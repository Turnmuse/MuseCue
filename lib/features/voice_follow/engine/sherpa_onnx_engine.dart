import 'dart:async';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:sherpa_onnx/sherpa_onnx.dart' as sherpa;
import 'package:tiefprompt/features/voice_follow/engine/speech_recognizer_engine.dart';

/// Resolved local file paths for a sherpa-onnx transducer model directory.
class SherpaModelFiles {
  final String encoderPath;
  final String decoderPath;
  final String joinerPath;
  final String tokensPath;

  const SherpaModelFiles({
    required this.encoderPath,
    required this.decoderPath,
    required this.joinerPath,
    required this.tokensPath,
  });

  /// Recursively locate encoder/decoder/joiner/tokens inside [modelDir],
  /// preferring int8 quantized ONNX files for faster mobile inference.
  static Future<SherpaModelFiles?> discover(Directory modelDir) async {
    if (!await modelDir.exists()) return null;

    final files = <File>[];
    await for (final entity
        in modelDir.list(recursive: true, followLinks: false)) {
      if (entity is File) {
        files.add(entity);
      }
    }

    String? pickOnnx(String prefix) {
      final matches = files.where((f) {
        final name = f.uri.pathSegments.last.toLowerCase();
        return name.startsWith(prefix) && name.endsWith('.onnx');
      }).toList();
      if (matches.isEmpty) return null;
      matches.sort((a, b) {
        final aInt8 = a.path.toLowerCase().contains('int8') ? 0 : 1;
        final bInt8 = b.path.toLowerCase().contains('int8') ? 0 : 1;
        return aInt8.compareTo(bInt8);
      });
      return matches.first.path;
    }

    final encoder = pickOnnx('encoder');
    final decoder = pickOnnx('decoder');
    final joiner = pickOnnx('joiner');
    final tokensMatches = files.where(
      (f) => f.uri.pathSegments.last.toLowerCase() == 'tokens.txt',
    );
    final tokens = tokensMatches.isNotEmpty ? tokensMatches.first.path : null;

    if (encoder == null || decoder == null || joiner == null || tokens == null) {
      return null;
    }

    return SherpaModelFiles(
      encoderPath: encoder,
      decoderPath: decoder,
      joinerPath: joiner,
      tokensPath: tokens,
    );
  }
}

/// Scheme A implementation: Pure offline on-device streaming ASR via sherpa-onnx
/// running inside a dedicated background [Isolate] so decoding never blocks UI animations.
class SherpaOnnxEngine implements SpeechRecognizerEngine {
  final Directory modelDir;
  final int numThreads;

  final _controller = StreamController<SpeechRecognitionEvent>.broadcast();
  Isolate? _isolate;
  ReceivePort? _receivePort;
  SendPort? _workerSendPort;
  bool _disposed = false;

  SherpaOnnxEngine({
    required this.modelDir,
    this.numThreads = 2,
  });

  @override
  String get engineName => 'Offline Sherpa-ONNX (Isolate)';

  @override
  Stream<SpeechRecognitionEvent> get events => _controller.stream;

  @override
  Future<void> initialize() async {
    final modelFiles = await SherpaModelFiles.discover(modelDir);
    if (modelFiles == null) {
      throw StateError(
        '模型文件不完整，缺少 encoder/decoder/joiner(.onnx) 或 tokens.txt',
      );
    }

    final receivePort = ReceivePort();
    _receivePort = receivePort;
    final readyCompleter = Completer<SendPort>();

    receivePort.listen((message) {
      if (message is SendPort) {
        if (!readyCompleter.isCompleted) {
          readyCompleter.complete(message);
        }
      } else if (message is Map) {
        final type = message['type'];
        if (type == 'error') {
          final err = StateError(message['message']?.toString() ?? '识别引擎初始化失败');
          if (!readyCompleter.isCompleted) {
            readyCompleter.completeError(err);
          }
        } else if (type == 'event' && !_disposed && !_controller.isClosed) {
          _controller.add(
            SpeechRecognitionEvent(
              text: message['text'] as String,
              isEndpoint: message['isEndpoint'] as bool,
            ),
          );
        }
      }
    });

    _isolate = await Isolate.spawn(_sherpaWorkerEntry, {
      'replyPort': receivePort.sendPort,
      'encoderPath': modelFiles.encoderPath,
      'decoderPath': modelFiles.decoderPath,
      'joinerPath': modelFiles.joinerPath,
      'tokensPath': modelFiles.tokensPath,
      'numThreads': numThreads,
    });

    _workerSendPort = await readyCompleter.future.timeout(
      const Duration(seconds: 20),
      onTimeout: () => throw TimeoutException('离线语音模型加载超时'),
    );
  }

