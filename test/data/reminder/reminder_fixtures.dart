import 'package:hatucampushub/data/core/course.dart';
import 'package:hatucampushub/data/core/school_clock.dart';
import 'package:hatucampushub/data/core/week_date.dart';
import 'package:hatucampushub/data/core/week_timetable.dart';
import 'package:hatucampushub/data/reminder/course_reminder_planner.dart';
import 'package:hatucampushub/data/reminder/reminder_models.dart';

final date = WeekDate.parse('2026-10-15');
int at(int hour, [int minute = 0]) => shanghaiWallTime(
  DateTime.utc(2026, 10, 15),
  hour,
  minute,
).millisecondsSinceEpoch;

Course course({
  String id = 'a',
  String? identity,
  String? name,
  String room = 'A101',
  String start = '10:00',
  String end = '10:45',
  List<int> periods = const [1],
  Set<int> weeks = const {1},
  int weekday = 4,
}) => Course(
  id: id,
  courseId: identity ?? id,
  name: name ?? id,
  teacher: 'teacher',
  location: room,
  dayOfWeek: weekday,
  periods: periods,
  startTime: start,
  endTime: end,
  teachingWeeks: '',
  weekNumbers: weeks,
);

WeekTimetable table(List<Course> courses) => WeekTimetable(
  semesterId: 'term',
  week: 1,
  currentWeek: 1,
  maxWeek: 18,
  dates: List.generate(7, (i) => date.addDays(i - 3)),
  periods: const [1, 2],
  courses: courses,
  syncedAt: 1,
);

const clock = ReminderSchoolClock(
  periods: [
    ReminderPeriodClock(1, '10:00', '10:45'),
    ReminderPeriodClock(2, '10:55', '11:40'),
  ],
  continuousPairs: {(1, 2)},
);

ReminderResolution resolve(
  List<Course> courses, {
  String account = 'account',
  ReminderSchoolClock schoolClock = const ReminderSchoolClock(),
}) => CourseReminderPlanner.resolve(
  account,
  'term',
  [table(courses)],
  at(7),
  schoolClock: schoolClock,
);
