import 'package:lpinyin/lpinyin.dart';

class ScriptSegment {
  final int index;
  final String displayText;
  final List<String> tokens;
  final List<String> pinyins;
  final bool paragraphBreakAfter;

  const ScriptSegment({
    required this.index,
    required this.displayText,
    required this.tokens,
    required this.pinyins,
    required this.paragraphBreakAfter,
  });
}

/// Splits a raw teleprompter script into sentence/clause-level segments for
/// exact RenderBox-based scrolling and sentence-aware voice matching.
class ScriptSegmenter {
  static final RegExp _keepChar = RegExp(r'[\u4e00-\u9fffA-Za-z0-9]');
  static final RegExp _isCjk = RegExp(r'[\u4e00-\u9fff]');
  static final RegExp _strongSplit = RegExp(r'(?<=[。！？!?；;])');
  static final RegExp _softSplit = RegExp(r'(?<=[，,、])');

  static List<ScriptSegment> segment(String rawScript) {
    final normalized = rawScript.replaceAll('\r\n', '\n').replaceAll('\r', '\n');
    final lines = normalized.split('\n');
    final result = <ScriptSegment>[];

    for (var lineIdx = 0; lineIdx < lines.length; lineIdx++) {
      final line = lines[lineIdx].trim();
      if (line.isEmpty) {
        // Mark previous segment as having extra paragraph break if an empty line follows.
        if (result.isNotEmpty && !result.last.paragraphBreakAfter) {
          final last = result.removeLast();
          result.add(
            ScriptSegment(
              index: last.index,
              displayText: last.displayText,
              tokens: last.tokens,
              pinyins: last.pinyins,
              paragraphBreakAfter: true,
            ),
          );
        }
        continue;
      }

      final pieces = _splitLineIntoClauses(line);
      for (var i = 0; i < pieces.length; i++) {
        final piece = pieces[i].trim();
        if (piece.isEmpty) continue;

        final isLastInLine = i == pieces.length - 1;
        final (:tokens, :pinyins) = tokenizeWithPinyin(piece);

        result.add(
          ScriptSegment(
            index: result.length,
            displayText: piece,
            tokens: tokens,
            pinyins: pinyins,
            paragraphBreakAfter: isLastInLine && lineIdx < lines.length - 1,
          ),
        );
      }
    }

    return result;
  }

  static List<String> _splitLineIntoClauses(String line) {
    final strongParts = line
        .split(_strongSplit)
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();

    final clauses = <String>[];
    for (final part in strongParts) {
      if (part.length <= 34) {
        clauses.add(part);
        continue;
      }

      // Split overly long sentences at commas and merge very short fragments (< 8 chars).
      final softParts = part
          .split(_softSplit)
          .map((s) => s.trim())
          .where((s) => s.isNotEmpty)
          .toList();

      String buffer = '';
      for (final sp in softParts) {
        if (buffer.isEmpty) {
          buffer = sp;
        } else if (buffer.length + sp.length <= 28) {
          buffer = '$buffer$sp';
        } else {
          clauses.add(buffer);
          buffer = sp;
        }
      }
      if (buffer.isNotEmpty) {
        clauses.add(buffer);
      }
    }
    return clauses;
  }

  /// Extract normalized characters and toneless pinyin tokens for fuzzy matching.
  static ({List<String> tokens, List<String> pinyins}) tokenizeWithPinyin(
    String text,
  ) {
    final tokens = <String>[];
    final pinyins = <String>[];

    for (var i = 0; i < text.length; i++) {
      final ch = text[i];
      if (!_keepChar.hasMatch(ch)) continue;
      final lower = ch.toLowerCase();
      tokens.add(lower);
      if (_isCjk.hasMatch(lower)) {
        final py = PinyinHelper.getPinyinE(
          lower,
          separator: '',
          defPinyin: lower,
          format: PinyinFormat.WITHOUT_TONE,
        ).trim().toLowerCase();
        pinyins.add(py.isNotEmpty ? py : lower);
      } else {
        pinyins.add(lower);
      }
    }

    return (tokens: tokens, pinyins: pinyins);
  }
}
