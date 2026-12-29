import 'dart:async';

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:musecue/core/constants.dart';
import 'package:musecue/core/control_buttons.dart';
import 'package:musecue/core/debouncer.dart';
import 'package:musecue/core/prompter_orientation.dart';
import 'package:musecue/core_bridge/prompter_scroll_bridge.dart';
import 'package:musecue/features/voice_follow/models/scroll_mode.dart';
import 'package:musecue/features/voice_follow/providers/voice_follow_provider.dart';
import 'package:musecue/features/voice_follow/ui/voice_follow_hud.dart';
import 'package:musecue/models/keybinding.dart';
import 'package:musecue/platform/desktop_window_preferences.dart';
import 'package:musecue/platform/desktop_window_service.dart';
import 'package:musecue/platform/platform_capabilities.dart';
import 'package:musecue/providers/all_chapter_provider.dart';
import 'package:musecue/providers/commands_provider.dart';
import 'package:musecue/providers/feature_provider.dart';
import 'package:musecue/providers/keybinding_provider.dart';
import 'package:musecue/providers/prompter_provider.dart';
import 'package:musecue/providers/prompter_settings_history_provider.dart';
import 'package:musecue/providers/settings_provider.dart';
import 'package:musecue/services/script_service.dart';
import 'package:musecue/ui/theme/musecue_design.dart';
import 'package:musecue/ui/widgets/audio_level_display.dart';
import 'package:musecue/ui/widgets/countdown_timer.dart';
import 'package:musecue/ui/widgets/current_chapter_banner.dart';
import 'package:musecue/ui/widgets/elapsed_time_display.dart';
import 'package:musecue/ui/widgets/prompter_bottom_bar.dart';
import 'package:musecue/ui/widgets/prompter_control_buttons_overlay.dart';
import 'package:musecue/ui/widgets/prompter_live_settings_overlay.dart';
import 'package:musecue/ui/widgets/prompter_top_bar.dart';
import 'package:musecue/ui/widgets/reading_indicator_overlay.dart';
import 'package:musecue/ui/widgets/vertical_margin.dart';
import 'package:musecue/ui/widgets/scrollable_text.dart';
import 'package:musecue/providers/script_provider.dart';
import 'package:musecue_core/musecue_core.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

class _ControlsVisible extends Notifier<bool> {
  @override
  bool build() => true;
  void toggle() => state = !state;
}

final controlsVisibleProvider = NotifierProvider<_ControlsVisible, bool>(
  _ControlsVisible.new,
);

class PrompterScreen extends ConsumerStatefulWidget {
  const PrompterScreen({super.key});

  @override
  ConsumerState<ConsumerStatefulWidget> createState() => _PrompterScreenState();
}

class _PrompterScreenState extends ConsumerState<PrompterScreen> {
  final _focusNode = FocusNode();
  late final ScrollableTextController _scrollableTextController;
  late final Debouncer _scrollableTextControllerSaveDebouncer;
  late final StreamSubscription<CommandEvent>
  _commandProviderStreamSubscription;
  late final StreamSubscription<CoreScrollRequest> _scrollRequestSubscription;
  late final VoiceFollowSessionNotifier _voiceFollowNotifier;
  late final DesktopWindowNotifier _desktopWindowNotifier;
  late final PrompterScrollBridgeNotifier _scrollBridgeNotifier;
  late final PrompterSettingsHistoryNotifier _historyNotifier;
  bool _isHoveringDesktop = true;

  @override
  void initState() {
    super.initState();
    _voiceFollowNotifier = ref.read(voiceFollowSessionProvider.notifier);
    _desktopWindowNotifier = ref.read(desktopWindowProvider.notifier);
    _scrollBridgeNotifier = ref.read(prompterScrollBridgeProvider.notifier);
    _historyNotifier = ref.read(prompterSettingsHistoryProvider.notifier);
    _scrollableTextController = ScrollableTextController();
    _scrollableTextControllerSaveDebouncer = PeriodicRunDebouncer(
      delay: const Duration(seconds: 1),
      periodicDelay: const Duration(seconds: 5),
    );
    WakelockPlus.enable();

    if (PlatformCapabilities.isMobile) {
      ref.read(settingsProvider).whenData((data) {
        SystemChrome.setPreferredOrientations(
          data.config.prompterOrientation.deviceOrientation,
        );
      });
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.leanBack);
    }

