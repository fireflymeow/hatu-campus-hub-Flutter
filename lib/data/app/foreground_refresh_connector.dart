import 'dart:async';

class ForegroundRefreshConnector {
  ForegroundRefreshConnector({
    required Stream<bool> foreground,
    required Stream<bool> validatedNetwork,
    required Future<void> Function() refresh,
    bool initiallyForeground = false,
    bool initiallyValidated = false,
    Duration interval = const Duration(minutes: 1),
  }) : _foreground = initiallyForeground,
       _validated = initiallyValidated {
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
    _networkEvents = validatedNetwork.listen((value) {
      final recovered = value && !_validated;
      _validated = value;
      if (recovered) trigger();
    });
    if (_foreground) start();
  }

  late final StreamSubscription<bool> _foregroundEvents;
  late final StreamSubscription<bool> _networkEvents;
  bool _foreground;
  bool _validated;
  Timer? _timer;

  Future<void> dispose() async {
    _foreground = false;
    _timer?.cancel();
    await Future.wait([_foregroundEvents.cancel(), _networkEvents.cancel()]);
  }
}
