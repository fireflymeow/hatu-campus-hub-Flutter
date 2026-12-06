import '../core/school_clock.dart';

// 用 UTC 字段承载无偏移的上游墙钟，避免设备本地 DST 归一化。
DateTime wallTime(DateTime time) => DateTime.utc(
  time.year,
  time.month,
  time.day,
  time.hour,
  time.minute,
  time.second,
  time.millisecond,
  time.microsecond,
);
DateTime schoolWallTime(DateTime instant) => wallTime(shanghaiTime(instant));

DateTime? checkedTime(
  int year,
  int month,
  int day,
  int hour,
  int minute,
  int second,
) {
  final date = DateTime.utc(year, month, day, hour, minute, second);
  return date.month == month &&
          date.day == day &&
          date.hour == hour &&
          date.minute == minute &&
          date.second == second
      ? date
      : null;
}

bool dueWithin48(DateTime? deadline, DateTime now) =>
    deadline != null &&
    !deadline.isBefore(now) &&
    deadline.isBefore(now.add(const Duration(hours: 48)));

int compareDeadline(DateTime? a, DateTime? b, {bool descending = false}) {
  if (a == null) return b == null ? 0 : 1;
  if (b == null) return -1;
  return descending ? b.compareTo(a) : a.compareTo(b);
}
