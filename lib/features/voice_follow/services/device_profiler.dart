import 'dart:io';

import 'package:tiefprompt/features/voice_follow/models/asr_model_info.dart';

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

/// Inspects device CPU cores and RAM to recommend the most suitable offline ASR model.
class DeviceProfiler {
  static Future<DevicePerformanceProfile> profile() async {
    final cores = Platform.numberOfProcessors;
    final ramGB = await _readTotalRamGB();

    // Redmi K30 5G reports ~5.56 GB usable RAM (6 GB physical) -> lightweight (22 MB)
    // is the safest, snappiest default recommendation; 7.2+ GB -> balanced; 10+ GB -> highAccuracy.
    late final AsrModelTier tier;
    late final String summary;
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
      }
    } catch (_) {
      // Fall back to safe conservative estimate.
    }
    return 6.0;
  }
}
