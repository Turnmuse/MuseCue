import 'package:easy_localization/easy_localization.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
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
  const PrompterLiveSettingsOverlay({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dockedRight = ref.watch(liveSettingsDockedRightProvider);
    final darkTheme = buildMuseCueDarkTheme(context);
    final screenWidth = MediaQuery.of(context).size.width;
    final panelWidth = (screenWidth * 0.56).clamp(270.0, 420.0);
    final borderRadius = dockedRight
        ? const BorderRadius.horizontal(left: Radius.circular(20))
        : const BorderRadius.horizontal(right: Radius.circular(20));

    return Positioned(
      top: 0,
      bottom: 0,
      left: dockedRight ? null : 0,
      right: dockedRight ? 0 : null,
      width: panelWidth,
      child: Theme(
        data: darkTheme,
        child: SafeArea(
          child: Container(
            decoration: BoxDecoration(
              color: MuseCueColors.panel,
              borderRadius: borderRadius,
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
                  blurRadius: 24,
                  offset: Offset(dockedRight ? -6 : 6, 0),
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
                      padding: const EdgeInsets.fromLTRB(14, 12, 10, 10),
                      child: Row(
                        children: [
                          const MuseCueIconBadge(
                            icon: Icons.tune_rounded,
                            color: MuseCueColors.accentIndigo,
                            size: 30,
                            iconSize: 16,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              context.tr(
                                "PrompterScreen.IconButton_LiveSettings",
                              ),
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.2,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          _OverlayHeaderButton(
                            icon: Icons.swap_horiz_rounded,
                            tooltip: context.tr(
                              "PrompterScreen.LiveSettings_SwitchSide",
                            ),
                            onTap: () => ref
                                .read(liveSettingsDockedRightProvider.notifier)
                                .toggle(),
                          ),
                          const SizedBox(width: 6),
                          _OverlayHeaderButton(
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
                      padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
                      child: Container(
                        height: 38,
                        padding: const EdgeInsets.all(3),
                        decoration: BoxDecoration(
                          color: MuseCueColors.cardElevated,
                          borderRadius: BorderRadius.circular(12),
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
                            borderRadius: BorderRadius.circular(9),
                            boxShadow: [
                              BoxShadow(
                                color: MuseCueColors.accentIndigo.withAlpha(80),
                                blurRadius: 8,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          labelColor: Colors.white,
                          unselectedLabelColor: Colors.white.withAlpha(155),
                          labelPadding: const EdgeInsets.symmetric(
                            horizontal: 4,
                          ),
                          labelStyle: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                          ),
                          unselectedLabelStyle: const TextStyle(
                            fontSize: 12.5,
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

                    const Expanded(
                      child: TabBarView(
                        children: [
                          DisplaySettingsScreen(embedded: true),
                          TextSettingsScreen(embedded: true),
                          ScrollSettingsScreen(embedded: true),
                        ],
                      ),
                    ),
                  ],
                ),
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

  const _OverlayHeaderButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.white.withAlpha(16),
        shape: const CircleBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            width: 32,
            height: 32,
            child: Icon(icon, size: 17, color: Colors.white.withAlpha(220)),
          ),
        ),
      ),
    );
  }
}
