import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:musecue/features/voice_follow/models/asr_model_info.dart';
import 'package:musecue/features/voice_follow/providers/voice_follow_provider.dart';
import 'package:musecue/ui/theme/musecue_design.dart';

class ModelManagerScreen extends ConsumerStatefulWidget {
  const ModelManagerScreen({super.key});

  @override
  ConsumerState<ModelManagerScreen> createState() => _ModelManagerScreenState();
}

class _ModelManagerScreenState extends ConsumerState<ModelManagerScreen> {
  String? _dropdownSelectedId;

  @override
  void initState() {
    super.initState();
    Future.microtask(() => ref.read(modelManagerProvider.notifier).refresh());
  }

  Future<void> _importArchive() async {
    final result = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: ['bz2', 'tbz2', 'zip'],
    );
    if (result?.path != null) {
      await ref.read(modelManagerProvider.notifier).importArchive(result!.path!);
    }
  }

  Future<void> _importModelFiles() async {
    final files = await FilePicker.pickFiles();
    final paths = files.map((f) => f.path).whereType<String>().toList();
    if (paths.isNotEmpty) {
      await ref.read(modelManagerProvider.notifier).importFiles(paths);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(modelManagerProvider);
    final profile = state.deviceProfile;
    final recommendedId = profile?.recommendedModelId;
    final currentPickId =
        _dropdownSelectedId ??
        state.selectedModelId ??
        recommendedId ??
        kBuiltInAsrModels.first.id;

    final pickedModel = state.allModels.firstWhere(
      (m) => m.id == currentPickId,
      orElse: () => state.allModels.first,
    );
    final isPickedInstalled = state.installedIds.contains(pickedModel.id);
    final isBusy = state.activeDownloadModelId != null;

    return MuseCuePageScaffold(
      title: '离线语音模型管理',
      body: state.isLoading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
              children: [
                // 1. Device Performance Recommendation Card
                if (profile != null)
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(20),
                      gradient: const LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [Color(0xFF171C2E), Color(0xFF10131F)],
                      ),
                      border: Border.all(
                        color: const Color(0xFF6366F1).withAlpha(90),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(
                              Icons.memory_rounded,
                              color: Color(0xFF818CF8),
                              size: 20,
                            ),
                            const SizedBox(width: 8),
                            const Text(
                              '本机性能评估与自动推荐',
                              style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w700,
                                fontSize: 15,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          profile.summaryLabel,
                          style: TextStyle(
                            color: Colors.white.withAlpha(200),
                            fontSize: 13,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '推荐模型：${kBuiltInAsrModels.firstWhere((m) => m.id == profile.recommendedModelId, orElse: () => kBuiltInAsrModels.first).name}',
                          style: const TextStyle(
                            color: Color(0xFF34D399),
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                const SizedBox(height: 16),

                // 2. Quick Dropdown Selector + Download / Activate
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(20),
                    color: const Color(0xFF131622),
                    border: Border.all(color: Colors.white.withAlpha(22)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        '选择在线模型下载或切换',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w600,
                          fontSize: 15,
                        ),
                      ),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<String>(
                        isExpanded: true,
                        initialValue: pickedModel.id,
                        icon: Icon(
                          Icons.keyboard_arrow_down_rounded,
                          size: 20,
                          color: Colors.white.withAlpha(180),
                        ),
                        dropdownColor: const Color(0xFF181C2B),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 13.5,
                        ),
                        decoration: InputDecoration(
                          filled: true,
                          fillColor: const Color(0xFF0E111B),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: BorderSide(
                              color: Colors.white.withAlpha(28),
                            ),
                          ),
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                        ),
                        items: state.allModels.map((m) {
                          final isRec = m.id == recommendedId;
                          final isInst = state.installedIds.contains(m.id);
                          final suffix = [
                            if (isRec) '推荐',
                            if (m.desktopRecommended) '桌面优先',
                            if (isInst) '已下载',
                            '~${state.displaySizeMB(m)}MB',
                          ].join(' · ');
                          return DropdownMenuItem(
                            value: m.id,
                            child: Text(
                              '${m.name} ($suffix)',
                              overflow: TextOverflow.ellipsis,
                            ),
                          );
                        }).toList(),
                        onChanged: isBusy
                            ? null
                            : (val) {
                                if (val != null) {
                                  setState(() => _dropdownSelectedId = val);
                                }
                              },
                      ),
                      const SizedBox(height: 10),
                      Text(
                        pickedModel.description,
                        style: TextStyle(
                          color: Colors.white.withAlpha(165),
                          fontSize: 12.5,
                          height: 1.45,
                        ),
                      ),
                      const SizedBox(height: 14),
                      if (isBusy) ...[
                        LinearProgressIndicator(
                          value: state.downloadProgress > 0
                              ? state.downloadProgress
                              : null,
                          backgroundColor: Colors.white.withAlpha(20),
                          color: const Color(0xFF6366F1),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          '${state.statusMessage}（支持后台下载，切换页面或返回首页不会中断）',
                          style: const TextStyle(
                            color: Color(0xFF60A5FA),
                            fontSize: 12.5,
                          ),
                        ),
                      ] else
                        Row(
                          children: [
                            Expanded(
                              child: ElevatedButton.icon(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: isPickedInstalled
                                      ? MuseCueColors.success
                                      : MuseCueColors.accentIndigo,
                                  foregroundColor: Colors.white,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 12,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                ),
                                onPressed: () {
                                  if (isPickedInstalled) {
                                    ref
                                        .read(modelManagerProvider.notifier)
                                        .selectModel(pickedModel.id);
                                  } else {
                                    ref
                                        .read(modelManagerProvider.notifier)
                                        .startDownloadInBackground(pickedModel);
                                  }
                                },
                                icon: Icon(
                                  isPickedInstalled
                                      ? Icons.check_circle_rounded
                                      : Icons.download_rounded,
                                  size: 18,
                                ),
                                label: MuseCueButtonLabel(
                                  isPickedInstalled
                                      ? (state.selectedModelId == pickedModel.id
                                            ? '当前已启用'
                                            : '切换到此模型')
                                      : '下载并安装 (~${state.displaySizeMB(pickedModel)} MB)',
                                ),
                              ),
                            ),
                          ],
                        ),
                    ],
                  ),
                ),

                if (state.errorMessage != null) ...[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(14),
                      color: const Color(0xFFEF4444).withAlpha(35),
                      border: Border.all(
                        color: const Color(0xFFEF4444).withAlpha(120),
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
                ],

                const SizedBox(height: 16),

                // 3. Local Import Card
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(20),
                    color: const Color(0xFF131622),
                    border: Border.all(color: Colors.white.withAlpha(22)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        '从本地导入离线模型',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w600,
                          fontSize: 15,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '支持 sherpa-onnx 流式模型压缩包（.tar.bz2 / .zip）或已解压的模型目录（包含 encoder/decoder/joiner.onnx 与 tokens.txt）。',
                        style: TextStyle(
                          color: Colors.white.withAlpha(150),
                          fontSize: 12.5,
                          height: 1.4,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 11,
                                ),
                                side: BorderSide(
                                  color: Colors.white.withAlpha(42),
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                              onPressed: isBusy ? null : _importArchive,
                              icon: const Icon(
                                Icons.folder_zip_rounded,
                                size: 17,
                              ),
                              label: const MuseCueButtonLabel('导入压缩包'),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 11,
                                ),
                                side: BorderSide(
                                  color: Colors.white.withAlpha(42),
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                              onPressed: isBusy ? null : _importModelFiles,
                              icon: const Icon(
                                Icons.file_open_rounded,
                                size: 17,
                              ),
                              label: const MuseCueButtonLabel('选择模型文件'),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 20),

                // 4. Installed Models List
                Text(
                  '已安装模型 (${state.installedIds.length})',
                  style: TextStyle(
                    color: Colors.white.withAlpha(180),
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 10),
                if (state.installedIds.isEmpty)
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(16),
                      color: const Color(0xFF131622),
                      border: Border.all(color: Colors.white.withAlpha(16)),
                    ),
                    child: Text(
                      '暂未安装离线模型。请在上方选择推荐模型下载，或从本地导入。',
                      style: TextStyle(
                        color: Colors.white.withAlpha(130),
                        fontSize: 13,
                      ),
                    ),
                  )
                else
                  ...state.allModels
                      .where((m) => state.installedIds.contains(m.id))
                      .map((m) {
                        final isSelected = state.selectedModelId == m.id;
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Material(
                            color: const Color(0xFF131622),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                              side: BorderSide(
                                color: isSelected
                                    ? const Color(0xFF34D399).withAlpha(150)
                                    : Colors.white.withAlpha(20),
                              ),
                            ),
                            clipBehavior: Clip.antiAlias,
                            child: ListTile(
                            onTap: () => ref
                                .read(modelManagerProvider.notifier)
                                .selectModel(m.id),
                            leading: Icon(
                              isSelected
                                  ? Icons.check_circle_rounded
                                  : Icons.radio_button_unchecked_rounded,
                              color: isSelected
                                  ? const Color(0xFF34D399)
                                  : Colors.white.withAlpha(110),
                            ),
                            title: Text(
                              m.name,
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w600,
                                fontSize: 14,
                              ),
                            ),
                            subtitle: Text(
                              '${m.language} · ~${state.displaySizeMB(m)} MB${isSelected ? ' · 使用中' : ''}',
                              style: TextStyle(
                                color: Colors.white.withAlpha(140),
                                fontSize: 12,
                              ),
                            ),
                            trailing: IconButton(
                              icon: const Icon(
                                Icons.delete_outline_rounded,
                                color: Color(0xFFF87171),
                                size: 20,
                              ),
                              onPressed: isBusy
                                  ? null
                                  : () => ref
                                        .read(modelManagerProvider.notifier)
                                        .deleteModel(m.id),
                            ),
                          ),
                          ),
                        );
                      }),
              ],
            ),
    );
  }
}
