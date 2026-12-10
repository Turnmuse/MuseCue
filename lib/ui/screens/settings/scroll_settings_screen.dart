import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:record/record.dart';
import 'package:musecue/core/constants.dart';
import 'package:musecue/features/voice_follow/models/scroll_mode.dart';
import 'package:musecue/features/voice_follow/providers/voice_follow_provider.dart';
import 'package:musecue/features/voice_follow/ui/model_manager_screen.dart';
import 'package:musecue/providers/settings_provider.dart';
import 'package:musecue/ui/widgets/app_settings.dart';
import 'package:musecue/ui/widgets/async_settings_builder.dart';
import 'package:musecue/ui/widgets/audio_level_display.dart';
import 'package:musecue/ui/theme/musecue_design.dart';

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
    ref.listen(settingsProvider, (previous, next) {
      next.whenData(
        (value) => setState(() {
          voiceActivationPreviewEnabled = value.config.voiceActivationEnabled;
        }),
      );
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

            final scrollMode = ref.watch(scrollModeProvider);
            final modelManagerState = ref.watch(modelManagerProvider);
            final activeModel = modelManagerState.selectedModel;

            final listView = ListView(
                padding: widget.embedded
                    ? const EdgeInsets.fromLTRB(4, 6, 4, 24)
                    : const EdgeInsets.fromLTRB(16, 8, 16, 28),
                children: [
                  DropdownAppSetting<PrompterScrollMode>(
                    key: const Key("SettingsScreen.ScrollSettings.ScrollMode"),
                    feature: Feature.scrollSpeed,
                    value: scrollMode,
                    displayText: "滚动模式",
                    onValueChanged: (updatedMode) => ref
                        .read(scrollModeProvider.notifier)
                        .setMode(updatedMode),
                    values: const [
                      ("自动匀速滚动", PrompterScrollMode.autoScroll),
                      ("声音分贝触发滚动", PrompterScrollMode.voiceVolume),
                      ("语音文字跟随滚动（离线）", PrompterScrollMode.voiceFollow),
                    ],
                  ),
                  if (scrollMode == PrompterScrollMode.voiceFollow)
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
                  NumberAppSetting(
                    key: const Key(
                      "SettingsScreen.ScrollSettings.DefaultScrollSpeed",
                    ),
                    feature: Feature.scrollSpeed,
                    value: prompterConfig.scrollSpeed,
                    displayText: context.tr(
                      "SettingsScreen.ScrollSettings.DefaultScrollSpeed",
                    ),
                    onValueChanged: (updatedValue) => ref
                        .read(settingsProvider.notifier)
                        .setScrollSpeed(updatedValue),
                    min: kPrompterMinSpeed,
                    max: kPrompterMaxSpeed,
                    stepSize: .1,
                    unit: context.tr(
                      "SettingsScreen.ScrollSettings.DefaultScrollSpeed_Unit",
                    ),
                  ),
                  NumberAppSetting(
                    key: const Key(
                      "SettingsScreen.ScrollSettings.CountdownTimer",
                    ),
                    feature: Feature.countdownTimer,
                    value: prompterConfig.countdownDuration,
                    displayText: context.tr(
                      "SettingsScreen.ScrollSettings.CountdownTimer",
                    ),
                    onValueChanged: (updatedValue) => ref
                        .read(settingsProvider.notifier)
                        .setCountdownDuration(updatedValue),
                    min: 0,
                    max: 60,
                    stepSize: 1,
                    unit: context.tr(
                      "SettingsScreen.ScrollSettings.CountdownTimer_Unit",
                    ),
                  ),
                  BooleanAppSetting(
                    key: const Key(
                      "SettingsScreen.ScrollSettings.VoiceActivation",
                    ),
                    feature: Feature.voiceActivation,
                    value: scrollMode == PrompterScrollMode.voiceVolume,
                    displayText: context.tr(
                      "SettingsScreen.ScrollSettings.VoiceActivation",
                    ),
                    onValueChanged: (updatedValue) => ref
                        .read(scrollModeProvider.notifier)
                        .setMode(
                          updatedValue
                              ? PrompterScrollMode.voiceVolume
                              : PrompterScrollMode.autoScroll,
                        ),
                  ),
                  NumberAppSetting(
                    key: const Key(
                      "SettingsScreen.ScrollSettings.VoiceActivationThreshold",
                    ),
                    feature: Feature.voiceActivation,
                    value: prompterConfig.voiceActivationThreshold,
                    displayText: context.tr(
                      "SettingsScreen.ScrollSettings.VoiceActivationThreshold",
                    ),
                    onValueChanged: (updatedValue) => ref
                        .read(settingsProvider.notifier)
                        .setVoiceActivationThreshold(updatedValue),
                    enabled: prompterConfig.voiceActivationEnabled,
                    min: -60,
                    max: 0,
                    stepSize: 1,
                    unit: context.tr(
                      "SettingsScreen.ScrollSettings.VoiceActivationThreshold_Unit",
                    ),
                  ),
                  DropdownAppSetting<String>(
                    key: const Key(
                      "SettingsScreen.ScrollSettings.VoiceActivationDevices",
                    ),
                    feature: Feature.voiceActivation,
                    enabled: prompterConfig.voiceActivationEnabled,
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
                  ListTile(
                    key: const Key(
                      "SettingsScreen.ScrollSettings.VoiceActivationPreview",
                    ),
                    title: Text(
                      context.tr(
                        "SettingsScreen.ScrollSettings.VoiceActivationPreview",
                      ),
                    ),
                    enabled: prompterConfig.voiceActivationEnabled,
                    trailing: voiceActivationPreviewEnabled
                        ? AudioLevelDisplay(config: prompterConfig)
                        : null,
                    onTap: () => setState(() {
                      voiceActivationPreviewEnabled =
                          !voiceActivationPreviewEnabled;
                    }),
                  ),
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
