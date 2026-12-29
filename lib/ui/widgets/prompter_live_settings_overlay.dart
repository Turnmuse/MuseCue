import 'package:easy_localization/easy_localization.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:musecue/platform/platform_capabilities.dart';
import 'package:musecue/providers/prompter_settings_history_provider.dart';
import 'package:musecue/ui/screens/settings/display_settings_screen.dart';
import 'package:musecue/ui/screens/settings/scroll_settings_screen.dart';
import 'package:musecue/ui/screens/settings/text_settings_screen.dart';
import 'package:musecue/ui/theme/musecue_design.dart';

class _LiveSettingsVisible extends Notifier<bool> {
  @override
  bool build() => false;

  void toggle() => state = !state;
  void close() => state = false;
}

final liveSettingsVisibleProvider =
    NotifierProvider<_LiveSettingsVisible, bool>(_LiveSettingsVisible.new);

class _LiveSettingsDockedRight extends Notifier<bool> {
  @override
  bool build() => true;

  void toggle() => state = !state;
}

final liveSettingsDockedRightProvider =
    NotifierProvider<_LiveSettingsDockedRight, bool>(
      _LiveSettingsDockedRight.new,
    );

class PrompterLiveSettingsOverlay extends ConsumerWidget {
  final double topInset;
  final double bottomInset;

  const PrompterLiveSettingsOverlay({
    super.key,
    this.topInset = 0.0,
    this.bottomInset = 0.0,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dockedRight = ref.watch(liveSettingsDockedRightProvider);
    final history = ref.watch(prompterSettingsHistoryProvider);
    final mq = MediaQuery.of(context);
    final screenWidth = mq.size.width;
    final screenHeight = mq.size.height;
    final isCompact = PlatformCapabilities.isDesktop ||
        screenHeight < 460 ||
        screenWidth < 760;

    final maxAllowedWidth = (screenWidth - 12).clamp(180.0, screenWidth);
    final panelWidth = (isCompact
            ? (screenWidth * 0.48).clamp(240.0, 320.0)
            : (screenWidth * 0.56).clamp(270.0, 420.0))
        .clamp(180.0, maxAllowedWidth);

    final baseDark = buildMuseCueDarkTheme(context);
    final darkTheme = isCompact
        ? baseDark.copyWith(
            visualDensity: VisualDensity.compact,
            listTileTheme: baseDark.listTileTheme.copyWith(
              dense: true,
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 10, vertical: 0),
              minVerticalPadding: 2,
              titleTextStyle: TextStyle(
                color: MuseCueColors.textPrimary,
                fontSize: 12.5,
                fontWeight: FontWeight.w500,
              ),
              subtitleTextStyle: TextStyle(
                color: MuseCueColors.textSecondary,
                fontSize: 10.5,
                height: 1.25,
              ),
            ),
            sliderTheme: baseDark.sliderTheme.copyWith(
              trackHeight: 2.5,
              thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 5.5),
              overlayShape: const RoundSliderOverlayShape(overlayRadius: 11),
            ),
          )
        : baseDark;

    final modKey = PlatformCapabilities.isMacOS ? 'Cmd' : 'Ctrl';
    final undoTooltip = history.canUndo
        ? '撤回：${history.lastUndoLabel} ($modKey+Z)'
        : '暂无可撤回的参数修改';

