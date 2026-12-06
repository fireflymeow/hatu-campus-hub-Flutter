import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hatucampushub/data/app/app_providers.dart';
import 'package:hatucampushub/data/app/app_state.dart';
import 'package:hatucampushub/data/app/sync_status.dart';
import 'package:hatucampushub/data/core/course.dart';
import 'package:hatucampushub/data/core/week_date.dart';
import 'package:hatucampushub/data/schedule/schedule_controller.dart';
import 'package:hatucampushub/data/schedule/schedule_models.dart';
import 'package:hatucampushub/data/schedule/schedule_provider.dart';
import 'package:hatucampushub/data/timetable/timetable_week.dart';
import 'package:hatucampushub/l10n/l10n.dart';
import 'package:hatucampushub/l10n/schedule_localizations.dart';
import 'package:hatucampushub/ui/icons/icons.dart';
import 'package:hatucampushub/ui/page/page_scaffold.dart';
import 'package:hatucampushub/views/schedule/schedule_quick_add_sheet.dart';
import 'package:hatucampushub/views/timetable/timetable_format.dart';
import 'package:prism_ui/prism_ui.dart';

Future<void> showConflictCoursesSheet(
  BuildContext context, {
  required List<Course> courses,
  required WeekDate? date,
}) async {
  final picked = await showSheet<Course>(
    context: context,
    builder: (sheetContext) =>
        _ConflictCoursesSheet(courses: courses, date: date),
  );
  if (picked == null || !context.mounted) {
    return;
  }
  await showCourseDetailSheet(context, course: picked, date: date);
}

Future<void> showCourseDetailSheet(
  BuildContext context, {
  required Course course,
  required WeekDate? date,
  bool unscheduled = false,
}) {
  return showSheet<void>(
    context: context,
    builder: (sheetContext) => _CourseDetailSheet(
      course: course,
      date: date,
      unscheduled: unscheduled,
    ),
  );
}

Future<void> showUnscheduledNoteDetailSheet(
  BuildContext context, {
  required String entry,
}) {
  return showCourseDetailSheet(
    context,
    course: Course(
      id: entry,
      courseId: '',
      name: entry,
      teacher: '',
      location: '',
      dayOfWeek: 0,
      periods: const [],
      startTime: '',
      endTime: '',
      teachingWeeks: '',
    ),
    date: null,
    unscheduled: true,
  );
}

Future<void> showSyncExplanationDialog(
  BuildContext context, {
  required AppState state,
  required VoidCallback onRelogin,
  required VoidCallback onSync,
}) {
  final l10n = context.l10n;
  final warnings = syncWarnings(state);
  final errorMessage = timetableErrorMessage(l10n, state.error);
  final needsLogin = state.requiresLogin || !state.authenticated;
  final canSync = !state.syncing && state.account.isNotEmpty;
  return showFloatingDialog<void>(
    context: context,
    child: Builder(
      builder: (dialogContext) {
        final colorScheme = dialogContext.colorScheme;
        final closeAction = TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(),
          child: Text(l10n.uiClose),
        );
        final reloginAction = TextButton(
          onPressed: () {
            Navigator.of(dialogContext).pop();
            onRelogin();
          },
          child: Text(l10n.coreActionRelogin),
        );
        final syncAction = TextButton(
          onPressed: canSync
              ? () {
                  Navigator.of(dialogContext).pop();
                  onSync();
                }
              : null,
          child: Text(l10n.coreSyncContinue),
        );
        return AlertDialog(
          title: l10n.coreSyncExplanationTitle,
          actions: [
            closeAction,
            if (needsLogin) ...[
              if (state.account.isNotEmpty) syncAction,
              reloginAction,
            ] else ...[
              reloginAction,
              syncAction,
            ],
          ],
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 8,
            children: [
              if (errorMessage != null)
                Text(
                  l10n.coreSyncFailedTemplate(errorMessage),
                  style: AppTextStyle.subheadline
                      .of(dialogContext)
                      .copyWith(color: colorScheme.error),
                ),
              for (final warning in warnings)
                Text(
                  timetableSyncWarningMessage(l10n, warning),
                  style: AppTextStyle.subheadline
                      .of(dialogContext)
                      .copyWith(color: colorScheme.warning),
                ),
              if (errorMessage == null && warnings.isEmpty)
                Text(
                  state.syncing
                      ? switch (state.progress) {
                          final progress? when progress.total > 0 =>
                            l10n.appSyncProgressTemplate(
                              progress.completed,
                              progress.total,
                            ),
                          _ => l10n.appSyncRunning,
                        }
                      : l10n.timetableSyncStatusNormal,
                ),
              Text(
                l10n.settingsSyncCachedWeeksTemplate(
                  state.timetables.length,
                  state.availableWeeks.length,
                ),
                style: AppTextStyle.footnote
                    .of(dialogContext)
                    .copyWith(color: colorScheme.onSurfaceVariant),
              ),
              Text(
                formatSyncTime(l10n, state.lastSuccessAt),
                style: AppTextStyle.footnote
                    .of(dialogContext)
                    .copyWith(color: colorScheme.onSurfaceVariant),
              ),
            ],
          ),
        );
      },
    ),
  );
}

