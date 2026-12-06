import 'package:hatucampushub/data/schedule/schedule_import_api.dart';
import 'package:hatucampushub/data/schedule/schedule_models.dart';
import 'package:hatucampushub/l10n/l10n.dart';

extension ScheduleLocalizations on AppLocalizations {
  String scheduleWeekdayShort(int dayOfWeek) => switch (dayOfWeek) {
    DateTime.monday => coreWeekdayShort1,
    DateTime.tuesday => coreWeekdayShort2,
    DateTime.wednesday => coreWeekdayShort3,
    DateTime.thursday => coreWeekdayShort4,
    DateTime.friday => coreWeekdayShort5,
    DateTime.saturday => coreWeekdayShort6,
    DateTime.sunday => coreWeekdayShort7,
    _ => coreWeekdayShort1,
  };

  String formatScheduleDate(DateTime date, DateTime today) {
    final day = calendarDay(date);
    final base = calendarDay(today);
    return switch (day.difference(base).inDays) {
      0 => classroomDateToday,
      1 => classroomDateTomorrow,
      2 => classroomDateAfterTomorrow,
      _ =>
        day.year == base.year
            ? scheduleDateMonthDayTemplate(day.month, day.day)
            : scheduleDateYearMonthDayTemplate(day.year, day.month, day.day),
    };
  }

  String formatScheduleDateOrUnscheduled(DateTime? date, DateTime today) =>
      date == null ? scheduleDateUnscheduled : formatScheduleDate(date, today);

  String formatScheduleTime(String? time) => time ?? classroomQuickAllday;

  String formatRepeatRule(RepeatRule rule) => switch (rule.kind) {
    RepeatKind.daily => scheduleRepeatDaily,
    RepeatKind.biweekly => scheduleRepeatBiweekly,
    RepeatKind.monthly => scheduleRepeatMonthly,
    RepeatKind.yearly => scheduleRepeatYearly,
    RepeatKind.weekly => _formatWeeklyRepeat(rule.weekdays),
  };

  String _formatWeeklyRepeat(Set<int> weekdays) {
    if (weekdays.isEmpty) {
      return scheduleRepeatWeekly;
    }
    final sorted = weekdays.toList()..sort();
    return scheduleRepeatWeeklyDaysTemplate(
      sorted.map(scheduleWeekdayShort).join(),
    );
  }

  String scheduleQuadrantLabel(Quadrant quadrant) => switch (quadrant) {
    Quadrant.importantUrgent => scheduleQuadrantImportantUrgent,
    Quadrant.important => scheduleQuadrantImportant,
    Quadrant.urgent => scheduleQuadrantUrgent,
    Quadrant.neither => scheduleQuadrantNeither,
  };

  String scheduleCategoryLabel(String category) =>
      switch (builtInCategories.indexOf(category)) {
        0 => scheduleCategoryHomework,
        1 => scheduleCategoryExam,
        2 => scheduleCategoryLife,
        3 => scheduleCategoryOther,
        _ => category,
      };

  String formatScheduleReminder(int? minutes) => switch (minutes) {
    null => scheduleReminderNone,
    0 => scheduleReminderOnTime,
    final value => scheduleReminderBeforeTemplate(value),
  };

  String formatImportFailure(ImportFailure failure) => switch (failure.issue) {
    ImportIssue.missingKey => scheduleImportErrorMissingKey,
    ImportIssue.invalidEndpoint => scheduleImportErrorInvalidEndpoint,
    ImportIssue.invalidModel => scheduleImportErrorInvalidModel,
    ImportIssue.missingContent => scheduleImportErrorMissingContent,
    ImportIssue.noTasks => scheduleImportErrorNoTasks,
    ImportIssue.rejectedKey =>
      failure.statusCode == null
          ? scheduleImportErrorRejectedKey
          : scheduleImportErrorRejectedKeyCode(failure.statusCode!),
    ImportIssue.quota => scheduleImportErrorQuota,
    ImportIssue.server =>
      failure.statusCode == null
          ? scheduleImportErrorServer
          : scheduleImportErrorServerCode(failure.statusCode!),
    ImportIssue.http => switch ((failure.statusCode, failure.detail?.trim())) {
      (final code?, final detail?) when detail.isNotEmpty =>
        scheduleImportErrorHttpDetail(code, detail),
      (final code?, _) => scheduleImportErrorHttpCode(code),
      _ => scheduleImportErrorGeneric,
    },
    ImportIssue.dns => scheduleImportErrorDns,
    ImportIssue.timeout => scheduleImportErrorTimeout,
    ImportIssue.network => scheduleImportErrorNetwork,
  };
}
