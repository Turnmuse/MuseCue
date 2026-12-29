import 'package:easy_localization/easy_localization.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:record/record.dart';
import 'package:musecue/core/constants.dart';
import 'package:musecue/features/voice_follow/models/scroll_mode.dart';
import 'package:musecue/features/voice_follow/providers/voice_follow_provider.dart';
import 'package:musecue/features/voice_follow/ui/model_manager_screen.dart';
import 'package:musecue/features/voice_follow/ui/voice_command_settings_screen.dart';
import 'package:musecue/features/web_remote/providers/web_remote_provider.dart';
import 'package:musecue/features/web_remote/ui/web_remote_screen.dart';
import 'package:musecue/platform/desktop_window_preferences.dart';
import 'package:musecue/platform/desktop_window_service.dart';
import 'package:musecue/platform/platform_capabilities.dart';
import 'package:musecue/providers/prompter_provider.dart';
import 'package:musecue/providers/prompter_settings_history_provider.dart';
import 'package:musecue/providers/settings_provider.dart';
import 'package:musecue/ui/theme/musecue_design.dart';
import 'package:musecue/ui/widgets/app_settings.dart';
import 'package:musecue/ui/widgets/async_settings_builder.dart';
import 'package:musecue/ui/widgets/audio_level_display.dart';

class ScrollSettingsScreen extends ConsumerStatefulWidget {
  final bool embedded;

  const ScrollSettingsScreen({super.key, this.embedded = false});

  @override
  ConsumerState<ScrollSettingsScreen> createState() =>
      _ScrollSettingsScreenState();
}

class _ScrollSettingsScreenState extends ConsumerState<ScrollSettingsScreen> {
  bool voiceActivationPreviewEnabled = false;
  late final Future<List<InputDevice>> audioDevices;

  @override
  void initState() {
    audioDevices = AudioRecorder().listInputDevices();
    super.initState();
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);
    final scrollMode = ref.watch(scrollModeProvider);
    final isVoiceVolume = scrollMode == PrompterScrollMode.voiceVolume;
    final isVoiceFollow = scrollMode == PrompterScrollMode.voiceFollow;

    ref.listen(scrollModeProvider, (previous, next) {
      if (next != PrompterScrollMode.voiceVolume &&
          voiceActivationPreviewEnabled) {
        setState(() {
          voiceActivationPreviewEnabled = false;
        });
      }
    });