class _ConflictCoursesSheet extends StatelessWidget {
  const _ConflictCoursesSheet({required this.courses, required this.date});

  final List<Course> courses;
  final WeekDate? date;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final brightness = context.colorScheme.brightness;
    return PageScaffold(
      title: l10n.timetableConflictTitle,
      body: Builder(
        builder: (context) => SingleChildScrollView(
          padding: context.listInsets.page(
            top: context.contentTopPadding,
            bottom: 20 + context.bottomInset,
          ),
          child: generateGroup([
            for (final course in courses)
              DecorationListItem(
                leading: SubjectDot(
                  color: subjectAccentColor(course.name, brightness),
                ),
                title: Text(course.name),
                subtitle: Text(
                  l10n.timetableConflictSubtitle(
                    formatPeriods(l10n, course.periods),
                    course.location.trim().isEmpty
                        ? l10n.timetableLocationMissing
                        : course.location,
                  ),
                ),
                trailing: const GlyphIcon(AppGlyphs.chevronForward),
                onPressed: () => Navigator.of(context).pop(course),
              ),
          ]),
        ),
      ),
    );
  }
}

class _CourseDetailSheet extends ConsumerWidget {
  const _CourseDetailSheet({
    required this.course,
    required this.date,
    required this.unscheduled,
  });

  final Course course;
  final WeekDate? date;
  final bool unscheduled;

  static bool _isDoneForSheet(ScheduleTask task, DateTime today) {
    if (task.when case ScheduleOnDay(:final date) when task.repeat != null) {
      final target = task.occursOn(today) ? today : date;
      return task.isDoneOn(target);
    }
    return task.done;
  }

  static DateTime _toggleDayForSheet(ScheduleTask task, DateTime today) {
    if (task.when case ScheduleOnDay(:final date)) {
      return task.repeat != null && task.occursOn(today) ? today : date;
    }
    return today;
  }

  static List<ScheduleTask> _courseSchedules(
    List<ScheduleTask> tasks,
    Course course,
    DateTime today,
  ) {
    final ids = <String>{
      if (course.courseId.trim().isNotEmpty) course.courseId.trim(),
      if (course.id.trim().isNotEmpty) course.id.trim(),
      if (scheduleCourseId(course).trim().isNotEmpty)
        scheduleCourseId(course).trim(),
    };
    final nameKey = course.name.trim().toLowerCase();
    final matched = [
      for (final task in tasks)
        if ((task.courseId.trim().isNotEmpty &&
                ids.contains(task.courseId.trim())) ||
            (nameKey.isNotEmpty &&
                task.courseName.trim().toLowerCase() == nameKey))
          task,
    ];
    matched.sort((a, b) {
      final doneCmp =
          (_isDoneForSheet(a, today) ? 1 : 0) -
          (_isDoneForSheet(b, today) ? 1 : 0);
      if (doneCmp != 0) return doneCmp;
      final aDate = a.date;
      final bDate = b.date;
      if (aDate != null && bDate != null) {
        final dateCmp = aDate.compareTo(bDate);
        if (dateCmp != 0) return dateCmp;
        final timeCmp = (a.time ?? '99:99').compareTo(b.time ?? '99:99');
        if (timeCmp != 0) return timeCmp;
      } else if (aDate != null || bDate != null) {
        return aDate != null ? -1 : 1;
      }
      final createdCmp = a.createdAt.compareTo(b.createdAt);
      return createdCmp != 0 ? createdCmp : a.id.compareTo(b.id);
    });
    return matched;
  }

