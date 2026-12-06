import 'school_clock.dart';

class WeekDate implements Comparable<WeekDate> {
  const WeekDate._(this.date, this._calendar);

  factory WeekDate.parse(String date) {
    final calendar = DateTime.tryParse('${date}T00:00:00Z');
    if (calendar == null ||
        calendar.toIso8601String().split('T').first != date) {
      throw const FormatException('Invalid ISO calendar date');
    }
    return WeekDate._(date, calendar);
  }

  factory WeekDate.today([DateTime? instant]) {
    final local = shanghaiTime(instant ?? DateTime.now());
    return WeekDate.parse(local.toIso8601String().split('T').first);
  }

  final String date;
  final DateTime _calendar;

  int get dayOfWeek => _calendar.weekday;

  DateTime atSchoolTime([int hour = 0, int minute = 0, int second = 0]) =>
      shanghaiWallTime(_calendar, hour, minute, second);

  WeekDate addDays(int days) => WeekDate.parse(
    _calendar.add(Duration(days: days)).toIso8601String().split('T').first,
  );

  @override
  int compareTo(WeekDate other) => _calendar.compareTo(other._calendar);

  @override
  bool operator ==(Object other) => other is WeekDate && other.date == date;

  @override
  int get hashCode => date.hashCode;
}
