import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:musecue/features/web_remote/providers/web_remote_provider.dart';
import 'package:musecue/ui/theme/musecue_design.dart';

class WebRemoteScreen extends ConsumerWidget {
  const WebRemoteScreen({super.key});

  void _copyUrl(BuildContext context, String url) {
    Clipboard.setData(ClipboardData(text: url));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('已复制地址：$url'),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(webRemoteProvider);

    return MuseCuePageScaffold(
      title: '局域网网页遥控',
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          // 1. Master Switch Card
          MuseCueCard(
            borderColor: state.isRunning
                ? MuseCueColors.success.withAlpha(110)
                : MuseCueColors.borderSubtle,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SwitchListTile(
                  secondary: MuseCueIconBadge(
                    icon: Icons.devices_rounded,
                    color: state.isRunning
                        ? MuseCueColors.success
                        : MuseCueColors.accentSky,
                  ),
                  title: const Text(
                    '开启局域网导演遥控',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  subtitle: Text(
                    state.isRunning
                        ? '服务运行中 · 已连接 ${state.connectedClients} 台遥控设备'
                        : '手机、平板或电脑浏览器免安装直连提词机',
                    style: TextStyle(
                      color: state.isRunning
                          ? const Color(0xFF34D399)
                          : MuseCueColors.textSecondary,
                      fontSize: 12.5,
                    ),
                  ),
                  value: state.isRunning,
                  onChanged: state.isBusy
                      ? null
                      : (_) => ref.read(webRemoteProvider.notifier).toggle(),
                ),
                if (state.isRunning && state.urls.isNotEmpty) ...[
                  const MuseCueCardDivider(),
                  Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '在任意手机 / 平板 / 电脑浏览器输入以下地址（需与当前提词机在同一 Wi-Fi 或热点）：',
                          style: TextStyle(
                            color: MuseCueColors.textSecondary,
                            fontSize: 12,
                          ),
                        ),
                        const SizedBox(height: 10),
                        for (final url in state.urls) ...[
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 12,
                            ),
                            decoration: BoxDecoration(
                              color: MuseCueColors.cardElevated,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: MuseCueColors.accentIndigo.withAlpha(90),
                              ),
                            ),
                            child: Row(
                              children: [
                                const Icon(
                                  Icons.link_rounded,
                                  color: MuseCueColors.accentSky,
                                  size: 18,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: SelectableText(
                                    url,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 15,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: 0.3,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                ElevatedButton(
                                  style: ElevatedButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 8,
                                    ),
                                    minimumSize: const Size(0, 34),
                                  ),
                                  onPressed: () => _copyUrl(context, url),
                                  child: const MuseCueButtonLabel('复制'),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 8),
                        ],
                        if (state.lastCommandLabel != null)
                          Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Row(
                              children: [
                                const Icon(
                                  Icons.bolt_rounded,
                                  size: 15,
                                  color: Color(0xFF34D399),
                                ),
                                const SizedBox(width: 5),
                                Text(
                                  '最近收到指令：${state.lastCommandLabel}',
                                  style: const TextStyle(
                                    color: Color(0xFF34D399),
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
                if (state.errorMessage != null)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
                    child: Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: MuseCueColors.danger.withAlpha(35),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: MuseCueColors.danger.withAlpha(100),
                        ),
                      ),
                      child: Text(
                        state.errorMessage!,
                        style: const TextStyle(
                          color: Color(0xFFFCA5A5),
                          fontSize: 12.5,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),

          // 2. Keyboard Shortcut Reference
          const MuseCueSectionHeader('导演端键盘快捷键一览'),
          MuseCueCard(
            padding: const EdgeInsets.all(14),
            child: Column(
              children: const [
                _ShortcutRow(label: '播放 / 暂停提词', keyCap: 'Space 空格'),
                MuseCueCardDivider(),
                _ShortcutRow(label: '向上 / 向下滚动一段', keyCap: '↑ / ↓'),
                MuseCueCardDivider(),
                _ShortcutRow(label: '向上 / 向下微调', keyCap: 'W / S'),
                MuseCueCardDivider(),
                _ShortcutRow(label: '上翻 / 下翻半屏', keyCap: 'PgUp / PgDn'),
                MuseCueCardDivider(),
                _ShortcutRow(label: '调快 / 调慢速度', keyCap: '+ / -'),
                MuseCueCardDivider(),
                _ShortcutRow(label: '增大 / 减小字号', keyCap: '] / ['),
                MuseCueCardDivider(),
                _ShortcutRow(label: '回到开头 / 显隐菜单', keyCap: 'R / H'),
              ],
            ),
          ),

          // 3. Usage Tips
          const MuseCueSectionHeader('使用说明'),
          MuseCueCard(
            padding: const EdgeInsets.all(14),
            child: Text(
              '1. 确保当前提词机（手机/电脑）与遥控设备连在同一个 Wi-Fi，或使用热点直连。\n'
              '2. 开启开关后保持运行，回到首页或进入提词页即可生效。\n'
              '3. 网页端同时支持直接粘贴/编辑文稿并一键同步到提词器，编辑文字时会自动暂停键盘快捷键防误触，按 Esc 键即可恢复遥控。',
              style: TextStyle(
                color: Colors.white.withAlpha(175),
                fontSize: 12.5,
                height: 1.55,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ShortcutRow extends StatelessWidget {
  final String label;
  final String keyCap;

  const _ShortcutRow({required this.label, required this.keyCap});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 9),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                color: MuseCueColors.textPrimary,
                fontSize: 13.5,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: MuseCueColors.cardElevated,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Colors.white.withAlpha(28)),
            ),
            child: Text(
              keyCap,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
