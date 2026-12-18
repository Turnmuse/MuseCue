import 'package:lpinyin/lpinyin.dart';

enum VoiceScrollCommand {
  none,
  /// Scroll backward toward earlier lines (看前面 / 重念).
  scrollUp,
  /// Scroll forward toward later lines (看后面 / 跳过).
  scrollDown,
}

class VoiceCommandMatch {
  final VoiceScrollCommand command;
  final String matchedKeyword;

  const VoiceCommandMatch({
    required this.command,
    required this.matchedKeyword,
  });
}

class VoiceCommandConfig {
  static const String lockedUpKeyword = '上上';
  static const String lockedDownKeyword = '下下';

  static const List<String> defaultUpKeywords = [
    lockedUpKeyword,
    '回回',
    'up up',
    'back back',
  ];

  static const List<String> defaultDownKeywords = [
    lockedDownKeyword,
    '走走',
    'down down',
    'next next',
  ];

  final bool enabled;
  final List<String> upKeywords;
  final List<String> downKeywords;

  const VoiceCommandConfig({
    this.enabled = true,
    this.upKeywords = defaultUpKeywords,
    this.downKeywords = defaultDownKeywords,
  });

  VoiceCommandConfig copyWith({
    bool? enabled,
    List<String>? upKeywords,
    List<String>? downKeywords,
  }) {
    return VoiceCommandConfig(
      enabled: enabled ?? this.enabled,
      upKeywords: upKeywords ?? this.upKeywords,
      downKeywords: downKeywords ?? this.downKeywords,
    );
  }

  static bool isLockedKeyword(String keyword) {
    final trimmed = keyword.trim();
    return trimmed == lockedUpKeyword || trimmed == lockedDownKeyword;
  }

  static List<String> ensureRequired(
    List<String> list,
    String requiredKeyword,
  ) {
    final cleaned = <String>[];
    final seen = <String>{};
    void addIfValid(String raw) {
      final t = raw.trim();
      if (t.isEmpty) return;
      final lower = t.toLowerCase();
      if (seen.add(lower)) {
        cleaned.add(t);
      }
    }

    addIfValid(requiredKeyword);
    for (final item in list) {
      addIfValid(item);
    }
    return cleaned;
  }
}

class _CompiledCommand {
  final VoiceScrollCommand command;
  final String keyword;
  final List<String> phoneticTokens;

  const _CompiledCommand({
    required this.command,
    required this.keyword,
    required this.phoneticTokens,
  });
}

/// Detects repeated scroll commands in live streaming ASR text using toneless
/// Chinese pinyin & normalized English word tokens so homophone typos
/// (e.g. "尚尚" for "上上", "夏夏" for "下下") still trigger reliably.
class VoiceCommandDetector {
  static final RegExp _isCjk = RegExp(r'[\u4e00-\u9fff]');
  static final RegExp _wordToken = RegExp(r'[\u4e00-\u9fff]|[a-zA-Z0-9]+');

  final Duration cooldown;
  List<_CompiledCommand> _compiled = const [];
  bool _enabled = true;

  int _lastUtteranceTokenCount = 0;
  int _consumedUntilToken = 0;
  DateTime _lastTriggerTime = DateTime.fromMillisecondsSinceEpoch(0);

  VoiceCommandDetector({
    required VoiceCommandConfig config,
    this.cooldown = const Duration(milliseconds: 450),
  }) {
    updateConfig(config);
  }

  void updateConfig(VoiceCommandConfig config) {
    _enabled = config.enabled;
    final list = <_CompiledCommand>[];
    for (final kw in config.upKeywords) {
      final tokens = toPhoneticTokens(kw);
      if (tokens.isNotEmpty) {
        list.add(
          _CompiledCommand(
            command: VoiceScrollCommand.scrollUp,
            keyword: kw,
            phoneticTokens: tokens,
          ),
        );
      }
    }
    for (final kw in config.downKeywords) {
      final tokens = toPhoneticTokens(kw);
      if (tokens.isNotEmpty) {
        list.add(
          _CompiledCommand(
            command: VoiceScrollCommand.scrollDown,
            keyword: kw,
            phoneticTokens: tokens,
          ),
        );
      }
    }
    // Prefer longer commands first if prefixes overlap.
    list.sort(
      (a, b) => b.phoneticTokens.length.compareTo(a.phoneticTokens.length),
    );
    _compiled = list;
  }

