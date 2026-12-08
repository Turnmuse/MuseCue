import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tiefprompt/providers/prompter_provider.dart';

class ElapsedTimeDisplay extends ConsumerStatefulWidget {
  const ElapsedTimeDisplay({super.key});

  @override
  ConsumerState<ConsumerStatefulWidget> createState() =>
      _ElapsedTimeDisplayState();
}

class _ElapsedTimeDisplayState extends ConsumerState<ElapsedTimeDisplay> {
  late final Timer _timer;
  late final Stopwatch _stopwatch;
  Duration _elapsed = Duration.zero;

  @override
  void initState() {
    super.initState();

    _stopwatch = Stopwatch();
    _timer = Timer.periodic(const Duration(milliseconds: 200), tick);
  }

  void tick(Timer timer) {
    if (mounted) {
      setState(() => _elapsed = _stopwatch.elapsed);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isPlaying = ref.watch(prompterProvider.select((p) => p.isPlaying));

    ref.listen(prompterProvider.select((p) => (isPlaying: p.isPlaying)), (
      prev,
      next,
    ) {
      if ((prev == null || prev.isPlaying) && !next.isPlaying) {
        _stopwatch.stop();
        tick(_timer);
      }

      if ((prev == null || !prev.isPlaying) && next.isPlaying) {
        _stopwatch.reset();
        tick(_timer);
        _stopwatch.start();
      }
    });

    final hoursText = _elapsed.inHours > 0
        ? "${_elapsed.inHours}${context.tr("PrompterScreen.ElapsedTime.UnitHours")} "
        : "";

    final minutesText = _elapsed.inMinutes > 0
        ? "${_elapsed.inMinutes % 60}${context.tr("PrompterScreen.ElapsedTime.UnitMinutes")} "
        : "";

    final secondsText =
        "${(_elapsed.inSeconds % 60).toString().padLeft(2, '0')}${context.tr("PrompterScreen.ElapsedTime.UnitSeconds")}";

    final statusColor = isPlaying
        ? const Color(0xFF34D399)
        : Colors.white.withAlpha(110);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        color: const Color(0xFF0E121D).withAlpha(215),
        border: Border.all(
          color: isPlaying
              ? const Color(0xFF34D399).withAlpha(130)
              : Colors.white.withAlpha(32),
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: (isPlaying ? const Color(0xFF34D399) : Colors.black)
                .withAlpha(isPlaying ? 60 : 50),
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
              color: statusColor,
              boxShadow: isPlaying
                  ? [
                      BoxShadow(
                        color: const Color(0xFF34D399).withAlpha(180),
                        blurRadius: 6,
                      ),
                    ]
                  : null,
            ),
          ),
          const SizedBox(width: 7),
          Icon(
            Icons.timer_outlined,
            size: 14,
            color: Colors.white.withAlpha(175),
          ),
          const SizedBox(width: 5),
          Text(
            "$hoursText$minutesText$secondsText",
            style: TextStyle(
              color: Colors.white.withAlpha(240),
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _stopwatch.stop();
    _timer.cancel();

    super.dispose();
  }
}
