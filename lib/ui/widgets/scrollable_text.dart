import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:material_ui/material_ui.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tief_weave/markdown.dart';
import 'package:musecue/features/voice_follow/models/scroll_mode.dart';
import 'package:musecue/features/voice_follow/providers/voice_follow_provider.dart';
import 'package:musecue/features/voice_follow/ui/voice_follow_script_view.dart';
import 'package:musecue/providers/all_chapter_provider.dart';
import 'package:musecue/providers/banner_provider.dart';
import 'package:musecue/providers/current_chapter_provider.dart';
import 'package:musecue/providers/prompter_provider.dart';
import 'package:bidi/bidi.dart' as bidi;
import 'package:musecue/providers/voice_activation_provider.dart';

class ScrollableTextController {
  final ScrollController scrollController;

  /// Fired whenever an external command (e.g. Bluetooth remote / keyboard shortcut)
  /// jumps the scroll position directly.
  VoidCallback? onExternalJump;

  ScrollableTextController({double initialScrollOffset = 0.0})
    : scrollController = ScrollController(
        initialScrollOffset: initialScrollOffset,
      );

  void jumpTo(double offset) {
    if (!scrollController.hasClients) return;
    final clamped = offset.clamp(0.0, scrollController.position.maxScrollExtent);
    scrollController.jumpTo(clamped);
    onExternalJump?.call();
  }

  void jumpRelative(double offset) {
    if (!scrollController.hasClients) return;
    final target = (scrollController.offset + offset).clamp(
      0.0,
      scrollController.position.maxScrollExtent,
    );
    scrollController.jumpTo(target);
    onExternalJump?.call();
  }

  void dispose() {
    onExternalJump = null;
    scrollController.dispose();
  }
}

class ScrollableText extends ConsumerStatefulWidget {
  final String text;
  final TextStyle? style;
  final double sideMargin;
  final ScrollableTextController controller;

  const ScrollableText({
    super.key,
    required this.text,
    this.style,
    this.sideMargin = 0.0,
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

  @override
  Widget build(BuildContext context) {
    final scrollMode = ref.watch(scrollModeProvider);

    // Delegate completely to the dedicated sentence-level RenderBox view
    // when Voice-Follow mode is active.
    if (scrollMode == PrompterScrollMode.voiceFollow) {
      _stopScrolling();
      return VoiceFollowScriptView(
        controller: widget.controller,
        text: widget.text,
        style: widget.style,
        sideMargin: widget.sideMargin,
      );
    }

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

    ref.listen(
      prompterProvider.select((p) => (p.isPlaying, p.config.scrollSpeed)),
      (previous, next) {
        final (isPlaying, currentScrollSpeed) = next;
        if (isPlaying) {
          _startScrolling(currentScrollSpeed);
        } else {
          _stopScrolling();
        }
      },
    );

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

    final mediaHeight = MediaQuery.of(context).size.height;
    final mediaWidth = MediaQuery.of(context).size.width;
    final renderWidth = mediaWidth - widget.sideMargin * 2;
    final topPadding = mediaHeight * 0.28;
    _topPadding = topPadding;

    if (!markdownEnabled || !showCurrentChapter) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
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
            topPadding,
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
    super.dispose();
  }
}
