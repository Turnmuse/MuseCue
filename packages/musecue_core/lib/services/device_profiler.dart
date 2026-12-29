import 'dart:io';

import '../models/asr_model_info.dart';

class DevicePerformanceProfile {
  final int cpuCores;
  final double totalRamGB;
  final AsrModelTier recommendedTier;
  final String recommendedModelId;
  final String summaryLabel;

  const DevicePerformanceProfile({
    required this.cpuCores,
    required this.totalRamGB,
    required this.recommendedTier,
    required this.recommendedModelId,
    required this.summaryLabel,
  });
}

/// Pure-Dart device profiler that inspects CPU cores and physical RAM on
/// Android, Linux, macOS, and Windows to recommend the best offline ASR model.
class DeviceProfiler {
  static Future<DevicePerformanceProfile> profile() async {
    final cores = Platform.numberOfProcessors;
    final ramGB = await _readTotalRamGB();
    final isDesktop =
        Platform.isMacOS || Platform.isWindows || Platform.isLinux;

    late final AsrModelTier tier;
    late final String summary;

    if (isDesktop) {
      if (ramGB >= 8.0 && cores >= 4) {
        tier = AsrModelTier.desktopPro;
        summary = '桌面高性能（${ramGB.toStringAsFixed(1)} GB 内存 · $cores 核）';
      } else {
        tier = AsrModelTier.highAccuracy;
        summary = '桌面标准档（${ramGB.toStringAsFixed(1)} GB 内存 · $cores 核）';
      }
    } else {
      // Preserve mobile thresholds: Redmi K30 5G (~5.56 GB usable / 6 GB RAM)
      // stays on lightweight (22 MB) by default.
      if (ramGB >= 9.5 && cores >= 8) {
        tier = AsrModelTier.highAccuracy;
        summary = '旗舰性能（${ramGB.toStringAsFixed(1)} GB 内存 · $cores 核）';
      } else if (ramGB >= 6.8 && cores >= 6) {
        tier = AsrModelTier.balanced;
        summary = '中高端性能（${ramGB.toStringAsFixed(1)} GB 内存 · $cores 核）';
      } else {
        tier = AsrModelTier.lightweight;
        summary = '均衡/省电档（${ramGB.toStringAsFixed(1)} GB 内存 · $cores 核）';
      }
    }

    final recommended = kBuiltInAsrModels.firstWhere(
      (m) => m.tier == tier,
      orElse: () => kBuiltInAsrModels.first,
    );

    return DevicePerformanceProfile(
      cpuCores: cores,
      totalRamGB: ramGB,
      recommendedTier: tier,
      recommendedModelId: recommended.id,
      summaryLabel: summary,
    );
  }

  static Future<double> _readTotalRamGB() async {
    try {
      if (Platform.isAndroid || Platform.isLinux) {
        final meminfo = File('/proc/meminfo');
        if (await meminfo.exists()) {
          final lines = await meminfo.readAsLines();
          for (final line in lines) {
            if (line.startsWith('MemTotal:')) {
              final match = RegExp(r'(\d+)').firstMatch(line);
              if (match != null) {
                final kb = int.parse(match.group(1)!);
                return kb / (1024 * 1024);
              }
            }
          }
        }
      } else if (Platform.isMacOS) {
        final result = await Process.run('sysctl', ['-n', 'hw.memsize']);
        if (result.exitCode == 0) {
          final bytes = int.tryParse(result.stdout.toString().trim());
          if (bytes != null && bytes > 0) {
            return bytes / (1024 * 1024 * 1024);
          }
        }
      } else if (Platform.isWindows) {
        final result = await Process.run('powershell', [
          '-NoProfile',
          '-Command',
          '(Get-CimInstance Win32_ComputerSystem).TotalPhysicalMemory',
        ]);
        if (result.exitCode == 0) {
          final bytes = int.tryParse(result.stdout.toString().trim());
          if (bytes != null && bytes > 0) {
            return bytes / (1024 * 1024 * 1024);
          }
        }
      }
    } catch (_) {
      // Fall back to safe conservative estimate.
    }
    return Platform.isMacOS || Platform.isWindows ? 8.0 : 6.0;
  }
}