  @override
  void feedPcm16(Uint8List pcm16Bytes, {int sampleRate = 16000}) {
    if (_disposed || _workerSendPort == null || pcm16Bytes.length < 2) return;
    _workerSendPort!.send({
      'type': 'pcm',
      'data': TransferableTypedData.fromList([pcm16Bytes]),
      'sampleRate': sampleRate,
    });
  }

  @override
  Future<void> dispose() async {
    _disposed = true;
    _workerSendPort?.send({'type': 'dispose'});
    _workerSendPort = null;
    _receivePort?.close();
    _receivePort = null;
    _isolate?.kill(priority: Isolate.immediate);
    _isolate = null;
    if (!_controller.isClosed) {
      await _controller.close();
    }
  }
}

void _sherpaWorkerEntry(Map<String, dynamic> initArgs) {
  final replyPort = initArgs['replyPort'] as SendPort;
  final commandPort = ReceivePort();

  sherpa.OnlineRecognizer? recognizer;
  sherpa.OnlineStream? stream;
  String lastEmittedText = '';

  try {
    sherpa.initBindings();

    final modelConfig = sherpa.OnlineModelConfig(
      transducer: sherpa.OnlineTransducerModelConfig(
        encoder: initArgs['encoderPath'] as String,
        decoder: initArgs['decoderPath'] as String,
        joiner: initArgs['joinerPath'] as String,
      ),
      tokens: initArgs['tokensPath'] as String,
      numThreads: initArgs['numThreads'] as int,
      provider: 'cpu',
      debug: false,
    );

    final config = sherpa.OnlineRecognizerConfig(
      model: modelConfig,
      enableEndpoint: true,
      rule1MinTrailingSilence: 2.0,
      rule2MinTrailingSilence: 1.0,
      rule3MinUtteranceLength: 16,
    );

    recognizer = sherpa.OnlineRecognizer(config);
    stream = recognizer.createStream();
    replyPort.send(commandPort.sendPort);
  } catch (e) {
    replyPort.send({'type': 'error', 'message': e.toString()});
    commandPort.close();
    return;
  }

  commandPort.listen((message) {
    if (message is! Map) return;
    final type = message['type'];
    if (type == 'dispose') {
      stream?.free();
      recognizer?.free();
      commandPort.close();
      return;
    }

    if (type == 'pcm' && recognizer != null && stream != null) {
      final transferable = message['data'] as TransferableTypedData;
      final sampleRate = message['sampleRate'] as int;
      final bytes = transferable.materialize().asUint8List();
      if (bytes.length < 2) return;

      final byteData = ByteData.sublistView(bytes);
      final sampleCount = bytes.length ~/ 2;
      final samples = Float32List(sampleCount);
      for (var i = 0; i < sampleCount; i++) {
        samples[i] = byteData.getInt16(i * 2, Endian.little) / 32768.0;
      }

      stream.acceptWaveform(samples: samples, sampleRate: sampleRate);
      while (recognizer.isReady(stream)) {
        recognizer.decode(stream);
      }

      final text = recognizer.getResult(stream).text.trim();
      final isEndpoint = recognizer.isEndpoint(stream);

      if (text.isNotEmpty && (text != lastEmittedText || isEndpoint)) {
        lastEmittedText = text;
        replyPort.send({
          'type': 'event',
          'text': text,
          'isEndpoint': isEndpoint,
        });
      }

      if (isEndpoint) {
        recognizer.reset(stream);
        lastEmittedText = '';
      }
    }
  });
}
