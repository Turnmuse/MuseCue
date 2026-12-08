import 'dart:typed_data';

/// Result emitted by any streaming speech recognition backend.
class SpeechRecognitionEvent {
  /// Latest recognized text for the current utterance (or incremental delta).
  final String text;

  /// True when the recognizer detected an utterance endpoint / pause.
  final bool isEndpoint;

  const SpeechRecognitionEvent({
    required this.text,
    this.isEndpoint = false,
  });
}

/// Abstract streaming ASR engine interface.
///
/// Scheme A (offline on-device sherpa-onnx) implements this interface.
/// Future Scheme B (cloud WebSocket ASR such as Aliyun / Volcano / iFlytek)
/// can simply implement this exact interface without touching script matching
/// or prompter scrolling logic.
abstract class SpeechRecognizerEngine {
  /// Human-readable engine name (e.g. "Offline Sherpa-ONNX" or "Cloud ASR").
  String get engineName;

  /// Stream of incremental recognition events.
  Stream<SpeechRecognitionEvent> get events;

  /// Prepare the engine (load local ONNX model or open cloud WebSocket).
  Future<void> initialize();

  /// Feed mono 16-bit signed little-endian PCM audio bytes.
  void feedPcm16(Uint8List pcm16Bytes, {int sampleRate = 16000});

  /// Release native/network resources cleanly.
  Future<void> dispose();
}
