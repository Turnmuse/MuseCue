import 'dart:math' as math;

import 'package:tiefprompt/features/voice_follow/matching/script_segmenter.dart';

class _FlatToken {
  final int segmentIndex;
  final int localCharOffset;
  final String token;
  final String pinyin;

  const _FlatToken({
    required this.segmentIndex,
    required this.localCharOffset,
    required this.token,
    required this.pinyin,
  });
}

enum PacingAction {
  idle,
  charPacing,
  semanticAdvance,
  waitingForSpeaker,
}

class SegmentMatchResult {
  /// Currently locked sentence/segment index in [0, totalSegments - 1].
  final int activeSegmentIndex;

  /// Exact character index inside [activeSegmentIndex]'s displayText.
  final int activeLocalCharOffset;

  /// Lead-ahead scroll target segment (compensates for ASR latency).
  final int scrollTargetSegmentIndex;

  /// Lead-ahead scroll target char offset inside [scrollTargetSegmentIndex].
  final int scrollTargetLocalCharOffset;

  /// Total number of segments in the script.
  final int totalSegments;

  /// Match confidence in [0.0, 1.0].
  final double confidence;

  /// True when the target position moved forward on this update.
  final bool positionAdvanced;

  /// True when semantic matching locked onto the script.
  final bool matched;

  final PacingAction action;

  const SegmentMatchResult({
    required this.activeSegmentIndex,
    required this.activeLocalCharOffset,
    required this.scrollTargetSegmentIndex,
    required this.scrollTargetLocalCharOffset,
    required this.totalSegments,
    required this.confidence,
    required this.positionAdvanced,
    required this.matched,
    required this.action,
  });
}

/// Hybrid ASR-driven matcher:
/// 1. Primary driver = incremental spoken character count (ΔN):
///    - Non-speech noise / silence -> ΔN = 0 -> stays completely still.
///    - Speaking (even with ASR typos or paraphrasing) -> ΔN > 0 -> gentle forward pacing.
/// 2. Semantic regulator = cross-sentence Skip-1 Bigram + toneless pinyin matching:
///    - Matched ahead of cursor -> smoothly advances target so the 60fps motor accelerates to catch up.
///    - Matched behind cursor -> holds steady (waits for speaker, NEVER scrolls backwards!).
///    - Unmatched (typo / free improvisation) -> gentle char pacing (0.65x) so it never freezes
///      and never runs far away.
/// 3. Instant bookmark re-anchor via [syncToPosition] for touch drag AND Bluetooth remote jumps.
class SegmentMatcher {
  final List<ScriptSegment> segments;
  final List<_FlatToken> _flat = [];

  int _cursor = 0;
  double _charCarry = 0.0;
  int _lastUtteranceTokenCount = 0;

  int? _pendingJumpToken;
  int _pendingJumpConfirmations = 0;

  static final RegExp _keepChar = RegExp(r'[\u4e00-\u9fffA-Za-z0-9]');
  static const Set<String> _stopChars = {
    '的', '了', '是', '在', '我', '有', '和', '就', '不', '人',
    '都', '一', '个', '上', '也', '很', '到', '说', '要', '去',
    '你', '会', '着', '没', '看', '好', '这', '那', '啊', '嗯',
    '呢', '吧', '嘛', '呀', '哦', '呃', '然', '后', '其', '实',
  };

  SegmentMatcher(this.segments) {
    _buildFlatIndex();
  }

  void _buildFlatIndex() {
    _flat.clear();
    for (final seg in segments) {
      int tokenIdx = 0;
      for (var charIdx = 0; charIdx < seg.displayText.length; charIdx++) {
        if (!_keepChar.hasMatch(seg.displayText[charIdx])) continue;
        if (tokenIdx >= seg.tokens.length) break;
        _flat.add(
          _FlatToken(
            segmentIndex: seg.index,
            localCharOffset: charIdx,
            token: seg.tokens[tokenIdx],
            pinyin: seg.pinyins[tokenIdx],
          ),
        );
        tokenIdx++;
      }
    }
    _cursor = 0;
    _charCarry = 0.0;
    _lastUtteranceTokenCount = 0;
    _pendingJumpToken = null;
    _pendingJumpConfirmations = 0;
  }

