import 'package:easy_localization/easy_localization.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tiefprompt/providers/settings_provider.dart';
import 'package:tiefprompt/providers/theme_provider.dart';
import 'package:tiefprompt/ui/screens/settings/display_settings_screen.dart';
import 'package:tiefprompt/ui/screens/settings/scroll_settings_screen.dart';
import 'package:tiefprompt/ui/screens/settings/text_settings_screen.dart';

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

  ThemeData _resolveAppTheme(BuildContext context, WidgetRef ref) {
    final themes = ref.watch(themesProvider).asData?.value;
    final themeMode =
        ref.watch(settingsProvider).asData?.value.themeMode ?? ThemeMode.system;
    final platformBrightness = MediaQuery.platformBrightnessOf(context);
    final useDark =
        themeMode == ThemeMode.dark ||
        (themeMode == ThemeMode.system &&
            platformBrightness == Brightness.dark);

    if (themes != null) {
      return useDark ? themes.darkTheme : themes.lightTheme;
    }
    return useDark ? ThemeData.dark() : ThemeData.light();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dockedRight = ref.watch(liveSettingsDockedRightProvider);
    final appTheme = _resolveAppTheme(context, ref);
    final screenWidth = MediaQuery.of(context).size.width;
    final panelWidth = (screenWidth * 0.56).clamp(260.0, 420.0);
    final surfaceColor = appTheme.colorScheme.surface.withAlpha(235);
    final borderRadius = dockedRight
        ? const BorderRadius.horizontal(left: Radius.circular(16))
        : const BorderRadius.horizontal(right: Radius.circular(16));

    return Positioned(
      top: 0,
      bottom: 0,
      left: dockedRight ? null : 0,
      right: dockedRight ? 0 : null,
      width: panelWidth,
      child: Theme(
        data: appTheme,
        child: SafeArea(
          child: Material(
            color: surfaceColor,
            elevation: 12,
            borderRadius: borderRadius,
            clipBehavior: Clip.antiAlias,
            child: DefaultTabController(
              length: 3,
              child: Column(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      border: Border(
                        bottom: BorderSide(
                          color: appTheme.colorScheme.outlineVariant,
                        ),
                      ),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            context.tr("PrompterScreen.IconButton_LiveSettings"),
                            style: appTheme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.swap_horiz),
                          tooltip: context.tr(
                            "PrompterScreen.LiveSettings_SwitchSide",
                          ),
                          onPressed: () => ref
                              .read(liveSettingsDockedRightProvider.notifier)
                              .toggle(),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close),
                          tooltip: context.tr("ChangelogModal.close"),
                          onPressed: () => ref
                              .read(liveSettingsVisibleProvider.notifier)
                              .close(),
                        ),
                      ],
                    ),
                  ),
                  TabBar(
                    isScrollable: false,
                    tabs: [
                      Tab(
                        text: context.tr("SettingsScreen.DisplaySettings.Title"),
                      ),
                      Tab(text: context.tr("SettingsScreen.TextSettings")),
                      Tab(
                        text: context.tr("SettingsScreen.ScrollSettings.Title"),
                      ),
                    ],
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
    );
  }
}
