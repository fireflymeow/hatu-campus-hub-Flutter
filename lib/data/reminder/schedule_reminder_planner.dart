import '../core/school_clock.dart';
import '../schedule/schedule_models.dart';

({int hour, int minute}) _parseClock(String? time) {
  final clock = (time ?? '09:00').split(':');
  return (hour: int.parse(clock.first), minute: int.parse(clock.last));
}

int? nextScheduleReminderAt(ScheduleTask task, int nowMillis) {
  final minutes = task.reminderMinutes;
  if (minutes == null) return null;
  if (task.when case ScheduleOnDay(:final date, :final time)) {
    final repeat = task.repeat;
    if (repeat == null && task.done) return null;
    final (:hour, :minute) = _parseClock(time);
    final lead = minutes * Duration.millisecondsPerMinute;
    int occurrence(DateTime day) =>
        shanghaiWallTime(day, hour, minute).millisecondsSinceEpoch;

    if (repeat == null) {
      final start = occurrence(date);
      return start >= nowMillis ? start - lead : null;
    }
    final today = _schoolDay(nowMillis);
    final first = date.isAfter(today) ? date : today;
    final until = repeat.until;
    if (until != null && first.isAfter(until)) return null;
    final maxDays =
        repeat.kind == RepeatKind.yearly && date.month == 2 && date.day == 29
        ? 1500
        : 400;
    for (var offset = 0; offset <= maxDays; offset++) {
      final day = first.add(Duration(days: offset));
      if (until != null && day.isAfter(until)) break;
      if (!task.occursOn(day) || task.isDoneOn(day)) continue;
      final at = occurrence(day) - lead;
      if (at > nowMillis) return at;
    }
  }
  return null;
}

bool scheduleReminderStillPending(ScheduleTask task, int nowMillis) {
  if (task.when is ScheduleUnscheduled) return false;
  if (task.repeat == null) return !task.done;
  final lead = (task.reminderMinutes ?? 0) * Duration.millisecondsPerMinute;
  final occurrenceDay = _schoolDay(nowMillis + lead);
  return task.occursOn(occurrenceDay) && !task.isDoneOn(occurrenceDay);
}

int? homeworkOverlayDueMillis(HomeworkScheduleOverlay overlay) {
  if (overlay.plannedDate case final date?) {
    final (:hour, :minute) = _parseClock(overlay.plannedTime);
    return shanghaiWallTime(date, hour, minute).millisecondsSinceEpoch;
  }
  return overlay.deadlineMillis;
}

int? nextHomeworkOverlayReminderAt(
  HomeworkScheduleOverlay overlay,
  int nowMillis,
) {
  if (overlay.disposition != HomeworkOverlayDisposition.normal) return null;
  final minutes = overlay.reminderMinutes;
  if (minutes == null) return null;
  final due = homeworkOverlayDueMillis(overlay);
  if (due == null) return null;
  final at = due - minutes * Duration.millisecondsPerMinute;
  return at > nowMillis ? at : null;
}

DateTime _schoolDay(int millis) => calendarDay(
  shanghaiTime(DateTime.fromMillisecondsSinceEpoch(millis, isUtc: true)),
);