  static const int _leadAheadTokens = 4;

  int get totalSegments => segments.length;

  int get _leadCursor =>
      _flat.isEmpty ? 0 : (_cursor + _leadAheadTokens).clamp(0, _flat.length - 1);

  int get currentSegmentIndex {
    if (_flat.isEmpty) return 0;
    return _flat[_cursor.clamp(0, _flat.length - 1)].segmentIndex;
  }

  int get currentLocalCharOffset {
    if (_flat.isEmpty) return 0;
    return _flat[_cursor.clamp(0, _flat.length - 1)].localCharOffset;
  }

  int get scrollTargetSegmentIndex {
    if (_flat.isEmpty) return 0;
    return _flat[_leadCursor].segmentIndex;
  }

  int get scrollTargetLocalCharOffset {
    if (_flat.isEmpty) return 0;
    return _flat[_leadCursor].localCharOffset;
  }

  SegmentMatchResult _buildResult({
    required double confidence,
    required bool positionAdvanced,
    required bool matched,
    required PacingAction action,
  }) {
    return SegmentMatchResult(
      activeSegmentIndex: currentSegmentIndex,
      activeLocalCharOffset: currentLocalCharOffset,
      scrollTargetSegmentIndex: scrollTargetSegmentIndex,
      scrollTargetLocalCharOffset: scrollTargetLocalCharOffset,
      totalSegments: segments.length,
      confidence: confidence,
      positionAdvanced: positionAdvanced,
      matched: matched,
      action: action,
    );
  }

  /// Re-anchor bookmark directly to a specific (segmentIndex, localCharOffset)
  /// after touch drag, long-press, or Bluetooth remote/keyboard scroll.
  void syncToPosition(int segmentIndex, int localCharOffset) {
    if (_flat.isEmpty) {
      _cursor = 0;
      return;
    }
    int bestIdx = 0;
    for (var i = 0; i < _flat.length; i++) {
      final t = _flat[i];
      if (t.segmentIndex < segmentIndex ||
          (t.segmentIndex == segmentIndex &&
              t.localCharOffset <= localCharOffset)) {
        bestIdx = i;
      } else {
        break;
      }
    }
    _cursor = bestIdx;
    _charCarry = 0.0;
    _pendingJumpToken = null;
    _pendingJumpConfirmations = 0;
  }

  void syncToSegment(int segmentIndex) => syncToPosition(segmentIndex, 0);

