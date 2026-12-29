import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:musecue/platform/desktop_window_preferences.dart';
import 'package:musecue/platform/desktop_window_service.dart';
import 'package:musecue/platform/platform_capabilities.dart';
import 'package:musecue/ui/theme/musecue_design.dart';

class DesktopWindowSettingsScreen extends ConsumerWidget {
  const DesktopWindowSettingsScreen({super.key});

  String _modeLabel(DesktopWindowMode mode) => switch (mode) {
        DesktopWindowMode.normal => '标准窗口',
        DesktopWindowMode.floating => '自由悬浮窗',
        DesktopWindowMode.topDocked => '顶部吸附（贴合摄像头）',
      };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final winState = ref.watch(desktopWindowProvider);
    final notifier = ref.read(desktopWindowProvider.notifier);
    final profile = winState.activeProfile;
    final mode = winState.mode;
    final modKey = PlatformCapabilities.isMacOS ? 'Cmd' : 'Ctrl';

    return MuseCuePageScaffold(
      title: '桌面窗口与悬浮设置',
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          const MuseCueSectionHeader('提词窗口模式（进入提词页自动生效，退出自动恢复标准窗口）'),
          MuseCueCard(
            child: RadioGroup<DesktopWindowMode>(
              groupValue: mode,
              onChanged: (val) {
                if (val != null) notifier.setMode(val);
              },
              child: Column(
                children: [
                  for (final m in DesktopWindowMode.values) ...[
                    RadioListTile<DesktopWindowMode>(
                      value: m,
                      title: Text(
                        _modeLabel(m),
                        style: const TextStyle(color: Colors.white),
                      ),
                      subtitle: Text(
                        () {
                          final p = winState.prefs.profileFor(m);
                          return '记忆尺寸 ${p.width.round()}×${p.height.round()} · 不透明度 ${(p.backgroundOpacity * 100).round()}%';
                        }(),
                        style: TextStyle(
                          color: MuseCueColors.textSecondary,
                          fontSize: 12,
                        ),
                      ),
                    ),
                    if (m != DesktopWindowMode.topDocked)
                      const MuseCueCardDivider(),
                  ],
                ],
              ),
            ),
          ),

          MuseCueSectionHeader('当前模式参数 · ${_modeLabel(mode)}'),
          MuseCueCard(
            child: Column(
              children: [
                ListTile(
                  leading: const MuseCueIconBadge(
                    icon: Icons.opacity_rounded,
                    color: MuseCueColors.accentViolet,
                  ),
                  title: const Text('背景不透明度（文字保持清晰）'),
                  subtitle: Slider(
                    value: profile.backgroundOpacity.clamp(0.15, 1.0),
                    min: 0.15,
                    max: 1.0,
                    onChanged: (v) => notifier.updateProfileForMode(
                      mode,
                      (p) => p.copyWith(backgroundOpacity: v),
                    ),
                  ),
                  trailing: Text(
                    '${(profile.backgroundOpacity * 100).round()}%',
                    style: const TextStyle(color: Colors.white),
                  ),
                ),
                const MuseCueCardDivider(),
                SwitchListTile(
                  secondary: const MuseCueIconBadge(
                    icon: Icons.push_pin_rounded,
                    color: MuseCueColors.accentIndigo,
                  ),
                  title: const Text('窗口置顶'),
                  subtitle: const Text('保持在会议/录屏软件最前方'),
                  value: profile.alwaysOnTop,
                  onChanged: (v) => notifier.updateProfileForMode(
                    mode,
                    (p) => p.copyWith(alwaysOnTop: v),
                  ),
                ),
                const MuseCueCardDivider(),
                SwitchListTile(
                  secondary: const MuseCueIconBadge(
                    icon: Icons.visibility_off_rounded,
                    color: MuseCueColors.success,
                  ),
                  title: const Text('录屏与共享屏幕隐身'),
                  subtitle: Text(
                    PlatformCapabilities.isMacOS
                        ? 'OBS / QuickTime / 会议共享屏幕时观众不可见（sharingType=.none）'
                        : 'OBS / 会议共享屏幕时观众不可见（WDA_EXCLUDEFROMCAPTURE）',
                  ),
                  value: profile.excludeFromCapture,
                  onChanged: (v) => notifier.updateProfileForMode(
                    mode,
                    (p) => p.copyWith(excludeFromCapture: v),
                  ),
                ),
                const MuseCueCardDivider(),
                SwitchListTile(
                  secondary: const MuseCueIconBadge(
                    icon: Icons.mouse_rounded,
                    color: MuseCueColors.warning,
                  ),
                  title: const Text('鼠标点击穿透'),
                  subtitle: Text('直接操作下方软件；按 $modKey+Shift+P 可随时解除'),
                  value: profile.clickThrough,
                  onChanged: (v) => notifier.updateProfileForMode(
                    mode,
                    (p) => p.copyWith(clickThrough: v),
                  ),
                ),
                if (mode != DesktopWindowMode.normal) ...[
                  const MuseCueCardDivider(),
                  SwitchListTile(
                    secondary: const MuseCueIconBadge(
                      icon: Icons.auto_awesome_rounded,
                      color: MuseCueColors.accentSky,
                    ),
                    title: const Text('移出鼠标自动隐藏工具栏'),
                    subtitle: const Text('录屏口播时只保留纯字幕画面'),
                    value: profile.autoHideChrome,
                    onChanged: (v) => notifier.updateProfileForMode(
                      mode,
                      (p) => p.copyWith(autoHideChrome: v),
                    ),
                  ),
                ],
                if (PlatformCapabilities.supportsNotchDocking &&
                    mode == DesktopWindowMode.topDocked) ...[
                  const MuseCueCardDivider(),
                  ListTile(
                    leading: const MuseCueIconBadge(
                      icon: Icons.crop_7_5_rounded,
                      color: MuseCueColors.accentSky,
                    ),
                    title: const Text('macOS 刘海屏贴合方式'),
                    subtitle: Text(
                      profile.notchAlignment == NotchAlignment.aroundNotch
                          ? '贴合屏幕最顶边（避让刘海区域）'
                          : '紧贴刘海下沿居中',
                    ),
                    trailing: SegmentedButton<NotchAlignment>(
                      segments: const [
                        ButtonSegment(
                          value: NotchAlignment.belowNotch,
                          label: Text('刘海下'),
                        ),
                        ButtonSegment(
                          value: NotchAlignment.aroundNotch,
                          label: Text('贴顶'),
                        ),
                      ],
                      selected: {profile.notchAlignment},
                      onSelectionChanged: (s) => notifier.updateProfileForMode(
                        mode,
                        (p) => p.copyWith(notchAlignment: s.first),
                      ),
                    ),
                  ),
                ],
                const MuseCueCardDivider(),
                ListTile(
                  leading: MuseCueIconBadge(
                    icon: Icons.restore_rounded,
                    color: MuseCueColors.textSecondary,
                  ),
                  title: const Text('重置当前模式位置与尺寸'),
                  onTap: () => notifier.resetCurrentModeBounds(),
                ),
              ],
            ),
          ),

          const MuseCueSectionHeader('全局快捷键'),
          MuseCueCard(
            child: Column(
              children: [
                SwitchListTile(
                  title: const Text('启用全局快捷键（无需切换窗口焦点）'),
                  value: winState.prefs.globalHotkeysEnabled,
                  onChanged: (v) => notifier.setGlobalHotkeysEnabled(v),
                ),
                const MuseCueCardDivider(),
                Padding(
                  padding: const EdgeInsets.all(14),
                  child: Text(
                    '$modKey + Shift + Space：播放 / 暂停\n'
                    '$modKey + Shift + P：开关鼠标点击穿透\n'
                    '$modKey + Shift + H：显示 / 隐藏提词窗\n'
                    '$modKey + Shift + M：循环切换窗口模式',
                    style: TextStyle(
                      color: MuseCueColors.textSecondary,
                      fontSize: 12.5,
                      height: 1.65,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
