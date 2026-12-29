import 'dart:async';
import 'dart:io';
import 'dart:isolate';

import 'package:archive/archive.dart';

import '../models/asr_model_info.dart';

/// Pure-Dart resilient model downloader with ordered multi-mirror fallback,
/// stream stall timeout, magic-byte validation, Zip/Tar-Slip protection,
/// atomic staging replacement, and Isolate extraction.
class ModelDownloadService {
  static const int _minArchiveBytes = 64 * 1024;
  static const Duration _connectTimeout = Duration(seconds: 10);
  static const Duration _chunkTimeout = Duration(seconds: 20);

  /// Probes the real remote archive size via HTTP HEAD across mirror sources.
  /// Returns `null` if no mirror responds with a valid Content-Length.
  Future<int?> probeArchiveSizeBytes(AsrModelInfo model) async {
    for (final source in model.effectiveSources) {
      final client = HttpClient()..connectionTimeout = const Duration(seconds: 5);
      try {
        final req = await client
            .headUrl(Uri.parse(source.url))
            .timeout(const Duration(seconds: 5));
        final res = await req.close().timeout(const Duration(seconds: 5));
        if (res.statusCode == 200) {
          final contentType =
              res.headers.contentType?.mimeType.toLowerCase() ?? '';
          final length = res.contentLength;
          if (!contentType.contains('text/html') && length > _minArchiveBytes) {
            return length;
          }
        }
      } catch (_) {
        // Try next mirror silently.
      } finally {
        client.close(force: true);
      }
    }
    return null;
  }

  Future<void> downloadAndExtractWithFallback(
    AsrModelInfo model, {
    required Directory targetDir,
    required Directory tempRootDir,
    required void Function(double progress, String statusText) onProgress,
    List<ModelMirrorSource>? overrideSources,
  }) async {
    final sources = overrideSources ?? model.effectiveSources;
    if (sources.isEmpty) {
      throw StateError('该模型未配置任何可用下载源，请使用本地压缩包导入。');
    }

    if (!await tempRootDir.exists()) {
      await tempRootDir.create(recursive: true);
    }
    final tempFile = File('${tempRootDir.path}/${model.id}.download.tmp');
    final errors = <String>[];

    for (var i = 0; i < sources.length; i++) {
      final source = sources[i];
      if (await tempFile.exists()) {
        await tempFile.delete();
      }

      final client = HttpClient()..connectionTimeout = _connectTimeout;
      try {
        onProgress(
          0.02,
          '正在连接「${source.name}」(${i + 1}/${sources.length})...',
        );
        final request = await client
            .getUrl(Uri.parse(source.url))
            .timeout(_connectTimeout);
        final response = await request.close().timeout(
              const Duration(seconds: 15),
            );

        if (response.statusCode != 200) {
          throw HttpException('HTTP ${response.statusCode}');
        }

        final contentType =
            response.headers.contentType?.mimeType.toLowerCase() ?? '';
        if (contentType.contains('text/html')) {
          throw const FormatException('镜像返回了网页而非模型文件');
        }

        final totalBytes = response.contentLength;
        var receivedBytes = 0;
        final sink = tempFile.openWrite();

        try {
          final iterator = StreamIterator<List<int>>(response);
          try {
            while (await iterator.moveNext().timeout(_chunkTimeout)) {
              final chunk = iterator.current;
              sink.add(chunk);
              receivedBytes += chunk.length;
              if (totalBytes > 0) {
                final ratio = (receivedBytes / totalBytes).clamp(0.0, 1.0);
                final mbDone =
                    (receivedBytes / (1024 * 1024)).toStringAsFixed(1);
                final mbTotal = (totalBytes / (1024 * 1024)).toStringAsFixed(1);
                onProgress(
                  ratio * 0.85,
                  '${source.name} · $mbDone / $mbTotal MB',
                );
              } else {
                final mbDone =
                    (receivedBytes / (1024 * 1024)).toStringAsFixed(1);
                onProgress(0.4, '${source.name} · $mbDone MB');
              }
            }
          } finally {
            await iterator.cancel();
          }
          await sink.flush();
        } finally {
          await sink.close();
        }

        if (receivedBytes < _minArchiveBytes) {
          throw FormatException('下载文件过小（$receivedBytes B），可能已损坏或被拦截');
        }

        if (!await _hasValidMagicBytes(tempFile, isTarBz2: true)) {
          throw const FormatException('下载文件格式校验失败（不是有效的 tar.bz2 归档）');
        }

        onProgress(0.90, '正在解压模型文件...');
        await extractArchiveToDir(
          tempFile.path,
          targetDir.path,
          isTarBz2: true,
        );

        // Clean up the downloaded archive immediately after successful extract.
        if (await tempFile.exists()) {
          await tempFile.delete();
        }

        onProgress(1.0, '安装完成');
        return;
      } catch (e) {
        errors.add('${source.name}: $e');
        if (await tempFile.exists()) {
          await tempFile.delete();
        }
        if (i + 1 < sources.length) {
          onProgress(
            0.01,
            '「${source.name}」不可用，正在切换「${sources[i + 1].name}」...',
          );
        }
      } finally {
        client.close(force: true);
      }
    }

    throw StateError(
      '所有下载源均失败，可尝试使用「本地导入模型包」：\n${errors.join('\n')}',
    );
  }

