import 'dart:async';

class ForegroundRefreshConnector {
  ForegroundRefreshConnector({
    required Stream<bool> foreground,
    required Future<void> Function() refresh,
    bool initiallyForeground = false,
    Duration interval = const Duration(minutes: 1),
  }) : _foreground = initiallyForeground {
    void trigger() {
      if (_foreground) unawaited(refresh());
    }

    void start() {
      _timer = Timer.periodic(interval, (_) => trigger());
      trigger();
    }

    _foregroundEvents = foreground.listen((value) {
      if (value == _foreground) return;
      _foreground = value;
      if (value) {
        start();
      } else {
        _timer?.cancel();
      }
    });
    if (_foreground) start();
  }

  late final StreamSubscription<bool> _foregroundEvents;
  bool _foreground;
  Timer? _timer;

  Future<void> dispose() async {
    _foreground = false;
    _timer?.cancel();
    await _foregroundEvents.cancel();
  }
}
