import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hatucampushub/app/appearance_preferences.dart';
import 'package:hatucampushub/data/app/app_controller.dart';
import 'package:hatucampushub/data/app/app_providers.dart';
import 'package:hatucampushub/data/app/sync_status.dart';
import 'package:hatucampushub/data/core/course.dart';
import 'package:hatucampushub/data/core/week_date.dart';
import 'package:hatucampushub/data/notice/notice_provider.dart';
import 'package:hatucampushub/data/plugins/extension_executor.dart';
import 'package:hatucampushub/data/plugins/plugin_manager.dart';
import 'package:hatucampushub/data/plugins/plugin_package.dart';
import 'package:hatucampushub/data/plugins/runtime/plugin_timetable_store.dart';
import 'package:hatucampushub/data/timetable/timetable_preferences.dart';
import 'package:hatucampushub/data/timetable/timetable_week.dart';
import 'package:hatucampushub/data/timetable/week_swipe_sequence.dart';
import 'package:hatucampushub/l10n/l10n.dart';
import 'package:hatucampushub/ui/icons/icons.dart';
import 'package:hatucampushub/ui/page/collapsing_bar_switcher.dart';
import 'package:hatucampushub/ui/page/page_scaffold.dart';
import 'package:hatucampushub/views/features/notice_view.dart';
import 'package:hatucampushub/views/login/ai_schedule_import_web_view.dart';
import 'package:hatucampushub/views/settings/plugins_view.dart';
import 'package:hatucampushub/views/timetable/timetable_format.dart';
import 'package:hatucampushub/views/timetable/timetable_grid_view.dart';
import 'package:hatucampushub/views/timetable/timetable_modals.dart';
import 'package:hatucampushub/views/timetable/timetable_timeline_view.dart';
import 'package:prism_ui/prism_ui.dart';

const double _maxCollapsedWeekCapsuleWidth = 208.0;

class TimetablePage extends ConsumerStatefulWidget {
  const TimetablePage({super.key});

  @override
  ConsumerState<TimetablePage> createState() => _TimetablePageState();
}

class _TimetablePageState extends ConsumerState<TimetablePage> {
  final _gridVertical = ScrollController();
  final _gridHorizontal = ScrollController();
  final _weekTimelineScroll = ScrollController();
  final _dayTimelineScroll = ScrollController();
  final _dayStripScroll = ScrollController();
  final _barCollapse = CollapsingBarController();

  var _selectedDay = DateTime.monday;
  var _dayDirection = 1;
  int? _lastWeekNumber;
  var _weekDirection = 1;
  var _dayInitialized = false;
  var _lastTodayVersion = 0;
  String? _lastReminderToken;
  TimetableView? _lastView;
  var _viewSaveFailed = false;
  var _weekSwipes = WeekSwipeSequence();

  // 原始指针跟踪：与网格横纵滚动并存，用于左右滑切周。
  final _activePointers = <int>{};
  int? _swipePointer;
  Offset? _swipeDownPosition;
  Duration? _swipeDownTime;
  double _gridHorizontalAtDown = 0;
  var _swipeCancelled = false;

