import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:musecue/features/voice_follow/matching/voice_command_detector.dart';
import 'package:musecue/features/voice_follow/providers/voice_follow_provider.dart';
import 'package:musecue/ui/theme/musecue_design.dart';

class VoiceCommandSettingsScreen extends ConsumerStatefulWidget {
  const VoiceCommandSettingsScreen({super.key});

  @override
  ConsumerState<VoiceCommandSettingsScreen> createState() =>
      _VoiceCommandSettingsScreenState();
}

class _VoiceCommandSettingsScreenState
    extends ConsumerState<VoiceCommandSettingsScreen> {
  final TextEditingController _upController = TextEditingController();
  final TextEditingController _downController = TextEditingController();

  @override
  void dispose() {
    _upController.dispose();
    _downController.dispose();
    super.dispose();
  }

  Future<void> _addUp() async {
    final text = _upController.text.trim();
    if (text.isEmpty) return;
    await ref.read(voiceCommandConfigProvider.notifier).addUpKeyword(text);
    _upController.clear();
  }

  Future<void> _addDown() async {
    final text = _downController.text.trim();
    if (text.isEmpty) return;
    await ref.read(voiceCommandConfigProvider.notifier).addDownKeyword(text);
    _downController.clear();
  }

  @override
  Widget build(BuildContext context) {
    final config = ref.watch(voiceCommandConfigProvider);

    return MuseCuePageScaffold(
      title: '语音指令上/下滚设置',
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          // Toggle & explanation card
          MuseCueCard(
            borderColor: config.enabled
                ? MuseCueColors.accentIndigo.withAlpha(90)
                : MuseCueColors.borderSubtle,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SwitchListTile(
                  secondary: const MuseCueIconBadge(
                    icon: Icons.spatial_audio_off_rounded,
                    color: MuseCueColors.accentSky,
                  ),
                  title: const Text(
                    '启用语音指令控制',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 14.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  subtitle: Text(
                    '说重复指令词即可免手控上/下滚，不计入口播字数',
                    style: TextStyle(
                      color: MuseCueColors.textSecondary,
                      fontSize: 12,
                    ),
                  ),
                  value: config.enabled,
                  onChanged: (v) => ref
                      .read(voiceCommandConfigProvider.notifier)
                      .setEnabled(v),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
                  child: Container(
                    padding: const EdgeInsets.all(11),
                    decoration: BoxDecoration(
                      color: MuseCueColors.cardElevated,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.white.withAlpha(18)),
                    ),
                    child: Text(
                      '支持无声调拼音与英文词容错识别（例如说“上上”即使误识别成“尚尚”也能准确触发）。“上上”与“下下”为内置保留词不可删除；连续重复说可连续滚动。',
                      style: TextStyle(
                        color: Colors.white.withAlpha(170),
                        fontSize: 12,
                        height: 1.45,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Scroll Up (back) keywords
          const MuseCueSectionHeader('往回滚指令（看前面 / 重念）'),
          _KeywordEditorCard(
            enabled: config.enabled,
            accentColor: MuseCueColors.accentSky,
            icon: Icons.arrow_upward_rounded,
            hintText: '输入中文或英文词，如 退退 / rewind',
            keywords: config.upKeywords,
            controller: _upController,
            onAdd: _addUp,
            onRemove: (kw) => ref
                .read(voiceCommandConfigProvider.notifier)
                .removeUpKeyword(kw),
          ),

          // Scroll Down (forward) keywords
          const MuseCueSectionHeader('往下滚指令（看后面 / 跳过）'),
          _KeywordEditorCard(
            enabled: config.enabled,
            accentColor: MuseCueColors.accentIndigo,
            icon: Icons.arrow_downward_rounded,
            hintText: '输入中文或英文词，如 跳跳 / skip',
            keywords: config.downKeywords,
            controller: _downController,
            onAdd: _addDown,
            onRemove: (kw) => ref
                .read(voiceCommandConfigProvider.notifier)
                .removeDownKeyword(kw),
          ),

          const SizedBox(height: 18),

          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 12),
                side: BorderSide(color: Colors.white.withAlpha(36)),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              onPressed: () =>
                  ref.read(voiceCommandConfigProvider.notifier).resetDefaults(),
              icon: const Icon(Icons.restart_alt_rounded, size: 18),
              label: const MuseCueButtonLabel('恢复默认指令词'),
            ),
          ),
        ],
      ),
    );
  }
}

class _KeywordEditorCard extends StatelessWidget {
  final bool enabled;
  final Color accentColor;
  final IconData icon;
  final String hintText;
  final List<String> keywords;
  final TextEditingController controller;
  final VoidCallback onAdd;
  final ValueChanged<String> onRemove;

  const _KeywordEditorCard({
    required this.enabled,
    required this.accentColor,
    required this.icon,
    required this.hintText,
    required this.keywords,
    required this.controller,
    required this.onAdd,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: enabled ? 1.0 : 0.45,
      child: MuseCueCard(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: keywords.map((kw) {
                final locked = VoiceCommandConfig.isLockedKeyword(kw);
                final pinyinPreview = VoiceCommandDetector.toPhoneticTokens(
                  kw,
                ).join(' ');
                return Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: locked
                        ? accentColor.withAlpha(38)
                        : MuseCueColors.cardElevated,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: locked
                          ? accentColor.withAlpha(110)
                          : Colors.white.withAlpha(24),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(icon, size: 13, color: accentColor),
                      const SizedBox(width: 5),
                      Text(
                        kw,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      if (pinyinPreview.isNotEmpty &&
                          pinyinPreview != kw.toLowerCase()) ...[
                        const SizedBox(width: 4),
                        Text(
                          '($pinyinPreview)',
                          style: TextStyle(
                            color: Colors.white.withAlpha(115),
                            fontSize: 11,
                          ),
                        ),
                      ],
                      const SizedBox(width: 6),
                      if (locked)
                        Icon(
                          Icons.lock_rounded,
                          size: 13,
                          color: accentColor.withAlpha(200),
                        )
                      else
                        GestureDetector(
                          onTap: enabled ? () => onRemove(kw) : null,
                          child: Icon(
                            Icons.close_rounded,
                            size: 15,
                            color: Colors.white.withAlpha(155),
                          ),
                        ),
                    ],
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: SizedBox(
                    height: 40,
                    child: TextField(
                      controller: controller,
                      enabled: enabled,
                      style: const TextStyle(color: Colors.white, fontSize: 13.5),
                      textInputAction: TextInputAction.done,
                      onSubmitted: (_) {
                        if (enabled) onAdd();
                      },
                      decoration: InputDecoration(
                        hintText: hintText,
                        hintStyle: TextStyle(
                          color: Colors.white.withAlpha(90),
                          fontSize: 12.5,
                        ),
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                SizedBox(
                  height: 40,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: accentColor,
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    onPressed: enabled ? onAdd : null,
                    child: const MuseCueButtonLabel('添加'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
