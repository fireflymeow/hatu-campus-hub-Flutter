import 'dart:ui' show Locale;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/l10n.dart';
import '../app/app_providers.dart';
import '../core/course.dart';
import '../core/school_clock.dart';
import '../core/week_date.dart';
import '../core/week_timetable.dart';
import '../homework/homework_aggregator.dart';
import '../homework/homework_time.dart';
import '../notice/notice_provider.dart';
import '../plugins/plugin_manager.dart';
import '../plugins/runtime/plugin_timetable_store.dart';
import '../profile/local_profile_store.dart';
import '../schedule/schedule_models.dart';
import '../schedule/schedule_provider.dart';

/// 问候时段分类（早 / 午 / 晚）。
enum AiGreetingKind { morning, afternoon, evening }

/// 今日课程条目（用于负一屏「课程」分组详细列表）。
@immutable
class AiPulseCourseItem {
  const AiPulseCourseItem({
    required this.title,
    required this.timeLabel,
    required this.location,
    required this.ended,
    required this.course,
    required this.date,
  });

  final String title;
  final String timeLabel;
  final String location;
  final bool ended;
  final Course course;
  final WeekDate date;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AiPulseCourseItem &&
          other.title == title &&
          other.timeLabel == timeLabel &&
          other.location == location &&
          other.ended == ended &&
          other.course == course &&
          other.date == date;

  @override
  int get hashCode =>
      Object.hash(title, timeLabel, location, ended, course, date);
}

/// 今日作业条目（用于负一屏「作业」分组详细列表）。
@immutable
class AiPulseHomeworkItem {
  const AiPulseHomeworkItem({
    required this.title,
    required this.deadlineLabel,
    required this.urgent,
  });

  final String title;
  final String deadlineLabel;
  final bool urgent;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AiPulseHomeworkItem &&
          other.title == title &&
          other.deadlineLabel == deadlineLabel &&
          other.urgent == urgent;

  @override
  int get hashCode => Object.hash(title, deadlineLabel, urgent);
}

/// 今日日程条目（用于负一屏「待办」分组详细列表）。
@immutable
class AiPulseScheduleItem {
  const AiPulseScheduleItem({
    required this.title,
    required this.timeLabel,
    required this.overdue,
  });

  final String title;
  final String timeLabel;
  final bool overdue;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AiPulseScheduleItem &&
          other.title == title &&
          other.timeLabel == timeLabel &&
          other.overdue == overdue;

  @override
  int get hashCode => Object.hash(title, timeLabel, overdue);
}

/// 负一屏单个分组详细列表的条目上限，避免长列表拖垮首帧滚动区域。
const aiPulseGroupItemLimit = 4;

/// 今日校园脉搏快照（零网络、零 Token 纯本地实时聚合）。
@immutable
class AiTodayPulse {
  const AiTodayPulse({
    required this.greetingKind,
    required this.displayUserName,
    required this.hasTimetable,
    this.nextCourseTitle,
    this.nextCourseSubtitle,
    this.nextCourseIsTomorrow = false,
    this.nextCourseDetails,
    required this.urgentHomeworkCount,
    this.nearestHomeworkTitle,
    required this.todayPendingScheduleCount,
    required this.overdueScheduleCount,
    required this.unreadNoticeCount,
    required this.todayCourses,
    required this.homeworkItems,
    required this.scheduleItems,
  });