  Timer? _clockTimer;
  WeekDate? _lastRenderedToday;
  var _lastRenderedWeekContainsToday = false;
  var _pluginTodayVersion = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!TickerMode.valuesOf(context).enabled) {
      _clockTimer?.cancel();
      _clockTimer = null;
    } else if (_clockTimer == null) {
      _scheduleMinuteTick();
    }
  }

  void _scheduleMinuteTick() {
    final now = _now();
    final delay =
        const Duration(minutes: 1) -
        Duration(
          seconds: now.second,
          milliseconds: now.millisecond,
          microseconds: now.microsecond,
        );
    _clockTimer = Timer(delay, () {
      if (!mounted) return;
      final currentToday = WeekDate.today(_now());
      final dayRolledOver = currentToday != _lastRenderedToday;
      final needsMinuteProgress =
          _lastView != TimetableView.weekGrid && _lastRenderedWeekContainsToday;
      if (dayRolledOver || needsMinuteProgress) {
        setState(() {});
      }
      _scheduleMinuteTick();
    });
  }

  @override
  void dispose() {
    _clockTimer?.cancel();
    _gridVertical.dispose();
    _gridHorizontal.dispose();
    _weekTimelineScroll.dispose();
    _dayTimelineScroll.dispose();
    _dayStripScroll.dispose();
    _barCollapse.dispose();
    super.dispose();
  }

  DateTime _now() => ref.read(timetableNowProvider)();

  ScrollController _verticalControllerFor(TimetableView view) => switch (view) {
    TimetableView.weekGrid => _gridVertical,
    TimetableView.weekTimeline => _weekTimelineScroll,
    TimetableView.day => _dayTimelineScroll,
  };

  void _updateSelectedDay(int nextDay) {
    if (nextDay != _selectedDay) {
      _dayDirection = nextDay > _selectedDay ? 1 : -1;
      _selectedDay = nextDay;
    }
  }

  Future<void> _selectView(TimetableView view) async {
    if (_viewSaveFailed) {
      setState(() => _viewSaveFailed = false);
    }
    try {
      await ref.read(timetableViewPreferenceProvider.notifier).select(view);
      if (mounted) {
        _barCollapse.scheduleSyncFromController(
          () => _verticalControllerFor(_lastView ?? view),
        );
      }
    } on Object {
      if (mounted) {
        setState(() => _viewSaveFailed = true);
        // 仍在显示的视图没切走，收拢进度按它的滚动位置恢复，不让胶囊卡在展开态。
        _barCollapse.scheduleSyncFromController(
          () => _verticalControllerFor(_lastView ?? view),
        );
      }
    }
  }

  void _withController(void Function(AppController controller) action) {
    final loaded = ref.read(appControllerProvider).value;
    if (loaded != null) {
      action(loaded);
      return;
    }
    unawaited(ref.read(appControllerProvider.future).then(action));
  }

  void _selectWeek(int week, {required bool isPluginDriver}) {
    if (isPluginDriver) {
      ref.read(pluginSelectedWeekProvider.notifier).state = week;
      return;
    }
    _withController((controller) => controller.selectWeek(week));
  }

  void _jumpToToday({required bool isPluginDriver, int? pluginCurrentWeek}) {
    if (isPluginDriver) {
      if (pluginCurrentWeek != null) {
        ref.read(pluginSelectedWeekProvider.notifier).state = pluginCurrentWeek;
      }
      setState(() => _pluginTodayVersion++);
      return;
    }
    _withController((controller) => controller.today());
  }

  void _openLogin() {
    _withController((controller) => controller.setWebLoginOpen(true));
  }

  Future<void> _openAiScheduleImport(HatuPluginSuite suite) =>
      BaseNavigator.push<bool>(context, AiScheduleImportWebView(suite: suite));

  Future<void> _syncNow() async {
    final loaded = ref.read(appControllerProvider).value;
    if (loaded != null) {
      await loaded.refresh(force: true);
      return;
    }
    final controller = await ref.read(appControllerProvider.future);
    await controller.refresh(force: true);
  }

  void _syncDerivedDayState(
    int todayNavigationVersion,
    Object? reminderTarget,
    TimetableWeek? week,
    TimetableView view,
    WeekDate today,
  ) {
    final enteringDay = _lastView != view && view == TimetableView.day;
    if (_lastView != null && _lastView != view) {
      _weekSwipes = WeekSwipeSequence();
      if (view == TimetableView.day) {
        _updateSelectedDay(initialTimetableDay(week?.snapshot, today));
      }
      _barCollapse.scheduleSyncFromController(
        () => _verticalControllerFor(view),
      );
    }
    _lastView = view;

    if (!_dayInitialized && week != null) {
      _selectedDay = initialTimetableDay(week.snapshot, today);
      _dayInitialized = true;
    }

    if (todayNavigationVersion != _lastTodayVersion) {
      _lastTodayVersion = todayNavigationVersion;
      if (todayNavigationVersion > 0) {
        _updateSelectedDay(today.dayOfWeek);
      }
    }

    final reminder = matchingReminderTargetFor(reminderTarget, week);
    if (reminder != null &&
        (enteringDay || reminder.token != _lastReminderToken)) {
      _lastReminderToken = reminder.token;
      _updateSelectedDay(reminder.date.dayOfWeek);
    } else if (reminder == null) {
      _lastReminderToken = null;
    }
  }

  void _handlePointerDown(PointerDownEvent event) {
    _activePointers.add(event.pointer);
    if (_activePointers.length > 1) {
      _swipeCancelled = true;
      return;
    }
    _swipePointer = event.pointer;
    _swipeDownPosition = event.position;
    _swipeDownTime = event.timeStamp;
    _gridHorizontalAtDown = _gridHorizontal.hasClients
        ? _gridHorizontal.offset
        : 0;
    _swipeCancelled = false;
  }

  void _handlePointerCancel(PointerCancelEvent event) {
    _activePointers.remove(event.pointer);
    if (event.pointer == _swipePointer) {
      _swipePointer = null;
      _swipeCancelled = true;
    }
  }

  void _handlePointerUp(
    PointerUpEvent event,
    List<int> availableWeeks,
    int selectedWeek,
    TimetableView view,
    double viewportWidth, {
    required bool isPluginDriver,
  }) {
    _activePointers.remove(event.pointer);
    if (event.pointer != _swipePointer) {
      return;
    }
    final downPosition = _swipeDownPosition;
    final downTime = _swipeDownTime;
    final cancelled = _swipeCancelled;
    _swipePointer = null;
    _swipeDownPosition = null;
    _swipeDownTime = null;
    if (cancelled || downPosition == null || downTime == null) {
      return;
    }
    final delta = event.position - downPosition;
    final elapsedMs = (event.timeStamp - downTime).inMilliseconds;
    final valid =
        delta.dx.abs() >= 72 &&
        delta.dx.abs() > delta.dy.abs() * 1.5 &&
        elapsedMs >= 0 &&
        elapsedMs <= 1100;
    final direction = valid ? (delta.dx < 0 ? 1 : -1) : 0;
    final triggered = switch (view) {
      TimetableView.weekGrid => _shouldGridSwipeTrigger(
        direction: direction,
        downX: downPosition.dx,
        viewportWidth: viewportWidth,
      ),
      TimetableView.weekTimeline || TimetableView.day => _weekSwipes.register(
        direction,
        event.timeStamp.inMilliseconds,
      ),
    };
    if (!triggered) {
      return;
    }
    final target = adjacentTeachingWeek(
      availableWeeks,
      selectedWeek,
      direction,
    );
    if (target != null) {
      _selectWeek(target, isPluginDriver: isPluginDriver);
    }
  }

  bool _shouldGridSwipeTrigger({
    required int direction,
    required double downX,
    required double viewportWidth,
  }) {
    if (direction == 0) {
      return false;
    }
    if (downX <= 24 || downX >= viewportWidth - 24) {
      return false;
    }
    if (!_gridHorizontal.hasClients) {
      return true;
    }
    final maxExtent = _gridHorizontal.position.maxScrollExtent;
    if (maxExtent <= 2) {
      return true;
    }
    if (direction > 0) {
      return maxExtent - _gridHorizontalAtDown <= 2;
    }
    return _gridHorizontalAtDown <= 2;
  }

  void _handleClusterTap(List<Course> courses, WeekDate? date) {
    if (courses.isEmpty) {
      return;
    }
    if (courses.length == 1) {
      unawaited(
        showCourseDetailSheet(context, course: courses.first, date: date),
      );
      return;
    }
    unawaited(showConflictCoursesSheet(context, courses: courses, date: date));
  }

  void _handleCourseTap(Course course, WeekDate? date) {
    unawaited(
      showCourseDetailSheet(
        context,
        course: course,
        date: date,
        unscheduled: course.periods.isEmpty,
      ),
    );
  }

  void _handleUnscheduledNoteTap(String entry) {
    unawaited(showUnscheduledNoteDetailSheet(context, entry: entry));
  }

  void _handleSyncButtonPressed(SyncStatus status) {
    final state = ref.read(appStateProvider).value;
    if (state == null) return;
    switch (status) {
      case SyncStatus.loading:
        return;
      case SyncStatus.error:
      case SyncStatus.warning:
        unawaited(
          showSyncExplanationDialog(
            context,
            state: state,
            onRelogin: _openLogin,
            onSync: () => unawaited(_syncNow()),
          ),
        );
      case SyncStatus.normal:
        if (state.authenticated && !state.requiresLogin) {
          unawaited(_syncNow());
        } else {
          _openLogin();
        }
    }
  }

  List<SyncWarning> _warningsFor(_TimetableAppSlice slice) => [
    if ((slice.account.isNotEmpty || slice.authenticated) &&
        (slice.requiresLogin || !slice.authenticated))
      SyncWarning.sessionExpired,
  ];

  List<Widget> _buildBarActions(
    BuildContext context,
    _TimetableAppSlice slice,
    TimetableView view,
    int unseenNoticeCount,
    List<ActiveExtensionItem> barExtensions, {
    required HatuPluginSuite activeSuite,
    required bool isPluginDriver,
    required bool pluginReady,
    required bool showNoticeBell,
    required int? effectiveCurrentWeek,
  }) {
    if (isPluginDriver ? !pluginReady : (!slice.loaded || slice.restoring)) {
      return const [];
    }
    final l10n = context.l10n;
    final colorScheme = context.colorScheme;
    final driver = activeSuite.contributes.timetable?.driver;
    final warnings = isPluginDriver
        ? const <SyncWarning>[]
        : _warningsFor(slice);
    final status = isPluginDriver
        ? SyncStatus.normal
        : syncStatus(
            loading: slice.syncing,
            error: slice.error,
            warnings: warnings,
          );
    final syncTooltip = isPluginDriver
        ? (driver == 'aischedule_js'
              ? l10n.pluginsActionAiScheduleExtract
              : l10n.timetableSyncAction)
        : switch (status) {
            SyncStatus.loading => l10n.timetableSyncRunning,
            SyncStatus.error => l10n.coreSyncErrorDescription,
            SyncStatus.warning => l10n.coreSyncWarningDescription,
            SyncStatus.normal => l10n.timetableSyncAction,
          };
    final syncIcon = isPluginDriver
        ? const BarItemGlyph(child: GlyphIcon(AppGlyphs.refresh))
        : switch (status) {
            SyncStatus.loading => ActivityIndicator(
              size: TonalButtonSize.bar.icon,
            ),
            SyncStatus.error => BarItemGlyph(
              child: GlyphIcon(AppGlyphs.error, color: colorScheme.error),
            ),
            SyncStatus.warning => BarItemGlyph(
              child: GlyphIcon(AppGlyphs.warning, color: colorScheme.warning),
            ),
            SyncStatus.normal => const BarItemGlyph(
              child: GlyphIcon(AppGlyphs.refresh),
            ),
          };
    final VoidCallback? syncOnPressed = isPluginDriver
        ? (driver == 'aischedule_js'
              ? () => unawaited(_openAiScheduleImport(activeSuite))
              : () => ref.invalidate(pluginTimetableProvider))
        : (status == SyncStatus.loading
              ? null
              : () => _handleSyncButtonPressed(status));
    Glyph viewGlyph(TimetableView value) => switch (value) {
      TimetableView.weekGrid => AppGlyphs.dashboard,
      TimetableView.weekTimeline => AppGlyphs.clock,
      TimetableView.day => HatuGlyphs.calendar,
    };
    final viewLabel = timetableViewLabel(l10n, view);
    final compactNarrow = MediaQuery.sizeOf(context).width < 360;
    final inlineExtensions = compactNarrow
        ? const <ActiveExtensionItem>[]
        : barExtensions;
    final menuExtensions = compactNarrow
        ? barExtensions
        : const <ActiveExtensionItem>[];
    final syncButton = IconButton(
      key: ValueKey(('sync', syncOnPressed != null)),
      tooltip: syncTooltip,
      onPressed: syncOnPressed,
      icon: syncIcon,
    );

    return [
      TonalButtonGroup(
        children: [
          for (final ext in inlineExtensions)
            IconButton(
              tooltip: ext.spec.label,
              onPressed: () =>
                  unawaited(PluginExtensionExecutor.execute(context, ref, ext)),
              icon: BarItemGlyph(
                child: GlyphIcon(
                  PluginExtensionExecutor.glyphFor(ext.spec.iconName),
                ),
              ),
            ),
          if (showNoticeBell)
            IconButton(
              tooltip: l10n.featureEntryNotices,
              onPressed: () => unawaited(
                BaseNavigator.push<void>(context, const NoticeView()),
              ),
              icon: _NoticeBellIcon(unseenCount: unseenNoticeCount),
            ),
          PopupAnchor(
            targetBuilder: (open) => IconButton(
              tooltip: l10n.timetableViewSwitchCurrent(viewLabel),
              onPressed: open,
              icon: BarItemGlyph(child: GlyphIcon(viewGlyph(view))),
            ),
            popupBuilder: (_) => PopupMenu(
              items: [
                for (final option in TimetableView.values)
                  PopupMenuItem(
                    label: timetableViewLabel(l10n, option),
                    glyph: viewGlyph(option),
                    checked: option == view,
                    onPressed: () => unawaited(_selectView(option)),
                  ),
                for (var i = 0; i < menuExtensions.length; i++)
                  PopupMenuItem(
                    label: menuExtensions[i].spec.label,
                    glyph: PluginExtensionExecutor.glyphFor(
                      menuExtensions[i].spec.iconName,
                    ),
                    section: i == 0 ? const PopupMenuSection() : null,
                    onPressed: () => unawaited(
                      PluginExtensionExecutor.execute(
                        context,
                        ref,
                        menuExtensions[i],
                      ),
                    ),
                  ),
              ],
            ),
          ),
          if (!isPluginDriver && status == SyncStatus.error)
            Semantics(
              button: true,
              enabled: syncOnPressed != null,
              label: l10n.coreSyncErrorRetrySemantics,
              onTap: syncOnPressed,
              excludeSemantics: true,
              child: syncButton,
            )
          else
            syncButton,
        ],
      ),
      IconButton(
        key: ValueKey(('today', effectiveCurrentWeek != null)),
        tooltip: l10n.timetableToday,
        onPressed: effectiveCurrentWeek != null
            ? () => _jumpToToday(
                isPluginDriver: isPluginDriver,
                pluginCurrentWeek: effectiveCurrentWeek,
              )
            : null,
        icon: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            l10n.timetableTodayShort,
            style: AppTextStyle.subheadline.of(context, emphasized: true),
          ),
        ),
      ),
    ];
  }

  Widget? _buildStatusNotice(
    BuildContext context,
    _TimetableAppSlice slice,
    SyncStatus status, {
    required bool isPluginDriver,
    TimetableValidationReport? compliance,
  }) {
    final l10n = context.l10n;
    final colorScheme = context.colorScheme;
    final notices = <Widget>[];
    if (compliance != null && compliance.isStaticOnly) {
      final reasons = compliance.missingRequirements.isNotEmpty
          ? compliance.missingRequirements.join('；')
          : l10n.timetableStaticComplianceFallbackReason;
      notices.add(
        _StatusNoticeCard(
          glyph: AppGlyphs.warning,
          color: colorScheme.warning,
          message: l10n.timetableStaticComplianceWarning(reasons),
          onPressed: () =>
              unawaited(BaseNavigator.push<void>(context, const PluginsView())),
        ),
      );
    }
    if (_viewSaveFailed) {
      notices.add(
        _StatusNoticeCard(
          glyph: AppGlyphs.error,
          color: colorScheme.error,
          message: l10n.timetableViewSaveFailed,
          onPressed: () => setState(() => _viewSaveFailed = false),
        ),
      );
    } else if (!isPluginDriver &&
        (status == SyncStatus.error || status == SyncStatus.warning)) {
      final warnings = _warningsFor(slice);
      final messages = timetableWarnings(
        syncError: timetableErrorMessage(l10n, slice.error),
        warnings: warnings,
        warningLabel: (warning) => timetableSyncWarningMessage(l10n, warning),
      );
      final label = messages.isNotEmpty
          ? messages.first
          : status == SyncStatus.error
          ? l10n.timetableSyncFailedKeepCache
          : l10n.coreSyncWarningSessionExpired;
      notices.add(
        _StatusNoticeCard(
          glyph: status == SyncStatus.error
              ? AppGlyphs.error
              : AppGlyphs.warning,
          color: status == SyncStatus.error
              ? colorScheme.error
              : colorScheme.warning,
          message: label,
          onPressed: () => _handleSyncButtonPressed(status),
        ),
      );
    }
    if (notices.isEmpty) return null;
    if (notices.length == 1) return notices.single;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 8,
      children: notices,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final activeTimetableSuite = ref.watch(activeTimetableSuiteProvider);
    final pluginsAsync = ref.watch(installedPluginsProvider);
    final showNoticeBell = ref.watch(timetableNoticeBellEnabledProvider);
    final compliance = ref.watch(activeTimetableComplianceProvider);
    final pluginTimetableAsync = ref.watch(pluginTimetableProvider);
    final pluginData = pluginTimetableAsync.value;
    final pluginSelectedWeek = ref.watch(pluginSelectedWeekProvider);

    if (activeTimetableSuite == null) {
      if (_barCollapse.value != 0) {
        _barCollapse.reset();
      }
      if (pluginsAsync.isLoading) {
        return PageScaffold(
          title: l10n.coreTabTimetable,
          body: const Center(child: ActivityIndicator()),
        );
      }
      return PageScaffold(
        title: l10n.coreTabTimetable,
        body: Builder(
          builder: (context) => Padding(
            padding: EdgeInsets.only(
              top: context.contentTopPadding,
              bottom: context.bottomInset,
            ),
            child: Center(
              child: IntrinsicHeight(
                child: NullStatus(
                  label: l10n.timetableEmptyNoPluginLabel,
                  description: l10n.timetableEmptyNoPluginDesc,
                  illustration: const TimetableIllustration(),
                  action: FilledButton(
                    onPressed: () => unawaited(
                      BaseNavigator.push<void>(context, const PluginsView()),
                    ),
                    child: Text(l10n.pluginsGoManageAction),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    final driver = activeTimetableSuite.contributes.timetable?.driver;
    final isPluginDriver = driver != 'qiangzhi_app';
    final isStaticOnly = compliance != null && compliance.isStaticOnly;

    final slice = ref.watch(
      appStateProvider.select<_TimetableAppSlice>((snapshot) {
        final s = snapshot.value;
        return (
          hasError: snapshot.hasError,
          loaded: s != null,
          restoring: s?.restoring ?? true,
          semesterId: s?.semesterId ?? '',
          availableWeeks: s?.availableWeeks ?? const [],
          selectedWeek: s?.selectedWeek ?? 0,
          currentWeek: s?.currentWeek,
          syncing: s?.syncing ?? false,
          error: s?.error,
          authenticated: s?.authenticated ?? false,
          requiresLogin: s?.requiresLogin ?? false,
          account: s?.account ?? '',
          todayNavigationVersion: s?.todayNavigationVersion ?? 0,
          reminderTarget: s?.reminderTarget,
        );
      }),
    );
    final unseenNoticeCount = ref.watch(
      noticeUnreadBadgeProvider.select((s) => s.unseenCount),
    );
    final barExtensions = ref.watch(timetableBarExtensionsProvider);
    final animations = ref.watch(
      appearancePreferenceProvider.select(
        (s) => (
          grid:
              s.value?.timetableGridAnimation ??
              TimetableGridAnimation.sharedAxis,
          timeline:
              s.value?.timetableTimelineAnimation ??
              TimetableTimelineAnimation.axisGrowth,
          day:
              s.value?.timetableDayAnimation ??
              TimetableDayAnimation.directionalPage,
        ),
      ),
    );
    final week = ref.watch(timetableWeekProvider);
    final viewPreference = ref.watch(timetableViewPreferenceProvider);
    final view = viewPreference.value ?? TimetableView.weekGrid;
    final now = _now();
    final today = WeekDate.today(now);
    final effectiveToday = isStaticOnly ? WeekDate.parse('1970-01-05') : today;
    _lastRenderedToday = today;
    _lastRenderedWeekContainsToday =
        !isStaticOnly &&
        week != null &&
        week.snapshot.dates.contains(effectiveToday);

    final weekNumber = week?.snapshot.week;
    if (weekNumber != null) {
      if (_lastWeekNumber != null && _lastWeekNumber != weekNumber) {
        _weekDirection = weekNumber > _lastWeekNumber! ? 1 : -1;
      }
      _lastWeekNumber = weekNumber;
    }

    final effectiveAvailableWeeks = isPluginDriver
        ? (pluginData == null || pluginData.report.tables.isEmpty
              ? const <int>[]
              : [
                  for (var w = 1; w <= pluginData.report.maxWeek; w++)
                    if (pluginData.report.tables.containsKey(w)) w,
                ])
        : slice.availableWeeks;
    final rawPluginSelected =
        pluginSelectedWeek ?? pluginData?.report.currentWeek ?? 1;
    final effectiveSelectedWeek = isPluginDriver
        ? (effectiveAvailableWeeks.contains(rawPluginSelected)
              ? rawPluginSelected
              : (effectiveAvailableWeeks.isNotEmpty
                    ? effectiveAvailableWeeks.first
                    : 1))
        : slice.selectedWeek;
    final effectiveCurrentWeek = isStaticOnly
        ? null
        : (isPluginDriver ? pluginData?.report.currentWeek : slice.currentWeek);
    final effectiveTodayNavigationVersion = isPluginDriver
        ? _pluginTodayVersion
        : slice.todayNavigationVersion;
    final effectiveReminderTarget = isPluginDriver
        ? null
        : slice.reminderTarget;
    final ready = isPluginDriver
        ? !pluginTimetableAsync.isLoading
        : (slice.loaded && !slice.restoring);
    final hasError = isPluginDriver
        ? pluginTimetableAsync.hasError
        : slice.hasError;

    if (ready) {
      _syncDerivedDayState(
        effectiveTodayNavigationVersion,
        effectiveReminderTarget,
        week,
        view,
        effectiveToday,
      );
    }

    final semesterText = isPluginDriver
        ? (pluginData?.report.semesterId.isNotEmpty == true
              ? pluginData!.report.semesterId
              : (activeTimetableSuite.contributes.timetable?.schoolName ??
                    l10n.timetableSchoolFallback))
        : (slice.loaded && slice.semesterId.trim().isNotEmpty
              ? slice.semesterId
              : (activeTimetableSuite.contributes.timetable?.schoolName ??
                    l10n.timetableSchoolFallback));
    final showWeekBar =
        !hasError && ready && effectiveAvailableWeeks.isNotEmpty;
    final canCollapse = showWeekBar && week != null;
    if (!canCollapse && _barCollapse.value != 0) {
      _barCollapse.reset();
    }

    final inlineExtensionCount = MediaQuery.sizeOf(context).width < 360
        ? 0
        : barExtensions.length;

    return CollapsingBarOverlay(
      controller: _barCollapse,
      trailingReservedWidth: collapsingBarTrailingWidth(
        context,
        buttonCount: (showNoticeBell ? 4 : 3) + inlineExtensionCount,
      ),
      maxCollapsedWidth: _maxCollapsedWeekCapsuleWidth,
      switcherBuilder: showWeekBar
          ? (context, metrics) => _WeekNavigationCapsule(
              availableWeeks: effectiveAvailableWeeks,
              selectedWeek: effectiveSelectedWeek,
              currentWeek: effectiveCurrentWeek,
              metrics: metrics,
              progress: _barCollapse,
              onSelectWeek: (w) =>
                  _selectWeek(w, isPluginDriver: isPluginDriver),
            )
          : null,
      child: PageScaffold(
        titleWidget: CollapsingBarTitle(
          progress: _barCollapse,
          title: l10n.coreTabTimetable,
          subtitle: semesterText,
          enabled: canCollapse,
        ),
        isLoading: isPluginDriver
            ? pluginTimetableAsync.isLoading
            : slice.syncing,
        actions: _buildBarActions(
          context,
          slice,
          view,
          unseenNoticeCount,
          barExtensions,
          activeSuite: activeTimetableSuite,
          isPluginDriver: isPluginDriver,
          pluginReady: ready,
          showNoticeBell: showNoticeBell,
          effectiveCurrentWeek: effectiveCurrentWeek,
        ),
        body: Builder(
          builder: (context) {
            final topPadding =
                context.contentTopPadding +
                (showWeekBar ? collapsingBarExtraTopPadding : 0);
            if (hasError) {
              return Padding(
                padding: EdgeInsets.only(
                  top: topPadding,
                  bottom: context.bottomInset,
                ),
                child: Center(
                  child: IntrinsicHeight(
                    child: NullStatus(
                      label: l10n.timetableRestoreFailed,
                      illustration: const TimetableIllustration(isError: true),
                    ),
                  ),
                ),
              );
            }
            if (!ready) {
              return const Center(child: ActivityIndicator());
            }
            final status = isPluginDriver
                ? SyncStatus.normal
                : syncStatus(
                    loading: slice.syncing,
                    error: slice.error,
                    warnings: _warningsFor(slice),
                  );
            if (week == null) {
              if (isPluginDriver) {
                return Padding(
                  padding: EdgeInsets.only(
                    top: topPadding,
                    bottom: context.bottomInset,
                  ),
                  child: Center(
                    child: IntrinsicHeight(
                      child: NullStatus(
                        label: l10n.timetableEmptyNoData,
                        illustration: const TimetableIllustration(),
                        action: FilledButton(
                          onPressed: driver == 'aischedule_js'
                              ? () => unawaited(
                                  _openAiScheduleImport(activeTimetableSuite),
                                )
                              : () => unawaited(
                                  BaseNavigator.push<void>(
                                    context,
                                    const PluginsView(),
                                  ),
                                ),
                          child: Text(
                            driver == 'aischedule_js'
                                ? l10n.pluginsActionAiScheduleExtract
                                : l10n.timetableSyncAction,
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              }
              final isGuest = !slice.authenticated && !slice.requiresLogin;
              final needsLogin = !slice.authenticated;
              final errorText = timetableErrorMessage(l10n, slice.error);
              return Padding(
                padding: EdgeInsets.only(
                  top: topPadding,
                  bottom: context.bottomInset,
                ),
                child: Center(
                  child: IntrinsicHeight(
                    child: NullStatus(
                      label: needsLogin
                          ? (isGuest
                                ? l10n.timetableEmptyGuest
                                : l10n.appSyncErrorSessionExpired)
                          : l10n.timetableEmptyNoData,
                      description: needsLogin
                          ? (isGuest
                                ? null
                                : l10n.coreSyncWarningSessionExpired)
                          : errorText,
                      illustration: TimetableIllustration(
                        isError: status == SyncStatus.error,
                      ),
                      action: needsLogin
                          ? FilledButton(
                              onPressed: _openLogin,
                              child: Text(l10n.coreProfileLogin),
                            )
                          : FilledButton(
                              key: ValueKey(!slice.syncing),
                              onPressed: slice.syncing
                                  ? null
                                  : () => unawaited(_syncNow()),
                              child: Text(l10n.timetableSyncAction),
                            ),
                    ),
                  ),
                ),
              );
            }

            final reminder = matchingReminderTargetFor(
              effectiveReminderTarget,
              week,
            );
            final notice = _buildStatusNotice(
              context,
              slice,
              status,
              isPluginDriver: isPluginDriver,
              compliance: compliance,
            );
            final viewportWidth = MediaQuery.sizeOf(context).width;
            final extraTop = showWeekBar ? collapsingBarExtraTopPadding : 0.0;

            return CollapsingBarScrollObserver(
              controller: _barCollapse,
              enabled: canCollapse,
              child: Listener(
                behavior: HitTestBehavior.translucent,
                onPointerDown: _handlePointerDown,
                onPointerCancel: _handlePointerCancel,
                onPointerUp: (event) => _handlePointerUp(
                  event,
                  effectiveAvailableWeeks,
                  effectiveSelectedWeek,
                  view,
                  viewportWidth,
                  isPluginDriver: isPluginDriver,
                ),
                child: switch (view) {
                  TimetableView.weekGrid => TimetableGridView(
                    week: week,
                    today: effectiveToday,
                    reminder: reminder,
                    todayNavigationVersion: effectiveTodayNavigationVersion,
                    verticalController: _gridVertical,
                    horizontalController: _gridHorizontal,
                    onTapCluster: _handleClusterTap,
                    onTapUnscheduledCourse: (course) =>
                        _handleCourseTap(course, null),
                    onTapUnscheduledNote: _handleUnscheduledNoteTap,
                    topBanner: notice,
                    topExtraPadding: extraTop,
                    weekDirection: _weekDirection,
                    animationStyle: animations.grid,
                  ),
                  TimetableView.weekTimeline => TimetableTimelineView(
                    week: week,
                    today: effectiveToday,
                    now: now,
                    isDayView: false,
                    selectedDay: _selectedDay,
                    onSelectDay: (day) =>
                        setState(() => _updateSelectedDay(day)),
                    reminder: reminder,
                    todayNavigationVersion: effectiveTodayNavigationVersion,
                    scrollController: _weekTimelineScroll,
                    dayStripController: _dayStripScroll,
                    onTapCourse: _handleCourseTap,
                    onTapUnscheduledCourse: (course) =>
                        _handleCourseTap(course, null),
                    onTapUnscheduledNote: _handleUnscheduledNoteTap,
                    topBanner: notice,
                    topExtraPadding: extraTop,
                    weekDirection: _weekDirection,
                    dayDirection: _dayDirection,
                    timelineAnimation: animations.timeline,
                    dayAnimation: animations.day,
                  ),
                  TimetableView.day => TimetableTimelineView(
                    week: week,
                    today: effectiveToday,
                    now: now,
                    isDayView: true,
                    selectedDay: _selectedDay,
                    onSelectDay: (day) =>
                        setState(() => _updateSelectedDay(day)),
                    reminder: reminder,
                    todayNavigationVersion: effectiveTodayNavigationVersion,
                    scrollController: _dayTimelineScroll,
                    dayStripController: _dayStripScroll,
                    onTapCourse: _handleCourseTap,
                    onTapUnscheduledCourse: (course) =>
                        _handleCourseTap(course, null),
                    onTapUnscheduledNote: _handleUnscheduledNoteTap,
                    topBanner: notice,
                    topExtraPadding: extraTop,
                    weekDirection: _weekDirection,
                    dayDirection: _dayDirection,
                    timelineAnimation: animations.timeline,
                    dayAnimation: animations.day,
                  ),
                },
              ),
            );
          },
        ),
      ),
    );
  }
}

class _NoticeBellIcon extends StatelessWidget {
  const _NoticeBellIcon({required this.unseenCount});

  final int unseenCount;

  @override
  Widget build(BuildContext context) {
    const bell = BarItemGlyph(child: GlyphIcon(HatuGlyphs.bell));
    if (unseenCount <= 0) {
      return bell;
    }
    final colorScheme = context.colorScheme;
    final label = unseenCount > 99 ? '99+' : '$unseenCount';
    final singleDigit = label.length == 1;
    return Stack(
      clipBehavior: Clip.none,
      alignment: Alignment.center,
      children: [
        bell,
        PositionedDirectional(
          top: -5,
          end: singleDigit ? -6 : -9,
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: ShapeDecoration(
                color: colorScheme.error,
                shape: AppShape.full,
              ),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 15, minHeight: 15),
                child: Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: singleDigit ? 3 : 4,
                    vertical: 1,
                  ),
                  child: Center(
                    widthFactor: 1,
                    heightFactor: 1,
                    child: MediaQuery.withNoTextScaling(
                      child: Text(
                        label,
                        maxLines: 1,
                        textHeightBehavior: const TextHeightBehavior(
                          applyHeightToFirstAscent: false,
                          applyHeightToLastDescent: false,
                        ),
                        style: AppTextStyle.custom(
                          context,
                          size: 9.5,
                          leading: 9.5,
                          weight: FontWeight.w700,
                        ).toTabular.copyWith(color: colorScheme.onError),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

typedef _TimetableAppSlice = ({
  bool hasError,
  bool loaded,
  bool restoring,
  String semesterId,
  List<int> availableWeeks,
  int selectedWeek,
  int? currentWeek,
  bool syncing,
  Object? error,
  bool authenticated,
  bool requiresLogin,
  String account,
  int todayNavigationVersion,
  Object? reminderTarget,
});

class _WeekNavigationCapsule extends StatelessWidget {
  const _WeekNavigationCapsule({
    required this.availableWeeks,
    required this.selectedWeek,
    required this.currentWeek,
    required this.metrics,
    required this.progress,
    required this.onSelectWeek,
  });

  final List<int> availableWeeks;
  final int selectedWeek;
  final int? currentWeek;
  final CollapsingBarMetrics metrics;
  final ValueListenable<double> progress;
  final ValueChanged<int> onSelectWeek;

  static const Duration _labelTransitionDuration = Duration(milliseconds: 220);

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colorScheme = context.colorScheme;
    final prevWeek = adjacentTeachingWeek(availableWeeks, selectedWeek, -1);
    final nextWeek = adjacentTeachingWeek(availableWeeks, selectedWeek, 1);
    final isTight = metrics.width < 168;
    final compactIsTight = metrics.collapsedWidth < 168;
    final compactArrowWidth = metrics.collapsedWidth < 140
        ? 28.0
        : compactIsTight
        ? 32.0
        : 38.0;
    final weekLabel = metrics.isCompact || selectedWeek != currentWeek
        ? l10n.timetableWeekTemplate(selectedWeek)
        : l10n.timetableWeekCurrentTemplate(selectedWeek);
    final labelStyle =
        (isTight ? AppTextStyle.footnote : AppTextStyle.subheadline)
            .of(context, emphasized: true)
            .toTabular
            .copyWith(color: colorScheme.onSurface);
    final labelDuration = context.motionDuration(_labelTransitionDuration);

    final weekText = Flexible(
      child: AnimatedDefaultTextStyle(
        duration: labelDuration,
        curve: Curves.easeOutCubic,
        style: labelStyle,
        child: ClipRect(
          child: AnimatedSwitcher(
            duration: labelDuration,
            switchInCurve: Curves.easeOutCubic,
            switchOutCurve: Curves.easeInCubic,
            transitionBuilder: (child, animation) => FadeTransition(
              opacity: animation,
              child: ScaleTransition(
                scale: Tween<double>(begin: 0.94, end: 1.0).animate(animation),
                child: child,
              ),
            ),
            child: Text(
              weekLabel,
              key: ValueKey<String>(weekLabel),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ),
      ),
    );

    return LiquidGlassCapsule(
      child: AnimatedBuilder(
        animation: progress,
        child: weekText,
        builder: (context, labelChild) {
          final t = progress.value.clamp(0.0, 1.0);
          final shrink = CollapsingBarMetrics.shrinkProgressOf(t);
          final height = ui.lerpDouble(
            collapsingBarExpandedHeight,
            TonalButtonSize.bar.button,
            CollapsingBarMetrics.heightProgressOf(t),
          )!;
          final arrowWidth = ui.lerpDouble(42.0, compactArrowWidth, shrink)!;
          final arrowIconSize = ui.lerpDouble(
            20.0,
            compactIsTight ? 18.0 : 20.0,
            shrink,
          )!;
          final chevronSize = ui.lerpDouble(
            16.0,
            compactIsTight ? 14.0 : 16.0,
            shrink,
          )!;
          final horizontalPadding = ui.lerpDouble(
            6.0,
            compactIsTight ? 2.0 : 6.0,
            shrink,
          )!;
          final innerSpacing = ui.lerpDouble(
            4.0,
            compactIsTight ? 2.0 : 4.0,
            shrink,
          )!;
          final arrowStyle = ButtonStyle.from(
            fixedSize: Size(arrowWidth, height),
            minimumSize: Size(arrowWidth, height),
            padding: EdgeInsets.zero,
            iconSize: arrowIconSize,
          );

          return Row(
            children: [
              IconButton(
                tooltip: l10n.timetablePrevWeek,
                style: arrowStyle,
                onPressed: prevWeek == null
                    ? null
                    : () => onSelectWeek(prevWeek),
                icon: const GlyphIcon(Glyphs.chevronBack),
              ),
              Expanded(
                child: PopupAnchor(
                  placement: PopupPlacement.overAnchorStart,
                  targetBuilder: (open) => Semantics(
                    button: true,
                    label: l10n.timetableSelectWeekSemantics(selectedWeek),
                    excludeSemantics: true,
                    child: PressSurface(
                      fill: Colors.transparent,
                      shape: AppShape.full,
                      look: PressLook.none,
                      childFills: true,
                      onPressed: availableWeeks.isEmpty ? null : open,
                      child: Center(
                        child: Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: horizontalPadding,
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            mainAxisSize: MainAxisSize.min,
                            spacing: innerSpacing,
                            children: [
                              labelChild!,
                              GlyphIcon(
                                Glyphs.chevronDown,
                                size: chevronSize,
                                color: colorScheme.onSurfaceVariant,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  popupBuilder: (_) => PopupMenu(
                    maxVisibleItems: 7,
                    items: [
                      for (final week in availableWeeks)
                        PopupMenuItem(
                          label: week == currentWeek
                              ? l10n.timetableWeekCurrentTemplate(week)
                              : l10n.timetableWeekTemplate(week),
                          checked: week == selectedWeek,
                          onPressed: () => onSelectWeek(week),
                        ),
                    ],
                  ),
                ),
              ),
              IconButton(
                tooltip: l10n.timetableNextWeek,
                style: arrowStyle,
                onPressed: nextWeek == null
                    ? null
                    : () => onSelectWeek(nextWeek),
                icon: const GlyphIcon(Glyphs.chevronForward),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _StatusNoticeCard extends StatelessWidget {
  const _StatusNoticeCard({
    required this.glyph,
    required this.color,
    required this.message,
    required this.onPressed,
  });

  final Glyph glyph;
  final Color color;
  final String message;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      button: true,
      child: Card(
        radius: AppCorner.md,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        onPressed: onPressed,
        child: Row(
          spacing: 10,
          children: [
            GlyphIcon(glyph, size: 18, color: color),
            Expanded(
              child: Text(
                message,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyle.footnote
                    .of(context, emphasized: true)
                    .copyWith(color: color),
              ),
            ),
            GlyphIcon(
              AppGlyphs.chevronForward,
              size: 16,
              color: context.colorScheme.onSurfaceVariant,
            ),
          ],
        ),
      ),
    );
  }
}
