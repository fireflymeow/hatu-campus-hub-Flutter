class AutomaticRefreshPolicy {
  static const everyOpenMinutes = 0;
  static const defaultIntervalMinutes = 180;
  static const manualOnlyMinutes = -1;

  static const supportedIntervalsMinutes = <int>[
    0,
    60,
    180,
    360,
    720,
    1440,
    -1,
  ];

  static const intervalMillis = defaultIntervalMinutes * 60 * 1000;
  static const everyOpenThrottleMillis = 30 * 1000;

  static int normalizeIntervalMinutes(int? minutes) =>
      minutes != null && supportedIntervalsMinutes.contains(minutes)
      ? minutes
      : defaultIntervalMinutes;

  static bool isDue(
    int now,
    int lastAttempt, {
    int intervalMinutes = defaultIntervalMinutes,
  }) {
    final normalized = normalizeIntervalMinutes(intervalMinutes);
    if (normalized == manualOnlyMinutes) return false;
    final threshold = normalized == everyOpenMinutes
        ? everyOpenThrottleMillis
        : normalized * 60 * 1000;
    return lastAttempt <= 0 ||
        now < lastAttempt ||
        now - lastAttempt >= threshold;
  }
}