  final AiGreetingKind greetingKind;
  final String displayUserName;
  final bool hasTimetable;
  final String? nextCourseTitle;
  final String? nextCourseSubtitle;
  final bool nextCourseIsTomorrow;
  final (Course, WeekDate)? nextCourseDetails;
  final int urgentHomeworkCount;
  final String? nearestHomeworkTitle;
  final int todayPendingScheduleCount;
  final int overdueScheduleCount;
  final int unreadNoticeCount;
  final List<AiPulseCourseItem> todayCourses;
  final List<AiPulseHomeworkItem> homeworkItems;
  final List<AiPulseScheduleItem> scheduleItems;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AiTodayPulse &&
          other.greetingKind == greetingKind &&
          other.displayUserName == displayUserName &&
          other.hasTimetable == hasTimetable &&
          other.nextCourseTitle == nextCourseTitle &&
          other.nextCourseSubtitle == nextCourseSubtitle &&
          other.nextCourseIsTomorrow == nextCourseIsTomorrow &&
          other.nextCourseDetails == nextCourseDetails &&
          other.urgentHomeworkCount == urgentHomeworkCount &&
          other.nearestHomeworkTitle == nearestHomeworkTitle &&
          other.todayPendingScheduleCount == todayPendingScheduleCount &&
          other.overdueScheduleCount == overdueScheduleCount &&
          other.unreadNoticeCount == unreadNoticeCount &&
          listEquals(other.todayCourses, todayCourses) &&
          listEquals(other.homeworkItems, homeworkItems) &&
          listEquals(other.scheduleItems, scheduleItems);

  @override
  int get hashCode => Object.hash(
    greetingKind,
    displayUserName,
    hasTimetable,
    nextCourseTitle,
    nextCourseSubtitle,
    nextCourseIsTomorrow,
    nextCourseDetails,
    urgentHomeworkCount,
    nearestHomeworkTitle,
    todayPendingScheduleCount,
    overdueScheduleCount,
    unreadNoticeCount,
    Object.hashAll(todayCourses),
    Object.hashAll(homeworkItems),
    Object.hashAll(scheduleItems),
  );
}

final aiPulseClockProvider = Provider<DateTime Function()>((_) => DateTime.now);

final _schedulePulseCountsProvider =
    Provider.autoDispose<
      ({int todayPending, int overdue, List<AiPulseScheduleItem> items})
    >((ref) {
      final controller = ref.watch(
        scheduleControllerProvider.select((state) => state.value),
      );
      if (controller == null) {
        return (
          todayPending: 0,
          overdue: 0,
          items: const <AiPulseScheduleItem>[],
        );
      }

      var invalidated = false;
      void onChanged() {
        if (invalidated || !ref.mounted) return;
        invalidated = true;
        ref.invalidateSelf();
      }

      controller.addListener(onChanged);
      ref.onDispose(() => controller.removeListener(onChanged));

      final clock = ref.watch(aiPulseClockProvider);
      final today = scheduleDay(clock());
      final occurrences = controller.data.occurrences(
        today,
        includeOverdue: true,
      );
      var todayPending = 0;
      var overdue = 0;
      final items = <AiPulseScheduleItem>[];
      for (final occ in occurrences) {
        if (occ.done) continue;
        final overdueDays = occ.overdueDays;
        if (occ.overdueDays > 0) {
          overdue++;
        } else {
          todayPending++;
        }
        if (items.length < aiPulseGroupItemLimit) {
          final l10n = lookupAppLocalizations(const Locale('zh'));
          final time = occ.task.time?.trim();
          final timeLabel = overdueDays > 0
              ? l10n.aiHubPulseOverdueDaysLabel(overdueDays)
              : (time != null && time.isNotEmpty
                    ? time
                    : l10n.aiHubPulseTimeUnset);
          items.add(
            AiPulseScheduleItem(
              title: occ.task.title,
              timeLabel: timeLabel,
              overdue: overdueDays > 0,
            ),
          );
        }
      }
      return (
        todayPending: todayPending,
        overdue: overdue,
        items: List<AiPulseScheduleItem>.unmodifiable(items),
      );
    });

