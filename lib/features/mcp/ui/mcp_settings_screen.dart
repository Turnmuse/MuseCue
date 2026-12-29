import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:musecue/features/mcp/mcp_provider.dart';
import 'package:musecue/ui/theme/musecue_design.dart';

class McpSettingsScreen extends ConsumerWidget {
  const McpSettingsScreen({super.key});

  void _copy(BuildContext context, String label, String text) {
    Clipboard.setData(ClipboardData(text: text));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('已复制 $label'),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(mcpServerProvider);
    final httpConfigJson = '''{
  "mcpServers": {
    "musecue": {
      "url": "${state.endpointUrl}"
    }
  }
}''';
    final stdioConfigJson = '''{
  "mcpServers": {
    "musecue": {
      "command": "dart",
      "args": [
        "run",
        "<MuseCuePrompt绝对路径>/bin/musecue_mcp_bridge.dart",
        "--port",
        "${state.port}"
      ]
    }
  }
}''';

    return MuseCuePageScaffold(
      title: 'AI / MCP 本地控制',
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          MuseCueCard(
            borderColor: state.isRunning
                ? MuseCueColors.success.withAlpha(110)
                : MuseCueColors.borderSubtle,
            child: Column(
              children: [
                SwitchListTile(
                  secondary: MuseCueIconBadge(
                    icon: Icons.hub_rounded,
                    color: state.isRunning
                        ? MuseCueColors.success
                        : MuseCueColors.accentIndigo,
                  ),
                  title: const Text('启用本机 MCP 服务'),
                  subtitle: Text(
                    state.isRunning
                        ? '仅本机回环监听：${state.endpointUrl}'
                        : '安全默认仅绑定 127.0.0.1，不暴露到局域网',
                  ),
                  value: state.isRunning,
                  onChanged: state.isBusy
                      ? null
                      : (_) => ref.read(mcpServerProvider.notifier).toggle(),
                ),
                if (state.errorMessage != null)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                    child: Text(
                      state.errorMessage!,
                      style: const TextStyle(color: MuseCueColors.danger),
                    ),
                  ),
              ],
            ),
          ),

          const MuseCueSectionHeader('AI 客户端接入配置'),
          MuseCueCard(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Text(
                      'HTTP 接口地址（Streamable HTTP）',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                      ),
                    ),
                    const Spacer(),
                    TextButton.icon(
                      onPressed: () =>
                          _copy(context, 'HTTP 配置', httpConfigJson),
                      icon: const Icon(Icons.copy_rounded, size: 15),
                      label: const Text('复制'),
                    ),
                  ],
                ),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFF0A0D16),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: SelectableText(
                    httpConfigJson,
                    style: const TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 11.5,
                      color: Color(0xFF93C5FD),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    const Text(
                      'stdio 桥接配置（Claude / Cursor）',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                      ),
                    ),
                    const Spacer(),
                    TextButton.icon(
                      onPressed: () =>
                          _copy(context, 'stdio 配置', stdioConfigJson),
                      icon: const Icon(Icons.copy_rounded, size: 15),
                      label: const Text('复制'),
                    ),
                  ],
                ),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFF0A0D16),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: SelectableText(
                    stdioConfigJson,
                    style: const TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 11.5,
                      color: Color(0xFF93C5FD),
                    ),
                  ),
                ),
              ],
            ),
          ),

          const MuseCueSectionHeader('支持的 MCP 工具'),
          MuseCueCard(
            padding: const EdgeInsets.all(14),
            child: Text(
              '• 稿件管理：list_scripts / get_script / create_script / update_script / delete_script / load_script\n'
              '• 播放与精确滚动：prompter_control / scroll_prompter (progress 0~1, offset px, delta px)\n'
              '• 参数配置：set_prompter_settings（速度、字号、左右边距、行高、镜像、滚动模式）\n'
              '• 桌面窗口：set_window_mode / set_window_options（标准/悬浮/顶部吸附、透明度、隐身、穿透、刘海贴合）',
              style: TextStyle(
                color: Colors.white.withAlpha(185),
                fontSize: 12.5,
                height: 1.6,
              ),
            ),
          ),

          Row(
            children: [
              Expanded(
                child: MuseCueSectionHeader(
                  '最近 AI 调用记录 (${state.recentCalls.length})',
                ),
              ),
              if (state.recentCalls.isNotEmpty)
                TextButton(
                  onPressed: () =>
                      ref.read(mcpServerProvider.notifier).clearLogs(),
                  child: const Text('清空'),
                ),
            ],
          ),
          MuseCueCard(
            child: state.recentCalls.isEmpty
                ? Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(
                      '暂无调用记录。连接 AI 客户端后即可在此实时查看。',
                      style: TextStyle(color: MuseCueColors.textSecondary),
                    ),
                  )
                : Column(
                    children: [
                      for (var i = 0; i < state.recentCalls.length; i++) ...[
                        if (i > 0) const MuseCueCardDivider(),
                        ListTile(
                          dense: true,
                          leading: Icon(
                            state.recentCalls[i].ok
                                ? Icons.check_circle_rounded
                                : Icons.error_rounded,
                            size: 18,
                            color: state.recentCalls[i].ok
                                ? MuseCueColors.success
                                : MuseCueColors.danger,
                          ),
                          title: Text(
                            state.recentCalls[i].toolName,
                            style: const TextStyle(
                              fontFamily: 'monospace',
                              fontSize: 13,
                              color: Colors.white,
                            ),
                          ),
                          subtitle: Text(
                            state.recentCalls[i].error ??
                                state.recentCalls[i].args.toString(),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 11.5),
                          ),
                        ),
                      ],
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}
