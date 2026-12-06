import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hatucampushub/data/ai/ai_providers.dart';
import 'package:hatucampushub/data/app/app_providers.dart';
import 'package:hatucampushub/data/core/course.dart';
import 'package:hatucampushub/data/core/school_clock.dart';
import 'package:hatucampushub/data/core/week_date.dart';
import 'package:hatucampushub/data/core/week_timetable.dart';
import 'package:hatucampushub/data/homework/homework_aggregator.dart';
import 'package:hatucampushub/data/homework/homework_platform_runner.dart';
import 'package:hatucampushub/data/homework/homework_plugin.dart';
import 'package:hatucampushub/data/homework/homework_registry.dart';
import 'package:hatucampushub/data/homework/homework_time.dart';
import 'package:hatucampushub/data/homework/homework_transport.dart';
import 'package:hatucampushub/data/plugins/extension_executor.dart';
import 'package:hatucampushub/data/plugins/plugin_manager.dart';
import 'package:hatucampushub/data/plugins/plugin_package.dart';
import 'package:hatucampushub/data/plugins/runtime/plugin_timetable_store.dart';
import 'package:hatucampushub/data/reminder/schedule_focus_target.dart';
import 'package:hatucampushub/data/schedule/schedule_controller.dart';
import 'package:hatucampushub/data/schedule/schedule_homework_projection.dart';
import 'package:hatucampushub/data/schedule/schedule_models.dart';
import 'package:hatucampushub/data/schedule/schedule_provider.dart';
import 'package:hatucampushub/l10n/l10n.dart';
import 'package:hatucampushub/ui/feedback/app_message.dart';
import 'package:hatucampushub/ui/icons/icons.dart';
import 'package:hatucampushub/ui/page/collapsing_bar_switcher.dart';
import 'package:hatucampushub/ui/page/page_scaffold.dart';
import 'package:hatucampushub/views/features/feature_common.dart';
import 'package:hatucampushub/views/homework/homework_navigation.dart';
import 'package:hatucampushub/views/homework/homework_web_port.dart';
import 'package:hatucampushub/views/homework/homework_web_view.dart';
import 'package:hatucampushub/views/schedule/schedule_calendar_view.dart';
import 'package:hatucampushub/views/schedule/schedule_form_sheet.dart';
import 'package:hatucampushub/views/schedule/schedule_ai_import_view.dart';
import 'package:hatucampushub/views/schedule/schedule_quadrant_view.dart';
import 'package:hatucampushub/views/schedule/schedule_quick_add_sheet.dart';
import 'package:hatucampushub/views/schedule/schedule_task_tile.dart';
import 'package:hatucampushub/views/settings/ai_settings_view.dart';
import 'package:prism_ui/prism_ui.dart';

final scheduleNowProvider = Provider<DateTime Function()>(
  (ref) => DateTime.now,
);

const double _maxCollapsedScheduleSwitcherWidth = 188.0;

enum _ScheduleSection { calendar, quadrant }

Map<int, WeekTimetable>? _activeTimetableTables(WidgetRef ref) {
  final activeSuite = ref.read(activeTimetableSuiteProvider);
  final isPluginTimetable =
      activeSuite != null &&
      activeSuite.contributes.timetable?.driver != 'qiangzhi_app';
  if (isPluginTimetable) {
    return ref.read(pluginTimetableProvider).value?.report.tables;
  }
  return ref.read(appStateProvider).value?.timetables;
}

List<Course> _coursesFromTables(
  Map<int, WeekTimetable>? tables, {
  int? preferredWeek,
}) {
  if (tables == null || tables.isEmpty) {
    return const [];
  }
  final result = <Course>[];
  final seen = <String>{};
  void addTable(WeekTimetable? table) {
    if (table == null) return;
    for (final course in table.courses) {
      final key = '${scheduleCourseId(course)}:${course.name.trim()}';
      if (seen.add(key)) {
        result.add(course);
      }
    }
  }

  if (preferredWeek != null) {
    addTable(tables[preferredWeek]);
  }
  for (final table in tables.values) {
    addTable(table);
  }
  return result;
}

Future<void> openHookScheduleAdd(
  BuildContext context,
  WidgetRef ref,
  DateTime? day,
) async {
  final subscription = ref.listenManual(scheduleControllerProvider, (_, _) {});
  try {
    final controller = await ref.read(scheduleControllerProvider.future);
    if (!context.mounted || !ref.context.mounted) return;
    final now = ref.read(scheduleNowProvider);
    final today = scheduleDay(now());
    await showScheduleQuickAddSheet(
      context,
      controller: controller,
      defaultDate: day ?? today,
      today: today,
      now: now,
      categories: controller.data.categories,
      courses: _coursesFromTables(
        _activeTimetableTables(ref),
        preferredWeek: ref.read(appStateProvider).value?.selectedWeek,
      ),
    );
  } finally {
    subscription.close();
  }
}

class ScheduleAiImportEntry extends ConsumerWidget {
  const ScheduleAiImportEntry({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final controller = ref.watch(scheduleControllerProvider);
    return controller.when(
      data: (value) => ScheduleAiImportView(
        controller: value,
        now: ref.read(scheduleNowProvider),
        courses: _coursesFromTables(
          _activeTimetableTables(ref),
          preferredWeek: ref.read(appStateProvider).value?.selectedWeek,
        ),
        onOpenSettings: () async {
          await BaseNavigator.push<void>(context, const AiSettingsView());
          if (context.mounted) {
            ref
              ..invalidate(aiSettingsProvider)
              ..invalidate(scheduleAiConfiguredProvider);
          }
        },
      ),
      loading: () => PageScaffold(
        title: context.l10n.scheduleAiImportTitle,
        isLoading: true,
        body: const SizedBox.shrink(),
      ),
      error: (_, _) => PageScaffold(
        title: context.l10n.scheduleAiImportTitle,
        body: Center(
          child: TextButton(
            onPressed: () => ref.invalidate(scheduleControllerProvider),
            child: Text(context.l10n.aiHubRetry),
          ),
        ),
      ),
    );
  }
}

class ScheduleView extends ConsumerStatefulWidget {
  const ScheduleView({super.key, this.onOpenImportSettings});

