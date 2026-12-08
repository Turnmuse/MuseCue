import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tiefprompt/providers/prompter_config.dart';
import 'package:tiefprompt/providers/voice_activation_provider.dart';

class AudioLevelDisplay extends ConsumerWidget {
  final PrompterConfiguration config;

  const AudioLevelDisplay({super.key, required this.config});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final audioLevel = ref.watch(voiceActivationProvider.future);

    return FutureBuilder(
      future: audioLevel,
      builder: (context, audioLevelSnapshot) {
        if (!audioLevelSnapshot.hasData) {
          return const SizedBox.shrink();
        }

        final db = audioLevelSnapshot.data ?? -60.0;
        final isTriggered = db >= config.voiceActivationThreshold;
        const barWidth = 68.0;
        final fillWidth = _getWidthFromAudioLevel(db, barWidth);
        final thresholdX = _getWidthFromAudioLevel(
          config.voiceActivationThreshold,
          barWidth,
        );

        final activeColor = isTriggered
            ? const Color(0xFF34D399)
            : const Color(0xFF60A5FA);

        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            color: const Color(0xFF0E121D).withAlpha(215),
            border: Border.all(
              color: isTriggered
                  ? const Color(0xFF34D399).withAlpha(170)
                  : Colors.white.withAlpha(32),
              width: 1,
            ),
            boxShadow: [
              BoxShadow(
                color: activeColor.withAlpha(isTriggered ? 75 : 30),
                blurRadius: 14,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                isTriggered ? Icons.mic_rounded : Icons.mic_none_rounded,
                size: 15,
                color: activeColor,
              ),
              const SizedBox(width: 7),
              SizedBox(
                width: barWidth,
                height: 8,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Container(
                      width: barWidth,
                      height: 8,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(6),
                        color: Colors.white.withAlpha(24),
                      ),
                    ),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 80),
                        width: fillWidth,
                        height: 8,
                        decoration: const BoxDecoration(
                          gradient: LinearGradient(
                            colors: [
                              Color(0xFF38BDF8),
                              Color(0xFF34D399),
                              Color(0xFFF59E0B),
                            ],
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      left: thresholdX.clamp(0.0, barWidth - 2),
                      top: -2,
                      bottom: -2,
                      child: Container(
                        width: 2,
                        decoration: BoxDecoration(
                          color: Colors.white.withAlpha(220),
                          borderRadius: BorderRadius.circular(1),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              SizedBox(
                width: 44,
                child: Text(
                  "${db.round()} dB",
                  textAlign: TextAlign.right,
                  style: TextStyle(
                    color: Colors.white.withAlpha(225),
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  double _getWidthFromAudioLevel(double? audioLevel, double maxWidth) {
    final normalized = (((audioLevel ?? -60) + 60) / 60).clamp(0.0, 1.0);
    return math.max(0.0, normalized * maxWidth);
  }
}
