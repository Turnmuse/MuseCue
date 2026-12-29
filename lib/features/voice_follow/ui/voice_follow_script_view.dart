import 'dart:async';

import 'package:bidi/bidi.dart' as bidi;
import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tief_weave/markdown.dart';
import 'package:musecue/features/voice_follow/matching/script_segmenter.dart';
import 'package:musecue/features/voice_follow/matching/voice_command_detector.dart';
import 'package:musecue/features/voice_follow/providers/voice_follow_provider.dart';
import 'package:musecue/providers/current_chapter_provider.dart';
import 'package:musecue/providers/prompter_provider.dart';
import 'package:musecue/ui/widgets/scrollable_text.dart';

/// Dedicated script renderer for [PrompterScrollMode.voiceFollow].
///
/// Key properties:
/// 1. Each sentence uses a keyed [RichText] so we query the exact live
///    [RenderParagraph.getOffsetForCaret] — 100% immune to any fontSize,
///    lineHeight, fontFamily, sideMargin, or system font-scale changes.
/// 2. Driven by a 60fps unidirectional damped gliding [Ticker] (ONLY scrolls
///    downward, never page-jumps, never scrolls backwards).
/// 3. Both touch drags AND Bluetooth remote / keyboard jumps automatically
///    re-anchor the bookmark to the exact visible (segmentIndex, localCharOffset).
class VoiceFollowScriptView extends ConsumerStatefulWidget {
  final ScrollableTextController controller;
  final String text;
  final TextStyle? style;
  final double sideMargin;

  const VoiceFollowScriptView({
    super.key,
    required this.controller,
    required this.text,
    this.style,
    this.sideMargin = 0.0,
  });

  @override
  ConsumerState<VoiceFollowScriptView> createState() =>
      _VoiceFollowScriptViewState();
}

