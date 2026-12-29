import 'package:easy_localization/easy_localization.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:musecue/core/constants.dart';
import 'package:musecue/core/fonts.dart';
import 'package:musecue/platform/desktop_window_preferences.dart';
import 'package:musecue/platform/desktop_window_service.dart';
import 'package:musecue/platform/platform_capabilities.dart';
import 'package:musecue/providers/combining_provider.dart';
import 'package:musecue/providers/fonts_provider.dart';
import 'package:musecue/providers/prompter_provider.dart';
import 'package:musecue/providers/prompter_settings_history_provider.dart';
import 'package:musecue/providers/settings_provider.dart';
import 'package:musecue/ui/theme/musecue_design.dart';
import 'package:musecue/ui/widgets/app_settings.dart';
import 'package:musecue/ui/widgets/async_settings_builder.dart';
import 'package:tief_weave/markdown.dart';

class TextSettingsScreen extends ConsumerWidget {
  final bool embedded;

  const TextSettingsScreen({super.key, this.embedded = false});

  void _recordUndo(WidgetRef ref, String label) {
    if (embedded) {
      ref.read(prompterSettingsHistoryProvider.notifier).recordBeforeChange(label);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final fonts = ref.watch(fontsProvider);
    final combinedAsyncData = ref.watch(
      combinedAsyncDataProvider.call([settings, fonts]),
    );

    return AsyncSettingsBuilder(
      state: combinedAsyncData,
      screenTitle: context.tr("SettingsScreen.TextSettings"),
      builder: (ref, value) {
        final settingsState = value.states[0] as SettingsState;
        final fontsList = value.states[1] as List<MuseCueFontsFile>;

        final prompterConfig = settingsState.config;
        final isDesktop = PlatformCapabilities.supportsDesktopWindowControls;
        final desktopWin = isDesktop ? ref.watch(desktopWindowProvider) : null;
        final isOverlayPerMode = desktopWin != null &&
            desktopWin.isInPrompterView &&
            desktopWin.mode != DesktopWindowMode.normal;
        final effectiveFontSize = isOverlayPerMode
            ? (desktopWin.activeProfile.fontSize ?? prompterConfig.fontSize)
            : prompterConfig.fontSize;
        final effectiveLineHeightEnabled = isOverlayPerMode
            ? (desktopWin.activeProfile.lineHeightEnabled ??
                prompterConfig.lineHeightEnabled)
            : prompterConfig.lineHeightEnabled;
        final effectiveLineHeight = isOverlayPerMode
            ? (desktopWin.activeProfile.lineHeight ?? prompterConfig.lineHeight)
            : prompterConfig.lineHeight;

        final sectionPadding = embedded
            ? const EdgeInsets.fromLTRB(4, 10, 4, 5)
            : const EdgeInsets.fromLTRB(6, 16, 6, 8);
        final firstSectionPadding = embedded
            ? const EdgeInsets.fromLTRB(4, 4, 4, 5)
            : const EdgeInsets.fromLTRB(6, 6, 6, 8);

        final listView = ListView(
          padding: embedded
              ? const EdgeInsets.fromLTRB(8, 4, 8, 20)
              : const EdgeInsets.fromLTRB(16, 8, 16, 28),
          children: [
            // Group 1: Font & Size
            MuseCueSectionHeader('字体与字号', padding: firstSectionPadding),
            MuseCueCard(
              child: Column(
                children: [
                  NumberAppSetting(
                    key: const Key(
                      "TextSettingsScreen.NumberAppSetting_FontSize",
                    ),
                    feature: Feature.fontSize,
                    value: effectiveFontSize,
                    displayText: context.tr(
                      "SettingsScreen.NumberAppSetting_DefaultFontSize",
                    ),
                    onValueChanged: (updatedValue) {
                      _recordUndo(ref, '字号');
                      if (isOverlayPerMode) {
                        ref
                            .read(prompterProvider.notifier)
                            .setFontSize(updatedValue);
                        ref
                            .read(desktopWindowProvider.notifier)
                            .saveModeReadingOverride(fontSize: updatedValue);
                      } else {
                        ref
                            .read(settingsProvider.notifier)
                            .setFontSize(updatedValue);
                      }
                    },
                    min: kPrompterMinFontSize,
                    max: kPrompterMaxFontSize,
                    unit: context.tr(
                      "SettingsScreen.NumberAppSetting_DefaultFontSize_Unit",
                    ),
                  ),
                  const MuseCueCardDivider(),
                  DropdownAppSetting<String>(
                    key: const Key(
                      "TextSettingsScreen.DropdownAppSetting_FontFamily",
                    ),
                    feature: Feature.fontFamily,
                    value: prompterConfig.fontFamily,
                    displayText: context.tr(
                      "SettingsScreen.DropdownAppSetting_DefaultFontFamily",
                    ),
                    onValueChanged: (updatedValue) {
                      _recordUndo(ref, '字体');
                      ref
                          .read(settingsProvider.notifier)
                          .setFontFamily(updatedValue);
                    },
                    values: fontsList.map((e) => (e.name, e.name)).toList(),
                    valueDisplayBuilder: (value) =>
                        Text(value, style: TextStyle(fontFamily: value)),
                  ),
                  const MuseCueCardDivider(),
                  LinkAppSetting(
                    key: const Key(
                      "TextSettingsScreen.LinkAppSetting_CustomFonts",
                    ),
                    feature: Feature.customFonts,
                    displayText: context.tr(
                      "SettingsScreen.LinkAppSetting_CustomFonts",
                    ),
                    value: "/settings/text/fonts",
                  ),
                ],
              ),
            ),

            // Group 2: Layout & Line Height
            MuseCueSectionHeader('排版与行距', padding: sectionPadding),
            MuseCueCard(
              child: Column(
                children: [
                  DropdownAppSetting<TextAlign>(
                    key: const Key(
                      "TextSettingsScreen.DropdownAppSetting_TextAlignment",
                    ),
                    feature: Feature.textAlignment,
                    value: prompterConfig.alignment,
                    displayText: context.tr(
                      "SettingsScreen.DropdownAppSetting_DefaultTextAlignment",
                    ),
                    onValueChanged: (updatedValue) {
                      _recordUndo(ref, '文本对齐');
                      ref
                          .read(settingsProvider.notifier)
                          .setAlignment(updatedValue);
                    },
                    values: [
                      (
                        context.tr(
                          "SettingsScreen.DropdownAppSetting_DefaultTextAlignment_Unit.Left",
                        ),
                        TextAlign.left,
                      ),
                      (
                        context.tr(
                          "SettingsScreen.DropdownAppSetting_DefaultTextAlignment_Unit.Center",
                        ),
                        TextAlign.center,
                      ),
                      (
                        context.tr(
                          "SettingsScreen.DropdownAppSetting_DefaultTextAlignment_Unit.Right",
                        ),
                        TextAlign.right,
                      ),
                      (
                        context.tr(
                          "SettingsScreen.DropdownAppSetting_DefaultTextAlignment_Unit.Justified",
                        ),
                        TextAlign.justify,
                      ),
                    ],
                  ),
                  const MuseCueCardDivider(),
                  DropdownAppSetting<TextDirectionMode>(
                    key: const Key(
                      "SettingsScreen.DropdownAppSetting_DefaultTextDirectionMode",
                    ),
                    feature: Feature.textDirectionMode,
                    value: prompterConfig.textDirectionMode,
                    displayText: context.tr(
                      "SettingsScreen.DropdownAppSetting_DefaultTextDirectionMode",
                    ),
                    onValueChanged: (updatedValue) {
                      _recordUndo(ref, '文本方向');
                      ref
                          .read(settingsProvider.notifier)
                          .setTextDirectionMode(updatedValue);
                    },
                    values: TextDirectionMode.values
                        .map(
                          (e) => (
                            context.tr(
                              "SettingsScreen.DropdownAppSetting_DefaultTextDirectionMode_Unit.${e.toString().split('.').last}",
                            ),
                            e,
                          ),
                        )
                        .toList(),
                  ),
                  const MuseCueCardDivider(),
                  BooleanAppSetting(
                    key: const Key(
                      "TextSettingsScreen.BooleanAppSetting_EnableCustomLineHeight",
                    ),
                    feature: Feature.lineHeight,
                    displayText: context.tr(
                      "SettingsScreen.LineHeight.EnableCustom",
                    ),
                    value: effectiveLineHeightEnabled,
                    onValueChanged: (updatedValue) {
                      _recordUndo(ref, '自定义行高');
                      if (isOverlayPerMode) {
                        if (ref
                                .read(prompterProvider)
                                .config
                                .lineHeightEnabled !=
                            updatedValue) {
                          ref
                              .read(prompterProvider.notifier)
                              .toggleLineHeightEnabled();
                        }
                        ref
                            .read(desktopWindowProvider.notifier)
                            .saveModeReadingOverride(
                              lineHeightEnabled: updatedValue,
                            );
                      } else {
                        ref
                            .read(settingsProvider.notifier)
                            .setLineHeightEnabled(updatedValue);
                      }
                    },
                  ),
                  const MuseCueCardDivider(),
                  NumberAppSetting(
                    key: const Key(
                      "TextSettingsScreen.NumberAppSetting_CustomLineHeight",
                    ),
                    feature: Feature.lineHeight,
                    displayText: context.tr(
                      "SettingsScreen.LineHeight.CustomValue",
                    ),
                    value: effectiveLineHeight,
                    onValueChanged: (updatedValue) {
                      _recordUndo(ref, '行高');
                      if (isOverlayPerMode) {
                        ref
                            .read(prompterProvider.notifier)
                            .setLineHeight(updatedValue);
                        ref
                            .read(desktopWindowProvider.notifier)
                            .saveModeReadingOverride(lineHeight: updatedValue);
                      } else {
                        ref
                            .read(settingsProvider.notifier)
                            .setLineHeight(updatedValue);
                      }
                    },
                    min: kPrompterMinLineHeight,
                    max: kPrompterMaxLineHeight,
                  ),
                ],
              ),
            ),

            // Group 3: Markdown & Chapters
            MuseCueSectionHeader('Markdown 与章节', padding: sectionPadding),
            MuseCueCard(
              child: Column(
                children: [
                  BooleanAppSetting(
                    key: const Key(
                      "TextSettingsScreen.BooleanAppSetting_Markdown",
                    ),
                    feature: Feature.markdown,
                    displayText: context.tr(
                      "SettingsScreen.BooleanAppSetting_Markdown",
                    ),
                    value: prompterConfig.markdownEnabled,
                    onValueChanged: (updatedValue) {
                      _recordUndo(ref, 'Markdown');
                      ref
                          .read(settingsProvider.notifier)
                          .setMarkdownEnabled(updatedValue);
                    },
                  ),
                  const MuseCueCardDivider(),
                  BooleanAppSetting(
                    key: const Key(
                      "TextSettingsScreen.BooleanAppSetting_ShowCurrentChapter",
                    ),
                    feature: Feature.currentChapter,
                    enabled: prompterConfig.markdownEnabled,
                    value: prompterConfig.showCurrentChapter,
                    displayText: context.tr(
                      "SettingsScreen.BooleanAppSetting_ShowCurrentChapter",
                    ),
                    onValueChanged: (updatedValue) {
                      _recordUndo(ref, '当前章节提示');
                      ref
                          .read(settingsProvider.notifier)
                          .setShowCurrentChapter(updatedValue);
                    },
                  ),
                ],
              ),
            ),
          ],
        );
        if (embedded) return listView;
        return MuseCuePageScaffold(
          title: context.tr("SettingsScreen.TextSettings"),
          body: listView,
        );
      },
    );
  }
}
