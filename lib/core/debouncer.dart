import 'dart:async';
import 'dart:ui';

class Debouncer {
  final Duration delay;
  Timer? _timer;
  bool _disposed = false;
  Debouncer({required this.delay});

  void run(VoidCallback action) {
    if (_disposed) return;
    _timer?.cancel();
    _timer = Timer(delay, () {
      if (!_disposed) {
        action();
      }
    });
  }

  void dispose() {
    _disposed = true;
    _timer?.cancel();
    _timer = null;
  }
}

class PeriodicRunDebouncer extends Debouncer {
  final Duration periodicDelay;
  Timer? _periodicTimer;
  bool _actionRanSinceLastPeriodic = false;

  PeriodicRunDebouncer({required super.delay, required this.periodicDelay});

  @override
  void run(VoidCallback action) {
    if (_disposed) return;
    _periodicTimer ??= Timer.periodic(periodicDelay, (_) {
      if (_disposed) return;
      if (!_actionRanSinceLastPeriodic) {
        action();
      }
      _actionRanSinceLastPeriodic = false;
    });

    super.run(() {
      if (_disposed) return;
      _actionRanSinceLastPeriodic = true;
      action();
    });
  }

  @override
  void dispose() {
    _periodicTimer?.cancel();
    _periodicTimer = null;
    super.dispose();
  }
}
