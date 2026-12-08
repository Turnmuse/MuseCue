import 'dart:math' as math;

class ScriptMatchResult {
  /// Exact character index in the raw script text.
  final int origCharOffset;

  /// Match confidence in [0.0, 1.0].
  final double confidence;

  /// True when the cursor moved based on this update.
  final bool matched;

  const ScriptMatchResult({
    required this.origCharOffset,
    required this.confidence,
    required this.matched,
  });
}

/// Anti-stuck, anti-jump sliding-window fuzzy script matcher.
///
/// Key guarantees:
/// 1. Reports exact [origCharOffset] in the raw script so the UI can map it to
///    exact rendered pixel Y via TextPainter (zero drift on blank/short lines).
/// 2. Never blindly drifts ahead when the user improvises off-script — holds steady
///    until the user returns to the script or manually scrolls.
/// 3. Two-zone matching:
///    - Near zone [cursor - 6, cursor + 36]: responsive normal reading, capped per step.
///    - Jump zone [cursor + 30, cursor + 120]: requires high weighted score (>= 0.74)
///      and 2 consecutive confirmations to allow intentional skips without false jumps.
class ScriptMatcher {
  final List<String> _tokens = [];
  final List<int> _origCharOffsets = [];
  int _cursor = 0;

  int? _pendingJumpTarget;
  int _pendingJumpConfirmations = 0;

  static final RegExp _keepChar = RegExp(r'[\u4e00-\u9fffA-Za-z0-9]');

  static const Set<String> _stopChars = {
    '的', '了', '是', '在', '我', '有', '和', '就', '不', '人',
    '都', '一', '个', '上', '也', '很', '到', '说', '要', '去',
    '你', '会', '着', '没', '看', '好', '这', '那', '啊', '嗯',
    '呢', '吧', '嘛', '呀', '哦', '呃', '然', '后', '其', '实',
  };

  ScriptMatcher(String rawScript) {
    _buildIndex(rawScript);
  }

  void _buildIndex(String raw) {
    _tokens.clear();
    _origCharOffsets.clear();
    _cursor = 0;
    _pendingJumpTarget = null;
    _pendingJumpConfirmations = 0;

    for (var i = 0; i < raw.length; i++) {
      final ch = raw[i];
      if (_keepChar.hasMatch(ch)) {
        _tokens.add(ch.toLowerCase());
        _origCharOffsets.add(i);
      }
    }
  }

  int get currentOrigCharOffset {
    if (_tokens.isEmpty) return 0;
    final idx = _cursor.clamp(0, _tokens.length - 1);
    return _origCharOffsets[idx];
  }

  /// Sync internal cursor directly to the exact character offset in the raw script.
  void syncToOrigOffset(int origCharOffset) {
    if (_tokens.isEmpty) return;
    var lo = 0;
    var hi = _tokens.length - 1;
    while (lo < hi) {
      final mid = (lo + hi) >> 1;
      if (_origCharOffsets[mid] < origCharOffset) {
        lo = mid + 1;
      } else {
        hi = mid;
      }
    }
    _cursor = lo;
    _pendingJumpTarget = null;
    _pendingJumpConfirmations = 0;
  }

