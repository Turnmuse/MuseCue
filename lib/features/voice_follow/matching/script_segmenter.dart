import 'package:lpinyin/lpinyin.dart';
import 'package:tief_weave/markdown.dart' as md;

class StyledTextRun {
  final String text;
  final bool bold;
  final bool italic;
  final bool underline;

  const StyledTextRun({
    required this.text,
    this.bold = false,
    this.italic = false,
    this.underline = false,
  });
}

class ScriptSegment {
  final int index;
  final String displayText;
  final List<String> tokens;
  final List<String> pinyins;
  final bool paragraphBreakAfter;
  final List<StyledTextRun>? styledRuns;
  final int headingLevel;

  const ScriptSegment({
    required this.index,
    required this.displayText,
    required this.tokens,
    required this.pinyins,
    required this.paragraphBreakAfter,
    this.styledRuns,
    this.headingLevel = 0,
  });
}

/// Splits a raw teleprompter script into sentence/clause-level segments for
/// exact RenderBox-based scrolling and sentence-aware voice matching.
class ScriptSegmenter {
  static final RegExp _keepChar = RegExp(r'[\u4e00-\u9fffA-Za-z0-9]');
  static final RegExp _isCjk = RegExp(r'[\u4e00-\u9fff]');
  static final RegExp _strongSplit = RegExp(r'(?<=[。！？!?；;])');
  static final RegExp _softSplit = RegExp(r'(?<=[，,、])');

  static List<ScriptSegment> segment(
    String rawScript, {
    bool markdownEnabled = false,
  }) {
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
              styledRuns: last.styledRuns,
              headingLevel: last.headingLevel,
            ),
          );
        }
        continue;
      }

      if (markdownEnabled) {
        final (:plainLine, :runs, :headingLevel) = _parseMarkdownLine(line);
        final clauseSpans = _splitLineIntoClauseSpans(plainLine);
        for (var i = 0; i < clauseSpans.length; i++) {
          final (:start, :end, :text) = clauseSpans[i];
          if (text.isEmpty) continue;
          final isLastInLine = i == clauseSpans.length - 1;
          final (:tokens, :pinyins) = tokenizeWithPinyin(text);
          final slicedRuns = _sliceRuns(runs, start, end);

          result.add(
            ScriptSegment(
              index: result.length,
              displayText: text,
              tokens: tokens,
              pinyins: pinyins,
              paragraphBreakAfter: isLastInLine && lineIdx < lines.length - 1,
              styledRuns: slicedRuns,
              headingLevel: headingLevel,
            ),
          );
        }
      } else {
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
    }

    return result;
  }

  static ({String plainLine, List<StyledTextRun> runs, int headingLevel})
  _parseMarkdownLine(String line) {
    final ast = md.MarkdownAstBuilder().build(md.MarkdownTokenizer().parse(line));
    final blocks = ast.document.blocks;
    if (blocks.isEmpty) {
      return (
        plainLine: line,
        runs: [StyledTextRun(text: line)],
        headingLevel: 0,
      );
    }

    final runs = <StyledTextRun>[];
    int headingLevel = 0;

    void collectInlines(
      List<md.Inline> inlines, {
      bool bold = false,
      bool italic = false,
      bool underline = false,
    }) {
      for (final inline in inlines) {
        switch (inline) {
          case md.PlainText(:final text):
            if (text.isNotEmpty) {
              runs.add(
                StyledTextRun(
                  text: text,
                  bold: bold,
                  italic: italic,
                  underline: underline,
                ),
              );
            }
          case md.Strong(:final children):
            collectInlines(
              children,
              bold: true,
              italic: italic,
              underline: underline,
            );
          case md.Emphasis(:final children):
            collectInlines(
              children,
              bold: bold,
              italic: true,
              underline: underline,
            );
          case md.Underline(:final children):
            collectInlines(
              children,
              bold: bold,
              italic: italic,
              underline: true,
            );
        }
      }
    }

    for (final block in blocks) {
      if (block is md.Heading) {
        headingLevel = block.level;
        collectInlines(block.inlines, bold: true);
      } else if (block is md.Paragraph) {
        collectInlines(block.inlines);
      }
    }

    if (runs.isEmpty) {
      return (
        plainLine: line,
        runs: [StyledTextRun(text: line)],
        headingLevel: 0,
      );
    }

    final plainLine = runs.map((r) => r.text).join();
    return (plainLine: plainLine, runs: runs, headingLevel: headingLevel);
  }

  static List<({int start, int end, String text})> _splitLineIntoClauseSpans(
    String line,
  ) {
    final clauses = _splitLineIntoClauses(line);
    final spans = <({int start, int end, String text})>[];
    int cursor = 0;

    for (final clause in clauses) {
      final trimmed = clause.trim();
      if (trimmed.isEmpty) continue;
      final idx = line.indexOf(trimmed, cursor);
      if (idx >= 0) {
        final end = idx + trimmed.length;
        spans.add((start: idx, end: end, text: trimmed));
        cursor = end;
      } else {
        spans.add((start: cursor, end: cursor + trimmed.length, text: trimmed));
      }
    }
    return spans;
  }

  static List<StyledTextRun> _sliceRuns(
    List<StyledTextRun> runs,
    int start,
    int end,
  ) {
    final sliced = <StyledTextRun>[];
    int pos = 0;
    for (final run in runs) {
      final runStart = pos;
      final runEnd = pos + run.text.length;
      pos = runEnd;

      if (runEnd <= start || runStart >= end) continue;
      final localStart = (start - runStart).clamp(0, run.text.length);
      final localEnd = (end - runStart).clamp(0, run.text.length);
      if (localEnd > localStart) {
        sliced.add(
          StyledTextRun(
            text: run.text.substring(localStart, localEnd),
            bold: run.bold,
            italic: run.italic,
            underline: run.underline,
          ),
        );
      }
    }
    return sliced;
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
