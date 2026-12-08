import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:material_ui/material_ui.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tief_weave/markdown.dart';
import 'package:tiefprompt/providers/all_chapter_provider.dart';
import 'package:tiefprompt/providers/banner_provider.dart';
import 'package:tiefprompt/providers/current_chapter_provider.dart';
import 'package:tiefprompt/providers/prompter_provider.dart';
import 'package:bidi/bidi.dart' as bidi;
import 'package:tiefprompt/features/voice_follow/models/scroll_mode.dart';
import 'package:tiefprompt/features/voice_follow/providers/voice_follow_provider.dart';
import 'package:tiefprompt/providers/voice_activation_provider.dart';

class ScrollableTextController {
  final ScrollController scrollController;

  ScrollableTextController({double initialScrollOffset = 0.0})
    : scrollController = ScrollController(
        initialScrollOffset: initialScrollOffset,
      );

  void jumpTo(double offset) {
    scrollController.jumpTo(offset);
  }

  void jumpRelative(double offset) {
    scrollController.jumpTo(scrollController.offset + offset);
  }

  void dispose() {
    scrollController.dispose();
  }
}

class ScrollableText extends ConsumerStatefulWidget {
  final ScrollableTextController controller;
  final String text;
  final TextStyle? style;
  final double sideMargin;

  const ScrollableText({
    super.key,
    required this.text,
    this.style,
    required this.sideMargin,
    required this.controller,
  });

  @override
  ConsumerState<ScrollableText> createState() => _ScrollableTextState();
}