    return Positioned(
      top: topInset,
      bottom: bottomInset,
      left: dockedRight ? null : 0,
      right: dockedRight ? 0 : null,
      width: panelWidth,
      child: Theme(
        data: darkTheme,
        child: Container(
          decoration: BoxDecoration(
            color: MuseCueColors.panel,
            border: Border(
              left: dockedRight
                  ? BorderSide(color: MuseCueColors.borderPanel, width: 1)
                  : BorderSide.none,
              right: !dockedRight
                  ? BorderSide(color: MuseCueColors.borderPanel, width: 1)
                  : BorderSide.none,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withAlpha(140),
                blurRadius: 18,
                offset: Offset(dockedRight ? -4 : 4, 0),
              ),
            ],
          ),
          clipBehavior: Clip.antiAlias,
          child: Material(
            color: Colors.transparent,
            child: DefaultTabController(
              length: 3,
              child: Column(
                children: [
                  // Header
                  Padding(
                    padding: EdgeInsets.fromLTRB(
                      isCompact ? 10 : 14,
                      isCompact ? 6 : 10,
                      isCompact ? 8 : 10,
                      isCompact ? 6 : 8,
                    ),
                    child: Row(
                      children: [
                        MuseCueIconBadge(
                          icon: Icons.tune_rounded,
                          color: MuseCueColors.accentIndigo,
                          size: isCompact ? 24 : 28,
                          iconSize: isCompact ? 13 : 15,
                        ),
                        SizedBox(width: isCompact ? 7 : 10),
                        Expanded(
                          child: Text(
                            context.tr(
                              "PrompterScreen.IconButton_LiveSettings",
                            ),
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: isCompact ? 13 : 14.5,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.2,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        _OverlayHeaderButton(
                          size: isCompact ? 26 : 30,
                          iconSize: isCompact ? 14 : 16,
                          icon: Icons.undo_rounded,
                          tooltip: undoTooltip,
                          enabled: history.canUndo,
                          onTap: () => ref
                              .read(prompterSettingsHistoryProvider.notifier)
                              .undo(),
                        ),
                        const SizedBox(width: 4),
                        _OverlayHeaderButton(
                          size: isCompact ? 26 : 30,
                          iconSize: isCompact ? 14 : 16,
                          icon: Icons.swap_horiz_rounded,
                          tooltip: context.tr(
                            "PrompterScreen.LiveSettings_SwitchSide",
                          ),
                          onTap: () => ref
                              .read(liveSettingsDockedRightProvider.notifier)
                              .toggle(),
                        ),
                        const SizedBox(width: 4),
                        _OverlayHeaderButton(
                          size: isCompact ? 26 : 30,
                          iconSize: isCompact ? 14 : 16,
                          icon: Icons.close_rounded,
                          tooltip: context.tr("ChangelogModal.close"),
                          onTap: () => ref
                              .read(liveSettingsVisibleProvider.notifier)
                              .close(),
                        ),
                      ],
                    ),
                  ),

                  // Segmented Pill TabBar
                  Padding(
                    padding: EdgeInsets.fromLTRB(
                      isCompact ? 8 : 12,
                      0,
                      isCompact ? 8 : 12,
                      isCompact ? 6 : 8,
                    ),
                    child: Container(
                      height: isCompact ? 30 : 36,
                      padding: const EdgeInsets.all(2.5),
                      decoration: BoxDecoration(
                        color: MuseCueColors.cardElevated,
                        borderRadius: BorderRadius.circular(isCompact ? 8 : 11),
                        border: Border.all(
                          color: Colors.white.withAlpha(18),
                        ),
                      ),
                      child: TabBar(
                        isScrollable: false,
                        dividerColor: Colors.transparent,
                        indicatorSize: TabBarIndicatorSize.tab,
                        indicator: BoxDecoration(
                          color: MuseCueColors.accentIndigo,
                          borderRadius:
                              BorderRadius.circular(isCompact ? 6 : 8),
                        ),
                        labelColor: Colors.white,
                        unselectedLabelColor: Colors.white.withAlpha(155),
                        labelPadding: const EdgeInsets.symmetric(
                          horizontal: 2,
                        ),
                        labelStyle: TextStyle(
                          fontSize: isCompact ? 11.5 : 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                        unselectedLabelStyle: TextStyle(
                          fontSize: isCompact ? 11.5 : 12.5,
                          fontWeight: FontWeight.w500,
                        ),
                        tabs: [
                          Tab(
                            child: MuseCueButtonLabel(
                              context.tr(
                                "SettingsScreen.DisplaySettings.Title",
                              ),
                            ),
                          ),
                          Tab(
                            child: MuseCueButtonLabel(
                              context.tr("SettingsScreen.TextSettings"),
                            ),
                          ),
                          Tab(
                            child: MuseCueButtonLabel(
                              context.tr(
                                "SettingsScreen.ScrollSettings.Title",
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  Divider(
                    height: 1,
                    thickness: 1,
                    color: Colors.white.withAlpha(16),
                  ),

                  Expanded(
                    child: MediaQuery(
                      data: mq.copyWith(
                        textScaler: TextScaler.linear(isCompact ? 0.88 : 1.0),
                      ),
                      child: const TabBarView(
                        children: [
                          DisplaySettingsScreen(embedded: true),
                          TextSettingsScreen(embedded: true),
                          ScrollSettingsScreen(embedded: true),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _OverlayHeaderButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final bool enabled;
  final double size;
  final double iconSize;

  const _OverlayHeaderButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.enabled = true,
    this.size = 30,
    this.iconSize = 16,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.white.withAlpha(enabled ? 18 : 8),
        shape: const CircleBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: enabled ? onTap : null,
          child: SizedBox(
            width: size,
            height: size,
            child: Icon(
              icon,
              size: iconSize,
              color: Colors.white.withAlpha(enabled ? 225 : 75),
            ),
          ),
        ),
      ),
    );
  }
}
