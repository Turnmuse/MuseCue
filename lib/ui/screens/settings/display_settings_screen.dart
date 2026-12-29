import 'package:easy_localization/easy_localization.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:musecue/core/constants.dart';
import 'package:musecue/core/control_buttons.dart';
import 'package:musecue/core/prompter_orientation.dart';
import 'package:musecue/platform/desktop_window_preferences.dart';
import 'package:musecue/platform/desktop_window_service.dart';
import 'package:musecue/platform/platform_capabilities.dart';
import 'package:musecue/providers/prompter_provider.dart';
import 'package:musecue/providers/prompter_settings_history_provider.dart';
import 'package:musecue/providers/settings_provider.dart';
import 'package:musecue/ui/theme/musecue_design.dart';
import 'package:musecue/ui/widgets/app_settings.dart';
import 'package:musecue/ui/widgets/async_settings_builder.dart';

class DisplaySettingsScreen extends ConsumerWidget {
  final bool embedded;

  const DisplaySettingsScreen({super.key, this.embedded = false});

  void _recordUndo(WidgetRef ref, String label) {
    if (embedded) {
      ref.read(prompterSettingsHistoryProvider.notifier).recordBeforeChange(label);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);

    return AsyncSettingsBuilder(
      state: settings,
      screenTitle: context.tr("SettingsScreen.DisplaySettings.Title"),
      builder: (ref, value) {
        final prompterConfig = value.config;
        final isDesktop = PlatformCapabilities.supportsDesktopWindowControls;
        final desktopWin = isDesktop ? ref.watch(desktopWindowProvider) : null;
        final winNotifier =
            isDesktop ? ref.read(desktopWindowProvider.notifier) : null;
        final isPerModeActive =
            desktopWin != null && desktopWin.isInPrompterView;
        final effectiveSideMargin = isPerModeActive
            ? (desktopWin.activeProfile.sideMargin ?? prompterConfig.sideMargin)
            : prompterConfig.sideMargin;
        final modKey = PlatformCapabilities.isMacOS ? 'Cmd' : 'Ctrl';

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
            // Group 1 (Desktop only): Window & Floating Controls
            if (isDesktop && desktopWin != null && winNotifier != null) ...[
              MuseCueSectionHeader(
                '桌面窗口与悬浮',
                padding: firstSectionPadding,
              ),
              MuseCueCard(
                child: Column(
                  children: [
                    ListTile(
                      dense: embedded,
                      title: const Text('窗口模式'),
                      subtitle: const Text('每种模式独立记忆位置、字号与速度'),
                      trailing: DropdownButton<DesktopWindowMode>(
                        value: desktopWin.mode,
                        underline: const SizedBox.shrink(),
                        onChanged: (next) {
                          if (next != null) {
                            _recordUndo(ref, '窗口模式');
                            winNotifier.setMode(next);
                          }
                        },
                        items: const [
                          DropdownMenuItem(
                            value: DesktopWindowMode.normal,
                            child: Text('标准窗口'),
                          ),
                          DropdownMenuItem(
                            value: DesktopWindowMode.floating,
                            child: Text('自由悬浮'),
                          ),
                          DropdownMenuItem(
                            value: DesktopWindowMode.topDocked,
                            child: Text('顶部吸附'),
                          ),
                        ],
                      ),
                    ),
                    if (desktopWin.mode != DesktopWindowMode.normal) ...[
                      const MuseCueCardDivider(),
                      ListTile(
                        dense: embedded,
                        title: Text(
                          '背景不透明度 (${(desktopWin.activeProfile.backgroundOpacity * 100).round()}%)',
                        ),
                        subtitle: Slider(
                          value: desktopWin.activeProfile.backgroundOpacity
                              .clamp(0.15, 1.0),
                          min: 0.15,
                          max: 1.0,
                          onChanged: (v) {
                            _recordUndo(ref, '背景不透明度');
                            winNotifier.updateProfileForMode(
                              desktopWin.mode,
                              (p) => p.copyWith(backgroundOpacity: v),
                            );
                          },
                        ),
                      ),
                    ],
                    const MuseCueCardDivider(),
                    SwitchListTile(
                      dense: embedded,
                      title: const Text('窗口置顶'),
                      value: desktopWin.activeProfile.alwaysOnTop,
                      onChanged: (v) {
                        _recordUndo(ref, '窗口置顶');
                        winNotifier.updateProfileForMode(
                          desktopWin.mode,
                          (p) => p.copyWith(alwaysOnTop: v),
                        );
                      },
                    ),
                    const MuseCueCardDivider(),
                    SwitchListTile(
                      dense: embedded,
                      title: const Text('录屏与共享屏幕隐身'),
                      value: desktopWin.activeProfile.excludeFromCapture,
                      onChanged: (v) {
                        _recordUndo(ref, '录屏隐身');
                        winNotifier.updateProfileForMode(
                          desktopWin.mode,
                          (p) => p.copyWith(excludeFromCapture: v),
                        );
                      },
                    ),
                    const MuseCueCardDivider(),
                    SwitchListTile(
                      dense: embedded,
                      title: const Text('鼠标点击穿透'),
                      subtitle: Text('按 $modKey+Shift+P 可随时解除'),
                      value: desktopWin.activeProfile.clickThrough,
                      onChanged: (v) {
                        _recordUndo(ref, '点击穿透');
                        winNotifier.updateProfileForMode(
                          desktopWin.mode,
                          (p) => p.copyWith(clickThrough: v),
                        );
                      },
                    ),
                    if (desktopWin.mode != DesktopWindowMode.normal) ...[
                      const MuseCueCardDivider(),
                      SwitchListTile(
                        dense: embedded,
                        title: const Text('移出鼠标自动隐藏工具栏'),
                        value: desktopWin.activeProfile.autoHideChrome,
                        onChanged: (v) {
                          _recordUndo(ref, '自动隐藏工具栏');
                          winNotifier.updateProfileForMode(
                            desktopWin.mode,
                            (p) => p.copyWith(autoHideChrome: v),
                          );
                        },
                      ),
                    ],
                    if (PlatformCapabilities.supportsNotchDocking &&
                        desktopWin.mode == DesktopWindowMode.topDocked) ...[
                      const MuseCueCardDivider(),
                      ListTile(
                        dense: embedded,
                        title: const Text('macOS 刘海贴合'),
                        trailing: DropdownButton<NotchAlignment>(
                          value: desktopWin.activeProfile.notchAlignment,
                          underline: const SizedBox.shrink(),
                          onChanged: (v) {
                            if (v != null) {
                              _recordUndo(ref, '刘海贴合');
                              winNotifier.updateProfileForMode(
                                desktopWin.mode,
                                (p) => p.copyWith(notchAlignment: v),
                              );
                            }
                          },
                          items: const [
                            DropdownMenuItem(
                              value: NotchAlignment.aroundNotch,
                              child: Text('覆盖融入刘海'),
                            ),
                            DropdownMenuItem(
                              value: NotchAlignment.belowNotch,
                              child: Text('刘海下沿'),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],

            // Group 2: Screen & Mirroring
            MuseCueSectionHeader(
              '画面与镜像',
              padding: isDesktop ? sectionPadding : firstSectionPadding,
            ),
            MuseCueCard(
              child: Column(
                children: [
                  BooleanAppSetting(
                    key: const Key(
                      "DisplaySettingsScreen.BooleanAppSetting_FlipX",
                    ),
                    feature: Feature.flipX,
                    value: prompterConfig.mirroredX,
                    displayText: context.tr(
                      "SettingsScreen.BooleanAppSetting_DefaultFlipX",
                    ),
                    onValueChanged: (updatedValue) {
                      _recordUndo(ref, '水平镜像');
                      ref
                          .read(settingsProvider.notifier)
                          .setMirroredX(updatedValue);
                    },
                  ),
                  const MuseCueCardDivider(),
                  BooleanAppSetting(
                    key: const Key(
                      "DisplaySettingsScreen.BooleanAppSetting_FlipY",
                    ),
                    feature: Feature.flipY,
                    value: prompterConfig.mirroredY,
                    displayText: context.tr(
                      "SettingsScreen.BooleanAppSetting_DefaultFlipY",
                    ),
                    onValueChanged: (updatedValue) {
                      _recordUndo(ref, '垂直镜像');
                      ref
                          .read(settingsProvider.notifier)
                          .setMirroredY(updatedValue);
                    },
                  ),
                  if (PlatformCapabilities.isMobile) ...[
                    const MuseCueCardDivider(),
                    BooleanAppSetting(
                      key: const Key(
                        "DisplaySettingsScreen.BooleanAppSetting_ControlButtonsEnable",
                      ),
                      feature: Feature.controlButtons,
                      displayText: context.tr(
                        "SettingsScreen.BooleanAppSetting_ControlButtons",
                      ),
                      value: prompterConfig.showControlButtons,
                      onValueChanged: (updatedValue) {
                        _recordUndo(ref, '控制按钮');
                        ref
                            .read(settingsProvider.notifier)
                            .setShowControlButtons(updatedValue);
                      },
                    ),
                    const MuseCueCardDivider(),
                    DropdownAppSetting(
                      key: const Key(
                        "DisplaySettingsScreen.DropdownAppSetting_ControlButtonsPosition",
                      ),
                      feature: Feature.controlButtons,
                      enabled: prompterConfig.showControlButtons,
                      displayText: context.tr(
                        "SettingsScreen.DropdownAppSetting_ControlButtonPosition.Label",
                      ),
                      value: prompterConfig.controlButtonsPosition,
                      onValueChanged: (updatedValue) {
                        _recordUndo(ref, '控制按钮位置');
                        ref
                            .read(settingsProvider.notifier)
                            .setControlButtonsPosition(updatedValue);
                      },
                      values: ControlButtonsPosition.values
                          .map(
                            (v) => (
                              context.tr(
                                "SettingsScreen.DropdownAppSetting_ControlButtonPosition.${v.name}",
                              ),
                              v,
                            ),
                          )
                          .toList(),
                    ),
                    const MuseCueCardDivider(),
                    DropdownAppSetting(
                      key: const Key(
                        "DisplaySettingsScreen.DropdownAppSetting_PrompterOrientation",
                      ),
                      feature: Feature.prompterOrientation,
                      displayText: context.tr(
                        "SettingsScreen.DropdownAppSetting_PrompterOrientation.Label",
                      ),
                      value: prompterConfig.prompterOrientation,
                      onValueChanged: (updatedValue) {
                        _recordUndo(ref, '屏幕方向');
                        ref
                            .read(settingsProvider.notifier)
                            .setPrompterOrientation(updatedValue);
                      },
                      values: PrompterOrientation.values
                          .map(
                            (v) => (
                              context.tr(
                                "SettingsScreen.DropdownAppSetting_PrompterOrientation.${v.name}",
                              ),
                              v,
                            ),
                          )
                          .toList(),
                    ),
                  ],
                ],
              ),
            ),

            // Group 3: Reading Guides & Margins
            MuseCueSectionHeader('阅读辅助与边距', padding: sectionPadding),
            MuseCueCard(
              child: Column(
                children: [
                  BooleanAppSetting(
                    key: const Key(
                      "DisplaySettingsScreen.BooleanAppSetting_ReadingIndicators",
                    ),
                    feature: Feature.readingIndicatorBoxes,
                    value: prompterConfig.displayReadingIndicatorBoxes,
                    displayText: context.tr(
                      "SettingsScreen.BooleanAppSetting_ReadingIndicatorBoxes",
                    ),
                    onValueChanged: (updatedValue) {
                      _recordUndo(ref, '阅读指示框');
                      ref
                          .read(settingsProvider.notifier)
                          .setDisplayReadingIndicatorBoxes(updatedValue);
                    },
                  ),
                  const MuseCueCardDivider(),
                  NumberAppSetting(
                    key: const Key(
                      "DisplaySettingsScreen.NumberAppSetting_ReadingIndicatorsHeight",
                    ),
                    feature: Feature.readingIndicatorBoxes,
                    enabled: prompterConfig.displayReadingIndicatorBoxes,
                    value: prompterConfig.readingIndicatorBoxesHeight,
                    displayText: context.tr(
                      "SettingsScreen.NumberAppSetting_ReadingIndicatorBoxes",
                    ),
                    onValueChanged: (updatedValue) {
                      _recordUndo(ref, '指示框高度');
                      ref
                          .read(settingsProvider.notifier)
                          .setReadingIndicatorBoxesHeight(updatedValue);
                    },
                    min: 0,
                    max: 100,
                    stepSize: 5,
                    unit: context.tr(
                      "SettingsScreen.NumberAppSetting_ReadingIndicatorBoxes_Unit",
                    ),
                  ),
                  const MuseCueCardDivider(),
                  BooleanAppSetting(
                    key: const Key(
                      "DisplaySettingsScreen.BooleanAppSetting_VerticalMarginBoxes",
                    ),
                    feature: Feature.verticalMargins,
                    value: prompterConfig.displayVerticalMarginBoxes,
                    displayText: context.tr(
                      "SettingsScreen.BooleanAppSetting_VerticalMarginBoxes",
                    ),
                    onValueChanged: (updatedValue) {
                      _recordUndo(ref, '上下遮罩');
                      ref
                          .read(settingsProvider.notifier)
                          .setDisplayVerticalMarginBoxes(updatedValue);
                    },
                  ),
                  const MuseCueCardDivider(),
                  NumberAppSetting(
                    key: const Key(
                      "DisplaySettingsScreen.NumberAppSetting_VerticalMarginBoxesHeight",
                    ),
                    feature: Feature.verticalMargins,
                    enabled: prompterConfig.displayVerticalMarginBoxes,
                    value: prompterConfig.verticalMarginBoxesHeight,
                    displayText: context.tr(
                      "SettingsScreen.NumberAppSetting_VerticalMarginBoxes",
                    ),
                    onValueChanged: (updatedValue) {
                      _recordUndo(ref, '遮罩高度');
                      ref
                          .read(settingsProvider.notifier)
                          .setVerticalMarginBoxesHeight(updatedValue);
                    },
                    min: 0,
                    max: 100,
                    stepSize: 5,
                    unit: context.tr(
                      "SettingsScreen.NumberAppSetting_VerticalMarginBoxes_Unit",
                    ),
                  ),
                  const MuseCueCardDivider(),
                  BooleanAppSetting(
                    key: const Key(
                      "DisplaySettingsScreen.BooleanAppSetting_FadeEnable",
                    ),
                    feature: Feature.verticalMarginFade,
                    value: prompterConfig.verticalMarginBoxesFadeEnabled,
                    displayText: context.tr(
                      "SettingsScreen.BooleanAppSetting_VerticalMarginBoxes_FadeEnabled",
                    ),
                    onValueChanged: (updatedValue) {
                      _recordUndo(ref, '遮罩渐隐');
                      ref
                          .read(settingsProvider.notifier)
                          .setVerticalMarginBoxesFadeEnabled(updatedValue);
                    },
                  ),
                  const MuseCueCardDivider(),
                  NumberAppSetting(
                    key: const Key(
                      "DisplaySettingsScreen.NumberAppSetting_FadeLength",
                    ),
                    feature: Feature.verticalMarginFade,
                    enabled: prompterConfig.verticalMarginBoxesFadeEnabled,
                    value: prompterConfig.verticalMarginBoxesFadeLength,
                    displayText: context.tr(
                      "SettingsScreen.NumberAppSetting_VerticalMarginBoxes_FadeLength",
                    ),
                    onValueChanged: (updatedValue) {
                      _recordUndo(ref, '渐隐长度');
                      ref
                          .read(settingsProvider.notifier)
                          .setVerticalMarginBoxesFadeLength(updatedValue);
                    },
                    min: 0,
                    max: 100,
                    stepSize: 20,
                    unit: context.tr(
                      "SettingsScreen.NumberAppSetting_VerticalMarginBoxes_FadeLength_Unit",
                    ),
                  ),
                  const MuseCueCardDivider(),
                  NumberAppSetting(
                    key: const Key(
                      "DisplaySettingsScreen.NumberAppSetting_SideMargin",
                    ),
                    feature: Feature.sideMargins,
                    value: effectiveSideMargin,
                    displayText: context.tr(
                      "SettingsScreen.NumberAppSetting_SideMargin",
                    ),
                    onValueChanged: (updatedValue) {
                      _recordUndo(ref, '左右边距');
                      if (isPerModeActive &&
                          desktopWin.mode != DesktopWindowMode.normal) {
                        ref
                            .read(prompterProvider.notifier)
                            .setSideMargin(updatedValue);
                        winNotifier?.saveModeReadingOverride(
                          sideMargin: updatedValue,
                        );
                      } else {
                        ref
                            .read(settingsProvider.notifier)
                            .setSideMargin(updatedValue);
                      }
                    },
                    min: kPrompterMinSideMargin,
                    max: kPrompterMaxSideMargin,
                    unit: context.tr(
                      "SettingsScreen.NumberAppSetting_SideMargin_Unit",
                    ),
                  ),
                  const MuseCueCardDivider(),
                  BooleanAppSetting(
                    key: const Key(
                      "DisplaySettingsScreen.BooleanAppSetting_ElapsedTime",
                    ),
                    feature: Feature.elapsedTime,
                    displayText: context.tr("SettingsScreen.ElapsedTime.Title"),
                    value: value.config.showElapsedTime,
                    onValueChanged: (updatedValue) {
                      _recordUndo(ref, '已用时间');
                      ref
                          .read(settingsProvider.notifier)
                          .setShowElapsedTime(updatedValue);
                    },
                  ),
                ],
              ),
            ),

            // Group 4: Prompter Colors
            MuseCueSectionHeader('提词配色', padding: sectionPadding),
            MuseCueCard(
              child: Column(
                children: [
                  ColorAppSetting(
                    key: const Key(
                      "DisplaySettingsScreen.ColorAppSetting_PrompterBackgroundColor",
                    ),
                    feature: Feature.prompterBackgroundColor,
                    value: value.prompterBackgroundColor,
                    displayText: context.tr(
                      "SettingsScreen.ColorAppSetting_PrompterBackgroundColor",
                    ),
                    onValueChanged: (updatedValue) {
                      _recordUndo(ref, '提词背景色');
                      ref
                          .read(settingsProvider.notifier)
                          .setPrompterBackgroundColor(updatedValue);
                    },
                  ),
                  const MuseCueCardDivider(),
                  ColorAppSetting(
                    key: const Key(
                      "DisplaySettingsScreen.ColorAppSetting_PrompterTextColor",
                    ),
                    feature: Feature.prompterTextColor,
                    value: value.prompterTextColor,
                    displayText: context.tr(
                      "SettingsScreen.ColorAppSetting_PrompterTextColor",
                    ),
                    onValueChanged: (updatedValue) {
                      _recordUndo(ref, '提词文字色');
                      ref
                          .read(settingsProvider.notifier)
                          .setPrompterTextColor(updatedValue);
                    },
                  ),
                ],
              ),
            ),
          ],
        );
        if (embedded) return listView;
        return MuseCuePageScaffold(
          title: context.tr("SettingsScreen.DisplaySettings.Title"),
          body: listView,
        );
      },
    );
  }
}