  SegmentMatchResult updateWithRecognizedText(
    String recognizedText, {
    bool isEndpoint = false,
  }) {
    if (_flat.isEmpty) {
      return const SegmentMatchResult(
        activeSegmentIndex: 0,
        activeLocalCharOffset: 0,
        scrollTargetSegmentIndex: 0,
        scrollTargetLocalCharOffset: 0,
        totalSegments: 0,
        confidence: 0.0,
        positionAdvanced: false,
        matched: false,
        action: PacingAction.idle,
      );
    }

    final (:tokens, :pinyins) = ScriptSegmenter.tokenizeWithPinyin(
      recognizedText,
    );

    final int deltaChars;
    if (tokens.length < _lastUtteranceTokenCount) {
      // New utterance started after a reset.
      deltaChars = tokens.length;
    } else {
      deltaChars = tokens.length - _lastUtteranceTokenCount;
    }

    _lastUtteranceTokenCount = isEndpoint ? 0 : tokens.length;

    if (deltaChars <= 0) {
      return _buildResult(
        confidence: 0.0,
        positionAdvanced: false,
        matched: false,
        action: PacingAction.idle,
      );
    }

    // 1) Try semantic match if we have at least 3 spoken tokens.
    if (tokens.length >= 3) {
      final tailLen = math.min(8, tokens.length);
      final qTokens = tokens.sublist(tokens.length - tailLen);
      final qPinyins = pinyins.sublist(pinyins.length - tailLen);

      // Cross-sentence near window: allows checking slightly behind (to detect
      // if screen ran ahead of the speaker) AND ahead up to +40 tokens.
      final nearStart = math.max(0, _cursor - qTokens.length - 18);
      final nearEnd = math.min(_flat.length, _cursor + 42);
      final nearBest = _searchRange(
        qTokens,
        qPinyins,
        nearStart,
        nearEnd,
        distanceScale: 0.07,
      );

      final nearThreshold = qTokens.length <= 3 ? 0.64 : 0.48;
      if (nearBest.score >= nearThreshold) {
        if (nearBest.endIndex > _cursor) {
          // Speaker is ahead -> smoothly advance bookmark (capped per step).
          _cursor = math.min(nearBest.endIndex, _cursor + 20);
          _charCarry = 0.0;
          _pendingJumpToken = null;
          _pendingJumpConfirmations = 0;
          return _buildResult(
            confidence: nearBest.score,
            positionAdvanced: true,
            matched: true,
            action: PacingAction.semanticAdvance,
          );
        } else {
          // Matched AT or BEHIND cursor -> screen is slightly ahead of speaker.
          // NEVER scroll backwards; wait in place for speaker to catch up!
          _charCarry = 0.0;
          _pendingJumpToken = null;
          _pendingJumpConfirmations = 0;
          return _buildResult(
            confidence: nearBest.score,
            positionAdvanced: false,
            matched: true,
            action: PacingAction.waitingForSpeaker,
          );
        }
      }

      // 2) Far jump window (+32 .. +120 tokens): requires >= 0.74 AND 2 confirmations.
      if (qTokens.length >= 5 && _cursor + 32 < _flat.length) {
        final jumpStart = _cursor + 32;
        final jumpEnd = math.min(_flat.length, _cursor + 120);
        final jumpBest = _searchRange(
          qTokens,
          qPinyins,
          jumpStart,
          jumpEnd,
          distanceScale: 0.04,
        );

        if (jumpBest.score >= 0.74) {
          if (_pendingJumpToken != null &&
              (jumpBest.endIndex - _pendingJumpToken!).abs() <= 14) {
            _pendingJumpConfirmations++;
          } else {
            _pendingJumpToken = jumpBest.endIndex;
            _pendingJumpConfirmations = 1;
          }

          if (_pendingJumpConfirmations >= 2) {
            _cursor = jumpBest.endIndex;
            _charCarry = 0.0;
            _pendingJumpToken = null;
            _pendingJumpConfirmations = 0;
            return _buildResult(
              confidence: jumpBest.score,
              positionAdvanced: true,
              matched: true,
              action: PacingAction.semanticAdvance,
            );
          }
        } else {
          _pendingJumpToken = null;
          _pendingJumpConfirmations = 0;
        }
      }
    }

    // 3) Fallback primary driver: ASR character-count pacing (0.88x responsive factor
    // so typos never stall scrolling and pace stays tightly synced to natural speech).
    _charCarry += deltaChars * 0.88;
    final step = _charCarry.floor();
    if (step > 0) {
      _charCarry -= step;
      final nextCursor = math.min(_flat.length - 1, _cursor + step);
      final moved = nextCursor > _cursor;
      _cursor = nextCursor;
      return _buildResult(
        confidence: 0.0,
        positionAdvanced: moved,
        matched: false,
        action: PacingAction.charPacing,
      );
    }

    return _buildResult(
      confidence: 0.0,
      positionAdvanced: false,
      matched: false,
      action: PacingAction.charPacing,
    );
  }