  /// Feed the latest recognized text from ASR and compute updated exact char offset.
  ScriptMatchResult updateWithRecognizedText(String recognizedText) {
    if (_tokens.isEmpty) {
      return const ScriptMatchResult(
        origCharOffset: 0,
        confidence: 0.0,
        matched: false,
      );
    }

    final spoken = <String>[];
    for (var i = 0; i < recognizedText.length; i++) {
      final ch = recognizedText[i];
      if (_keepChar.hasMatch(ch)) {
        spoken.add(ch.toLowerCase());
      }
    }

    if (spoken.length < 2) {
      return ScriptMatchResult(
        origCharOffset: currentOrigCharOffset,
        confidence: 0.0,
        matched: false,
      );
    }

    final tailLen = math.min(10, spoken.length);
    final query = spoken.sublist(spoken.length - tailLen);

    // 1) Near zone: [cursor - 6, cursor + 36]
    final nearStart = math.max(0, _cursor - 6);
    final nearEnd = math.min(_tokens.length, _cursor + 36);
    final nearBest = _searchRange(query, nearStart, nearEnd, distanceScale: 0.08);

    final nearThreshold = query.length <= 3 ? 0.65 : 0.50;
    if (nearBest.score >= nearThreshold && nearBest.anchorIndex > _cursor) {
      // Smoothly advance up to 16 tokens per update so it tracks your voice
      // without ever racing ahead of what you're reading.
      _cursor = math.min(nearBest.anchorIndex, _cursor + 16);
      _pendingJumpTarget = null;
      _pendingJumpConfirmations = 0;
      return ScriptMatchResult(
        origCharOffset: currentOrigCharOffset,
        confidence: nearBest.score.clamp(0.0, 1.0),
        matched: true,
      );
    }

    // 2) Jump zone: [cursor + 30, cursor + 120] (requires 2 confirmations & >= 0.74)
    if (query.length >= 5 && _cursor + 30 < _tokens.length) {
      final jumpStart = _cursor + 30;
      final jumpEnd = math.min(_tokens.length, _cursor + 120);
      final jumpBest = _searchRange(
        query,
        jumpStart,
        jumpEnd,
        distanceScale: 0.05,
      );

      if (jumpBest.score >= 0.74) {
        if (_pendingJumpTarget != null &&
            (jumpBest.anchorIndex - _pendingJumpTarget!).abs() <= 16) {
          _pendingJumpConfirmations++;
        } else {
          _pendingJumpTarget = jumpBest.anchorIndex;
          _pendingJumpConfirmations = 1;
        }

        if (_pendingJumpConfirmations >= 2) {
          _cursor = jumpBest.anchorIndex;
          _pendingJumpTarget = null;
          _pendingJumpConfirmations = 0;
          return ScriptMatchResult(
            origCharOffset: currentOrigCharOffset,
            confidence: jumpBest.score.clamp(0.0, 1.0),
            matched: true,
          );
        }
      } else {
        _pendingJumpTarget = null;
        _pendingJumpConfirmations = 0;
      }
    }

    // Hold steady when unmatched (improvising / pausing) — never race ahead!
    return ScriptMatchResult(
      origCharOffset: currentOrigCharOffset,
      confidence: nearBest.score.clamp(0.0, 1.0),
      matched: false,
    );
  }

  ({double score, int anchorIndex}) _searchRange(
    List<String> query,
    int rangeStart,
    int rangeEnd, {
    required double distanceScale,
  }) {
    double bestScore = 0.0;
    int bestAnchorIndex = _cursor;

    final spanLen = math.min(query.length + 4, rangeEnd - rangeStart);
    if (spanLen < 2) {
      return (score: 0.0, anchorIndex: _cursor);
    }

    for (var start = rangeStart; start <= rangeEnd - 2; start++) {
      final end = math.min(rangeEnd, start + spanLen);
      final rawScore = _scoreSpanWeighted(query, start, end);
      final distance = (start - _cursor).abs();
      final penalty = (distance / 140.0) * distanceScale;
      final adjusted = rawScore - penalty;

      if (adjusted > bestScore) {
        bestScore = adjusted;
        // Anchor near the middle-end of the matched phrase rather than overshooting past it.
        bestAnchorIndex = math.min(
          _tokens.length - 1,
          start + (query.length * 0.7).round(),
        );
      }
    }

    return (score: bestScore, anchorIndex: bestAnchorIndex);
  }

  double _charWeight(String ch) => _stopChars.contains(ch) ? 0.35 : 1.0;

  double _scoreSpanWeighted(List<String> query, int start, int end) {
    final qLen = query.length;
    if (qLen == 0 || end <= start) return 0.0;

    double totalCharWeight = 0.0;
    double hitCharWeight = 0.0;
    int searchFrom = start;

    for (var i = 0; i < qLen; i++) {
      final ch = query[i];
      final w = _charWeight(ch);
      totalCharWeight += w;
      for (var j = searchFrom; j < end; j++) {
        if (_tokens[j] == ch) {
          hitCharWeight += w;
          searchFrom = j + 1;
          break;
        }
      }
    }

    double totalBigramWeight = 0.0;
    double hitBigramWeight = 0.0;
    if (qLen >= 2) {
      for (var i = 0; i < qLen - 1; i++) {
        final a = query[i];
        final b = query[i + 1];
        final bw = (_charWeight(a) + _charWeight(b)) * 0.5;
        totalBigramWeight += bw;
        for (var j = start; j < end - 1; j++) {
          if (_tokens[j] == a && _tokens[j + 1] == b) {
            hitBigramWeight += bw;
            break;
          }
        }
      }
    }

    final charRatio = totalCharWeight > 0 ? hitCharWeight / totalCharWeight : 0.0;
    final bigramRatio =
        totalBigramWeight > 0 ? hitBigramWeight / totalBigramWeight : 0.0;
    return charRatio * 0.50 + bigramRatio * 0.50;
  }
}
