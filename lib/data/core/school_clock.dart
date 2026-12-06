import 'package:timezone/timezone.dart' as tz;

/// 固定东八区（Asia/Shanghai 自 1992 年起无夏令时），避免首帧在 UI 线程同步解压全量 IANA 时区库。
final tz.Location _shanghai = tz.Location(
  'Asia/Shanghai',
  const [tz.minTime],
  const [0],
  const [tz.TimeZone(Duration(hours: 8), isDst: false, abbreviation: 'CST')],
);

DateTime shanghaiTime(DateTime instant) =>
    tz.TZDateTime.from(instant, _shanghai);

DateTime shanghaiWallTime(
  DateTime date, [
  int hour = 0,
  int minute = 0,
  int second = 0,
]) => tz.TZDateTime(
  _shanghai,
  date.year,
  date.month,
  date.day,
  hour,
  minute,
  second,
);
