/// The three coexisting scrolling modes for the teleprompter.
enum PrompterScrollMode {
  /// Constant-speed automatic scrolling (classic behavior).
  autoScroll,

  /// Scroll only while microphone volume exceeds threshold (existing dB mode).
  voiceVolume,

  /// Real-time speech-to-text script following (offline ASR now, extensible to cloud ASR).
  voiceFollow,
}

extension PrompterScrollModeX on PrompterScrollMode {
  String get storageKey => name;

  static PrompterScrollMode fromStorageKey(String? raw) {
    return PrompterScrollMode.values.firstWhere(
      (m) => m.name == raw,
      orElse: () => PrompterScrollMode.autoScroll,
    );
  }
}
