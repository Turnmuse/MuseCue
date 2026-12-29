import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:musecue_core/musecue_core.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:musecue/features/voice_follow/engine/sherpa_onnx_engine.dart';

const _kSelectedModelIdKey = 'voice_follow_selected_model_id';
const _kCustomModelsKey = 'voice_follow_custom_models_json';

class ModelManagerService {
  final ModelDownloadService _downloader = ModelDownloadService();

  Future<Directory> getModelsRootDir() async {
    final appDir = await getApplicationSupportDirectory();
    final dir = Directory('${appDir.path}/asr_models');
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  Future<Directory> getModelDir(String modelId) async {
    final root = await getModelsRootDir();
    return Directory('${root.path}/$modelId');
  }

  Future<int?> probeRemoteSizeBytes(AsrModelInfo model) =>
      _downloader.probeArchiveSizeBytes(model);

  Future<List<AsrModelInfo>> loadCustomModels() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_kCustomModelsKey);
    if (raw == null || raw.isEmpty) return [];
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      return list
          .map((e) => AsrModelInfo.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> _saveCustomModels(List<AsrModelInfo> customModels) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _kCustomModelsKey,
      jsonEncode(customModels.map((m) => m.toJson()).toList()),
    );
  }

  Future<String?> getSelectedModelId() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_kSelectedModelIdKey);
  }

  Future<void> setSelectedModelId(String? modelId) async {
    final prefs = await SharedPreferences.getInstance();
    if (modelId == null) {
      await prefs.remove(_kSelectedModelIdKey);
    } else {
      await prefs.setString(_kSelectedModelIdKey, modelId);
    }
  }

  Future<bool> isModelInstalled(String modelId) async {
    final dir = await getModelDir(modelId);
    final files = await SherpaModelFiles.discover(dir);
    return files != null;
  }

  Future<Set<String>> getInstalledModelIds(List<AsrModelInfo> allModels) async {
    final installed = <String>{};
    for (final m in allModels) {
      if (await isModelInstalled(m.id)) {
        installed.add(m.id);
      }
    }
    return installed;
  }

  /// Download and extract a built-in `.tar.bz2` model with ordered multi-mirror
  /// China-friendly fallback via pure-Dart [ModelDownloadService].
  Future<void> downloadAndInstallModel(
    AsrModelInfo model, {
    required void Function(double progress, String statusText) onProgress,
  }) async {
    final targetDir = await getModelDir(model.id);
    final rootDir = await getModelsRootDir();

    await _downloader.downloadAndExtractWithFallback(
      model,
      targetDir: targetDir,
      tempRootDir: rootDir,
      onProgress: onProgress,
    );

    final verified = await SherpaModelFiles.discover(targetDir);
    if (verified == null) {
      if (await targetDir.exists()) {
        await targetDir.delete(recursive: true);
      }
      throw StateError('解压后未找到有效的 ONNX 模型文件');
    }
  }

  /// Import a local `.tar.bz2` or `.zip` archive as a custom offline ASR model.
  Future<AsrModelInfo> importFromArchiveFile(
    String archivePath, {
    required void Function(double progress, String statusText) onProgress,
  }) async {
    final file = File(archivePath);
    if (!await file.exists()) {
      throw StateError('所选文件不存在');
    }

    final fileName = file.uri.pathSegments.last;
    final lower = fileName.toLowerCase();
    final isTarBz2 = lower.endsWith('.tar.bz2') || lower.endsWith('.tbz2');
    final isZip = lower.endsWith('.zip');
    if (!isTarBz2 && !isZip) {
      throw StateError('仅支持 .tar.bz2 或 .zip 格式的 sherpa-onnx 模型包');
    }

    final baseName = fileName
        .replaceAll(RegExp(r'\.(tar\.bz2|tbz2|zip)$', caseSensitive: false), '')
        .trim();
    final safeId =
        'custom_${DateTime.now().millisecondsSinceEpoch}_${baseName.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_')}';
    final targetDir = await getModelDir(safeId);

    onProgress(0.3, '正在解压本地模型包...');
    await _downloader.extractArchiveToDir(
      archivePath,
      targetDir.path,
      isTarBz2: isTarBz2,
    );

    onProgress(0.85, '正在校验模型文件...');
    final verified = await SherpaModelFiles.discover(targetDir);
    if (verified == null) {
      if (await targetDir.exists()) {
        await targetDir.delete(recursive: true);
      }
      throw StateError(
        '压缩包中缺少必要文件（需包含 encoder*.onnx、decoder*.onnx、joiner*.onnx 和 tokens.txt，或 Paraformer 模型文件）',
      );
    }

    final sizeBytes = await file.length();
    final sizeMB = (sizeBytes / (1024 * 1024)).round();

    final info = AsrModelInfo(
      id: safeId,
      name: baseName.isNotEmpty ? baseName : '本地导入模型',
      language: '本地导入',
      approxSizeMB: sizeMB > 0 ? sizeMB : 1,
      recommendedMinRamGB: 4,
      tier: AsrModelTier.balanced,
      architecture: verified.isParaformer
          ? AsrModelArchitecture.paraformer
          : AsrModelArchitecture.transducer,
      description: '从本地压缩包导入的离线 sherpa-onnx 流式模型',
      isCustomImported: true,
    );

    final existing = await loadCustomModels();
    await _saveCustomModels([...existing, info]);
    onProgress(1.0, '导入成功');
    return info;
  }

  /// Import multiple locally selected files (encoder/decoder/joiner .onnx + tokens.txt).
  Future<AsrModelInfo> importFromFiles(List<String> filePaths) async {
    final files = filePaths.map((p) => File(p)).toList();

    File? pickOnnx(String prefix) {
      final matches = files.where((f) {
        final name = f.uri.pathSegments.last.toLowerCase();
        return name.startsWith(prefix) && name.endsWith('.onnx');
      }).toList();
      if (matches.isEmpty) return null;
      matches.sort((a, b) {
        final aInt8 = a.path.toLowerCase().contains('int8') ? 0 : 1;
        final bInt8 = b.path.toLowerCase().contains('int8') ? 0 : 1;
        return aInt8.compareTo(bInt8);
      });
      return matches.first;
    }

    final encoder = pickOnnx('encoder');
    final decoder = pickOnnx('decoder');
    final joiner = pickOnnx('joiner');
    final tokensMatches = files.where(
      (f) => f.uri.pathSegments.last.toLowerCase() == 'tokens.txt',
    );
    final tokens = tokensMatches.isNotEmpty ? tokensMatches.first : null;

    if (encoder == null || decoder == null || tokens == null) {
      throw StateError(
        '所选文件不完整，请同时选中 encoder*.onnx、decoder*.onnx、joiner*.onnx 和 tokens.txt',
      );
    }

    final isParaformer = joiner == null;
    final safeId = isParaformer
        ? 'custom_paraformer_${DateTime.now().millisecondsSinceEpoch}'
        : 'custom_${DateTime.now().millisecondsSinceEpoch}';
    final targetDir = await getModelDir(safeId);
    await targetDir.create(recursive: true);

    int totalBytes = 0;
    for (final srcFile in [encoder, decoder, ?joiner, tokens]) {
      final name = srcFile.uri.pathSegments.last;
      await srcFile.copy('${targetDir.path}/$name');
      totalBytes += await srcFile.length();
    }

    final info = AsrModelInfo(
      id: safeId,
      name: '本地导入模型 (${DateTime.now().month}/${DateTime.now().day})',
      language: '本地导入',
      approxSizeMB: (totalBytes / (1024 * 1024)).round().clamp(1, 9999),
      recommendedMinRamGB: 4,
      tier: AsrModelTier.balanced,
      architecture: isParaformer
          ? AsrModelArchitecture.paraformer
          : AsrModelArchitecture.transducer,
      description: '从本地文件导入的离线 sherpa-onnx 流式模型',
      isCustomImported: true,
    );

    final existing = await loadCustomModels();
    await _saveCustomModels([...existing, info]);
    return info;
  }

  Future<void> deleteModel(String modelId) async {
    final dir = await getModelDir(modelId);
    if (await dir.exists()) {
      await dir.delete(recursive: true);
    }

    final custom = await loadCustomModels();
    final updatedCustom = custom.where((m) => m.id != modelId).toList();
    if (updatedCustom.length != custom.length) {
      await _saveCustomModels(updatedCustom);
    }

    final selected = await getSelectedModelId();
    if (selected == modelId) {
      await setSelectedModelId(null);
    }
  }
}