  void resetUtterance() {
    _lastUtteranceTokenCount = 0;
    _consumedUntilToken = 0;
  }

  /// Inspects the current streaming ASR utterance. Returns a [VoiceCommandMatch]
  /// when a configured keyword is detected in newly spoken tokens.
  VoiceCommandMatch? detect(
    String recognizedText, {
    bool isEndpoint = false,
    DateTime? now,
  }) {
    if (!_enabled || _compiled.isEmpty) {
      if (isEndpoint) resetUtterance();
      return null;
    }

    final tokens = toPhoneticTokens(recognizedText);
    if (tokens.length < _lastUtteranceTokenCount) {
      // Utterance restarted cleanly.
      _consumedUntilToken = 0;
    }
    _lastUtteranceTokenCount = tokens.length;

    if (tokens.length <= _consumedUntilToken) {
      if (isEndpoint) resetUtterance();
      return null;
    }

    final freshTokens = tokens.sublist(_consumedUntilToken);
    final currentTime = now ?? DateTime.now();

    VoiceCommandMatch? hit;
    for (final cmd in _compiled) {
      final pat = cmd.phoneticTokens;
      if (freshTokens.length < pat.length) continue;

      // Check if freshTokens ends with pat (or contains pat right before tail noise).
      final startIdx = freshTokens.length - pat.length;
      if (_matchesAt(freshTokens, startIdx, pat)) {
        if (currentTime.difference(_lastTriggerTime) >= cooldown) {
          _lastTriggerTime = currentTime;
          _consumedUntilToken = tokens.length;
          hit = VoiceCommandMatch(
            command: cmd.command,
            matchedKeyword: cmd.keyword,
          );
        }
        break;
      }
    }

    // Support rapid continuous repeat like "上上上" after "上上" already triggered:
    // if the very last token repeats the 2-token identical command (e.g. shang),
    // trigger again once cooldown elapses!
    if (hit == null &&
        _consumedUntilToken > 0 &&
        freshTokens.length == 1 &&
        currentTime.difference(_lastTriggerTime) >= cooldown) {
      final tail = freshTokens.first;
      final prevToken = tokens[_consumedUntilToken - 1];
      if (tail == prevToken) {
        for (final cmd in _compiled) {
          final pat = cmd.phoneticTokens;
          if (pat.length == 2 && pat[0] == tail && pat[1] == tail) {
            _lastTriggerTime = currentTime;
            _consumedUntilToken = tokens.length;
            hit = VoiceCommandMatch(
              command: cmd.command,
              matchedKeyword: cmd.keyword,
            );
            break;
          }
        }
      }
    }

    if (isEndpoint) {
      resetUtterance();
    }
    return hit;
  }

  bool _matchesAt(List<String> haystack, int start, List<String> needle) {
    for (var i = 0; i < needle.length; i++) {
      if (haystack[start + i] != needle[i]) return false;
    }
    return true;
  }

  /// Converts mixed Chinese/English text into toneless pinyin + lowercase English tokens.
  /// Example: "尚尚" -> ["shang", "shang"], "Up Up!" -> ["up", "up"].
  static List<String> toPhoneticTokens(String text) {
    final result = <String>[];
    for (final m in _wordToken.allMatches(text)) {
      final raw = m.group(0)!;
      if (_isCjk.hasMatch(raw)) {
        final py = PinyinHelper.getPinyinE(
          raw,
          separator: '',
          defPinyin: raw,
          format: PinyinFormat.WITHOUT_TONE,
        ).trim().toLowerCase();
        result.add(py.isNotEmpty ? py : raw);
      } else {
        result.add(raw.toLowerCase());
      }
    }
    return result;
  }
}
