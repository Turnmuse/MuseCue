import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:musecue/platform/desktop_window_preferences.dart';
import 'package:musecue/platform/desktop_window_service.dart';
import 'package:musecue/platform/platform_capabilities.dart';
import 'package:musecue/providers/script_provider.dart';
import 'package:musecue/ui/theme/musecue_design.dart';
import 'package:musecue/ui/widgets/prompter_live_settings_overlay.dart';

/// Unified clean top bar shared by Mobile and Desktop prompter views.
/// Desktop window mode, opacity, capture exclusion, click-through, and notch
/// alignment live inside the Display tab of the Live Settings sidebar.
class PrompterTopBar extends ConsumerWidget {
  final bool visible;

  const PrompterTopBar({super.key, this.visible = true});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final script = ref.watch(scriptProvider);
    final liveSettingsVisible = ref.watch(liveSettingsVisibleProvider);
    final onSurface = Theme.of(context).colorScheme.onSurface;
    final isDesktop = PlatformCapabilities.supportsDesktopWindowControls;
    final desktopWin = isDesktop ? ref.watch(desktopWindowProvider) : null;
    final isOverlayMode = desktopWin != null &&
        desktopWin.isInPrompterView &&
        desktopWin.mode != DesktopWindowMode.normal;
    final isNotchAround = isOverlayMode &&
        PlatformCapabilities.supportsNotchDocking &&
        desktopWin.mode == DesktopWindowMode.topDocked &&
        desktopWin.activeProfile.notchAlignment == NotchAlignment.aroundNotch &&
        desktopWin.activeDisplaySafeTopInset > 0;
    final notchInset =
        isNotchAround ? desktopWin.activeDisplaySafeTopInset : 0.0;

    final barBackground = onSurface.computeLuminance() > 0.5
        ? Colors.black.withAlpha(isOverlayMode ? 200 : 210)
        : Colors.white.withAlpha(isOverlayMode ? 205 : 220);

    final isNormalMacOS = PlatformCapabilities.isMacOS && !isOverlayMode;
    final barHeight = isDesktop ? 40.0 : 52.0;

    final barContent = Container(
      decoration: BoxDecoration(
        color: barBackground,
        border: Border(
          bottom: BorderSide(color: onSurface.withAlpha(38), width: 1),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (isNormalMacOS) const DesktopTitlebarStrip(),
          if (notchInset > 0) SizedBox(height: notchInset),
          SafeArea(
            top: !isDesktop,
            bottom: false,
            child: SizedBox(
              height: barHeight,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8.0),
                child: Row(
                  children: [
                    IconButton(
                      visualDensity: isDesktop
                          ? VisualDensity.compact
                          : VisualDensity.standard,
                      iconSize: isDesktop ? 18 : 22,
                      icon: Icon(Icons.close_rounded, color: onSurface),
                      onPressed: () async {
                        if (PlatformCapabilities.isMobile) {
                          await SystemChrome.setPreferredOrientations([
                            DeviceOrientation.portraitUp,
                          ]);
                          await SystemChrome.setEnabledSystemUIMode(
                            SystemUiMode.manual,
                            overlays: SystemUiOverlay.values,
                          );
                        }
                        if (context.mounted) {
                          Navigator.of(context).pop();
                        }
                      },
                    ),
                    if (isOverlayMode &&
                        desktopWin.mode == DesktopWindowMode.floating) ...[
                      Icon(
                        Icons.drag_indicator_rounded,
                        size: 16,
                        color: onSurface.withAlpha(140),
                      ),
                      const SizedBox(width: 4),
                    ],
                    Expanded(
                      child: Text(
                        script.title ?? context.tr("empty_title"),
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: isDesktop ? 14 : 18,
                          fontWeight: FontWeight.w600,
                          color: onSurface,
                        ),
                      ),
                    ),
                    IconButton(
                      visualDensity: isDesktop
                          ? VisualDensity.compact
                          : VisualDensity.standard,
                      iconSize: isDesktop ? 18 : 22,
                      tooltip: context.tr(
                        "PrompterScreen.IconButton_LiveSettings",
                      ),
                      icon: Icon(
                        Icons.tune_rounded,
                        color: liveSettingsVisible
                            ? MuseCueColors.accentIndigo
                            : onSurface,
                      ),
                      onPressed: () => ref
                          .read(liveSettingsVisibleProvider.notifier)
                          .toggle(),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );

    final draggableBar = isDesktop &&
            (!isOverlayMode || desktopWin.mode == DesktopWindowMode.floating)
        ? GestureDetector(
            behavior: HitTestBehavior.translucent,
            onPanStart: (_) =>
                ref.read(desktopWindowProvider.notifier).startWindowDrag(),
            child: barContent,
          )
        : barContent;

    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      child: IgnorePointer(
        ignoring: !visible,
        child: AnimatedOpacity(
          duration: const Duration(milliseconds: 160),
          opacity: visible ? 1.0 : 0.0,
          child: draggableBar,
        ),
      ),
    );
  }
}
