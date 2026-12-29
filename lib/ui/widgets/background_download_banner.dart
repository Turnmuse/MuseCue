import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:musecue/features/voice_follow/providers/voice_follow_provider.dart';
import 'package:musecue/features/voice_follow/ui/model_manager_screen.dart';
import 'package:musecue/ui/theme/musecue_design.dart';

/// Persistent global download indicator shown across Home/Settings while a
/// voice model is downloading in the background.
class BackgroundModelDownloadBanner extends ConsumerWidget {
  final EdgeInsetsGeometry margin;

  const BackgroundModelDownloadBanner({
    super.key,
    this.margin = const EdgeInsets.fromLTRB(16, 0, 16, 12),
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(modelManagerProvider);
    if (state.activeDownloadModelId == null) {
      return const SizedBox.shrink();
    }

    final activeName = state.activeDownloadModel?.name ?? '离线语音模型';

    return Padding(
      padding: margin,
      child: Material(
        color: MuseCueColors.cardElevated,
        borderRadius: BorderRadius.circular(10),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const ModelManagerScreen()),
          ),
          child: Container(
            padding: const EdgeInsets.fromLTRB(12, 9, 12, 9),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: MuseCueColors.accentIndigo.withAlpha(110),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.downloading_rounded,
                      size: 16,
                      color: MuseCueColors.accentSky,
                    ),
                    const SizedBox(width: 7),
                    Expanded(
                      child: Text(
                        '后台下载中 · $activeName',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    Text(
                      '${(state.downloadProgress * 100).round()}%',
                      style: const TextStyle(
                        color: MuseCueColors.accentSky,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    minHeight: 3.5,
                    value: state.downloadProgress > 0
                        ? state.downloadProgress
                        : null,
                    backgroundColor: Colors.white.withAlpha(22),
                    color: MuseCueColors.accentIndigo,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  state.statusMessage,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: MuseCueColors.textSecondary,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