  Future<bool> _hasValidMagicBytes(
    File file, {
    required bool isTarBz2,
  }) async {
    final raf = await file.open();
    try {
      final header = await raf.read(3);
      if (isTarBz2) {
        // BZip2 magic bytes: 'B', 'Z', 'h'
        return header.length >= 3 &&
            header[0] == 0x42 &&
            header[1] == 0x5A &&
            header[2] == 0x68;
      } else {
        // Zip magic bytes: 'P', 'K'
        return header.length >= 2 && header[0] == 0x50 && header[1] == 0x4B;
      }
    } finally {
      await raf.close();
    }
  }

  Future<void> extractArchiveToDir(
    String archivePath,
    String destDirPath, {
    required bool isTarBz2,
  }) async {
    await Isolate.run(
      () => _extractAtomicallySync(
        archivePath: archivePath,
        destDirPath: destDirPath,
        isTarBz2: isTarBz2,
      ),
    );
  }
}

void _extractAtomicallySync({
  required String archivePath,
  required String destDirPath,
  required bool isTarBz2,
}) {
  final destDir = Directory(destDirPath);
  final stagingDir = Directory('$destDirPath.staging');
  final backupDir = Directory('$destDirPath.bak');

  if (stagingDir.existsSync()) {
    stagingDir.deleteSync(recursive: true);
  }
  stagingDir.createSync(recursive: true);

  final stagingRoot = _normalizePath(stagingDir.absolute.path);

  try {
    final bytes = File(archivePath).readAsBytesSync();
    if (isTarBz2) {
      if (bytes.length < 3 ||
          bytes[0] != 0x42 ||
          bytes[1] != 0x5A ||
          bytes[2] != 0x68) {
        throw const FormatException('无效的 tar.bz2 文件头');
      }
    } else {
      if (bytes.length < 2 || bytes[0] != 0x50 || bytes[1] != 0x4B) {
        throw const FormatException('无效的 zip 文件头');
      }
    }

    final Archive archive;
    if (isTarBz2) {
      final tarBytes = BZip2Decoder().decodeBytes(bytes);
      archive = TarDecoder().decodeBytes(tarBytes);
    } else {
      archive = ZipDecoder().decodeBytes(bytes);
    }

    for (final file in archive) {
      final entryPath = file.name.replaceAll('\\', '/');
      if (entryPath.startsWith('/') ||
          RegExp(r'^[A-Za-z]:/').hasMatch(entryPath)) {
        throw FormatException('压缩包包含非法绝对路径：${file.name}');
      }
      final resolved = _normalizePath('$stagingRoot/$entryPath');
      if (resolved != stagingRoot && !resolved.startsWith('$stagingRoot/')) {
        throw FormatException('压缩包包含非法越界路径：${file.name}');
      }

      if (file.isFile) {
        final outFile = File(resolved);
        outFile.parent.createSync(recursive: true);
        outFile.writeAsBytesSync(file.content as List<int>);
      } else {
        Directory(resolved).createSync(recursive: true);
      }
    }

    // Atomic swap: move old -> backup, staging -> dest, delete backup.
    if (backupDir.existsSync()) {
      backupDir.deleteSync(recursive: true);
    }
    final hadExisting = destDir.existsSync();
    if (hadExisting) {
      destDir.renameSync(backupDir.path);
    }
    try {
      stagingDir.renameSync(destDir.path);
    } catch (_) {
      if (hadExisting && backupDir.existsSync() && !destDir.existsSync()) {
        backupDir.renameSync(destDir.path);
      }
      rethrow;
    }
    if (backupDir.existsSync()) {
      backupDir.deleteSync(recursive: true);
    }
  } catch (_) {
    if (stagingDir.existsSync()) {
      stagingDir.deleteSync(recursive: true);
    }
    rethrow;
  }
}

/// Normalizes `.` and `..` segments cleanly on both POSIX and Windows paths.
String _normalizePath(String path) {
  final unified = path.replaceAll('\\', '/');
  final isAbsolutePosix = unified.startsWith('/');
  final parts = unified.split('/');
  final stack = <String>[];
  for (final part in parts) {
    if (part.isEmpty || part == '.') continue;
    if (part == '..') {
      if (stack.isNotEmpty && stack.last != '..') {
        stack.removeLast();
      } else if (!isAbsolutePosix) {
        stack.add('..');
      }
    } else {
      stack.add(part);
    }
  }
  final joined = stack.join('/');
  return isAbsolutePosix ? '/$joined' : joined;
}
