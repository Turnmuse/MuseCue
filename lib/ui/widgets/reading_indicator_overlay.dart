import 'package:material_ui/material_ui.dart';
import 'package:musecue/ui/theme/musecue_design.dart';

/// Refined dark-harmonious reading indicator overlay replacing the legacy
/// muddy gray bars. Dims the outer top/bottom bands slightly while highlighting
/// the active reading zone with subtle indigo hairline rules and side chevrons.
class ReadingIndicatorOverlay extends StatelessWidget {
  final double heightRatio;
  final bool isDarkBackground;

  const ReadingIndicatorOverlay({
    super.key,
    required this.heightRatio,
    this.isDarkBackground = true,
  });

  @override
  Widget build(BuildContext context) {
    final screenHeight = MediaQuery.of(context).size.height;
    final rawBandHeight = screenHeight * (heightRatio / 200);
    final maxBandHeight = ((screenHeight - 36.0) / 2).clamp(0.0, screenHeight);
    final bandHeight = rawBandHeight.clamp(0.0, maxBandHeight);

    final scrimColor = isDarkBackground
        ? const Color(0xFF04060C).withValues(alpha: 0.46)
        : Colors.black.withValues(alpha: 0.12);
    final focusTint = isDarkBackground
        ? MuseCueColors.accentIndigo.withValues(alpha: 0.065)
        : MuseCueColors.accentIndigo.withValues(alpha: 0.05);
    final lineColor = MuseCueColors.accentIndigo.withValues(
      alpha: isDarkBackground ? 0.65 : 0.45,
    );
    final chevronColor = MuseCueColors.accentSky.withValues(
      alpha: isDarkBackground ? 0.85 : 0.70,
    );

    return IgnorePointer(
      child: Column(
        children: [
          Container(height: bandHeight, color: scrimColor),
          _GuideHairline(color: lineColor),
          Expanded(
            child: Container(
              width: double.infinity,
              color: focusTint,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(left: 2),
                    child: Icon(
                      Icons.arrow_right_rounded,
                      size: 22,
                      color: chevronColor,
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(right: 2),
                    child: Icon(
                      Icons.arrow_left_rounded,
                      size: 22,
                      color: chevronColor,
                    ),
                  ),
                ],
              ),
            ),
          ),
          _GuideHairline(color: lineColor),
          Container(height: bandHeight, color: scrimColor),
        ],
      ),
    );
  }
}

class _GuideHairline extends StatelessWidget {
  final Color color;

  const _GuideHairline({required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 1.0,
      width: double.infinity,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            Colors.transparent,
            color,
            color,
            Colors.transparent,
          ],
          stops: const [0.0, 0.14, 0.86, 1.0],
        ),
      ),
    );
  }
}
