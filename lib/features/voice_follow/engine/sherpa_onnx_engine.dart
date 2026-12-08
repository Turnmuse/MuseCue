import 'dart:async';
import 'dart:io';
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
    await for (final entity in modelDir.list(recursive: true, followLinks: false)) {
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

/// Scheme A implementation: Pure offline on-device streaming ASR via sherpa-onnx.
class SherpaOnnxEngine implements SpeechRecognizerEngine {
  final Directory modelDir;
  final int numThreads;

  static bool _bindingsInitialized = false;

  final _controller = StreamController<SpeechRecognitionEvent>.broadcast();
  sherpa.OnlineRecognizer? _recognizer;
  sherpa.OnlineStream? _stream;
  String _lastEmittedText = '';
  bool _disposed = false;

  SherpaOnnxEngine({
    required this.modelDir,
    this.numThreads = 2,
  });

  @override
  String get engineName => 'Offline Sherpa-ONNX';

  @override
  Stream<SpeechRecognitionEvent> get events => _controller.stream;

  @override
  Future<void> initialize() async {
    if (!_bindingsInitialized) {
      sherpa.initBindings();
      _bindingsInitialized = true;
    }

    final modelFiles = await SherpaModelFiles.discover(modelDir);
    if (modelFiles == null) {
      throw StateError(
        '模型文件不完整，缺少 encoder/decoder/joiner(.onnx) 或 tokens.txt',
      );
    }

    final modelConfig = sherpa.OnlineModelConfig(
      transducer: sherpa.OnlineTransducerModelConfig(
        encoder: modelFiles.encoderPath,
        decoder: modelFiles.decoderPath,
        joiner: modelFiles.joinerPath,
      ),
      tokens: modelFiles.tokensPath,
      numThreads: numThreads,
      provider: 'cpu',
      debug: false,
    );

    final config = sherpa.OnlineRecognizerConfig(
      model: modelConfig,
      enableEndpoint: true,
      rule1MinTrailingSilence: 2.0,
      rule2MinTrailingSilence: 1.0,
      rule3MinUtteranceLength: 18,
    );

    _recognizer = sherpa.OnlineRecognizer(config);
    _stream = _recognizer!.createStream();
  }

  @override
  void feedPcm16(Uint8List pcm16Bytes, {int sampleRate = 16000}) {
    if (_disposed || _recognizer == null || _stream == null) return;
    if (pcm16Bytes.length < 2) return;

    final samples = _pcm16ToFloat32(pcm16Bytes);
    _stream!.acceptWaveform(samples: samples, sampleRate: sampleRate);

    while (_recognizer!.isReady(_stream!)) {
      _recognizer!.decode(_stream!);
    }

    final result = _recognizer!.getResult(_stream!);
    final text = result.text.trim();
    final isEndpoint = _recognizer!.isEndpoint(_stream!);

    if (text.isNotEmpty && (text != _lastEmittedText || isEndpoint)) {
      _lastEmittedText = text;
      if (!_controller.isClosed) {
        _controller.add(
          SpeechRecognitionEvent(text: text, isEndpoint: isEndpoint),
        );
      }
    }

    if (isEndpoint) {
      _recognizer!.reset(_stream!);
      _lastEmittedText = '';
    }
  }

  Float32List _pcm16ToFloat32(Uint8List bytes) {
    final byteData = ByteData.sublistView(bytes);
    final sampleCount = bytes.length ~/ 2;
    final floats = Float32List(sampleCount);
    for (var i = 0; i < sampleCount; i++) {
      final sample = byteData.getInt16(i * 2, Endian.little);
      floats[i] = sample / 32768.0;
    }
    return floats;
  }

  @override
  Future<void> dispose() async {
    _disposed = true;
    _stream?.free();
    _stream = null;
    _recognizer?.free();
    _recognizer = null;
    await _controller.close();
  }
}
