import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tiefprompt/features/voice_follow/engine/sherpa_onnx_engine.dart';
import 'package:tiefprompt/features/voice_follow/models/asr_model_info.dart';

const _kSelectedModelIdKey = 'voice_follow_selected_model_id';
const _kCustomModelsKey = 'voice_follow_custom_models_json';

class ModelManagerService {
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

  /// Download and extract a built-in `.tar.bz2` model with progress callback [0.0..1.0].
  Future<void> downloadAndInstallModel(
    AsrModelInfo model, {
    required void Function(double progress, String statusText) onProgress,
  }) async {
    final targetDir = await getModelDir(model.id);
    final rootDir = await getModelsRootDir();
    final tempFile = File('${rootDir.path}/${model.id}.download.tmp');

    if (await tempFile.exists()) {
      await tempFile.delete();
    }

    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 20);

    try {
      onProgress(0.02, '正在连接下载服务器...');
      final request = await client.getUrl(Uri.parse(model.downloadUrl));
      final response = await request.close();

      if (response.statusCode != 200) {
        throw HttpException('下载失败 (HTTP ${response.statusCode})');
      }

      final totalBytes = response.contentLength;
      int receivedBytes = 0;
      final sink = tempFile.openWrite();

      await for (final chunk in response) {
        sink.add(chunk);
        receivedBytes += chunk.length;
        if (totalBytes > 0) {
          final ratio = (receivedBytes / totalBytes).clamp(0.0, 1.0);
          final mbDone = (receivedBytes / (1024 * 1024)).toStringAsFixed(1);
          final mbTotal = (totalBytes / (1024 * 1024)).toStringAsFixed(1);
          onProgress(ratio * 0.85, '下载中 $mbDone / $mbTotal MB');
        } else {
          final mbDone = (receivedBytes / (1024 * 1024)).toStringAsFixed(1);
          onProgress(0.4, '下载中 $mbDone MB');
        }
      }
      await sink.flush();
      await sink.close();

      onProgress(0.90, '正在解压模型文件...');
      await _extractArchiveToDir(tempFile.path, targetDir.path, isTarBz2: true);

      final verified = await SherpaModelFiles.discover(targetDir);
      if (verified == null) {
        if (await targetDir.exists()) {
          await targetDir.delete(recursive: true);
        }
        throw StateError('解压后未找到有效的 ONNX 模型文件');
      }

      onProgress(1.0, '安装完成');
    } finally {
      client.close(force: true);
      if (await tempFile.exists()) {
        await tempFile.delete();
      }
    }
  }

  /// Import a local `.tar.bz2`, `.tar`, or `.zip` archive as a custom offline ASR model.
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
    await _extractArchiveToDir(archivePath, targetDir.path, isTarBz2: isTarBz2);

    onProgress(0.85, '正在校验模型文件...');
    final verified = await SherpaModelFiles.discover(targetDir);
    if (verified == null) {
      if (await targetDir.exists()) {
        await targetDir.delete(recursive: true);
      }
      throw StateError(
        '压缩包中缺少必要文件（需包含 encoder*.onnx、decoder*.onnx、joiner*.onnx 和 tokens.txt）',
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
      downloadUrl: '',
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

    if (encoder == null || decoder == null || joiner == null || tokens == null) {
      throw StateError(
        '所选文件不完整，请同时选中 encoder*.onnx、decoder*.onnx、joiner*.onnx 和 tokens.txt',
      );
    }

    final safeId = 'custom_${DateTime.now().millisecondsSinceEpoch}';
    final targetDir = await getModelDir(safeId);
    await targetDir.create(recursive: true);

    int totalBytes = 0;
    for (final srcFile in [encoder, decoder, joiner, tokens]) {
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
      downloadUrl: '',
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

  Future<void> _extractArchiveToDir(
    String archivePath,
    String destDirPath, {
    required bool isTarBz2,
  }) async {
    await compute(_extractInIsolate, (
      archivePath: archivePath,
      destDirPath: destDirPath,
      isTarBz2: isTarBz2,
    ));
  }
}

void _extractInIsolate(
  ({String archivePath, String destDirPath, bool isTarBz2}) args,
) {
  final destDir = Directory(args.destDirPath);
  if (destDir.existsSync()) {
    destDir.deleteSync(recursive: true);
  }
  destDir.createSync(recursive: true);

  final bytes = File(args.archivePath).readAsBytesSync();
  final Archive archive;
  if (args.isTarBz2) {
    final tarBytes = BZip2Decoder().decodeBytes(bytes);
    archive = TarDecoder().decodeBytes(tarBytes);
  } else {
    archive = ZipDecoder().decodeBytes(bytes);
  }

  for (final file in archive) {
    final outPath = '${destDir.path}/${file.name}';
    if (file.isFile) {
      final outFile = File(outPath);
      outFile.parent.createSync(recursive: true);
      outFile.writeAsBytesSync(file.content as List<int>);
    } else {
      Directory(outPath).createSync(recursive: true);
    }
  }
}
