import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:musecue/features/voice_follow/providers/voice_follow_provider.dart';
import 'package:musecue/features/voice_follow/ui/model_manager_screen.dart';

/// Compact dark-glass HUD pill shown on the opposite side of the live settings panel
/// when PrompterScrollMode.voiceFollow is active.
class VoiceFollowHud extends ConsumerWidget {
  const VoiceFollowHud({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(voiceFollowSessionProvider);

    final progressPrefix = session.totalSegments > 0
        ? '${session.activeSegmentIndex + 1}/${session.totalSegments} · '
        : '';

    final (dotColor, label) = switch (session.status) {
      VoiceFollowStatus.idle => (
        Colors.white.withAlpha(110),
        '$progressPrefix语音跟随待机',
      ),
      VoiceFollowStatus.loadingModel => (
        const Color(0xFF60A5FA),
        session.message ?? '加载模型中...',
      ),
      VoiceFollowStatus.listening => (
        session.message != null &&
                (session.message!.startsWith('⬆') ||
                    session.message!.startsWith('⬇'))
            ? const Color(0xFF38BDF8)
            : (session.matchedRecently
                  ? const Color(0xFF34D399)
                  : const Color(0xFF818CF8)),
        session.message != null &&
                (session.message!.startsWith('⬆') ||
                    session.message!.startsWith('⬇'))
            ? session.message!
            : (session.lastRecognizedText.isNotEmpty
                  ? '$progressPrefix${_tail(session.lastRecognizedText, 10)}'
                  : '$progressPrefix正在聆听...'),
      ),
      VoiceFollowStatus.noModelInstalled => (
        const Color(0xFFF59E0B),
        '未装模型 · 点此下载',
      ),
      VoiceFollowStatus.error => (
        const Color(0xFFF87171),
        session.message ?? '识别异常',
      ),
    };

    final tappable = session.status == VoiceFollowStatus.noModelInstalled;

    return GestureDetector(
      onTap: tappable
          ? () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const ModelManagerScreen()),
            )
          : null,
      child: Container(
        constraints: const BoxConstraints(maxWidth: 230),
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          color: const Color(0xFF0E121D).withAlpha(215),
          border: Border.all(color: dotColor.withAlpha(135), width: 1),
          boxShadow: [
            BoxShadow(
              color: dotColor.withAlpha(55),
              blurRadius: 14,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 7,
              height: 7,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: dotColor,
                boxShadow: [
                  BoxShadow(color: dotColor.withAlpha(170), blurRadius: 6),
                ],
              ),
            ),
            const SizedBox(width: 7),
            Icon(Icons.graphic_eq_rounded, size: 14, color: dotColor),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: Colors.white.withAlpha(235),
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _tail(String text, int maxLen) {
    final clean = text.trim();
    if (clean.length <= maxLen) return clean;
    return '…${clean.substring(clean.length - maxLen)}';
  }
}