class _VoiceFollowScriptViewState extends ConsumerState<VoiceFollowScriptView>
    with SingleTickerProviderStateMixin {
  final GlobalKey _viewportKey = GlobalKey();
  List<ScriptSegment> _segments = [];
  List<GlobalKey> _paragraphKeys = [];

  Ticker? _glideTicker;
  Duration _lastTickElapsed = Duration.zero;
  Duration _lastAdvanceElapsed = Duration.zero;
  double? _targetScrollOffset;
  double _currentVelocityPxPerSec = 0.0;
  double _inertiaPxPerSec = 0.0;
  bool _isUserScrolling = false;
  bool _lastMarkdownEnabled = false;
  late final VoiceFollowSessionNotifier _voiceFollowNotifier;
  String? _lastChapterTitle;

  static const double _readingLineRatio = 0.34;
  static const double _inertiaWindowSec = 0.42;

  ScrollController get _scrollController => widget.controller.scrollController;

  @override
  void initState() {
    super.initState();
    _voiceFollowNotifier = ref.read(voiceFollowSessionProvider.notifier);
    _lastMarkdownEnabled = ref.read(prompterProvider).config.markdownEnabled;
    _rebuildSegments();
    widget.controller.onExternalJump = _handleExternalJump;
    _scrollController.addListener(_updateCurrentChapter);
    _glideTicker = createTicker(_onGlideTick)..start();

    // If switched into voiceFollow mode while prompter is already playing, start immediately.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _updateCurrentChapter();
      if (ref.read(prompterProvider).isPlaying) {
        final (:segmentIndex, :localCharOffset) =
            _findVisiblePositionAtReadingLine();
        _voiceFollowNotifier.start(
          segments: _segments,
          initialSegmentIndex: segmentIndex,
          initialLocalCharOffset: localCharOffset,
        );
      }
    });
  }

  @override
  void dispose() {
    _scrollController.removeListener(_updateCurrentChapter);
    if (widget.controller.onExternalJump == _handleExternalJump) {
      widget.controller.onExternalJump = null;
    }
    _glideTicker?.dispose();
    _glideTicker = null;
    unawaited(_voiceFollowNotifier.stop(updateState: false));
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant VoiceFollowScriptView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.scrollController.removeListener(
        _updateCurrentChapter,
      );
      widget.controller.scrollController.addListener(_updateCurrentChapter);
      if (oldWidget.controller.onExternalJump == _handleExternalJump) {
        oldWidget.controller.onExternalJump = null;
      }
      widget.controller.onExternalJump = _handleExternalJump;
    }
    if (widget.text != oldWidget.text) {
      _rebuildSegments();
    }
    // Re-anchor cleanly whenever font size, line height, font family, or margin changes!
    if (widget.style != oldWidget.style ||
        widget.sideMargin != oldWidget.sideMargin) {
      final session = ref.read(voiceFollowSessionProvider);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !_scrollController.hasClients) return;
        final exactTarget = _computeTargetOffset(
          session.activeSegmentIndex,
          session.activeLocalCharOffset,
        );
        if (exactTarget != null) {
          _scrollController.jumpTo(exactTarget);
          _targetScrollOffset = exactTarget;
          _currentVelocityPxPerSec = 0.0;
        }
      });
    }
  }

  void _rebuildSegments() {
    _segments = ScriptSegmenter.segment(
      widget.text,
      markdownEnabled: _lastMarkdownEnabled,
    );
    _paragraphKeys = List.generate(_segments.length, (_) => GlobalKey());
  }

  /// Called when Bluetooth remote or keyboard shortcut jumps the scroll position.
  void _handleExternalJump() {
    _targetScrollOffset = null;
    _currentVelocityPxPerSec = 0.0;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final (:segmentIndex, :localCharOffset) =
          _findVisiblePositionAtReadingLine();
      ref
          .read(voiceFollowSessionProvider.notifier)
          .syncToPosition(segmentIndex, localCharOffset);
    });
  }

  void _onGlideTick(Duration elapsed) {
    final dt =
        (elapsed - _lastTickElapsed).inMicroseconds /
        Duration.microsecondsPerSecond;
    _lastTickElapsed = elapsed;
    if (dt <= 0 || dt > 0.25) return;

    if (_isUserScrolling || !_scrollController.hasClients) {
      _currentVelocityPxPerSec = 0.0;
      _inertiaPxPerSec = 0.0;
      return;
    }

    final pos = _scrollController.position;
    final lineHeightPx =
        (widget.style?.fontSize ?? 36.0) * (widget.style?.height ?? 1.3);
    final maxSpeedPxPerSec = lineHeightPx * 3.0;

    final double gap = _targetScrollOffset == null
        ? 0.0
        : _targetScrollOffset!.clamp(0.0, pos.maxScrollExtent) - pos.pixels;

    final timeSinceAdvanceSec =
        (elapsed - _lastAdvanceElapsed).inMicroseconds /
        Duration.microsecondsPerSecond;
    final inInertiaWindow =
        _lastAdvanceElapsed > Duration.zero &&
        timeSinceAdvanceSec <= _inertiaWindowSec &&
        ref.read(prompterProvider).isPlaying;

    double desiredSpeed = 0.0;
    if (gap > 1.0) {
      desiredSpeed = (gap * 4.2).clamp(0.0, maxSpeedPxPerSec);
      // Track smoothed speaking velocity for short inter-word inertia.
      _inertiaPxPerSec +=
          (desiredSpeed * 0.55 - _inertiaPxPerSec) * (dt * 4.0).clamp(0.0, 1.0);
    } else if (inInertiaWindow && _inertiaPxPerSec > 4.0) {
      // Gently glide on speaking inertia during the ~420ms ASR chunk gap,
      // tapering smoothly to 0 as soon as the speaker pauses.
      final decay = (1.0 - timeSinceAdvanceSec / _inertiaWindowSec).clamp(
        0.0,
        1.0,
      );
      desiredSpeed = (_inertiaPxPerSec * decay).clamp(0.0, lineHeightPx * 1.2);
    } else {
      _inertiaPxPerSec = 0.0;
      desiredSpeed = 0.0;
    }

    // Smooth low-pass velocity filter for silky motor-like motion.
    _currentVelocityPxPerSec +=
        (desiredSpeed - _currentVelocityPxPerSec) * (dt * 12.0).clamp(0.0, 1.0);

    if (_currentVelocityPxPerSec < 1.0) {
      _currentVelocityPxPerSec = 0.0;
      return;
    }

    final step = _currentVelocityPxPerSec * dt;
    if (step > 0.1) {
      final upperBound = gap > 1.0
          ? _targetScrollOffset!.clamp(0.0, pos.maxScrollExtent)
          : pos.maxScrollExtent;
      final nextPixels = (pos.pixels + step).clamp(0.0, upperBound);
      _scrollController.jumpTo(nextPixels);
    }
  }

  /// Find exact (segmentIndex, localCharOffset) currently at the 40% reading line.
  ({int segmentIndex, int localCharOffset})
  _findVisiblePositionAtReadingLine() {
    if (_segments.isEmpty) return (segmentIndex: 0, localCharOffset: 0);
    final viewportBox =
        _viewportKey.currentContext?.findRenderObject() as RenderBox?;
    if (viewportBox == null || !viewportBox.hasSize) {
      return (segmentIndex: 0, localCharOffset: 0);
    }

    final readingLineY = viewportBox.size.height * _readingLineRatio;

    int bestSeg = 0;
    int bestChar = 0;
    double bestDist = double.infinity;

    for (var i = 0; i < _paragraphKeys.length; i++) {
      final ro = _paragraphKeys[i].currentContext?.findRenderObject();
      if (ro is! RenderParagraph || !ro.hasSize) continue;
      // Measure inside viewportBox's pre-flip local space so X/Y mirroring
      // (Transform.flip) never inverts coordinates or scroll direction.
      final topY = ro.localToGlobal(Offset.zero, ancestor: viewportBox).dy;
      final bottomY = topY + ro.size.height;

      if (readingLineY >= topY && readingLineY <= bottomY) {
        final localY = (readingLineY - topY).clamp(0.0, ro.size.height);
        final charIdx = ro
            .getPositionForOffset(Offset(0, localY))
            .offset
            .clamp(0, _segments[i].displayText.length);
        return (segmentIndex: i, localCharOffset: charIdx);
      }

      final centerY = (topY + bottomY) * 0.5;
      final dist = (centerY - readingLineY).abs();
      if (dist < bestDist) {
        bestDist = dist;
        bestSeg = i;
        bestChar = readingLineY < topY
            ? 0
            : _segments[i].displayText.length;
      }
    }

    return (segmentIndex: bestSeg, localCharOffset: bestChar);
  }

  /// Query the real RenderParagraph for the exact pixel Y of (segmentIndex, localCharOffset).
  double? _computeTargetOffset(int segmentIndex, int localCharOffset) {
    if (!_scrollController.hasClients) return null;
    if (segmentIndex < 0 || segmentIndex >= _paragraphKeys.length) return null;

    final viewportBox =
        _viewportKey.currentContext?.findRenderObject() as RenderBox?;
    final ro = _paragraphKeys[segmentIndex].currentContext?.findRenderObject();
    if (viewportBox == null ||
        !viewportBox.hasSize ||
        ro is! RenderParagraph ||
        !ro.hasSize) {
      return null;
    }

    final rawLen = _segments[segmentIndex].displayText.length;
    final plainLen = ro.text.toPlainText().length;
    final scaledChar = (rawLen > 0 && plainLen != rawLen)
        ? ((localCharOffset.clamp(0, rawLen) / rawLen) * plainLen).round()
        : localCharOffset;
    final clampedChar = scaledChar.clamp(0, plainLen);
    final caretDy = ro
        .getOffsetForCaret(TextPosition(offset: clampedChar), Rect.zero)
        .dy;
    final lineHeightPx =
        (widget.style?.fontSize ?? 36.0) * (widget.style?.height ?? 1.3);
    // Measure in pre-flip viewportBox local space so mirroredY stays exact.
    final charLocalCenterY =
        ro.localToGlobal(Offset(0, caretDy), ancestor: viewportBox).dy +
        lineHeightPx * 0.4;

    final readingLineY = viewportBox.size.height * _readingLineRatio;

    final deltaY = charLocalCenterY - readingLineY;
    final pos = _scrollController.position;
    return (pos.pixels + deltaY).clamp(0.0, pos.maxScrollExtent);
  }

  void _updateTargetFromPosition(int segmentIndex, int localCharOffset) {
    if (_isUserScrolling || !_scrollController.hasClients) return;
    final newTarget = _computeTargetOffset(segmentIndex, localCharOffset);
    if (newTarget == null) return;

    _lastAdvanceElapsed = _lastTickElapsed;

    // Never pull target backwards — keep unidirectional forward gliding!
    final currentPixels = _scrollController.position.pixels;
    if (newTarget > currentPixels) {
      _targetScrollOffset = _targetScrollOffset == null
          ? newTarget
          : (newTarget > _targetScrollOffset!
                ? newTarget
                : _targetScrollOffset);
    }
  }

  void _updateCurrentChapter() {
    if (!mounted) return;
    final (:markdownEnabled, :showCurrentChapter) = ref.read(
      prompterProvider.select(
        (s) => (
          markdownEnabled: s.config.markdownEnabled,
          showCurrentChapter: s.config.showCurrentChapter,
        ),
      ),
    );

    if (!markdownEnabled || !showCurrentChapter) {
      if (_lastChapterTitle != null) {
        _lastChapterTitle = null;
        ref.read(currentChapterProvider.notifier).clearChapter();
      }
      return;
    }

    final (:segmentIndex, localCharOffset: _) =
        _findVisiblePositionAtReadingLine();
    String? latestHeading;
    int? latestHeadingIdx;
    for (var i = segmentIndex; i >= 0; i--) {
      if (i < _segments.length && _segments[i].headingLevel > 0) {
        latestHeading = _segments[i].displayText;
        latestHeadingIdx = i;
        break;
      }
    }

    if (latestHeading == _lastChapterTitle) return;
    _lastChapterTitle = latestHeading;
    if (latestHeading != null && latestHeadingIdx != null) {
      final offset = _computeTargetOffset(latestHeadingIdx, 0) ?? 0.0;
      ref.read(currentChapterProvider.notifier).setChapter(
        latestHeading,
        offset,
      );
    } else {
      ref.read(currentChapterProvider.notifier).clearChapter();
    }
  }

  void _handleVoiceScrollCommand(VoiceScrollCommand command) {
    if (!mounted || !_scrollController.hasClients) return;
    if (command == VoiceScrollCommand.none) return;

    final lineHeightPx =
        (widget.style?.fontSize ?? 36.0) * (widget.style?.height ?? 1.3);
    final stepPx = (lineHeightPx * 2.2).clamp(110.0, 260.0);
    final pos = _scrollController.position;
    final targetPx =
        (command == VoiceScrollCommand.scrollUp
                ? pos.pixels - stepPx
                : pos.pixels + stepPx)
            .clamp(0.0, pos.maxScrollExtent);

    // Stop any previous forward glide and smoothly animate to the commanded spot.
    _targetScrollOffset = null;
    _currentVelocityPxPerSec = 0.0;
    _inertiaPxPerSec = 0.0;

    _scrollController
        .animateTo(
          targetPx,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
        )
        .then((_) {
          if (!mounted || !_scrollController.hasClients) return;
          final (:segmentIndex, :localCharOffset) =
              _findVisiblePositionAtReadingLine();
          _voiceFollowNotifier.syncToPosition(segmentIndex, localCharOffset);
        });
  }

  @override
  Widget build(BuildContext context) {
    final (
      :mirroredX,
      :mirroredY,
      :markdownEnabled,
      :showCurrentChapter,
      :alignment,
      :textDirectionMode,
    ) = ref.watch(
      prompterProvider.select(
        (p) => (
          mirroredX: p.config.mirroredX,
          mirroredY: p.config.mirroredY,
          markdownEnabled: p.config.markdownEnabled,
          showCurrentChapter: p.config.showCurrentChapter,
          alignment: p.config.alignment,
          textDirectionMode: p.config.textDirectionMode,
        ),
      ),
    );

    if (markdownEnabled != _lastMarkdownEnabled) {
      _lastMarkdownEnabled = markdownEnabled;
      _rebuildSegments();
    }

    final appLang = context.locale.languageCode;
    final cmdLang = ref.watch(
      voiceCommandConfigProvider.select((c) => c.languageCode),
    );
    if (cmdLang != appLang) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          ref
              .read(voiceCommandConfigProvider.notifier)
              .setLanguageCode(appLang);
        }
      });
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (!markdownEnabled || !showCurrentChapter) {
        if (_lastChapterTitle != null) {
          _lastChapterTitle = null;
          ref.read(currentChapterProvider.notifier).clearChapter();
        }
      } else {
        _updateCurrentChapter();
      }
    });

    final activeSegmentIndex = ref.watch(
      voiceFollowSessionProvider.select((s) => s.activeSegmentIndex),
    );
    final isListening = ref.watch(
      voiceFollowSessionProvider.select(
        (s) => s.status == VoiceFollowStatus.listening,
      ),
    );

    ref.listen(prompterProvider.select((p) => p.isPlaying), (previous, next) {
      if (next) {
        final (:segmentIndex, :localCharOffset) =
            _findVisiblePositionAtReadingLine();
        _targetScrollOffset = null;
        _currentVelocityPxPerSec = 0.0;
        ref
            .read(voiceFollowSessionProvider.notifier)
            .start(
              segments: _segments,
              initialSegmentIndex: segmentIndex,
              initialLocalCharOffset: localCharOffset,
            );
      } else {
        _targetScrollOffset = null;
        _currentVelocityPxPerSec = 0.0;
        ref.read(voiceFollowSessionProvider.notifier).stop();
      }
    });

    ref.listen(
      voiceFollowSessionProvider.select(
        (s) => (
          s.matchTick,
          s.scrollTargetSegmentIndex,
          s.scrollTargetLocalCharOffset,
        ),
      ),
      (previous, next) {
        if (previous?.$1 != next.$1) {
          _updateTargetFromPosition(next.$2, next.$3);
        }
      },
    );

    ref.listen(
      voiceFollowSessionProvider.select((s) => (s.commandTick, s.lastCommand)),
      (previous, next) {
        if (previous?.$1 != next.$1) {
          _handleVoiceScrollCommand(next.$2);
        }
      },
    );

    final mediaHeight = MediaQuery.of(context).size.height;
    final textScaler = MediaQuery.textScalerOf(context);
    final paragraphGap = ((widget.style?.fontSize ?? 32.0) * 0.45).clamp(
      10.0,
      36.0,
    );
    final sentenceGap = ((widget.style?.fontSize ?? 32.0) * 0.14).clamp(
      4.0,
      14.0,
    );

    return NotificationListener<ScrollNotification>(
      onNotification: (notification) {
        if (notification.depth != 0) return false;
        if (notification is ScrollStartNotification &&
            notification.dragDetails != null) {
          _targetScrollOffset = null;
          _currentVelocityPxPerSec = 0.0;
          setState(() => _isUserScrolling = true);
        } else if (notification is ScrollEndNotification) {
          if (_isUserScrolling) {
            final (:segmentIndex, :localCharOffset) =
                _findVisiblePositionAtReadingLine();
            ref
                .read(voiceFollowSessionProvider.notifier)
                .syncToPosition(segmentIndex, localCharOffset);
          }
          if (SchedulerBinding.instance.schedulerPhase ==
              SchedulerPhase.persistentCallbacks) {
            SchedulerBinding.instance.addPostFrameCallback((_) {
              if (mounted) {
                setState(() => _isUserScrolling = false);
              }
            });
          } else {
            setState(() => _isUserScrolling = false);
          }
        }
        return false;
      },
      child: Transform.flip(
        flipX: mirroredX,
        flipY: mirroredY,
        child: KeyedSubtree(
          key: _viewportKey,
          child: SingleChildScrollView(
            controller: _scrollController,
            padding: EdgeInsets.fromLTRB(
              widget.sideMargin,
              mediaHeight * 0.28,
              widget.sideMargin,
              0,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < _segments.length; i++)
                  _buildSegmentTile(
                    index: i,
                    segment: _segments[i],
                    isActive: i == activeSegmentIndex,
                    isListening: isListening,
                    markdownEnabled: markdownEnabled,
                    alignment: alignment,
                    textDirectionMode: textDirectionMode,
                    textScaler: textScaler,
                    bottomGap: _segments[i].paragraphBreakAfter
                        ? paragraphGap
                        : sentenceGap,
                  ),
                SizedBox(
                  height: mediaHeight,
                  child: Center(
                    child: Text(
                      "PrompterScreen.TheEnd".tr(),
                      style: widget.style,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  TextSpan _buildSegmentTextSpan({
    required ScriptSegment segment,
    required bool markdownEnabled,
    required TextDirectionMode textDirectionMode,
    required TextStyle? baseStyle,
  }) {
    final effectiveBase = baseStyle ?? const TextStyle();
    if (!markdownEnabled ||
        segment.styledRuns == null ||
        segment.styledRuns!.isEmpty) {
      final displayStr = textDirectionMode == TextDirectionMode.auto
          ? String.fromCharCodes(bidi.logicalToVisual(segment.displayText))
          : segment.displayText;
      return TextSpan(text: displayStr, style: effectiveBase);
    }

    final headingScale = switch (segment.headingLevel) {
      1 => 1.32,
      2 => 1.20,
      3 => 1.10,
      >= 4 => 1.04,
      _ => 1.0,
    };
    final blockStyle = headingScale != 1.0
        ? effectiveBase.copyWith(
            fontSize: (effectiveBase.fontSize ?? 36.0) * headingScale,
            fontWeight: FontWeight.w800,
          )
        : effectiveBase;

    final textColor = blockStyle.color ?? Colors.white;
    final isHeading = segment.headingLevel > 0;

    return TextSpan(
      style: blockStyle,
      children: segment.styledRuns!.map((run) {
        final runText = textDirectionMode == TextDirectionMode.auto
            ? String.fromCharCodes(bidi.logicalToVisual(run.text))
            : run.text;
        final isInlineBold = run.bold && !isHeading;
        return TextSpan(
          text: runText,
          style: blockStyle.copyWith(
            fontWeight: run.bold ? FontWeight.w900 : blockStyle.fontWeight,
            fontStyle: run.italic ? FontStyle.italic : blockStyle.fontStyle,
            decoration: run.underline
                ? TextDecoration.underline
                : blockStyle.decoration,
            backgroundColor: isInlineBold ? textColor.withAlpha(38) : null,
          ),
        );
      }).toList(),
    );
  }

  Widget _buildSegmentTile({
    required int index,
    required ScriptSegment segment,
    required bool isActive,
    required bool isListening,
    required bool markdownEnabled,
    required TextAlign alignment,
    required TextDirectionMode textDirectionMode,
    required TextScaler textScaler,
    required double bottomGap,
  }) {
    final dir = textDirectionMode == TextDirectionMode.rtl
        ? TextDirection.rtl
        : TextDirection.ltr;

    // Use RichText directly with GlobalKey so findRenderObject() is the exact RenderParagraph!
    final richText = RichText(
      key: _paragraphKeys[index],
      textAlign: alignment,
      textDirection: dir,
      textScaler: textScaler,
      text: _buildSegmentTextSpan(
        segment: segment,
        markdownEnabled: markdownEnabled,
        textDirectionMode: textDirectionMode,
        baseStyle: widget.style,
      ),
    );

    final indicatorColor = isListening
        ? const Color(0xFF34D399)
        : const Color(0xFF60A5FA);

    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onLongPress: () {
        _targetScrollOffset = null;
        _currentVelocityPxPerSec = 0.0;
        ref.read(voiceFollowSessionProvider.notifier).syncToPosition(index, 0);
        final exact = _computeTargetOffset(index, 0);
        if (exact != null && _scrollController.hasClients) {
          _scrollController.animateTo(
            exact,
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeOutCubic,
          );
        }
      },
      child: Padding(
        padding: EdgeInsets.only(bottom: bottomGap),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Subtle 3px luminous left-edge indicator for the active sentence
              // without altering the user's text color at all.
              AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                width: 3,
                margin: const EdgeInsets.only(right: 10, top: 4, bottom: 4),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(2),
                  color: isActive ? indicatorColor : Colors.transparent,
                  boxShadow: isActive
                      ? [
                          BoxShadow(
                            color: indicatorColor.withAlpha(150),
                            blurRadius: 8,
                          ),
                        ]
                      : null,
                ),
              ),
              Expanded(child: richText),
            ],
          ),
        ),
      ),
    );
  }
}