  static List<Course> _coursesForQuickAdd(WidgetRef ref, Course current) {
    final weekCourses = ref.read(timetableWeekProvider)?.snapshot.courses;
    List<Course> base;
    if (weekCourses != null && weekCourses.isNotEmpty) {
      base = weekCourses;
    } else {
      final appState = ref.read(appStateProvider).value;
      final selected = appState?.timetables[appState.selectedWeek];
      if (selected != null && selected.courses.isNotEmpty) {
        base = selected.courses;
      } else {
        base = const [];
        if (appState != null) {
          for (final table in appState.timetables.values) {
            if (table.courses.isNotEmpty) {
              base = table.courses;
              break;
            }
          }
        }
      }
    }
    final currentKey = scheduleCourseId(current).trim();
    if (current.name.trim().isEmpty || currentKey.isEmpty) {
      return base;
    }
    final alreadyPresent = base.any(
      (item) => scheduleCourseId(item).trim() == currentKey,
    );
    return alreadyPresent ? base : [current, ...base];
  }

  static String _taskSubtitle(
    AppLocalizations l10n,
    ScheduleTask task,
    DateTime today,
  ) {
    final datePart = switch (task.when) {
      ScheduleOnDay(:final date, :final time) =>
        time == null
            ? l10n.formatScheduleDateOrUnscheduled(date, today)
            : '${l10n.formatScheduleDateOrUnscheduled(date, today)} · $time',
      ScheduleUnscheduled() => l10n.formatScheduleDateOrUnscheduled(
        null,
        today,
      ),
    };
    return [
      datePart,
      if (task.category.trim().isNotEmpty)
        l10n.scheduleCategoryLabel(task.category),
      if (task.repeat case final repeat?) l10n.formatRepeatRule(repeat),
    ].join(' · ');
  }

  Future<void> _openQuickAdd(
    BuildContext context,
    WidgetRef ref,
    ScheduleController controller, {
    required DateTime Function() now,
    required DateTime today,
    required DateTime defaultDate,
  }) {
    final courseId = scheduleCourseId(course).trim();
    final courseName = course.name.trim();
    return showScheduleQuickAddSheet(
      context,
      controller: controller,
      defaultDate: defaultDate,
      today: today,
      now: now,
      categories: controller.data.categories,
      courses: _coursesForQuickAdd(ref, course),
      initialWhen: date != null ? ScheduleOnDay(defaultDate) : null,
      initialCourseId: courseId.isEmpty ? null : courseId,
      initialCourseName: courseName.isEmpty ? null : courseName,
    );
  }