class _ScrollableTextState extends ConsumerState<ScrollableText>
    with SingleTickerProviderStateMixin {
  Ticker? _ticker;
  double _scrollSpeed = 0;
  Duration _lastElapsed = Duration.zero;
  bool _isUserScrolling = false;
  Function? _onReachedEnd;

  MarkdownAst _ast = const MarkdownAst.empty();
  final MarkdownRendererController _markdownController =
      MarkdownRendererController();
  List<Chapter> _chapterOffsets = [];
  double _topPadding = 0;

  // Cached TextPainter for exact character <-> pixel Y mapping in voice-follow mode.
  TextPainter? _layoutPainter;
  String? _painterText;
  TextStyle? _painterStyle;
  double? _painterWidth;
  TextAlign? _painterAlign;

  TextPainter _ensureLayoutPainter(double renderWidth, TextAlign alignment) {
    final effectiveWidth = renderWidth.clamp(1.0, double.infinity);
    if (_layoutPainter != null &&
        _painterText == widget.text &&
        _painterStyle == widget.style &&
        _painterWidth == effectiveWidth &&
        _painterAlign == alignment) {
      return _layoutPainter!;
    }
    _layoutPainter?.dispose();
    final painter = TextPainter(
      text: TextSpan(text: widget.text, style: widget.style),
      textAlign: alignment,
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: effectiveWidth);
    _layoutPainter = painter;
    _painterText = widget.text;
    _painterStyle = widget.style;
    _painterWidth = effectiveWidth;
    _painterAlign = alignment;
    return painter;
  }

  void _startScrolling(double speed) {
    _stopScrolling();
    _scrollSpeed = speed;
    _lastElapsed = Duration.zero;
    _ticker?.start();
  }

  void _stopScrolling() {
    _ticker?.stop();
  }

  @override
  void initState() {
    super.initState();

    _onReachedEnd = () {
      ref.read(prompterProvider.notifier).togglePlayPause();
    };

    _ticker = createTicker((Duration elapsed) {
      _tick(elapsed);
    });

    _rebuildAst();

    _markdownController.addListener(_recomputeChapterOffsets);
    widget.controller.scrollController.addListener(_updateCurrentChapter);
  }

  @override
  void didUpdateWidget(covariant ScrollableText oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.text != oldWidget.text) {
      _rebuildAst();
    }
  }

  void _rebuildAst() {
    _ast = MarkdownAstBuilder().build(MarkdownTokenizer().parse(widget.text));
    _chapterOffsets = [];
  }

  void _recomputeChapterOffsets() {
    final blocks = _ast.document.blocks;
    _chapterOffsets = [
      for (var i = 0; i < blocks.length; i++)
        if (blocks[i] case final Heading heading)
          if (_markdownController.offsetOf(i) case final double offset)
            Chapter(
              title: _inlinesToText(heading.inlines),
              offset: offset + _topPadding,
            ),
    ];

    ref.read(allChapterProvider.notifier).setChapters(_chapterOffsets);

    _updateCurrentChapter();
  }

  String _inlinesToText(List<Inline> inlines) {
    return inlines
        .map(
          (inline) => switch (inline) {
            PlainText(:final text) => text,
            Emphasis(:final children) => _inlinesToText(children),
            Strong(:final children) => _inlinesToText(children),
            Underline(:final children) => _inlinesToText(children),
          },
        )
        .join();
  }

  void _updateCurrentChapter() {
    final (:markdownEnabled, :showCurrentChapter) = ref.read(
      prompterProvider.select(
        (s) => (
          markdownEnabled: s.config.markdownEnabled,
          showCurrentChapter: s.config.showCurrentChapter,
        ),
      ),
    );
    if (!showCurrentChapter || !markdownEnabled) {
      return;
    }

    final offset = widget.controller.scrollController.offset;
    String? current;
    for (final chapter in _chapterOffsets) {
      if (chapter.offset <= offset) {
        current = chapter.title;
      } else {
        break;
      }
    }

    if (current == null) {
      ref.read(currentChapterProvider.notifier).clearChapter();
      return;
    }

    ref
        .read(currentChapterProvider.notifier)
        .setChapter(
          current,
          _chapterOffsets.lastWhere((c) => c.offset <= offset).offset,
        );
  }

  void _tick(Duration elapsed) {
    final deltaSeconds =
        (elapsed - _lastElapsed).inMicroseconds /
        Duration.microsecondsPerSecond;
    _lastElapsed = elapsed;

    if (_isUserScrolling) {
      return;
    }

    final calculatedScrollOffset =
        _getScrollOffsetInLinesPerSecond(_scrollSpeed) * deltaSeconds;

    if (widget.controller.scrollController.hasClients) {
      if (widget.controller.scrollController.position.pixels +
              calculatedScrollOffset >=
          widget.controller.scrollController.position.maxScrollExtent) {
        _onReachedEnd?.call();
        return;
      }
      widget.controller.scrollController.jumpTo(
        widget.controller.scrollController.position.pixels +
            calculatedScrollOffset,
      );
    }
  }

  double _getScrollOffsetInLinesPerSecond(double speed) {
    final textStyle = widget.style ?? const TextStyle(fontSize: 14);
    final lineHeight = textStyle.height ?? 1.0;
    final fontSize = textStyle.fontSize ?? 14.0;
    final lineHeightInPixels = lineHeight * fontSize;

    return speed * lineHeightInPixels;
  }

  int _currentVisibleCharOffset(double renderWidth, TextAlign alignment) {
    if (!widget.controller.scrollController.hasClients || widget.text.isEmpty) {
      return 0;
    }
    final pos = widget.controller.scrollController.position;
    final actualTextHeight =
        (pos.maxScrollExtent + pos.viewportDimension - 2 * _topPadding).clamp(
          1.0,
          double.infinity,
        );
    final painter = _ensureLayoutPainter(renderWidth, alignment);
    final painterHeight = painter.height.clamp(1.0, double.infinity);
    final scale = actualTextHeight / painterHeight;

    final readingLineYInText =
        (pos.pixels + pos.viewportDimension * 0.45 - _topPadding).clamp(
          0.0,
          actualTextHeight,
        );
    final painterY = (readingLineYInText / scale).clamp(0.0, painterHeight);
    return painter
        .getPositionForOffset(Offset(0, painterY))
        .offset
        .clamp(0, widget.text.length);
  }

  void _scrollToCharOffset(
    int charOffset,
    double renderWidth,
    TextAlign alignment,
  ) {
    if (!widget.controller.scrollController.hasClients ||
        _isUserScrolling ||
        widget.text.isEmpty) {
      return;
    }
    final pos = widget.controller.scrollController.position;
    final actualTextHeight =
        (pos.maxScrollExtent + pos.viewportDimension - 2 * _topPadding).clamp(
          0.0,
          double.infinity,
        );
    final painter = _ensureLayoutPainter(renderWidth, alignment);
    final painterHeight = painter.height.clamp(1.0, double.infinity);
    final scale = actualTextHeight / painterHeight;

    final clampedOffset = charOffset.clamp(0, widget.text.length);
    final caretDy = painter
        .getOffsetForCaret(TextPosition(offset: clampedOffset), Rect.zero)
        .dy;
    final lineYInScroll = _topPadding + caretDy * scale;
    final targetOffset = (lineYInScroll - pos.viewportDimension * 0.45).clamp(
      0.0,
      pos.maxScrollExtent,
    );
    final delta = (targetOffset - pos.pixels).abs();
    if (delta < 4.0) return;
    final durationMs = (260 + (delta * 0.45)).round().clamp(260, 680);
    widget.controller.scrollController.animateTo(
      targetOffset,
      duration: Duration(milliseconds: durationMs),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    final scrollMode = ref.watch(scrollModeProvider);
    final (
      :mirroredX,
      :mirroredY,
      :markdownEnabled,
      :showCurrentChapter,
      :alignment,
      :textDirectionMode,
      :scrollSpeed,
      :voiceActivationThreshold,
      :voiceActivationEnabled,
    ) = ref.watch(
      prompterProvider.select(
        (p) => (
          mirroredX: p.config.mirroredX,
          mirroredY: p.config.mirroredY,
          markdownEnabled: p.config.markdownEnabled,
          showCurrentChapter: p.config.showCurrentChapter,
          alignment: p.config.alignment,
          textDirectionMode: p.config.textDirectionMode,
          scrollSpeed: p.config.scrollSpeed,
          voiceActivationThreshold: p.config.voiceActivationThreshold,
          voiceActivationEnabled: p.config.voiceActivationEnabled,
        ),
      ),
    );

    final mediaHeight = MediaQuery.of(context).size.height;
    final mediaWidth = MediaQuery.of(context).size.width;
    final renderWidth = mediaWidth - widget.sideMargin * 2;
    _topPadding = mediaHeight;

    ref.listen(
      prompterProvider.select((p) => (p.isPlaying, p.config.scrollSpeed)),
      (previous, next) {
        final (isPlaying, currentScrollSpeed) = next;
        final currentMode = ref.read(scrollModeProvider);
        if (currentMode == PrompterScrollMode.voiceFollow) {
          _stopScrolling();
          if (isPlaying) {
            ref
                .read(voiceFollowSessionProvider.notifier)
                .start(
                  scriptText: widget.text,
                  initialCharOffset: _currentVisibleCharOffset(
                    renderWidth,
                    alignment,
                  ),
                );
          } else {
            ref.read(voiceFollowSessionProvider.notifier).stop();
          }
          return;
        }

        if (isPlaying) {
          _startScrolling(currentScrollSpeed);
        } else {
          _stopScrolling();
        }
      },
    );

    ref.listen(scrollModeProvider, (previous, next) {
      final isPlaying = ref.read(prompterProvider).isPlaying;
      if (previous == PrompterScrollMode.voiceFollow &&
          next != PrompterScrollMode.voiceFollow) {
        ref.read(voiceFollowSessionProvider.notifier).stop();
        if (isPlaying && next == PrompterScrollMode.autoScroll) {
          _startScrolling(scrollSpeed);
        }
      } else if (next == PrompterScrollMode.voiceFollow) {
        _stopScrolling();
        if (isPlaying) {
          ref
              .read(voiceFollowSessionProvider.notifier)
              .start(
                scriptText: widget.text,
                initialCharOffset: _currentVisibleCharOffset(
                  renderWidth,
                  alignment,
                ),
              );
        }
      }
    });

    if (scrollMode == PrompterScrollMode.voiceFollow) {
      ref.listen(
        voiceFollowSessionProvider.select(
          (s) => (s.matchTick, s.targetCharOffset),
        ),
        (previous, next) {
          if (previous?.$1 != next.$1) {
            _scrollToCharOffset(next.$2, renderWidth, alignment);
          }
        },
      );
    }

    if (scrollMode == PrompterScrollMode.voiceVolume &&
        voiceActivationEnabled) {
      ref.listen(voiceActivationProvider, (previous, next) async {
        next.when(
          data: (data) {
            final previousValue = previous?.whenOrNull() ?? -100.0;
            if (data <= voiceActivationThreshold) {
              _stopScrolling();
            } else if (ref.read(prompterProvider).isPlaying &&
                previousValue <= voiceActivationThreshold &&
                data > voiceActivationThreshold) {
              _startScrolling(scrollSpeed);
            }
          },
          error: (error, stackTrace) {
            _stopScrolling();
            ref
                .read(bannerMessageProvider.notifier)
                .set("Failed to activate voice activation");
          },
          loading: () {},
        );
      });
    }

    if (!markdownEnabled || !showCurrentChapter) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        ref.read(currentChapterProvider.notifier).clearChapter();
      });
    }

    return NotificationListener<ScrollNotification>(
      onNotification: (notification) {
        if (notification.depth != 0) {
          return false;
        }
        if (notification is ScrollStartNotification &&
            notification.dragDetails != null) {
          setState(() => _isUserScrolling = true);
        } else if (notification is ScrollEndNotification) {
          if (_isUserScrolling &&
              ref.read(scrollModeProvider) == PrompterScrollMode.voiceFollow) {
            ref
                .read(voiceFollowSessionProvider.notifier)
                .syncCursorFromUserCharOffset(
                  _currentVisibleCharOffset(renderWidth, alignment),
                );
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
        child: SingleChildScrollView(
          controller: widget.controller.scrollController,
          padding: EdgeInsets.fromLTRB(
            widget.sideMargin,
            mediaHeight,
            widget.sideMargin,
            0,
          ),
          child: Column(
            children: [
              if (markdownEnabled)
                Markdown(
                  widget.text,
                  controller: _markdownController,
                  textAlign: alignment,
                  style: widget.style,
                  width: renderWidth,
                  textDirectionMode: textDirectionMode,
                )
              else
                textDirectionMode == TextDirectionMode.ltr
                    ? Text(
                        widget.text,
                        style: widget.style,
                        textAlign: alignment,
                        textDirection: TextDirection.ltr,
                      )
                    : textDirectionMode == TextDirectionMode.rtl
                    ? Text(
                        widget.text,
                        style: widget.style,
                        textAlign: alignment,
                        textDirection: TextDirection.rtl,
                      )
                    : Text(
                        String.fromCharCodes(bidi.logicalToVisual(widget.text)),
                        style: widget.style,
                        textAlign: alignment,
                      ),
              SizedBox(
                height: mediaHeight,
                child: Center(
                  child: Text("PrompterScreen.TheEnd".tr(), style: widget.style),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _stopScrolling();
    _ticker?.dispose();
    _ticker = null;
    widget.controller.scrollController.removeListener(_updateCurrentChapter);
    _markdownController.removeListener(_recomputeChapterOffsets);
    _markdownController.dispose();
    _layoutPainter?.dispose();
    super.dispose();
  }
}