    return AsyncSettingsBuilder(
      state: settings,
      screenTitle: context.tr("SettingsScreen.ScrollSettings.Title"),
      builder: (ref, value) {
        final prompterConfig = value.config;
        return FutureBuilder(
          future: audioDevices,
          initialData: <InputDevice>[
            InputDevice(
              id: prompterConfig.voiceActivationDevice,
              label: prompterConfig.voiceActivationDevice,
            ),
          ],
          builder: (context, snapshot) {
            List<(String, String)> devices =
                snapshot.data
                    ?.map(
                      (device) => ("${device.label} (${device.id})", device.id),
                    )
                    .toList() ??
                [];

            if (prompterConfig.voiceActivationDevice != "default" &&
                !devices.any(
                  (device) => device.$2 == prompterConfig.voiceActivationDevice,
                )) {
              devices.add((
                context.tr("SettingsScreen.ScrollSettings.UnknownDevice"),
                prompterConfig.voiceActivationDevice,
              ));
            }

            final modelManagerState = ref.watch(modelManagerProvider);
            final activeModel = modelManagerState.selectedModel;
            final voiceCmdConfig = ref.watch(voiceCommandConfigProvider);
            final webRemote = ref.watch(webRemoteProvider);
            final appLang = context.locale.languageCode;
            if (voiceCmdConfig.languageCode != appLang) {
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (mounted) {
                  ref
                      .read(voiceCommandConfigProvider.notifier)
                      .setLanguageCode(appLang);
                }
              });
            }

            final listView = ListView(
              padding: widget.embedded
                  ? const EdgeInsets.fromLTRB(10, 8, 10, 24)
                  : const EdgeInsets.fromLTRB(16, 8, 16, 28),
              children: [
                // Group 1: Scroll Mode & Basic Parameters
                MuseCueSectionHeader(
                  "滚动模式与基础参数",
                  padding: const EdgeInsets.fromLTRB(6, 4, 6, 8),
                ),
                MuseCueCard(
                  child: Column(
                    children: [
                      DropdownAppSetting<PrompterScrollMode>(
                        key: const Key(
                          "SettingsScreen.ScrollSettings.ScrollMode",
                        ),
                        feature: Feature.scrollSpeed,
                        value: scrollMode,
                        displayText: "滚动模式",
                        onValueChanged: (updatedMode) {
                          if (widget.embedded) {
                            ref
                                .read(prompterSettingsHistoryProvider.notifier)
                                .recordBeforeChange('滚动模式');
                          }
                          ref
                              .read(scrollModeProvider.notifier)
                              .setMode(updatedMode);
                        },
                        values: const [
                          ("自动匀速滚动", PrompterScrollMode.autoScroll),
                          ("声音分贝触发滚动", PrompterScrollMode.voiceVolume),
                          ("语音文字跟随滚动（离线）", PrompterScrollMode.voiceFollow),
                        ],
                      ),
                      if (isVoiceFollow) ...[
                        const MuseCueCardDivider(),
                        ListTile(
                          leading: const MuseCueIconBadge(
                            icon: Icons.record_voice_over_rounded,
                            color: MuseCueColors.success,
                          ),
                          title: const Text(
                            "离线语音模型管理",
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          subtitle: Text(
                            activeModel != null
                                ? "当前模型：${activeModel.name}"
                                : "尚未安装模型，点此下载或本地导入",
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          trailing: Icon(
                            Icons.chevron_right_rounded,
                            size: 20,
                            color: Colors.white.withAlpha(110),
                          ),
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => const ModelManagerScreen(),
                            ),
                          ),
                        ),
                        const MuseCueCardDivider(),
                        ListTile(
                          leading: const MuseCueIconBadge(
                            icon: Icons.spatial_audio_off_rounded,
                            color: MuseCueColors.accentSky,
                          ),
                          title: const Text(
                            "语音指令上/下滚",
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          subtitle: Text(
                            voiceCmdConfig.enabled
                                ? "已开启 · ${voiceCmdConfig.effectiveUpKeywords.take(2).join('/')} · ${voiceCmdConfig.effectiveDownKeywords.take(2).join('/')}"
                                : "已关闭（点此开启或自定义指令词）",
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          trailing: Switch(
                            value: voiceCmdConfig.enabled,
                            onChanged: (v) => ref
                                .read(voiceCommandConfigProvider.notifier)
                                .setEnabled(v),
                          ),
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) =>
                                  const VoiceCommandSettingsScreen(),
                            ),
                          ),
                        ),
                      ],
                      const MuseCueCardDivider(),
                      NumberAppSetting(
                        key: const Key(
                          "SettingsScreen.ScrollSettings.DefaultScrollSpeed",
                        ),
                        feature: Feature.scrollSpeed,
                        enabled: !isVoiceFollow,
                        value: () {
                          if (PlatformCapabilities.supportsDesktopWindowControls) {
                            final dw = ref.watch(desktopWindowProvider);
                            if (dw.isInPrompterView &&
                                dw.mode != DesktopWindowMode.normal) {
                              return dw.activeProfile.scrollSpeed ??
                                  prompterConfig.scrollSpeed;
                            }
                          }
                          return prompterConfig.scrollSpeed;
                        }(),
                        displayText: context.tr(
                          "SettingsScreen.ScrollSettings.DefaultScrollSpeed",
                        ),
                        onValueChanged: (updatedValue) {
                          if (widget.embedded) {
                            ref
                                .read(prompterSettingsHistoryProvider.notifier)
                                .recordBeforeChange('滚动速度');
                          }
                          if (PlatformCapabilities.supportsDesktopWindowControls) {
                            final dw = ref.read(desktopWindowProvider);
                            if (dw.isInPrompterView &&
                                dw.mode != DesktopWindowMode.normal) {
                              ref
                                  .read(prompterProvider.notifier)
                                  .setSpeed(updatedValue);
                              ref
                                  .read(desktopWindowProvider.notifier)
                                  .saveModeReadingOverride(
                                    scrollSpeed: updatedValue,
                                  );
                              return;
                            }
                          }
                          ref
                              .read(settingsProvider.notifier)
                              .setScrollSpeed(updatedValue);
                        },
                        min: kPrompterMinSpeed,
                        max: kPrompterMaxSpeed,
                        stepSize: .1,
                        unit: context.tr(
                          "SettingsScreen.ScrollSettings.DefaultScrollSpeed_Unit",
                        ),
                      ),
                      const MuseCueCardDivider(),
                      NumberAppSetting(
                        key: const Key(
                          "SettingsScreen.ScrollSettings.CountdownTimer",
                        ),
                        feature: Feature.countdownTimer,
                        value: prompterConfig.countdownDuration,
                        displayText: context.tr(
                          "SettingsScreen.ScrollSettings.CountdownTimer",
                        ),
                        onValueChanged: (updatedValue) {
                          if (widget.embedded) {
                            ref
                                .read(prompterSettingsHistoryProvider.notifier)
                                .recordBeforeChange('开拍倒计时');
                          }
                          ref
                              .read(settingsProvider.notifier)
                              .setCountdownDuration(updatedValue);
                        },
                        min: 0,
                        max: 60,
                        stepSize: 1,
                        unit: context.tr(
                          "SettingsScreen.ScrollSettings.CountdownTimer_Unit",
                        ),
                      ),
                    ],
                  ),
                ),

                // Group 2: Voice Volume Activation Parameters (only interactive in voiceVolume mode)
                MuseCueSectionHeader(
                  context.tr("SettingsScreen.ScrollSettings.VoiceActivation"),
                ),
                MuseCueCard(
                  borderColor: isVoiceVolume
                      ? MuseCueColors.accentIndigo.withAlpha(85)
                      : MuseCueColors.borderSubtle,
                  child: Column(
                    children: [
                      NumberAppSetting(
                        key: const Key(
                          "SettingsScreen.ScrollSettings.VoiceActivationThreshold",
                        ),
                        feature: Feature.voiceActivation,
                        enabled: isVoiceVolume,
                        value: prompterConfig.voiceActivationThreshold,
                        displayText: context.tr(
                          "SettingsScreen.ScrollSettings.VoiceActivationThreshold",
                        ),
                        onValueChanged: (updatedValue) {
                          if (widget.embedded) {
                            ref
                                .read(prompterSettingsHistoryProvider.notifier)
                                .recordBeforeChange('分贝阈值');
                          }
                          ref
                              .read(settingsProvider.notifier)
                              .setVoiceActivationThreshold(updatedValue);
                        },
                        min: -60,
                        max: 0,
                        stepSize: 1,
                        unit: context.tr(
                          "SettingsScreen.ScrollSettings.VoiceActivationThreshold_Unit",
                        ),
                      ),
                      const MuseCueCardDivider(),
                      DropdownAppSetting<String>(
                        key: const Key(
                          "SettingsScreen.ScrollSettings.VoiceActivationDevices",
                        ),
                        feature: Feature.voiceActivation,
                        enabled: isVoiceVolume || isVoiceFollow,
                        value: prompterConfig.voiceActivationDevice,
                        displayText: context.tr(
                          "SettingsScreen.ScrollSettings.VoiceActivationDevices",
                        ),
                        values: [("Default", "default")]
                            .followedBy(
                              devices.where((device) => device.$2 != "default"),
                            )
                            .toList(),
                        onValueChanged: (updatedValue) => ref
                            .read(settingsProvider.notifier)
                            .setVoiceActivationDevice(updatedValue),
                      ),
                      const MuseCueCardDivider(),
                      ListTile(
                        key: const Key(
                          "SettingsScreen.ScrollSettings.VoiceActivationPreview",
                        ),
                        enabled: isVoiceVolume,
                        title: Text(
                          context.tr(
                            "SettingsScreen.ScrollSettings.VoiceActivationPreview",
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: isVoiceVolume
                                ? MuseCueColors.textPrimary
                                : MuseCueColors.textMuted,
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        trailing: isVoiceVolume && voiceActivationPreviewEnabled
                            ? AudioLevelDisplay(config: prompterConfig)
                            : Icon(
                                Icons.graphic_eq_rounded,
                                size: 20,
                                color: isVoiceVolume
                                    ? MuseCueColors.accentSky
                                    : MuseCueColors.textMuted,
                              ),
                        onTap: isVoiceVolume
                            ? () => setState(() {
                                voiceActivationPreviewEnabled =
                                    !voiceActivationPreviewEnabled;
                              })
                            : null,
                      ),
                    ],
                  ),
                ),

                // Group 3: LAN Web Remote (Director Mode) quick access inside live sidebar only
                if (widget.embedded) ...[
                  const MuseCueSectionHeader('导演模式遥控'),
                  MuseCueCard(
                    borderColor: webRemote.isRunning
                        ? MuseCueColors.success.withAlpha(90)
                        : MuseCueColors.borderSubtle,
                    child: ListTile(
                      leading: MuseCueIconBadge(
                        icon: Icons.devices_rounded,
                        color: webRemote.isRunning
                            ? MuseCueColors.success
                            : MuseCueColors.accentSky,
                      ),
                      title: const Text(
                        '局域网导演遥控',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      subtitle: Text(
                        webRemote.isRunning
                            ? '${webRemote.primaryUrl ?? ''} · ${webRemote.connectedClients} 台已连接'
                            : '任意手机、平板或电脑浏览器遥控与传稿',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      trailing: Switch(
                        value: webRemote.isRunning,
                        onChanged: webRemote.isBusy
                            ? null
                            : (_) =>
                                  ref.read(webRemoteProvider.notifier).toggle(),
                      ),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => const WebRemoteScreen(),
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            );

            if (widget.embedded) return listView;
            return MuseCuePageScaffold(
              title: context.tr("SettingsScreen.ScrollSettings.Title"),
              body: listView,
            );
          },
        );
      },
    );
  }
}