  Widget _buildScheduleSection(
    BuildContext context,
    WidgetRef ref,
    AsyncValue<ScheduleController> controllerAsync, {
    required DateTime Function() now,
    required DateTime today,
    required DateTime defaultDate,
  }) {
    final l10n = context.l10n;
    final colorScheme = context.colorScheme;
    final controller = controllerAsync.value;
    if (controller == null) {
      return Padding(
        padding: const EdgeInsets.only(top: 16),
        child: TonalButton(
          key: const ValueKey(false),
          size: TonalButtonSize.section,
          glyph: AppGlyphs.add,
          label: l10n.timetableAddCourseScheduleAction,
          onPressed: null,
        ),
      );
    }
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final canAdd = controller.loaded;
        final related = canAdd
            ? _courseSchedules(controller.data.tasks, course, today)
            : const <ScheduleTask>[];
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (related.isNotEmpty) ...[
              ListHeader(title: l10n.timetableCourseSchedulesTitle),
              generateGroup([
                for (final task in related)
                  () {
                    final done = _isDoneForSheet(task, today);
                    final toggleDay = _toggleDayForSheet(task, today);
                    final taskTitle = task.title.trim().isEmpty
                        ? l10n.scheduleUntitled
                        : task.title.trim();
                    return DecorationListItem(
                      leading: Semantics(
                        label: l10n.scheduleMarkDoneSemantics(taskTitle),
                        child: Checkbox(
                          value: done,
                          isCircle: true,
                          onChanged: (_) => unawaited(
                            controller
                                .toggle(task.id, toggleDay)
                                .catchError((Object _) {}),
                          ),
                        ),
                      ),
                      title: Text(
                        taskTitle,
                        style: AppTextStyle.body
                            .of(context)
                            .copyWith(
                              color: done
                                  ? colorScheme.onSurfaceVariant
                                  : colorScheme.onSurface,
                              decoration: done
                                  ? TextDecoration.lineThrough
                                  : null,
                            ),
                      ),
                      subtitle: Text(
                        _taskSubtitle(l10n, task, today),
                        style: AppTextStyle.footnote
                            .of(context)
                            .toTabular
                            .copyWith(color: colorScheme.onSurfaceVariant),
                      ),
                      trailing: task.reminderMinutes != null
                          ? GlyphIcon(
                              HatuGlyphs.bell,
                              size: 16,
                              color: colorScheme.onSurfaceVariant,
                            )
                          : null,
                      onPressed: () => unawaited(
                        controller
                            .toggle(task.id, toggleDay)
                            .catchError((Object _) {}),
                      ),
                    );
                  }(),
              ]),
            ],
            Padding(
              padding: EdgeInsets.only(top: related.isEmpty ? 16 : 12),
              child: TonalButton(
                key: ValueKey(canAdd),
                size: TonalButtonSize.section,
                glyph: AppGlyphs.add,
                label: l10n.timetableAddCourseScheduleAction,
                onPressed: canAdd
                    ? () => unawaited(
                        _openQuickAdd(
                          context,
                          ref,
                          controller,
                          now: now,
                          today: today,
                          defaultDate: defaultDate,
                        ),
                      )
                    : null,
              ),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final colorScheme = context.colorScheme;
    final controllerAsync = ref.watch(scheduleControllerProvider);
    final nowFn = ref.read(timetableNowProvider);
    final today = scheduleDay(nowFn());
    final defaultDate = date != null
        ? calendarDay(date!.atSchoolTime())
        : today;
    final accent = subjectAccentColor(course.name, colorScheme.brightness);
    final hasClock =
        course.startTime.trim().isNotEmpty && course.endTime.trim().isNotEmpty;
    final timeLines = [
      formatPeriods(l10n, course.periods),
      hasClock
          ? '${course.startTime}–${course.endTime}'
          : l10n.timetableTimeUnknown,
    ].join('\n');
    final sortedWeeks = course.weekNumbers.toList()..sort();
    final weeksText = course.teachingWeeks.trim().isNotEmpty
        ? course.teachingWeeks
        : sortedWeeks.isNotEmpty
        ? sortedWeeks.join(l10n.timetablePeriodSeparator)
        : l10n.timetableFieldMissing;
    final rows = <(Glyph, String, String)>[
      (
        HatuGlyphs.calendar,
        l10n.timetableDetailDate,
        unscheduled && date == null && course.dayOfWeek == 0
            ? l10n.timetableUnscheduledPeriods
            : formatCourseDate(l10n, date, course.dayOfWeek),
      ),
      (AppGlyphs.clock, l10n.timetableDetailTime, timeLines),
      (
        HatuGlyphs.mapPin,
        l10n.timetableDetailLocation,
        course.location.trim().isEmpty
            ? l10n.timetableFieldMissing
            : course.location,
      ),
      (
        AppGlyphs.account,
        l10n.timetableDetailTeacher,
        course.teacher.trim().isEmpty
            ? l10n.timetableFieldMissing
            : course.teacher,
      ),
      (HatuGlyphs.calendarDays, l10n.timetableDetailWeeks, weeksText),
    ];
    return PageScaffold(
      title: course.name,
      body: Builder(
        builder: (context) => SingleChildScrollView(
          padding: context.listInsets.page(
            top: context.contentTopPadding,
            bottom: 20 + context.bottomInset,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              generateGroup([
                for (final (glyph, label, value) in rows)
                  DecorationListItem(
                    leading: GlyphIcon(glyph, color: accent),
                    title: Text(
                      label,
                      style: AppTextStyle.footnote
                          .of(context)
                          .copyWith(color: colorScheme.onSurfaceVariant),
                    ),
                    subtitle: Text(
                      value,
                      style: AppTextStyle.body
                          .of(context)
                          .copyWith(color: colorScheme.onSurface),
                    ),
                  ),
              ]),
              if (unscheduled)
                ListFooter(
                  text: l10n.timetableUnscheduledDescription,
                  last: controllerAsync.hasError,
                ),
              if (!controllerAsync.hasError)
                _buildScheduleSection(
                  context,
                  ref,
                  controllerAsync,
                  now: nowFn,
                  today: today,
                  defaultDate: defaultDate,
                ),
            ],
          ),
        ),
      ),
    );
  }
}
