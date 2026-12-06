import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hatucampushub/app/brand.dart';
import 'package:hatucampushub/data/app/app_state.dart';
import 'package:hatucampushub/data/app/sync_status.dart';
import 'package:hatucampushub/data/core/course.dart';
import 'package:hatucampushub/data/core/school_clock.dart';
import 'package:hatucampushub/data/core/school_errors.dart';
import 'package:hatucampushub/data/core/semester_importer.dart';
import 'package:hatucampushub/data/core/week_date.dart';
import 'package:hatucampushub/data/core/week_timetable.dart';
import 'package:hatucampushub/data/reminder/reminder_timetable_target.dart';
import 'package:hatucampushub/data/timetable/timetable_preferences.dart';
import 'package:hatucampushub/data/timetable/timetable_timeline.dart';
import 'package:hatucampushub/data/timetable/timetable_week.dart';
import 'package:hatucampushub/l10n/l10n.dart';
import 'package:hatucampushub/ui/icons/icons.dart';
import 'package:intl/intl.dart';
import 'package:prism_ui/prism_ui.dart';

/// 当前时刻提供器，测试可覆盖以固定上海日期与进行中课程进度。
final timetableNowProvider = Provider<DateTime Function()>(
  (ref) => DateTime.now,
);

Color subjectAccentColor(String subject, Brightness brightness) {
  final palette = brightness == Brightness.dark
      ? darkSubjectAccents
      : lightSubjectAccents;
  var hash = 2166136261;
  for (final unit in subject.trim().codeUnits) {
    hash ^= unit;
    hash = (hash * 16777619) & 0x7fffffff;
  }
  return palette[hash % palette.length];
}

String timetableWeekdayShort(AppLocalizations l10n, int dayOfWeek) =>
    switch (dayOfWeek) {
      DateTime.monday => l10n.coreWeekdayShort1,
      DateTime.tuesday => l10n.coreWeekdayShort2,
      DateTime.wednesday => l10n.coreWeekdayShort3,
      DateTime.thursday => l10n.coreWeekdayShort4,
      DateTime.friday => l10n.coreWeekdayShort5,
      DateTime.saturday => l10n.coreWeekdayShort6,
      DateTime.sunday => l10n.coreWeekdayShort7,
      _ => l10n.coreWeekdayShort1,
    };

String timetableViewLabel(AppLocalizations l10n, TimetableView view) =>
    switch (view) {
      TimetableView.weekGrid => l10n.timetableViewWeekGrid,
      TimetableView.weekTimeline => l10n.timetableViewWeekTimeline,
      TimetableView.day => l10n.timetableViewDayTimeline,
    };

String formatPeriods(AppLocalizations l10n, List<int> periods) {
  if (periods.isEmpty) {
    return l10n.timetableUnscheduledPeriods;
  }
  return l10n.timetablePeriodsTemplate(
    periods.join(l10n.timetablePeriodSeparator),
  );
}

final _dateFormats = <String, DateFormat>{};

DateFormat _dateFormat(String pattern) =>
    _dateFormats.putIfAbsent(pattern, () => DateFormat(pattern));

String formatCourseDate(AppLocalizations l10n, WeekDate? date, int dayOfWeek) {
  if (date != null) {
    return _dateFormat(l10n.timetableDetailDatePattern)
        .format(date.atSchoolTime());
  }
  if (dayOfWeek >= DateTime.monday && dayOfWeek <= DateTime.sunday) {
    return l10n.timetableWeekdayTemplate(
      timetableWeekdayShort(l10n, dayOfWeek),
    );
  }
  return l10n.timetableFieldMissing;
}

String formatShortMonthDay(WeekDate? date) {
  if (date == null) {
    return '—';
  }
  final local = date.atSchoolTime();
  return '${local.month}/${local.day}';
}

int? weekDateMonth(WeekDate? date) => date?.atSchoolTime().month;

int? weekDateDay(WeekDate? date) => date?.atSchoolTime().day;

String? timetableErrorMessage(AppLocalizations l10n, Object? error) {
  if (error == null) {
    return null;
  }
  return switch (error) {
    SchoolAuthenticationException() => l10n.schoolErrorSessionExpired,
    SchoolResponseException(:final problem) => switch (problem) {
      SchoolResponseProblem.incomplete => l10n.coreSchoolErrorIncomplete,
      SchoolResponseProblem.unavailable => l10n.coreSchoolErrorUnavailable,
      SchoolResponseProblem.profileMismatch =>
        l10n.coreSchoolErrorProfileMismatch,
      SchoolResponseProblem.missingLoginSession =>
        l10n.coreSchoolErrorLoginNoSession,
      SchoolResponseProblem.studentsOnly => l10n.coreSchoolErrorStudentsOnly,
    },
    SchoolNetworkException() => l10n.schoolErrorNetwork,
    SchoolRateLimitException() => l10n.schoolErrorRateLimited,
    SchoolLoginException(:final needsCaptcha) =>
      needsCaptcha ? l10n.schoolErrorLoginCaptcha : l10n.schoolErrorLoginFailed,
    SemesterImportException(:final failedWeeks, :final deadline) =>
      failedWeeks.isNotEmpty
          ? l10n.coreSemesterErrorPartialTemplate(failedWeeks.length)
          : deadline != null
          ? l10n.coreSemesterErrorTimeoutTemplate(deadline.inSeconds)
          : l10n.coreErrorSyncFailed,
    final String text when text.trim().isNotEmpty => text.trim(),
    _ => l10n.coreErrorSyncFailed,
  };
}