/// 精细切片聚合今日校园脉搏（全部依赖均使用 `.select(...)`，零网络、零 Token）。
final aiTodayPulseProvider = Provider.autoDispose<AiTodayPulse>((ref) {
  final clock = ref.watch(aiPulseClockProvider);
  final now = shanghaiTime(clock());
  final greetingKind = switch (now.hour) {
    < 12 => AiGreetingKind.morning,
    < 18 => AiGreetingKind.afternoon,
    _ => AiGreetingKind.evening,
  };

  final localNickname = ref.watch(
    localProfileProvider.select((state) => state.value?.nickname),
  );
  final studentName = ref.watch(
    appStateProvider.select((state) => state.value?.profile?.name),
  );
  final displayUserName = _resolveDisplayUserName(localNickname, studentName);

  final activeDriver = ref.watch(
    activeTimetableSuiteProvider.select(
      (suite) => suite?.contributes.timetable?.driver,
    ),
  );
  final Map<int, WeekTimetable>? tables;
  if (activeDriver != null && activeDriver != 'qiangzhi_app') {
    tables = ref.watch(
      pluginTimetableProvider.select((state) => state.value?.report.tables),
    );
  } else {
    tables = ref.watch(
      appStateProvider.select((state) => state.value?.timetables),
    );
  }

  final hasTimetable = tables != null && tables.isNotEmpty;
  final nextCourse = _resolveNextCourse(tables, now);
  final todayCourses = _resolveTodayCourseItems(tables, now);

  final homeworkSlice = ref.watch(
    homeworkAggregatedTodosProvider.select((todos) {
      final nowWall = schoolWallTime(now);
      var urgent = 0;
      final items = <AiPulseHomeworkItem>[];
      for (final todo in todos) {
        final dueSoon = todo.task.isDueSoon(nowWall);
        if (dueSoon) {
          urgent++;
        }
        if (items.length < aiPulseGroupItemLimit) {
          items.add(
            AiPulseHomeworkItem(
              title: todo.task.title,
              deadlineLabel: todo.task.deadlineText,
              urgent: dueSoon,
            ),
          );
        }
      }
      return (
        urgentCount: urgent,
        nearestTitle: todos.isNotEmpty ? todos.first.task.title : null,
        items: List<AiPulseHomeworkItem>.unmodifiable(items),
      );
    }),
  );

  final scheduleCounts = ref.watch(_schedulePulseCountsProvider);
  final unreadNoticeCount = ref.watch(
    noticeUnreadBadgeProvider.select((state) => state.unseenCount),
  );

  return AiTodayPulse(
    greetingKind: greetingKind,
    displayUserName: displayUserName,
    hasTimetable: hasTimetable,
    nextCourseTitle: nextCourse.title,
    nextCourseSubtitle: nextCourse.subtitle,
    nextCourseIsTomorrow: nextCourse.isTomorrow,
    nextCourseDetails: nextCourse.details,
    todayCourses: todayCourses,
    urgentHomeworkCount: homeworkSlice.urgentCount,
    nearestHomeworkTitle: homeworkSlice.nearestTitle,
    homeworkItems: homeworkSlice.items,
    todayPendingScheduleCount: scheduleCounts.todayPending,
    overdueScheduleCount: scheduleCounts.overdue,
    scheduleItems: scheduleCounts.items,
    unreadNoticeCount: unreadNoticeCount,
  );
});

String _resolveDisplayUserName(String? localNickname, String? studentName) {
  final nick = localNickname?.trim() ?? '';
  if (nick.isNotEmpty && nick != LocalProfile.defaultNickname) {
    return nick;
  }
  final name = studentName?.trim() ?? '';
  if (name.isNotEmpty) {
    return name;
  }
  return LocalProfile.defaultNickname;
}

({
  String? title,
  String? subtitle,
  bool isTomorrow,
  (Course, WeekDate)? details,
})
_resolveNextCourse(Map<int, WeekTimetable>? tables, DateTime now) {
  if (tables == null || tables.isEmpty) {
    return (title: null, subtitle: null, isTomorrow: false, details: null);
  }
  final today = WeekDate.today(now);
  final nowMinutes = now.hour * 60 + now.minute;

  final todayTable = _tableForDate(tables, today);
  if (todayTable != null) {
    final todayCourses = _coursesForDay(todayTable, today.dayOfWeek);
    for (final course in todayCourses) {
      final startMin = _parseClockMinutes(course.startTime);
      final endMin = _parseClockMinutes(course.endTime);
      final isRemaining = endMin != null
          ? nowMinutes < endMin
          : (startMin == null || nowMinutes <= startMin);
      if (isRemaining) {
        return (
          title: course.name,
          subtitle: _formatCourseSubtitle(course),
          isTomorrow: false,
          details: (course, today),
        );
      }
    }
  }

  final tomorrow = today.addDays(1);
  final tomorrowTable = _tableForDate(tables, tomorrow);
  if (tomorrowTable != null) {
    final tomorrowCourses = _coursesForDay(tomorrowTable, tomorrow.dayOfWeek);
    if (tomorrowCourses.isNotEmpty) {
      final first = tomorrowCourses.first;
      return (
        title: first.name,
        subtitle: _formatCourseSubtitle(first),
        isTomorrow: true,
        details: (first, tomorrow),
      );
    }
  }

  return (title: null, subtitle: null, isTomorrow: false, details: null);
}

