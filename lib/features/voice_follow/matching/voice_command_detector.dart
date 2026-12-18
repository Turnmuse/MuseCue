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

class LocaleCommandDefaults {
  final String lockedUp;
  final List<String> optionalUp;
  final String lockedDown;
  final List<String> optionalDown;

  const LocaleCommandDefaults({
    required this.lockedUp,
    required this.optionalUp,
    required this.lockedDown,
    required this.optionalDown,
  });
}

class VoiceCommandConfig {
  static const Map<String, LocaleCommandDefaults> defaultsByLanguage = {
    'zh': LocaleCommandDefaults(
      lockedUp: '上上',
      optionalUp: ['回回'],
      lockedDown: '下下',
      optionalDown: ['走走'],
    ),
    'en': LocaleCommandDefaults(
      lockedUp: 'up up',
      optionalUp: ['back back'],
      lockedDown: 'down down',
      optionalDown: ['next next'],
    ),
    'de': LocaleCommandDefaults(
      lockedUp: 'hoch hoch',
      optionalUp: ['zurück zurück'],
      lockedDown: 'runter runter',
      optionalDown: ['weiter weiter'],
    ),
    'ru': LocaleCommandDefaults(
      lockedUp: 'вверх вверх',
      optionalUp: ['назад назад'],
      lockedDown: 'вниз вниз',
      optionalDown: ['дальше дальше'],
    ),
    'ar': LocaleCommandDefaults(
      lockedUp: 'فوق فوق',
      optionalUp: ['ارجع ارجع'],
      lockedDown: 'تحت تحت',
      optionalDown: ['كمل كمل'],
    ),
  };

  static LocaleCommandDefaults defaultsForLanguage(String languageCode) {
    final norm = languageCode.toLowerCase().split(RegExp(r'[-_@]')).first;
    return defaultsByLanguage[norm] ?? defaultsByLanguage['en']!;
  }

  final bool enabled;

  /// Active app language code (e.g. 'zh', 'en', 'de', 'ru', 'ar').
  final String languageCode;

  /// User-defined custom keywords — language-independent, always preserved & active.
  final List<String> customUpKeywords;
  final List<String> customDownKeywords;

  /// Optional built-in defaults explicitly removed by the user (per language).
  final List<String> hiddenOptionalDefaults;

  const VoiceCommandConfig({
    this.enabled = true,
    this.languageCode = 'zh',
    this.customUpKeywords = const [],
    this.customDownKeywords = const [],
    this.hiddenOptionalDefaults = const [],
  });

  LocaleCommandDefaults get currentDefaults =>
      defaultsForLanguage(languageCode);

  /// Built-in defaults for the current language (excluding user-hidden optionals).
  List<String> get builtInUpKeywords => [
    currentDefaults.lockedUp,
    ...currentDefaults.optionalUp.where(
      (k) => !hiddenOptionalDefaults.contains(_hiddenKey(languageCode, true, k)),
    ),
  ];

  List<String> get builtInDownKeywords => [
    currentDefaults.lockedDown,
    ...currentDefaults.optionalDown.where(
      (k) => !hiddenOptionalDefaults.contains(_hiddenKey(languageCode, false, k)),
    ),
  ];

  /// Effective combined keywords = current language built-ins + global custom keywords.
  List<String> get effectiveUpKeywords =>
      _dedupe([...builtInUpKeywords, ...customUpKeywords]);

  List<String> get effectiveDownKeywords =>
      _dedupe([...builtInDownKeywords, ...customDownKeywords]);

  bool isLockedUp(String keyword) =>
      keyword.trim().toLowerCase() == currentDefaults.lockedUp.toLowerCase();

  bool isLockedDown(String keyword) =>
      keyword.trim().toLowerCase() == currentDefaults.lockedDown.toLowerCase();

  bool isCustomUp(String keyword) =>
      customUpKeywords.any((k) => k.toLowerCase() == keyword.toLowerCase());

  bool isCustomDown(String keyword) =>
      customDownKeywords.any((k) => k.toLowerCase() == keyword.toLowerCase());

  static String hiddenKeyFor(String languageCode, bool isUp, String keyword) =>
      _hiddenKey(languageCode, isUp, keyword);

  static String _hiddenKey(String languageCode, bool isUp, String keyword) {
    final norm = languageCode.toLowerCase().split(RegExp(r'[-_@]')).first;
    return '$norm:${isUp ? 'u' : 'd'}:${keyword.trim().toLowerCase()}';
  }

  static List<String> _dedupe(List<String> items) {
    final out = <String>[];
    final seen = <String>{};
    for (final raw in items) {
      final t = raw.trim();
      if (t.isEmpty) continue;
      if (seen.add(t.toLowerCase())) {
        out.add(t);
      }
    }
    return out;
  }

  VoiceCommandConfig copyWith({
    bool? enabled,
    String? languageCode,
    List<String>? customUpKeywords,
    List<String>? customDownKeywords,
    List<String>? hiddenOptionalDefaults,
  }) {
    return VoiceCommandConfig(
      enabled: enabled ?? this.enabled,
      languageCode: languageCode ?? this.languageCode,
      customUpKeywords: customUpKeywords ?? this.customUpKeywords,
      customDownKeywords: customDownKeywords ?? this.customDownKeywords,
      hiddenOptionalDefaults:
          hiddenOptionalDefaults ?? this.hiddenOptionalDefaults,
    );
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
/// Chinese pinyin & Unicode normalized word tokens so homophone typos
/// (e.g. "尚尚" for "上上", "夏夏" for "下下") and multilingual commands
/// (EN / DE / RU / AR) trigger reliably.
class VoiceCommandDetector {
  static final RegExp _isCjk = RegExp(r'[\u4e00-\u9fff]');
  static final RegExp _wordToken = RegExp(
    r'[\u4e00-\u9fff]|[\p{L}\p{N}]+',
    unicode: true,
  );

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
    for (final kw in config.effectiveUpKeywords) {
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
    for (final kw in config.effectiveDownKeywords) {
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
    list.sort(
      (a, b) => b.phoneticTokens.length.compareTo(a.phoneticTokens.length),
    );
    _compiled = list;
  }

  void resetUtterance() {
    _lastUtteranceTokenCount = 0;
    _consumedUntilToken = 0;
  }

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

    // Continuous repeat support: e.g. "上上上" after "上上" already triggered.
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

  /// Converts CJK characters into toneless pinyin and non-CJK words into lowercase.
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