String timetableSyncWarningMessage(
  AppLocalizations l10n,
  SyncWarning warning,
) => switch (warning) {
  SyncWarning.sessionExpired => l10n.coreSyncWarningSessionExpired,
};

String formatSyncTime(AppLocalizations l10n, int lastSuccessAt) {
  if (lastSuccessAt <= 0) {
    return l10n.settingsSyncNever;
  }
  final formatted = _dateFormat(l10n.settingsSyncLastTimePattern).format(
    shanghaiTime(
      DateTime.fromMillisecondsSinceEpoch(lastSuccessAt, isUtc: true),
    ),
  );
  return l10n.settingsSyncLastTemplate(formatted);
}

int shanghaiClockSeconds(DateTime now) {
  final local = shanghaiTime(now);
  return (local.hour * 60 + local.minute) * 60 + local.second;
}

/// 当天且具备有效起止时钟的课程，按开始含、结束不含返回 [0, 1] 进度。
double? currentCourseProgress(
  TimelineCourse entry,
  WeekDate? date,
  DateTime now, {
  WeekDate? today,
  int? nowSeconds,
}) {
  if (date == null || !entry.hasClock) {
    return null;
  }
  if (date != (today ?? WeekDate.today(now))) {
    return null;
  }
  final start = entry.startSeconds;
  final end = entry.endSeconds;
  if (start == null || end == null || end <= start) {
    return null;
  }
  final seconds = nowSeconds ?? shanghaiClockSeconds(now);
  if (seconds < start || seconds >= end) {
    return null;
  }
  return ((seconds - start) / (end - start)).clamp(0.0, 1.0);
}

ReminderTimetableTarget? matchingReminderTargetFor(
  Object? target,
  TimetableWeek? week,
) {
  if (target is! ReminderTimetableTarget || week == null) {
    return null;
  }
  final table = week.snapshot;
  if (table.semesterId != target.semesterId || table.week != target.week) {
    return null;
  }
  if (!table.dates.contains(target.date)) {
    return null;
  }
  return target;
}

ReminderTimetableTarget? matchingReminderTarget(
  AppState state,
  TimetableWeek? week,
) => matchingReminderTargetFor(state.reminderTarget, week);

List<Course> unscheduledCoursesOf(WeekTimetable snapshot) => [
  for (final course in snapshot.courses)
    if (course.periods.isEmpty) course,
];

List<String> unscheduledNoteEntries(TimetableWeek week) {
  final notes = week.unscheduledNotes;
  if (notes.isEmpty) {
    return const [];
  }
  return notes.split('\n');
}

class TimetableIllustration implements Illustration {
  const TimetableIllustration({this.isError = false});

  @override
  Glyph get glyph => HatuGlyphs.calendarDays;

  @override
  final bool isError;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is TimetableIllustration && isError == other.isError;

  @override
  int get hashCode => Object.hash(TimetableIllustration, isError);
}

class SubjectDot extends StatelessWidget {
  const SubjectDot({super.key, required this.color, this.size = 8});

  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: size,
      child: DecoratedBox(
        decoration: ShapeDecoration(color: color, shape: AppShape.full),
      ),
    );
  }
}

class UnscheduledCoursesSection extends StatelessWidget {
  const UnscheduledCoursesSection({
    super.key,
    required this.courses,
    required this.noteEntries,
    required this.onTapCourse,
    required this.onTapNote,
  });

  final List<Course> courses;
  final List<String> noteEntries;
  final ValueChanged<Course> onTapCourse;
  final ValueChanged<String> onTapNote;

  @override
  Widget build(BuildContext context) {
    if (courses.isEmpty && noteEntries.isEmpty) {
      return const SizedBox.shrink();
    }
    final l10n = context.l10n;
    final brightness = context.colorScheme.brightness;
    final items = <Widget>[
      for (final course in courses)
        DecorationListItem(
          leading: SubjectDot(
            color: subjectAccentColor(course.name, brightness),
          ),
          title: Text(course.name),
          subtitle: course.location.trim().isNotEmpty
              ? Text(course.location)
              : course.teachingWeeks.trim().isNotEmpty
              ? Text(course.teachingWeeks)
              : null,
          trailing: const GlyphIcon(AppGlyphs.chevronForward),
          onPressed: () => onTapCourse(course),
        ),
      for (final entry in noteEntries)
        DecorationListItem(
          leading: SubjectDot(color: subjectAccentColor(entry, brightness)),
          title: Text(entry),
          trailing: const GlyphIcon(AppGlyphs.chevronForward),
          onPressed: () => onTapNote(entry),
        ),
    ];
    return generateSection(
      title: l10n.timetableUnscheduledTitle,
      items: items,
      footer: l10n.timetableUnscheduledDescription,
      last: true,
    );
  }
}