List<AiPulseCourseItem> _resolveTodayCourseItems(
  Map<int, WeekTimetable>? tables,
  DateTime now,
) {
  if (tables == null || tables.isEmpty) {
    return const [];
  }
  final today = WeekDate.today(now);
  final nowMinutes = now.hour * 60 + now.minute;
  final todayTable = _tableForDate(tables, today);
  if (todayTable == null) {
    return const [];
  }
  final todayCourses = _coursesForDay(todayTable, today.dayOfWeek);
  final items = <AiPulseCourseItem>[];
  for (final course in todayCourses) {
    final startMin = _parseClockMinutes(course.startTime);
    final endMin = _parseClockMinutes(course.endTime);
    final ended = endMin != null
        ? nowMinutes >= endMin
        : (startMin != null && nowMinutes > startMin);
    items.add(
      AiPulseCourseItem(
        title: course.name,
        timeLabel: _formatCourseTimeLabel(course),
        location: course.location.trim(),
        ended: ended,
        course: course,
        date: today,
      ),
    );
    if (items.length >= aiPulseGroupItemLimit) break;
  }
  return List.unmodifiable(items);
}

WeekTimetable? _tableForDate(Map<int, WeekTimetable> tables, WeekDate day) {
  for (final table in tables.values) {
    if (table.dates.contains(day)) {
      return table;
    }
  }
  return null;
}

List<Course> _coursesForDay(WeekTimetable table, int dayOfWeek) {
  final list = [
    for (final course in table.courses)
      if (course.dayOfWeek == dayOfWeek &&
          (course.weekNumbers.isEmpty ||
              course.weekNumbers.contains(table.week)))
        course,
  ];
  list.sort((a, b) {
    final aMin = _parseClockMinutes(a.startTime);
    final bMin = _parseClockMinutes(b.startTime);
    if (aMin != null && bMin != null && aMin != bMin) {
      return aMin.compareTo(bMin);
    }
    final periodCmp = a.startPeriod.compareTo(b.startPeriod);
    return periodCmp != 0 ? periodCmp : a.id.compareTo(b.id);
  });
  return list;
}

int? _parseClockMinutes(String raw) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty) return null;
  final parts = trimmed.split(':');
  if (parts.length < 2) return null;
  final hour = int.tryParse(parts[0]);
  final minute = int.tryParse(parts[1]);
  if (hour == null || minute == null || hour < 0 || hour >= 24) return null;
  if (minute < 0 || minute >= 60) return null;
  return hour * 60 + minute;
}

String _formatCourseTimeLabel(Course course) {
  final start = course.startTime.trim();
  final end = course.endTime.trim();
  if (start.isNotEmpty && end.isNotEmpty) {
    return '$start–$end';
  }
  if (course.periods.isEmpty) return '';
  final l10n = lookupAppLocalizations(const Locale('zh'));
  return course.periods.length == 1
      ? l10n.aiTodayPulseSinglePeriod(course.periods.first)
      : l10n.aiTodayPulsePeriodRange(course.periods.first, course.periods.last);
}

String _formatCourseSubtitle(Course course) {
  final timePart = _formatCourseTimeLabel(course);
  final location = course.location.trim();
  if (timePart.isNotEmpty && location.isNotEmpty) {
    return '$timePart · $location';
  }
  return timePart.isNotEmpty ? timePart : location;
}
