import 'package:flutter_test/flutter_test.dart';
import 'package:tiefprompt/features/voice_follow/matching/script_matcher.dart';
import 'package:tiefprompt/features/voice_follow/matching/script_segmenter.dart';

void main() {
  const sampleScript = '''
管的是自己公司那一台机器。
可你一换电脑、麻烦就来了。
所有的配置都得重新安装一遍。
今天我们来测试离线提词器的语音跟随功能。
这个功能可以自动识别你正在说的话。
当你跳过几段继续读时，它依然能够稳稳跟上。
最后感谢大家的观看，我们下期再见！
''';

  group('Continuous ASR char-pacing + semantic SegmentMatcher', () {
    test('handles exact screenshot scenario: oral insertion "可你一旦换了电脑" matches "可你一换电脑"', () {
      final segments = ScriptSegmenter.segment(sampleScript);
      final matcher = SegmentMatcher(segments);

      // Speaking sentence 0
      final r0 = matcher.updateWithRecognizedText('管的是自己公司那一台机器');
      expect(r0.activeSegmentIndex, 0);
      expect(r0.activeLocalCharOffset, greaterThan(5));
      expect(r0.positionAdvanced, isTrue);

      // Now user says "可你一旦换了电脑" (with inserted "旦" and "了") across sentence boundary!
      final r1 = matcher.updateWithRecognizedText('管的是自己公司那一台机器可你一旦换了电脑');
      expect(r1.activeSegmentIndex, 1);
      expect(r1.matched, isTrue);
      expect(r1.positionAdvanced, isTrue);
    });

    test('silence / non-speech noise (no new chars) produces zero movement', () {
      final segments = ScriptSegmenter.segment(sampleScript);
      final matcher = SegmentMatcher(segments);

      final r1 = matcher.updateWithRecognizedText('管的是自己');
      final segAfter = r1.activeSegmentIndex;
      final charAfter = r1.activeLocalCharOffset;

      // Same text repeated (no new spoken characters) -> idle, zero advance
      final r2 = matcher.updateWithRecognizedText('管的是自己');
      expect(r2.action, PacingAction.idle);
      expect(r2.positionAdvanced, isFalse);
      expect(r2.activeSegmentIndex, segAfter);
      expect(r2.activeLocalCharOffset, charAfter);
    });

    test('advances gently by char count even when ASR outputs total typos', () {
      final segments = ScriptSegmenter.segment(sampleScript);
      final matcher = SegmentMatcher(segments);

      final r = matcher.updateWithRecognizedText('香蕉苹果橘子西瓜葡萄');
      expect(r.action, PacingAction.charPacing);
      expect(r.positionAdvanced, isTrue);
      expect(r.activeLocalCharOffset, greaterThan(0));
    });

    test('waits in place (never scrolls backwards) when screen is slightly ahead', () {
      final segments = ScriptSegmenter.segment(sampleScript);
      final matcher = SegmentMatcher(segments);

      // Suppose cursor is already at segment 1, char 8
      matcher.syncToPosition(1, 8);

      // Speaker says words from segment 0 (behind cursor) -> MUST wait, never move backwards
      final res = matcher.updateWithRecognizedText('管的是自己公司那一台机器');
      expect(res.activeSegmentIndex, 1);
      expect(res.activeLocalCharOffset, greaterThanOrEqualTo(8));
      expect(res.positionAdvanced, isFalse);
      expect(res.action, PacingAction.waitingForSpeaker);
    });

    test('tolerates Chinese homophone ASR typos via pinyin matching', () {
      final segments = ScriptSegmenter.segment(sampleScript);
      final matcher = SegmentMatcher(segments);
      matcher.syncToPosition(2, 0);

      // "今天我们来侧室离线题词气" -> matches segment 3 ("今天我们来测试离线提词器的语音跟随功能。")
      final res = matcher.updateWithRecognizedText('今天我们来侧室离线题词气');
      expect(res.activeSegmentIndex, 3);
      expect(res.matched, isTrue);
      expect(res.positionAdvanced, isTrue);
    });

    test('manual or remote syncToPosition re-anchors immediately', () {
      final segments = ScriptSegmenter.segment(sampleScript);
      final matcher = SegmentMatcher(segments);

      matcher.syncToPosition(4, 0);
      expect(matcher.currentSegmentIndex, 4);

      final res = matcher.updateWithRecognizedText('当你跳过几段继续读时');
      expect(res.activeSegmentIndex, 5);
      expect(res.positionAdvanced, isTrue);
    });
  });
}