  ({double score, int endIndex}) _searchRange(
    List<String> qTokens,
    List<String> qPinyins,
    int rangeStart,
    int rangeEnd, {
    required double distanceScale,
  }) {
    double bestScore = 0.0;
    int bestEndIndex = _cursor;

    final spanLen = math.min(qTokens.length + 4, rangeEnd - rangeStart);
    if (spanLen < 2) {
      return (score: 0.0, endIndex: _cursor);
    }

    for (var start = rangeStart; start <= rangeEnd - 2; start++) {
      final end = math.min(rangeEnd, start + spanLen);
      final rawScore = _scoreSpanSkip1(qTokens, qPinyins, start, end);
      final candidateEnd = math.min(_flat.length - 1, start + qTokens.length);
      final distance = (candidateEnd - _cursor).abs();
      final penalty = (distance / 150.0) * distanceScale;
      final adjusted = rawScore - penalty;

      if (adjusted > bestScore) {
        bestScore = adjusted;
        bestEndIndex = candidateEnd;
      }
    }

    return (score: bestScore, endIndex: bestEndIndex);
  }

  double _charWeight(String ch) => _stopChars.contains(ch) ? 0.35 : 1.0;

  /// Order-aware unigram + Skip-1 Bigram score (tolerating 1-2 inserted oral chars
  /// like "可你一旦换了电脑" vs "可你一换电脑") blended 55% literal + 45% pinyin.
  double _scoreSpanSkip1(
    List<String> qTokens,
    List<String> qPinyins,
    int start,
    int end,
  ) {
    final qLen = qTokens.length;
    if (qLen == 0 || end <= start) return 0.0;

    double totalW = 0.0;
    double charHitW = 0.0;
    double pyHitW = 0.0;
    int searchCharFrom = start;
    int searchPyFrom = start;

    for (var i = 0; i < qLen; i++) {
      final ch = qTokens[i];
      final py = qPinyins[i];
      final w = _charWeight(ch);
      totalW += w;

      for (var j = searchCharFrom; j < end; j++) {
        if (_flat[j].token == ch) {
          charHitW += w;
          searchCharFrom = j + 1;
          break;
        }
      }

      for (var j = searchPyFrom; j < end; j++) {
        if (_flat[j].pinyin == py) {
          pyHitW += w;
          searchPyFrom = j + 1;
          break;
        }
      }
    }

    // Skip-1 Bigrams: check pairs (i, i+1) AND (i, i+2) within a 3-char window in script!
    double totalPairW = 0.0;
    double charPairHitW = 0.0;
    double pyPairHitW = 0.0;

    if (qLen >= 2) {
      for (var i = 0; i < qLen - 1; i++) {
        final maxStep = math.min(2, qLen - 1 - i);
        for (var step = 1; step <= maxStep; step++) {
          final a = qTokens[i];
          final b = qTokens[i + step];
          final pa = qPinyins[i];
          final pb = qPinyins[i + step];
          final pw =
              (_charWeight(a) + _charWeight(b)) * (step == 1 ? 0.5 : 0.35);
          totalPairW += pw;

          bool charMatched = false;
          bool pyMatched = false;
          for (var j = start; j < end - 1; j++) {
            final maxJ2 = math.min(end - 1, j + 2);
            if (!charMatched && _flat[j].token == a) {
              for (var j2 = j + 1; j2 <= maxJ2; j2++) {
                if (_flat[j2].token == b) {
                  charMatched = true;
                  break;
                }
              }
            }
            if (!pyMatched && _flat[j].pinyin == pa) {
              for (var j2 = j + 1; j2 <= maxJ2; j2++) {
                if (_flat[j2].pinyin == pb) {
                  pyMatched = true;
                  break;
                }
              }
            }
            if (charMatched && pyMatched) break;
          }

          if (charMatched) charPairHitW += pw;
          if (pyMatched) pyPairHitW += pw;
        }
      }
    }

    final charUni = totalW > 0 ? charHitW / totalW : 0.0;
    final pyUni = totalW > 0 ? pyHitW / totalW : 0.0;
    final charPair = totalPairW > 0 ? charPairHitW / totalPairW : 0.0;
    final pyPair = totalPairW > 0 ? pyPairHitW / totalPairW : 0.0;

    final charScore = charUni * 0.55 + charPair * 0.45;
    final pyScore = pyUni * 0.55 + pyPair * 0.45;
    return (charScore * 0.55 + pyScore * 0.45).clamp(0.0, 1.0);
  }
}
