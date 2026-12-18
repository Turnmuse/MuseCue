import 'package:flutter_test/flutter_test.dart';
import 'package:musecue/features/voice_follow/matching/voice_command_detector.dart';

void main() {
  group('VoiceCommandDetector (locale-aware defaults + global custom)', () {
    test('zh defaults trigger on Chinese homophones and exclude EN defaults', () {
      const cfg = VoiceCommandConfig(languageCode: 'zh');
      expect(cfg.effectiveUpKeywords, containsAll(['上上', '回回']));
      expect(cfg.effectiveUpKeywords, isNot(contains('up up')));
      expect(cfg.isLockedUp('上上'), isTrue);
      expect(cfg.isLockedUp('回回'), isFalse);
      expect(cfg.isLockedDown('下下'), isTrue);

      final detector = VoiceCommandDetector(
        config: cfg,
        cooldown: const Duration(milliseconds: 400),
      );
      final t0 = DateTime(2026, 12, 18, 12, 0, 0);

      // Single "上" in normal speech must NOT trigger!
      expect(detector.detect('上面的内容很重要', now: t0), isNull);

      // Homophone "尚尚" triggers scrollUp via toneless pinyin.
      final hitUp = detector.detect(
        '上面的内容很重要尚尚',
        isEndpoint: true,
        now: t0.add(const Duration(seconds: 1)),
      );
      expect(hitUp?.command, VoiceScrollCommand.scrollUp);
      expect(hitUp?.matchedKeyword, '上上');

      // Homophone "夏夏" triggers scrollDown via toneless pinyin.
      final hitDown = detector.detect(
        '夏夏',
        isEndpoint: true,
        now: t0.add(const Duration(seconds: 2)),
      );
      expect(hitDown?.command, VoiceScrollCommand.scrollDown);
      expect(hitDown?.matchedKeyword, '下下');
    });

    test('en/de/ru/ar each have own locked defaults without zh clutter', () {
      const enCfg = VoiceCommandConfig(languageCode: 'en');
      expect(enCfg.effectiveUpKeywords, ['up up', 'back back']);
      expect(enCfg.effectiveDownKeywords, ['down down', 'next next']);
      expect(enCfg.isLockedUp('up up'), isTrue);
      expect(enCfg.isLockedDown('down down'), isTrue);

      final enDetector = VoiceCommandDetector(config: enCfg);
      expect(
        enDetector.detect('Down down', isEndpoint: true)?.command,
        VoiceScrollCommand.scrollDown,
      );

      final deDetector = VoiceCommandDetector(
        config: const VoiceCommandConfig(languageCode: 'de'),
      );
      expect(
        deDetector.detect('zurück zurück', isEndpoint: true)?.command,
        VoiceScrollCommand.scrollUp,
      );

      final ruDetector = VoiceCommandDetector(
        config: const VoiceCommandConfig(languageCode: 'ru'),
      );
      expect(
        ruDetector.detect('вниз вниз', isEndpoint: true)?.command,
        VoiceScrollCommand.scrollDown,
      );

      final arDetector = VoiceCommandDetector(
        config: const VoiceCommandConfig(languageCode: 'ar'),
      );
      expect(
        arDetector.detect('فوق فوق', isEndpoint: true)?.command,
        VoiceScrollCommand.scrollUp,
      );
    });

    test('custom keywords stay active across all languages', () {
      const enWithCustom = VoiceCommandConfig(
        languageCode: 'en',
        customUpKeywords: ['退退'],
        customDownKeywords: ['跳跳'],
      );
      expect(enWithCustom.effectiveUpKeywords, containsAll(['up up', '退退']));
      expect(
        enWithCustom.effectiveDownKeywords,
        containsAll(['down down', '跳跳']),
      );

      final detector = VoiceCommandDetector(config: enWithCustom);
      final hit = detector.detect('推推', isEndpoint: true);
      // "推" = tui, same toneless pinyin as "退" -> triggers custom "退退"!
      expect(hit?.command, VoiceScrollCommand.scrollUp);
      expect(hit?.matchedKeyword, '退退');
    });

    test('supports continuous repeat and respects disabled switch', () {
      final detector = VoiceCommandDetector(
        config: const VoiceCommandConfig(languageCode: 'zh'),
        cooldown: const Duration(milliseconds: 400),
      );
      final t0 = DateTime(2026, 12, 18, 12, 0, 0);

      expect(detector.detect('上上', now: t0)?.command, VoiceScrollCommand.scrollUp);
      expect(
        detector.detect('上上上', now: t0.add(const Duration(milliseconds: 150))),
        isNull,
      );
      expect(
        detector
            .detect('上上上上', now: t0.add(const Duration(milliseconds: 500)))
            ?.command,
        VoiceScrollCommand.scrollUp,
      );

      final disabled = VoiceCommandDetector(
        config: const VoiceCommandConfig(enabled: false, languageCode: 'zh'),
      );
      expect(disabled.detect('上上'), isNull);
    });
  });
}