    _commandProviderStreamSubscription = ref
        .read(commandProvider.notifier)
        .stream
        .listen((event) {
          _executeCommand(event);
        });

    _scrollRequestSubscription = _scrollBridgeNotifier
        .requests
        .listen(_handleScrollRequest);

    // Defer ALL provider mutations until after the first frame so Riverpod
    // never throws "Tried to modify a provider while the widget tree was building".
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.invalidate(allChapterProvider);
      _scrollBridgeNotifier.setAttached(true);
      ref.read(settingsProvider).whenData((data) {
        ref.read(prompterProvider.notifier).applySettings(data);
        _applyDesktopModeReadingOverrides();
      });
      if (PlatformCapabilities.supportsDesktopWindowControls) {
        unawaited(_desktopWindowNotifier.enterPrompterView());
      }
      if (_scrollableTextController.scrollController.hasClients) {
        final storedScrollOffset = ref.read(scriptProvider).scrollPosition;
        _scrollableTextController.jumpTo(storedScrollOffset ?? 0.0);
        _reportScrollMetrics();
      }
    });

    _scrollableTextController.scrollController.addListener(_saveOnScroll);
  }

  void _applyDesktopModeReadingOverrides() {
    if (!PlatformCapabilities.supportsDesktopWindowControls) return;
    final win = ref.read(desktopWindowProvider);
    // Normal mode uses global settingsProvider directly; only floating/topDocked
    // apply their own independent reading & scrolling overrides.
    if (win.mode == DesktopWindowMode.normal) return;
    final profile = win.activeProfile;
    final notifier = ref.read(prompterProvider.notifier);
    final cur = ref.read(prompterProvider).config;

    if (profile.fontSize != null) {
      notifier.setFontSize(profile.fontSize!);
    }
    if (profile.sideMargin != null) {
      notifier.setSideMargin(profile.sideMargin!);
    }
    if (profile.lineHeight != null) {
      notifier.setLineHeight(profile.lineHeight!);
    }
    if (profile.lineHeightEnabled != null &&
        profile.lineHeightEnabled! != cur.lineHeightEnabled) {
      notifier.toggleLineHeightEnabled();
    }
    if (profile.scrollSpeed != null) {
      notifier.setSpeed(profile.scrollSpeed!);
    }
  }

  void _handleScrollRequest(CoreScrollRequest req) {
    if (!mounted || !_scrollableTextController.scrollController.hasClients) {
      return;
    }
    final pos = _scrollableTextController.scrollController.position;
    final maxExtent = pos.maxScrollExtent;
    double target = pos.pixels;
    if (req.progress != null) {
      target = req.progress!.clamp(0.0, 1.0) * maxExtent;
    } else if (req.offset != null) {
      target = req.offset!.clamp(0.0, maxExtent);
    } else if (req.delta != null) {
      target = (pos.pixels + req.delta!).clamp(0.0, maxExtent);
    }
    _scrollableTextController.jumpTo(target);
    _reportScrollMetrics();
  }

  void _reportScrollMetrics() {
    if (!mounted || !_scrollableTextController.scrollController.hasClients) {
      return;
    }
    final pos = _scrollableTextController.scrollController.position;
    ref.read(prompterScrollBridgeProvider.notifier).reportMetrics(
          offset: pos.pixels,
          maxScrollExtent: pos.maxScrollExtent,
        );
  }

  @override
  Widget build(BuildContext context) {
    final script = ref.watch(scriptProvider);

    ref.listen(settingsProvider, (previous, next) async {
      next.whenData((data) {
        if (PlatformCapabilities.isMobile) {
          SystemChrome.setPreferredOrientations(
            data.config.prompterOrientation.deviceOrientation,
          );
        }
        ref.read(prompterProvider.notifier).applySettings(data);
        _applyDesktopModeReadingOverrides();
      });
    });

    if (PlatformCapabilities.supportsDesktopWindowControls) {
      ref.listen(
        desktopWindowProvider.select((s) => (s.isInPrompterView, s.mode)),
        (prev, next) {
          if (next.$1 && prev?.$2 != next.$2) {
            _applyDesktopModeReadingOverrides();
          }
        },
      );
    }

    final (:prompterConfig, :displayCountdown) = ref.watch(
      prompterProvider.select(
        (p) => (prompterConfig: p.config, displayCountdown: p.displayCountdown),
      ),
    );

    final isDesktop = PlatformCapabilities.supportsDesktopWindowControls;
    final desktopWin = isDesktop ? ref.watch(desktopWindowProvider) : null;
    final isOverlayMode = desktopWin != null &&
        desktopWin.isInPrompterView &&
        desktopWin.mode != DesktopWindowMode.normal;
    final bgOpacity =
        isOverlayMode ? desktopWin.activeProfile.backgroundOpacity : 1.0;
    final isNotchAround = isOverlayMode &&
        PlatformCapabilities.supportsNotchDocking &&
        desktopWin.mode == DesktopWindowMode.topDocked &&
        desktopWin.activeProfile.notchAlignment == NotchAlignment.aroundNotch &&
        desktopWin.activeDisplaySafeTopInset > 0;
    final notchInset =
        isNotchAround ? desktopWin.activeDisplaySafeTopInset : 0.0;

    final controlsVisible = ref.watch(controlsVisibleProvider);
    final showTopBar = isDesktop
        ? (!isOverlayMode ||
            !desktopWin.activeProfile.autoHideChrome ||
            _isHoveringDesktop)
        : controlsVisible;
    final showBottomBar = controlsVisible &&
        (!isOverlayMode ||
            !desktopWin.activeProfile.autoHideChrome ||
            _isHoveringDesktop);

    // Strict non-overlapping vertical layout zones so no element can bleed into
    // the macOS traffic lights, PrompterTopBar, or PrompterBottomBar.
    final systemTopReserve = isDesktop
        ? (isNotchAround
            ? notchInset
            : (!isOverlayMode && PlatformCapabilities.isMacOS ? 28.0 : 0.0))
        : MediaQuery.of(context).padding.top;
    final topBarHeight = isDesktop ? 40.0 : 52.0;
    final topBarTotalHeight = systemTopReserve + topBarHeight;
    final isCompactBottom =
        isOverlayMode || MediaQuery.of(context).size.height < 420;
    final bottomBarHeight = isCompactBottom ? 46.0 : 68.0;
    final hudTop = (showTopBar ? topBarTotalHeight : systemTopReserve) + 8.0;
    final sidebarTop = showTopBar ? topBarTotalHeight : systemTopReserve;
    final sidebarBottom = showBottomBar ? bottomBarHeight : 0.0;

    final baseBg = Theme.of(context).canvasColor;
    final effectiveBg = isOverlayMode
        ? baseBg.withValues(alpha: bgOpacity.clamp(0.15, 1.0))
        : baseBg;

    final stackContent = Stack(
      fit: StackFit.expand,
      children: [
        GestureDetector(
          onTap: () {
            ref.read(controlsVisibleProvider.notifier).toggle();
          },
          child: SafeArea(
            top: false,
            bottom: false,
            // Keep top padding constant on desktop so hover toolbar reveal never
            // causes the scrolling text to jump; always reserve notch/titlebar height.
            minimum: EdgeInsets.fromLTRB(
              16.0,
              isDesktop
                  ? (isOverlayMode ? (systemTopReserve + 12.0) : (topBarTotalHeight + 8.0))
                  : (topBarTotalHeight + 8.0),
              16.0,
              bottomBarHeight + 8.0,
            ),
            child: ScrollableText(
              controller: _scrollableTextController,
              text: script.text,
              style: TextStyle(
                fontSize: prompterConfig.fontSize,
                fontFamily: prompterConfig.fontFamily,
                color: Theme.of(context).colorScheme.onSurface,
                height: prompterConfig.lineHeightEnabled
                    ? prompterConfig.lineHeight
                    : null,
              ),
              sideMargin:
                  (MediaQuery.of(context).size.width / 2) *
                  (prompterConfig.sideMargin / 100),
            ),
          ),
        ),
        if (prompterConfig.displayVerticalMarginBoxes)
          VerticalMargin(
            heightRatio: prompterConfig.verticalMarginBoxesHeight,
            color: effectiveBg,
            fade: prompterConfig.verticalMarginBoxesFadeEnabled,
            // NOTE: fadeLength should be normalized to [0, 1]
            fadeLength: prompterConfig.verticalMarginBoxesFadeLength / 100,
          ),
        if (prompterConfig.displayReadingIndicatorBoxes)
          ReadingIndicatorOverlay(
            heightRatio: prompterConfig.readingIndicatorBoxesHeight,
            isDarkBackground:
                Theme.of(context).colorScheme.onSurface.computeLuminance() >
                0.5,
          ),
        CurrentChapterBanner(
          offset: EdgeInsets.fromLTRB(0, hudTop, 0, 0),
          scrollableTextController: _scrollableTextController,
        ),
        if ((!controlsVisible ||
                (prompterConfig.controlButtonsPosition ==
                        ControlButtonsPosition.left ||
                    prompterConfig.controlButtonsPosition ==
                        ControlButtonsPosition.right)) &&
            prompterConfig.showControlButtons &&
            !isDesktop)
          PrompterControlButtonsOverlay(),
        if (prompterConfig.voiceActivationEnabled ||
            prompterConfig.showElapsedTime ||
            ref.watch(scrollModeProvider) == PrompterScrollMode.voiceFollow)
          Positioned(
            top: hudTop,
            left: ref.watch(liveSettingsDockedRightProvider) ? 10 : null,
            right: ref.watch(liveSettingsDockedRightProvider) ? null : 10,
            child: Column(
              crossAxisAlignment:
                  ref.watch(liveSettingsDockedRightProvider)
                  ? CrossAxisAlignment.start
                  : CrossAxisAlignment.end,
              spacing: 6,
              children: [
                if (ref.watch(scrollModeProvider) ==
                    PrompterScrollMode.voiceFollow)
                  const VoiceFollowHud(),
                if (prompterConfig.voiceActivationEnabled &&
                    ref.watch(scrollModeProvider) ==
                        PrompterScrollMode.voiceVolume)
                  AudioLevelDisplay(config: prompterConfig),
                if (prompterConfig.showElapsedTime)
                  const ElapsedTimeDisplay(),
              ],
            ),
          ),
        PrompterTopBar(visible: showTopBar),
        if (showBottomBar) PrompterBottomBar(),
        if (ref.watch(liveSettingsVisibleProvider))
          PrompterLiveSettingsOverlay(
            topInset: sidebarTop,
            bottomInset: sidebarBottom,
          ),
        if (displayCountdown && prompterConfig.countdownDuration > 0)
          CountdownTimer(
            duration: prompterConfig.countdownDuration.toInt(),
          ),
      ],
    );

    final bodyWidget = isDesktop
        ? MouseRegion(
            onEnter: (_) => setState(() => _isHoveringDesktop = true),
            onExit: (_) => setState(() => _isHoveringDesktop = false),
            child: Container(
              decoration: BoxDecoration(
                color: effectiveBg,
                borderRadius: isOverlayMode
                    ? BorderRadius.circular(14)
                    : BorderRadius.zero,
                border: isOverlayMode
                    ? Border.all(color: Colors.white.withValues(alpha: 0.16))
                    : null,
              ),
              clipBehavior: isOverlayMode ? Clip.antiAlias : Clip.none,
              child: stackContent,
            ),
          )
        : stackContent;

    return PopScope(
      canPop: true,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop && PlatformCapabilities.isMobile) {
          applyHomeOrientation();
          SystemChrome.setEnabledSystemUIMode(
            SystemUiMode.manual,
            overlays: SystemUiOverlay.values,
          );
        }
      },
      child: KeyboardListener(
        onKeyEvent: (keyEvent) {
          if (keyEvent is KeyDownEvent) {
            final isUndoMod = PlatformCapabilities.isMacOS
                ? HardwareKeyboard.instance.isMetaPressed
                : HardwareKeyboard.instance.isControlPressed;
            if (isUndoMod &&
                !HardwareKeyboard.instance.isShiftPressed &&
                keyEvent.logicalKey == LogicalKeyboardKey.keyZ) {
              unawaited(ref.read(prompterSettingsHistoryProvider.notifier).undo());
              return;
            }
            _runEventAction(
              ref.read(keybindingsProvider.notifier).actionForEvent(keyEvent),
            );
          }
        },
        focusNode: _focusNode,
        autofocus: true,
        child: Scaffold(
          backgroundColor: isOverlayMode ? Colors.transparent : null,
          body: bodyWidget,
        ),
      ),
    );
  }

  @override
  void dispose() {
    unawaited(_voiceFollowNotifier.stop(updateState: false));
    // Defer provider mutations out of dispose() lifecycle.
    final scrollBridge = _scrollBridgeNotifier;
    final desktopWinNotifier = _desktopWindowNotifier;
    final historyNotifier = _historyNotifier;
    Future<void>.microtask(() {
      scrollBridge.setAttached(false);
      historyNotifier.clear();
      if (PlatformCapabilities.supportsDesktopWindowControls) {
        unawaited(desktopWinNotifier.exitPrompterView());
      }
    });
    if (PlatformCapabilities.isMobile) {
      applyHomeOrientation();
      SystemChrome.setEnabledSystemUIMode(
        SystemUiMode.manual,
        overlays: SystemUiOverlay.values,
      );
    }
    WakelockPlus.disable();
    _scrollableTextController.scrollController.removeListener(_saveOnScroll);
    _scrollableTextControllerSaveDebouncer.dispose();
    _commandProviderStreamSubscription.cancel();
    _scrollRequestSubscription.cancel();
    _focusNode.dispose();
    _scrollableTextController.dispose();

    super.dispose();
  }

  Future<void> _runEventAction(
    Future<List<CommandAction>> actionForEvent,
  ) async {
    if (!context.mounted) {
      throw StateError("Context not available.");
    }

    for (final action in await actionForEvent) {
      ref
          .read(commandProvider.notifier)
          .sendCommandToPrompter(
            CommandEvent(action, CommandSource.keybinding),
          );
    }
  }

  void _executeCommand(CommandEvent event) {
    switch (event.action) {
      case CommandAction.playPause:
        _executeCommandCallback(
          event.source,
          () => ref.read(prompterProvider.notifier).togglePlayPause(),
          feature: Feature.playPause,
        );
        break;
      case CommandAction.scrollUp:
        _executeCommandCallback(
          event.source,
          () => _scrollableTextController.jumpRelative(-kPrompterJumpDistance),
        );
        break;
      case CommandAction.scrollDown:
        _executeCommandCallback(
          event.source,
          () => _scrollableTextController.jumpRelative(kPrompterJumpDistance),
        );
        break;
      case CommandAction.scrollUpSmall:
        _executeCommandCallback(
          event.source,
          () => _scrollableTextController.jumpRelative(-25),
        );
        break;
      case CommandAction.scrollDownSmall:
        _executeCommandCallback(
          event.source,
          () => _scrollableTextController.jumpRelative(25),
        );
        break;
      case CommandAction.pageUp:
        _executeCommandCallback(
          event.source,
          () => _scrollableTextController.jumpRelative(
            -MediaQuery.of(context).size.height,
          ),
        );
        break;
      case CommandAction.pageDown:
        _executeCommandCallback(
          event.source,
          () => _scrollableTextController.jumpRelative(
            MediaQuery.of(context).size.height,
          ),
        );
        break;
      case CommandAction.jumpStart:
        _executeCommandCallback(
          event.source,
          () => _scrollableTextController.jumpTo(0),
        );
        break;
      case CommandAction.jumpEnd:
        _executeCommandCallback(
          event.source,
          () => _scrollableTextController.jumpTo(
            _scrollableTextController.scrollController.position.maxScrollExtent,
          ),
        );
        break;
      case CommandAction.toggleControls:
        _executeCommandCallback(
          event.source,
          () => ref.read(controlsVisibleProvider.notifier).toggle(),
        );
        break;
      case CommandAction.fontSizeUp:
        _executeCommandCallback(
          event.source,
          () {
            ref.read(prompterProvider.notifier).increaseFontSize(1);
            if (PlatformCapabilities.supportsDesktopWindowControls &&
                ref.read(desktopWindowProvider).mode !=
                    DesktopWindowMode.normal) {
              _desktopWindowNotifier.saveModeReadingOverride(
                fontSize: ref.read(prompterProvider).config.fontSize,
              );
            }
          },
          feature: Feature.fontSize,
        );
        break;
      case CommandAction.fontSizeDown:
        _executeCommandCallback(
          event.source,
          () {
            ref.read(prompterProvider.notifier).decreaseFontSize(1);
            if (PlatformCapabilities.supportsDesktopWindowControls &&
                ref.read(desktopWindowProvider).mode !=
                    DesktopWindowMode.normal) {
              _desktopWindowNotifier.saveModeReadingOverride(
                fontSize: ref.read(prompterProvider).config.fontSize,
              );
            }
          },
          feature: Feature.fontSize,
        );
        break;
      case CommandAction.speedUp:
        _executeCommandCallback(
          event.source,
          () {
            ref.read(prompterProvider.notifier).increaseSpeed(.1);
            if (PlatformCapabilities.supportsDesktopWindowControls &&
                ref.read(desktopWindowProvider).mode !=
                    DesktopWindowMode.normal) {
              _desktopWindowNotifier.saveModeReadingOverride(
                scrollSpeed: ref.read(prompterProvider).config.scrollSpeed,
              );
            }
          },
        );
        break;
      case CommandAction.speedDown:
        _executeCommandCallback(
          event.source,
          () {
            ref.read(prompterProvider.notifier).decreaseSpeed(.1);
            if (PlatformCapabilities.supportsDesktopWindowControls &&
                ref.read(desktopWindowProvider).mode !=
                    DesktopWindowMode.normal) {
              _desktopWindowNotifier.saveModeReadingOverride(
                scrollSpeed: ref.read(prompterProvider).config.scrollSpeed,
              );
            }
          },
        );
        break;
      case CommandAction.openSettings:
        _executeCommandCallback(event.source, () => context.push('/settings'));
        break;
      case CommandAction.saveSettingsFromPrompter:
        _executeCommandCallback(
          event.source,
          () => ref
              .read(settingsProvider.notifier)
              .applySettingsFromPrompter(ref.read(prompterProvider)),
        );
        break;
      case CommandAction.jumpChapterUp:
        _executeCommandCallback(event.source, () {
          final currentOffset =
              _scrollableTextController.scrollController.offset;
          final chapters = ref.read(allChapterProvider);
          final targetChapter =
              chapters.where((c) => c.offset < currentOffset).lastOrNull ??
              chapters.firstOrNull;
          if (targetChapter != null) {
            _scrollableTextController.jumpTo(targetChapter.offset);
          }
        });
        break;
      case CommandAction.jumpChapterDown:
        _executeCommandCallback(event.source, () {
          final currentOffset =
              _scrollableTextController.scrollController.offset;
          final chapters = ref.read(allChapterProvider);
          final targetChapter =
              chapters.where((c) => c.offset > currentOffset).firstOrNull ??
              chapters.lastOrNull;
          if (targetChapter != null) {
            _scrollableTextController.jumpTo(targetChapter.offset);
          }
        });
        break;
    }
  }

  void _executeCommandCallback(
    CommandSource source,
    Function() action, {
    Feature? feature,
  }) {
    final sourceFeature = switch (source) {
      CommandSource.keybinding => Feature.keybindings,
      CommandSource.controlButton => Feature.controlButtons,
      CommandSource.remote => Feature.remoteControl,
    };

    final isEnabled = ref.read(
      featuresProvider.select(
        (s) =>
            (feature == null || s.features.contains(feature)) &&
            s.features.contains(sourceFeature),
      ),
    );

    if (isEnabled) {
      action();
    }
  }

  void _saveOnScroll() {
    _reportScrollMetrics();
    _scrollableTextControllerSaveDebouncer.run(_saveScrollPosition);
  }

  void _saveScrollPosition() {
    if (!mounted || !_scrollableTextController.scrollController.hasClients) {
      return;
    }
    final scriptId = ref.read(scriptProvider).id;
    final scrollOffset = _scrollableTextController.scrollController.offset;

    ref.read(scriptProvider.notifier).setScrollPosition(scrollOffset);
    if (scriptId != null) {
      ref
          .read(scriptServiceProvider.notifier)
          .updateScrollPosition(scriptId, scrollOffset);
    }
  }
}