  /// 供测试与外部替换的直达入口；缺省跳到「AI 接口」设置页。
  final Future<void> Function(BuildContext context)? onOpenImportSettings;

  @override
  ConsumerState<ScheduleView> createState() => _ScheduleViewState();
}

class _ScheduleViewState extends ConsumerState<ScheduleView>
    with WidgetsBindingObserver {
  ScheduleController? _lastController;
  var _controllerSerial = 0;

  var _section = _ScheduleSection.calendar;
  var _calendarMode = ScheduleCalendarMode.week;
  DateTime? _selectedDay;
  DateTime? _anchor;
  var _saveFailed = false;
  var _searching = false;
  var _searchQuery = '';
  var _guestMergePromptOpen = false;
  int? _lastHandledFocusSerial;
  String? _highlightedTaskId;
  String? _highlightedHomeworkKey;
  Timer? _dayTimer;
  DateTime? _trackedDay;

  final _calendarScroll = ScrollController();
  final _quadrantScroll = ScrollController();
  final _searchScroll = ScrollController();
  final _barCollapse = CollapsingBarController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!TickerMode.valuesOf(context).enabled) {
      _dayTimer?.cancel();
      _dayTimer = null;
      return;
    }
    // 切回日程页立即核对一次上海日期，不等下一次分钟对齐。
    _syncShanghaiDay();
    _dayTimer ??= _scheduleDayTick();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _tickShanghaiDay();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _dayTimer?.cancel();
    _calendarScroll.dispose();
    _quadrantScroll.dispose();
    _searchScroll.dispose();
    _barCollapse.dispose();
    super.dispose();
  }

  ScrollController _scrollControllerFor(_ScheduleSection section) =>
      switch (section) {
        _ScheduleSection.calendar => _calendarScroll,
        _ScheduleSection.quadrant => _quadrantScroll,
      };

  void _selectSection(_ScheduleSection next) {
    if (next == _section) {
      return;
    }
    setState(() => _section = next);
    // 目标视图的控制器此时还没挂上，提前写进度会把它归零；切完后再同步。
    _barCollapse.scheduleSyncFromController(
      () => _scrollControllerFor(_section),
    );
  }

  Timer _scheduleDayTick() {
    final now = _now();
    final delay =
        const Duration(minutes: 1) -
        Duration(
          seconds: now.second,
          milliseconds: now.millisecond,
          microseconds: now.microsecond,
        );
    return Timer(delay, () {
      _dayTimer = null;
      _tickShanghaiDay();
      if (mounted && TickerMode.valuesOf(context).enabled) {
        _dayTimer = _scheduleDayTick();
      }
    });
  }

  void _tickShanghaiDay() {
    if (_syncShanghaiDay() && mounted) {
      setState(() {});
    }
  }

  /// 随上海日期推进；仍跟随「今天」时选中日期跟着前进，否则保持用户所选。
  bool _syncShanghaiDay() {
    final today = scheduleDay(_now());
    final previous = _trackedDay;
    _trackedDay = today;
    if (previous == null || previous == today) {
      return false;
    }
    if (_selectedDay == null || _selectedDay == previous) {
      _selectedDay = null;
      _anchor = _calendarMode == ScheduleCalendarMode.month
          ? DateTime.utc(today.year, today.month, 1)
          : today;
    }
    return true;
  }

  void _trackController(ScheduleController? next) {
    if (identical(_lastController, next)) {
      return;
    }
    _lastController = next;
    _controllerSerial++;
    if (_saveFailed) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _saveFailed) {
          setState(() => _saveFailed = false);
        }
      });
    }
  }

  DateTime _now() => ref.read(scheduleNowProvider)();

  DateTime _today() => scheduleDay(_now());

  List<Course> _currentCourses() {
    final tables = _activeTimetableTables(ref);
    final selectedWeek = ref.read(appStateProvider).value?.selectedWeek;
    return _coursesFromTables(tables, preferredWeek: selectedWeek);
  }

  int? _teachingWeekFor({
    required Map<int, WeekTimetable>? tables,
    required ScheduleCalendarMode mode,
    required DateTime anchor,
    required DateTime selectedDay,
  }) {
    if (tables == null || tables.isEmpty) {
      return null;
    }
    int? matchDay(DateTime day) {
      final target = WeekDate.parse(dayText(day));
      for (final table in tables.values) {
        if (table.dates.contains(target)) {
          return table.week;
        }
      }
      return null;
    }

    if (mode == ScheduleCalendarMode.week) {
      final weekStart = anchor.subtract(Duration(days: anchor.weekday - 1));
      final weekEnd = weekStart.add(const Duration(days: 6));
      if (!selectedDay.isBefore(weekStart) && !selectedDay.isAfter(weekEnd)) {
        final matchedSelected = matchDay(selectedDay);
        if (matchedSelected != null) return matchedSelected;
      }
      for (var i = 0; i < 7; i++) {
        final matched = matchDay(weekStart.add(Duration(days: i)));
        if (matched != null) return matched;
      }
      return null;
    }

    if (selectedDay.year == anchor.year && selectedDay.month == anchor.month) {
      final matchedSelected = matchDay(selectedDay);
      if (matchedSelected != null) return matchedSelected;
    }
    return matchDay(DateTime.utc(anchor.year, anchor.month, 1));
  }

  Future<bool> _runMutation(
    ScheduleController controller,
    Future<void> Function() action,
  ) async {
    final serial = _controllerSerial;
    if (_saveFailed) {
      setState(() => _saveFailed = false);
    }
    try {
      await action();
      return true;
    } on Object {
      if (mounted &&
          serial == _controllerSerial &&
          identical(_lastController, controller)) {
        setState(() => _saveFailed = true);
      }
      return false;
    }
  }

  Future<void> _openImportSettings() async {
    final handler = widget.onOpenImportSettings;
    if (handler != null) {
      await handler(context);
    } else {
      await BaseNavigator.push<void>(context, const AiSettingsView());
    }
    if (mounted) {
      ref
        ..invalidate(aiSettingsProvider)
        ..invalidate(scheduleAiConfiguredProvider);
    }
  }

  Future<void> _openQuickAdd(
    ScheduleController controller, {
    required DateTime selectedDay,
    required DateTime today,
    required List<Course> courses,
  }) {
    return showScheduleQuickAddSheet(
      context,
      controller: controller,
      defaultDate: selectedDay,
      today: today,
      now: _now,
      categories: controller.data.categories,
      courses: courses,
    );
  }

  Future<void> _openTaskForm(
    ScheduleController controller, {
    ScheduleTask? initial,
    required DateTime defaultDate,
  }) async {
    final serial = _controllerSerial;
    final outcome = await showScheduleFormSheet(
      context,
      initial: initial,
      defaultDate: defaultDate,
      today: _today(),
      now: _now,
      categories: controller.data.categories,
      courses: _currentCourses(),
    );
    if (!mounted ||
        outcome == null ||
        serial != _controllerSerial ||
        !identical(_lastController, controller)) {
      return;
    }
    switch (outcome) {
      case ScheduleFormSaved(:final task):
        await _runMutation(controller, () => controller.saveTask(task));
      case ScheduleFormDeleted(:final id):
        await _runMutation(controller, () => controller.delete(id));
    }
  }

  Future<void> _rescheduleTask(
    ScheduleController controller,
    ScheduleTask task,
    DateTime today,
  ) async {
    final serial = _controllerSerial;
    final nextWhen = await showScheduleRescheduleSheet(
      context,
      task: task,
      today: today,
    );
    if (!mounted ||
        nextWhen == null ||
        serial != _controllerSerial ||
        !identical(_lastController, controller)) {
      return;
    }
    await _runMutation(
      controller,
      () => controller.rescheduleTask(task.id, nextWhen),
    );
  }

  Future<void> _rolloverOverdue(
    ScheduleController controller,
    DateTime today,
    List<AggregatedHomeworkTodo> todos,
  ) async {
    var moved = 0;
    final ok = await _runMutation(controller, () async {
      moved = await controller.rolloverOverdueToToday(today, todos, _now());
    });
    if (!mounted || !ok || moved <= 0) {
      return;
    }
    showAppToast(
      context,
      context.l10n.scheduleRolloverDoneToast(moved),
      level: BannerLevel.success,
    );
  }

  int? _deadlineMillisFor(UnifiedHomeworkTask task) {
    final deadline = task.deadline;
    if (deadline == null) {
      return null;
    }
    return shanghaiWallTime(
      deadline,
      deadline.hour,
      deadline.minute,
      deadline.second,
    ).millisecondsSinceEpoch;
  }

  HomeworkWebPort _webPort(
    String title, {
    Set<String> allowedHttpHostSuffixes = const {},
  }) =>
      InAppHomeworkWebPort((uri, userAgent, {required allowAttachments}) async {
        await BaseNavigator.push<String>(
          context,
          HomeworkWebView(
            title: title,
            uri: uri,
            userAgent: userAgent,
            allowAttachments: allowAttachments,
            allowedHttpHostSuffixes: allowedHttpHostSuffixes,
          ),
        );
      });

  Future<void> _openHomeworkItem(ProjectedHomeworkItem item) async {
    final l10n = context.l10n;
    final sessions = ref.read(homeworkEnabledSessionsProvider);
    final session = sessions.cast<HomeworkPlatformSession?>().firstWhere(
      (s) => s?.manifest.id == item.todo.task.pluginId,
      orElse: () => item.todo.session,
    );
    if (session == null) {
      return;
    }
    final task = item.todo.task;
    final course = item.todo.course;
    final port = _webPort(
      l10n.homeworkTaskDetails,
      allowedHttpHostSuffixes: task.allowAttachments
          ? const {}
          : session.manifest.trustedHttpHosts,
    );
    try {
      await session.openTaskDetail(port, course, task);
    } on FormatException {
      if (!mounted) return;
      await showFloatingDialog<void>(
        context: context,
        child: Builder(
          builder: (dialogContext) => AlertDialog(
            title: l10n.homeworkTaskDetails,
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(),
                child: Text(l10n.uiClose),
              ),
            ],
            child: Text(l10n.homeworkTaskUrlUnavailable),
          ),
        ),
      );
      return;
    }
    if (!mounted) return;
    final latestCourse = session.courses
        .cast<UnifiedHomeworkCourse?>()
        .firstWhere(
          (candidate) => candidate?.courseId == course.courseId,
          orElse: () => null,
        );
    if (latestCourse != null) {
      await runHomeworkRequest(() => session.refreshCourse(latestCourse));
    }
  }

  Future<void> _toggleHomeworkDone(
    ScheduleController controller,
    ProjectedHomeworkItem item,
    DateTime today,
  ) async {
    final overlay = item.overlay;
    final nextDisposition = item.isManuallyDone
        ? HomeworkOverlayDisposition.normal
        : HomeworkOverlayDisposition.manuallyDone;
    final nextOverlay = HomeworkScheduleOverlay(
      pluginId: item.todo.task.pluginId,
      taskId: item.todo.task.taskId,
      plannedDate: overlay?.plannedDate,
      plannedTime: overlay?.plannedTime,
      reminderMinutes: overlay?.reminderMinutes,
      disposition: nextDisposition,
      titleSnapshot: item.todo.task.title,
      courseSnapshot: item.todo.course.title,
      deadlineMillis: _deadlineMillisFor(item.todo.task),
      updatedAt: _now().millisecondsSinceEpoch,
      doneDate: nextDisposition == HomeworkOverlayDisposition.manuallyDone
          ? today
          : null,
    );
    await _runMutation(
      controller,
      () => controller.upsertHomeworkOverlay(nextOverlay),
    );
  }

  Future<void> _planHomework(
    ScheduleController controller,
    ProjectedHomeworkItem item,
    DateTime today,
  ) async {
    final serial = _controllerSerial;
    final plan = await showHomeworkPlanSheet(context, item: item, today: today);
    if (!mounted ||
        plan == null ||
        serial != _controllerSerial ||
        !identical(_lastController, controller)) {
      return;
    }
    final existing = item.overlay;
    final nextOverlay = HomeworkScheduleOverlay(
      pluginId: item.todo.task.pluginId,
      taskId: item.todo.task.taskId,
      plannedDate: plan.plannedDate,
      plannedTime: plan.plannedTime,
      reminderMinutes: plan.reminderMinutes,
      disposition: existing?.disposition ?? HomeworkOverlayDisposition.normal,
      titleSnapshot: item.todo.task.title,
      courseSnapshot: item.todo.course.title,
      deadlineMillis: _deadlineMillisFor(item.todo.task),
      updatedAt: _now().millisecondsSinceEpoch,
      doneDate: existing?.doneDate,
    );
    await _runMutation(
      controller,
      () => controller.upsertHomeworkOverlay(nextOverlay),
    );
  }

  Future<void> _clearHomeworkPlan(
    ScheduleController controller,
    ProjectedHomeworkItem item,
  ) async {
    final existing = item.overlay;
    if (existing == null) {
      return;
    }
    final deadlineMillis =
        _deadlineMillisFor(item.todo.task) ?? existing.deadlineMillis;
    final nextOverlay = HomeworkScheduleOverlay(
      pluginId: item.todo.task.pluginId,
      taskId: item.todo.task.taskId,
      plannedDate: null,
      plannedTime: null,
      reminderMinutes: deadlineMillis == null ? null : existing.reminderMinutes,
      disposition: existing.disposition,
      titleSnapshot: item.todo.task.title,
      courseSnapshot: item.todo.course.title,
      deadlineMillis: deadlineMillis,
      updatedAt: _now().millisecondsSinceEpoch,
      doneDate: existing.doneDate,
    );
    await _runMutation(
      controller,
      () => controller.upsertHomeworkOverlay(nextOverlay),
    );
  }

  Future<void> _ignoreHomework(
    ScheduleController controller,
    ProjectedHomeworkItem item,
  ) async {
    final l10n = context.l10n;
    final existing = item.overlay;
    final nextOverlay = HomeworkScheduleOverlay(
      pluginId: item.todo.task.pluginId,
      taskId: item.todo.task.taskId,
      plannedDate: existing?.plannedDate,
      plannedTime: existing?.plannedTime,
      reminderMinutes: null,
      disposition: HomeworkOverlayDisposition.ignored,
      titleSnapshot: item.todo.task.title,
      courseSnapshot: item.todo.course.title,
      deadlineMillis: _deadlineMillisFor(item.todo.task),
      updatedAt: _now().millisecondsSinceEpoch,
    );
    final ok = await _runMutation(
      controller,
      () => controller.upsertHomeworkOverlay(nextOverlay),
    );
    if (mounted && ok) {
      showAppToast(
        context,
        l10n.scheduleHomeworkIgnoredToast(item.todo.task.title),
        level: BannerLevel.info,
      );
    }
  }

  void _maybeShowGuestMergeDialog(ScheduleController controller) {
    if (_guestMergePromptOpen ||
        !mounted ||
        controller.isGuest ||
        controller.pendingGuestCount <= 0) {
      return;
    }
    _guestMergePromptOpen = true;
    final serial = _controllerSerial;
    final count = controller.pendingGuestCount;
    unawaited(() async {
      try {
        final choice = await showFloatingDialog<bool>(
          context: context,
          child: Builder(
            builder: (dialogContext) {
              final l10n = dialogContext.l10n;
              return AlertDialog(
                title: l10n.scheduleGuestMergeTitle,
                actions: [
                  TextButton(
                    onPressed: () => Navigator.of(dialogContext).pop(false),
                    child: Text(l10n.scheduleGuestMergeDiscard),
                  ),
                  TextButton(
                    onPressed: () => Navigator.of(dialogContext).pop(true),
                    child: Text(l10n.scheduleGuestMergeConfirm),
                  ),
                ],
                child: Text(l10n.scheduleGuestMergeBodyTemplate(count)),
              );
            },
          ),
        );
        if (!mounted ||
            choice == null ||
            serial != _controllerSerial ||
            !identical(_lastController, controller)) {
          return;
        }
        await _runMutation(
          controller,
          () => controller.resolveGuestMerge(merge: choice),
        );
      } finally {
        _guestMergePromptOpen = false;
      }
    }());
  }

  DateTime? _tryParseDay(String? raw) {
    if (raw == null || raw.trim().isEmpty) {
      return null;
    }
    try {
      return parseDay(raw);
    } on FormatException {
      return null;
    }
  }

  void _consumeFocusTarget({
    required ScheduleController controller,
    required ScheduleFocusTarget target,
    required List<AggregatedHomeworkTodo> todos,
    required DateTime today,
  }) {
    final matches = controller.isGuest
        ? target.matchesAccount(controller.owner.reminderRevisionKey)
        : target.matchesAccount(controller.account);
    if (!matches || target.serial == _lastHandledFocusSerial) {
      return;
    }
    _lastHandledFocusSerial = target.serial;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final explicitDate = _tryParseDay(target.dateText);
      DateTime? resolvedDate = explicitDate;
      String? nextTaskId;
      String? nextHwKey;

      if (target.itemId.startsWith('hw:')) {
        final parts = target.itemId.split(':');
        if (parts.length == 3) {
          final pluginId = Uri.decodeComponent(parts[1]);
          final taskId = Uri.decodeComponent(parts[2]);
          nextHwKey = '$pluginId:$taskId';
          final overlay =
              controller.data.homeworkOverlays['$pluginId\u0000$taskId'];
          final todo = todos.cast<AggregatedHomeworkTodo?>().firstWhere(
            (item) =>
                item?.task.pluginId == pluginId && item?.task.taskId == taskId,
            orElse: () => null,
          );
          final deadlineDay = todo?.task.deadline == null
              ? null
              : calendarDay(wallTime(todo!.task.deadline!));
          resolvedDate ??= overlay?.plannedDate ?? deadlineDay;
        }
      } else {
        final task = controller.data.tasks.cast<ScheduleTask?>().firstWhere(
          (item) => item?.id == target.itemId,
          orElse: () => null,
        );
        if (task != null) {
          nextTaskId = task.id;
          resolvedDate ??= task.date;
        }
      }

      final targetDay = calendarDay(resolvedDate ?? today);
      setState(() {
        _section = _ScheduleSection.calendar;
        _selectedDay = targetDay;
        _anchor = _calendarMode == ScheduleCalendarMode.month
            ? DateTime.utc(targetDay.year, targetDay.month, 1)
            : targetDay;
        _highlightedTaskId = nextTaskId;
        _highlightedHomeworkKey = nextHwKey;
      });
      ref
          .read(scheduleFocusTargetProvider.notifier)
          .clear(serial: target.serial);
    });
  }

  void _selectDay(DateTime date) {
    final day = calendarDay(date);
    setState(() {
      _selectedDay = day;
      _anchor = _calendarMode == ScheduleCalendarMode.month
          ? DateTime.utc(day.year, day.month, 1)
          : day;
      _highlightedTaskId = null;
      _highlightedHomeworkKey = null;
    });
  }

  void _setAnchor(DateTime anchorDay) {
    final day = calendarDay(anchorDay);
    setState(() {
      _anchor = _calendarMode == ScheduleCalendarMode.month
          ? DateTime.utc(day.year, day.month, 1)
          : day;
    });
  }

  void _switchCalendarMode(ScheduleCalendarMode mode, DateTime selectedDay) {
    setState(() {
      _calendarMode = mode;
      _anchor = mode == ScheduleCalendarMode.month
          ? DateTime.utc(selectedDay.year, selectedDay.month, 1)
          : selectedDay;
    });
  }

  void _jumpToday(DateTime today) {
    setState(() {
      _selectedDay = today;
      _anchor = _calendarMode == ScheduleCalendarMode.month
          ? DateTime.utc(today.year, today.month, 1)
          : today;
    });
  }

  Widget? _buildTopNotice(
    BuildContext context, {
    required ScheduleController controller,
    required bool authenticated,
  }) {
    final l10n = context.l10n;
    final colorScheme = context.colorScheme;
    final isGuest = controller.account.trim().isEmpty && !authenticated;
    final items = <Widget>[];
    if (_saveFailed) {
      items.add(
        Semantics(
          liveRegion: true,
          child: Card(
            radius: AppCorner.lg,
            inert: true,
            padding: figureCardPadding,
            child: Row(
              spacing: 10,
              children: [
                GlyphIcon(AppGlyphs.error, size: 18, color: colorScheme.error),
                Expanded(
                  child: Text(
                    l10n.scheduleSaveFailedWithReload,
                    style: AppTextStyle.footnote
                        .of(context, emphasized: true)
                        .copyWith(color: colorScheme.error),
                  ),
                ),
                TextButton(
                  onPressed: () {
                    setState(() => _saveFailed = false);
                    unawaited(controller.reload().catchError((Object _) {}));
                  },
                  child: Text(l10n.scheduleReloadAction),
                ),
              ],
            ),
          ),
        ),
      );
    }
    if (isGuest) {
      items.add(
        Card(
          radius: AppCorner.lg,
          inert: true,
          padding: figureCardPadding,
          child: Row(
            spacing: 10,
            children: [
              GlyphIcon(
                AppGlyphs.info,
                size: 18,
                color: colorScheme.onSurfaceVariant,
              ),
              Expanded(
                child: Text(
                  l10n.scheduleGuestNotice,
                  style: AppTextStyle.footnote
                      .of(context)
                      .copyWith(color: colorScheme.onSurfaceVariant),
                ),
              ),
              TextButton(
                onPressed: () => openSchoolWebLogin(ref),
                child: Text(l10n.coreProfileLogin),
              ),
            ],
          ),
        ),
      );
    }
    if (items.isEmpty) {
      return null;
    }
    if (items.length == 1) {
      return items.single;
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 8,
      children: items,
    );
  }

  Widget _buildSearchBody(
    BuildContext context, {
    required ScheduleController controller,
    required List<AggregatedHomeworkTodo> todos,
    required DateTime today,
    required double undoPadding,
  }) {
    final l10n = context.l10n;
    final nowMoment = _now();
    final hasQuery = _searchQuery.trim().isNotEmpty;
    final taskMatches = hasQuery
        ? controller.data.searchTasks(_searchQuery).tasks
        : const <ScheduleTask>[];
    final hwMatches = hasQuery
        ? searchHomeworks(
            query: _searchQuery,
            todos: todos,
            overlays: controller.data.homeworkOverlays,
            now: nowMoment,
            today: today,
          )
        : const <ProjectedHomeworkItem>[];
    final total = hwMatches.length + taskMatches.length;

    return CustomScrollView(
      controller: _searchScroll,
      slivers: [
        SliverPadding(
          padding: EdgeInsets.fromLTRB(
            context.listInsets.leading,
            context.contentTopPadding,
            context.listInsets.trailing,
            context.bottomInset + undoPadding + 24,
          ),
          sliver: total == 0
              ? SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(
                    child: IntrinsicHeight(
                      child: NullStatus(
                        label: hasQuery
                            ? l10n.scheduleSearchEmpty
                            : l10n.scheduleSearchHint,
                        illustration: hasQuery
                            ? const ScheduleIllustration()
                            : const ScheduleIllustration(glyph: Glyphs.search),
                      ),
                    ),
                  ),
                )
              : SliverList.separated(
                  itemCount: total,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    if (index < hwMatches.length) {
                      final item = hwMatches[index];
                      final itemKey =
                          '${item.todo.task.pluginId}:${item.todo.task.taskId}';
                      return ScheduleHomeworkTile(
                        key: ValueKey('search:hw:$itemKey'),
                        item: item,
                        today: today,
                        now: nowMoment,
                        highlighted: _highlightedHomeworkKey == itemKey,
                        onToggleDone: () => unawaited(
                          _toggleHomeworkDone(controller, item, today),
                        ),
                        onOpen: () => unawaited(_openHomeworkItem(item)),
                        onPlan: () =>
                            unawaited(_planHomework(controller, item, today)),
                        onClearPlan: item.overlay?.plannedDate == null
                            ? null
                            : () => unawaited(
                                _clearHomeworkPlan(controller, item),
                              ),
                        onIgnore: () =>
                            unawaited(_ignoreHomework(controller, item)),
                      );
                    }
                    final task = taskMatches[index - hwMatches.length];
                    final taskDay = task.date ?? today;
                    final overdueDays =
                        (!task.done &&
                            task.date != null &&
                            task.date!.isBefore(today))
                        ? today.difference(task.date!).inDays
                        : 0;
                    final occ = (
                      task: task,
                      date: taskDay,
                      overdueDays: overdueDays,
                    );
                    return ScheduleTaskTile(
                      key: ValueKey('search:task:${task.id}'),
                      occurrence: occ,
                      today: today,
                      highlighted: _highlightedTaskId == task.id,
                      onToggleDone: () => unawaited(
                        _runMutation(
                          controller,
                          () => controller.toggle(task.id, taskDay),
                        ),
                      ),
                      onEdit: () => unawaited(
                        _openTaskForm(
                          controller,
                          initial: task,
                          defaultDate: task.date ?? today,
                        ),
                      ),
                      onDelete: () => unawaited(
                        _runMutation(
                          controller,
                          () => controller.delete(task.id, allowUndo: true),
                        ),
                      ),
                      onToggleSubtask: (subtaskId) => unawaited(
                        _runMutation(
                          controller,
                          () => controller.toggleSubtask(task.id, subtaskId),
                        ),
                      ),
                      onReschedule: () =>
                          unawaited(_rescheduleTask(controller, task, today)),
                    );
                  },
                ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final appState = ref.watch(
      appStateProvider.select(
        (s) => (
          restoring: s.value?.restoring ?? false,
          authenticated: s.value?.authenticated ?? false,
          timetables: s.value?.timetables,
          selectedWeek: s.value?.selectedWeek,
        ),
      ),
    );
    final activeSuite = ref.watch(activeTimetableSuiteProvider);
    final isPluginTimetable =
        activeSuite != null &&
        activeSuite.contributes.timetable?.driver != 'qiangzhi_app';
    final pluginTables = isPluginTimetable
        ? ref.watch(pluginTimetableProvider).value?.report.tables
        : null;
    final tables = isPluginTimetable ? pluginTables : appState.timetables;
    final courses = _coursesFromTables(
      tables,
      preferredWeek: appState.selectedWeek,
    );

    final controllerAsync = ref.watch(scheduleControllerProvider);
    const addTarget = 'host:schedule:add';
    final appearance = PluginExtensionExecutor.watchAppearance(ref, addTarget);
    final menuExtensions = ref.watch(
      activeExtensionPluginsProvider.select(
        (items) => items
            .where(
              (item) => item.spec.mount == ExtensionMountPoint.scheduleMenu,
            )
            .toList(),
      ),
    );
    final barExtensions = ref.watch(scheduleBarExtensionsProvider);
    final homeworkTodos = ref.watch(homeworkAggregatedTodosProvider);
    final focusTarget = ref.watch(scheduleFocusTargetProvider);
    final today = scheduleDay(ref.watch(scheduleNowProvider)());
    _trackedDay ??= today;

    final controller = controllerAsync.value;
    _trackController(controller);

    if (controllerAsync.hasError) {
      if (_barCollapse.value != 0) {
        _barCollapse.reset();
      }
      return PageScaffold(
        title: l10n.coreTabSchedule,
        body: Builder(
          builder: (context) => Padding(
            padding: EdgeInsets.only(
              top: context.contentTopPadding,
              bottom: context.bottomInset,
            ),
            child: NullStatus(
              label: l10n.scheduleRestoreFailed,
              illustration: const ScheduleIllustration(isError: true),
              action: FilledButton(
                onPressed: () => ref.invalidate(scheduleControllerProvider),
                child: Text(l10n.scheduleReloadAction),
              ),
            ),
          ),
        ),
      );
    }

    if (appState.restoring || controllerAsync.isLoading || controller == null) {
      if (_barCollapse.value != 0) {
        _barCollapse.reset();
      }
      return PageScaffold(
        title: l10n.coreTabSchedule,
        isLoading: true,
        body: const Center(child: ActivityIndicator()),
      );
    }

    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        if (!controller.loaded) {
          if (_barCollapse.value != 0) {
            _barCollapse.reset();
          }
          return PageScaffold(
            title: l10n.coreTabSchedule,
            isLoading: true,
            body: const Center(child: ActivityIndicator()),
          );
        }

        if (!controller.isGuest &&
            controller.pendingGuestCount > 0 &&
            !_guestMergePromptOpen) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            _maybeShowGuestMergeDialog(controller);
          });
        }

        if (focusTarget != null) {
          _consumeFocusTarget(
            controller: controller,
            target: focusTarget,
            todos: homeworkTodos,
            today: today,
          );
        }

        final selectedDay = _selectedDay ?? today;
        final anchor =
            _anchor ??
            (_calendarMode == ScheduleCalendarMode.month
                ? DateTime.utc(selectedDay.year, selectedDay.month, 1)
                : selectedDay);
        final teachingWeek = _teachingWeekFor(
          tables: tables,
          mode: _calendarMode,
          anchor: anchor,
          selectedDay: selectedDay,
        );
        final undoTask = controller.undoTask;
        final topNotice = _buildTopNotice(
          context,
          controller: controller,
          authenticated: appState.authenticated,
        );

        void onAdd() => unawaited(
          PluginExtensionExecutor.openTarget(
            context,
            ref,
            addTarget,
            day: selectedDay,
            openOriginal: () => _openQuickAdd(
              controller,
              selectedDay: selectedDay,
              today: today,
              courses: courses,
            ),
          ),
        );
        final replaceAdd = appearance?.replaceBlock == true;
        final addGlyph = appearance?.iconName == null
            ? AppGlyphs.add
            : PluginExtensionExecutor.glyphFor(appearance!.iconName!);
        final addLabel = appearance?.label ?? l10n.scheduleAddAction;
        final primaryAction = replaceAdd
            ? null
            : IconButtonData(
                glyph: addGlyph,
                tooltip: addLabel,
                onPressed: onAdd,
              );
        final extraIconActions = <IconButtonData>[
          for (final ext in barExtensions)
            IconButtonData(
              glyph: PluginExtensionExecutor.glyphFor(ext.spec.iconName),
              tooltip: ext.spec.label,
              onPressed: () =>
                  unawaited(PluginExtensionExecutor.execute(context, ref, ext)),
            ),
        ];
        final menuItems = <PopupMenuItem>[
          for (final ext in menuExtensions)
            PopupMenuItem(
              glyph: PluginExtensionExecutor.glyphFor(ext.spec.iconName),
              label: ext.spec.label,
              onPressed: () =>
                  unawaited(PluginExtensionExecutor.execute(context, ref, ext)),
            ),
        ];
        final barSlots = countCollapsingBarActionSlots(
          hasSearch: true,
          widgetCount: replaceAdd ? 1 : 0,
          primaryAction: primaryAction,
          iconActions: extraIconActions,
          menuItems: menuItems,
        );

        return CollapsingBarOverlay(
          controller: _barCollapse,
          trailingReservedWidth: collapsingBarTrailingWidth(
            context,
            buttonCount: barSlots.buttonCount,
            groupCount: barSlots.groupCount,
          ),
          maxCollapsedWidth: _maxCollapsedScheduleSwitcherWidth,
          switcherBuilder: _searching
              ? null
              : (context, metrics) =>
                    LiquidGlassSegmentedControl<_ScheduleSection>(
                      segments: [
                        (_ScheduleSection.calendar, l10n.scheduleViewCalendar),
                        (_ScheduleSection.quadrant, l10n.scheduleViewQuadrant),
                      ],
                      value: _section,
                      compact: metrics.width < 168,
                      onChanged: _selectSection,
                    ),
          child: PageScaffold(
            titleWidget: CollapsingBarTitle(
              progress: _barCollapse,
              title: l10n.coreTabSchedule,
            ),
            searchState: AppBarSearchState(
              query: _searching ? _searchQuery : null,
              hintText: l10n.scheduleSearchHint,
              onSearchingChanged: (searching) {
                setState(() {
                  _searching = searching;
                  if (!searching) {
                    _searchQuery = '';
                  }
                });
                if (!searching) {
                  _barCollapse.scheduleSyncFromController(
                    () => _scrollControllerFor(_section),
                  );
                } else {
                  _barCollapse.reset();
                }
              },
              onSearch: (query) => setState(() => _searchQuery = query),
            ),
            actions: [
              if (replaceAdd)
                Semantics(
                  label: addLabel,
                  child: FilledButton(
                    onPressed: onAdd,
                    child: GlyphIcon(addGlyph),
                  ),
                ),
            ],
            primaryAction: primaryAction,
            iconActions: extraIconActions,
            menuItems: menuItems,
            body: Builder(
              builder: (context) {
                final undoPadding = undoTask == null ? 0.0 : 68.0;
                final importPadding = _searching ? 0.0 : 64.0;
                return CollapsingBarScrollObserver(
                  controller: _barCollapse,
                  child: Stack(
                    children: [
                      if (_searching)
                        _buildSearchBody(
                          context,
                          controller: controller,
                          todos: homeworkTodos,
                          today: today,
                          undoPadding: undoPadding,
                        )
                      else
                        switch (_section) {
                          _ScheduleSection.calendar => ScheduleCalendarView(
                            data: controller.data,
                            today: today,
                            now: _now,
                            mode: _calendarMode,
                            anchor: anchor,
                            selectedDay: selectedDay,
                            teachingWeek: teachingWeek,
                            homeworkTodos: homeworkTodos,
                            highlightedTaskId: _highlightedTaskId,
                            highlightedHomeworkKey: _highlightedHomeworkKey,
                            scrollController: _calendarScroll,
                            onModeChanged: (mode) =>
                                _switchCalendarMode(mode, selectedDay),
                            onAnchorChanged: _setAnchor,
                            onSelectedDayChanged: _selectDay,
                            onJumpToday: () => _jumpToday(today),
                            onToggleDone: (task, date) => unawaited(
                              _runMutation(
                                controller,
                                () => controller.toggle(task.id, date),
                              ),
                            ),
                            onEditTask: (task) => unawaited(
                              _openTaskForm(
                                controller,
                                initial: task,
                                defaultDate: task.date ?? selectedDay,
                              ),
                            ),
                            onDeleteTask: (task) => unawaited(
                              _runMutation(
                                controller,
                                () =>
                                    controller.delete(task.id, allowUndo: true),
                              ),
                            ),
                            onToggleSubtask: (task, subtaskId) => unawaited(
                              _runMutation(
                                controller,
                                () => controller.toggleSubtask(
                                  task.id,
                                  subtaskId,
                                ),
                              ),
                            ),
                            onRescheduleTask: (task) => unawaited(
                              _rescheduleTask(controller, task, today),
                            ),
                            onRolloverOverdue: () => unawaited(
                              _rolloverOverdue(
                                controller,
                                today,
                                homeworkTodos,
                              ),
                            ),
                            onToggleHomeworkDone: (item) => unawaited(
                              _toggleHomeworkDone(controller, item, today),
                            ),
                            onOpenHomework: (item) =>
                                unawaited(_openHomeworkItem(item)),
                            onPlanHomework: (item) => unawaited(
                              _planHomework(controller, item, today),
                            ),
                            onClearHomeworkPlan: (item) =>
                                unawaited(_clearHomeworkPlan(controller, item)),
                            onIgnoreHomework: (item) =>
                                unawaited(_ignoreHomework(controller, item)),
                            topNotice: topNotice,
                            topExtraPadding: collapsingBarExtraTopPadding,
                            bottomExtraPadding: undoPadding + importPadding,
                          ),
                          _ScheduleSection.quadrant => ScheduleQuadrantView(
                            data: controller.data,
                            today: today,
                            selectedDay: selectedDay,
                            highlightedTaskId: _highlightedTaskId,
                            scrollController: _quadrantScroll,
                            onJumpToday: () => _jumpToday(today),
                            onToggleDone: (task, date) => unawaited(
                              _runMutation(
                                controller,
                                () => controller.toggle(task.id, date),
                              ),
                            ),
                            onEditTask: (task) => unawaited(
                              _openTaskForm(
                                controller,
                                initial: task,
                                defaultDate: task.date ?? selectedDay,
                              ),
                            ),
                            onDeleteTask: (task) => unawaited(
                              _runMutation(
                                controller,
                                () =>
                                    controller.delete(task.id, allowUndo: true),
                              ),
                            ),
                            onToggleSubtask: (task, subtaskId) => unawaited(
                              _runMutation(
                                controller,
                                () => controller.toggleSubtask(
                                  task.id,
                                  subtaskId,
                                ),
                              ),
                            ),
                            onRescheduleTask: (task) => unawaited(
                              _rescheduleTask(controller, task, today),
                            ),
                            topNotice: topNotice,
                            topExtraPadding: collapsingBarExtraTopPadding,
                            bottomExtraPadding: undoPadding + importPadding,
                          ),
                        },
                      if (!_searching)
                        PositionedDirectional(
                          end: context.listInsets.margin,
                          bottom: context.bottomInset + undoPadding + 12,
                          child: IconButton.filled(
                            key: const ValueKey('schedule-ai-import'),
                            tooltip: l10n.scheduleAiImportTitle,
                            style: const ButtonStyle(
                              fixedSize: Size.square(48),
                              shape: AppShape.full,
                            ),
                            onPressed: () => unawaited(
                              BaseNavigator.push<void>(
                                context,
                                ScheduleAiImportView(
                                  controller: controller,
                                  now: _now,
                                  courses: courses,
                                  onOpenSettings: _openImportSettings,
                                ),
                              ),
                            ),
                            icon: const GlyphIcon(HatuGlyphs.calendarCheck),
                          ),
                        ),
                      if (undoTask != null)
                        PositionedDirectional(
                          start: context.listInsets.margin,
                          end: context.listInsets.margin,
                          bottom: context.bottomInset + 12,
                          child: _ScheduleUndoBar(
                            title: undoTask.title.trim().isEmpty
                                ? l10n.scheduleUntitled
                                : undoTask.title.trim(),
                            onUndo: () => unawaited(
                              _runMutation(controller, controller.undo),
                            ),
                          ),
                        ),
                    ],
                  ),
                );
              },
            ),
          ),
        );
      },
    );
  }
}

class _ScheduleUndoBar extends StatelessWidget {
  const _ScheduleUndoBar({required this.title, required this.onUndo});

  final String title;
  final VoidCallback onUndo;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colorScheme = context.colorScheme;
    final surface = SurfaceLevel.floatingOf(colorScheme);

    return Semantics(
      liveRegion: true,
      child: Surface(
        color: surface.colorOf(colorScheme),
        shadowColor: colorScheme.shadow.withValues(alpha: 0.35),
        elevation: 3,
        shape: AppShape.xl,
        child: SurfaceScope(
          level: surface,
          child: Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(16, 6, 8, 6),
            child: Row(
              spacing: 8,
              children: [
                Expanded(
                  child: Text(
                    l10n.scheduleDeletedTemplate(title),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyle.subheadline
                        .of(context, emphasized: true)
                        .copyWith(color: colorScheme.onSurface),
                  ),
                ),
                TextButton.icon(
                  onPressed: onUndo,
                  icon: const GlyphIcon(AppGlyphs.undo, size: 16),
                  label: Text(l10n.scheduleUndoAction),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
