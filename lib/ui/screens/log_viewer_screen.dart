import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:musecue/core/app_diagnostics.dart';
import 'package:musecue/providers/talker_provider.dart';
import 'package:talker_flutter/talker_flutter.dart';

class LogViewerScreen extends ConsumerWidget {
  const LogViewerScreen({super.key});

  @override
  Widget build(context, ref) {
    final talker = ref.read(talkerProvider);
    final logPath = AppDiagnostics.instance.logFilePath;

    return Stack(
      children: [
        TalkerScreen(talker: talker),
        if (logPath != null)
          Positioned(
            right: 16,
            bottom: 16,
            child: SafeArea(
              child: FloatingActionButton.extended(
                heroTag: 'copy_log_path',
                icon: const Icon(Icons.copy_rounded, size: 18),
                label: const Text('复制日志路径'),
                onPressed: () {
                  Clipboard.setData(ClipboardData(text: logPath));
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('已复制日志路径：$logPath'),
                      duration: const Duration(seconds: 2),
                    ),
                  );
                },
              ),
            ),
          ),
      ],
    );
  }
}
