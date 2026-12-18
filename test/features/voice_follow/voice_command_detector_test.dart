import 'package:flutter_test/flutter_test.dart';
import 'package:musecue/features/voice_follow/matching/voice_command_detector.dart';

void main() {
  group('VoiceCommandDetector (pinyin + English tolerant)', () {
    test('triggers scrollUp on Chinese homophones via toneless pinyin', () {
      final detector = VoiceCommandDetector(
        config: const VoiceCommandConfig(),
        cooldown: const Duration(milliseconds: 400),
      );
      final t0 = DateTime(2026, 12, 18, 12, 0, 0);

      // Single "上" in normal speech must NOT trigger!
      expect(detector.detect('上面的内容很重要', now: t0), isNull);

      // Homophone "尚尚" (same pinyin shang shang as "上上") triggers scrollUp!
      final hit = detector.detect(
        '上面的内容很重要尚尚',
        now: t0.add(const Duration(seconds: 1)),
      );
      expect(hit, isNotNull);
      expect(hit!.command, VoiceScrollCommand.scrollUp);
      expect(hit.matchedKeyword, '上上');
    });

    test('triggers scrollDown on "夏夏" (homophone of "下下") and "down down"', () {
      final detector = VoiceCommandDetector(
        config: const VoiceCommandConfig(),
        cooldown: const Duration(milliseconds: 400),
      );
      final t0 = DateTime(2026, 12, 18, 12, 0, 0);

      final hitZh = detector.detect('夏夏', isEndpoint: true, now: t0);
      expect(hitZh?.command, VoiceScrollCommand.scrollDown);
      expect(hitZh?.matchedKeyword, '下下');

      final hitEn = detector.detect(
        'Down down',
        isEndpoint: true,
        now: t0.add(const Duration(seconds: 1)),
      );
      expect(hitEn?.command, VoiceScrollCommand.scrollDown);
      expect(hitEn?.matchedKeyword, 'down down');
    });

    test('supports continuous repeat ("上上" then extra "上") after cooldown', () {
      final detector = VoiceCommandDetector(
        config: const VoiceCommandConfig(),
        cooldown: const Duration(milliseconds: 400),
      );
      final t0 = DateTime(2026, 12, 18, 12, 0, 0);

      final first = detector.detect('上上', now: t0);
      expect(first?.command, VoiceScrollCommand.scrollUp);

      // Too fast (inside cooldown) -> ignored
      final tooFast = detector.detect(
        '上上上',
        now: t0.add(const Duration(milliseconds: 150)),
      );
      expect(tooFast, isNull);

      // After cooldown -> extra repeat triggers another step
      final second = detector.detect(
        '上上上上',
        now: t0.add(const Duration(milliseconds: 500)),
      );
      expect(second?.command, VoiceScrollCommand.scrollUp);
    });

    test('respects disabled toggle and protects locked keywords', () {
      final detector = VoiceCommandDetector(
        config: const VoiceCommandConfig(enabled: false),
      );
      expect(detector.detect('上上'), isNull);
      expect(detector.detect('下下'), isNull);

      expect(VoiceCommandConfig.isLockedKeyword('上上'), isTrue);
      expect(VoiceCommandConfig.isLockedKeyword('下下'), isTrue);
      expect(VoiceCommandConfig.isLockedKeyword('回回'), isFalse);

      final ensured = VoiceCommandConfig.ensureRequired(
        ['退退'],
        VoiceCommandConfig.lockedUpKeyword,
      );
      expect(ensured.first, '上上');
      expect(ensured, contains('退退'));
    });
  });
}
