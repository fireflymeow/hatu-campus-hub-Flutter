import 'dart:async';
import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hatucampushub/app/app.dart';
import 'package:hatucampushub/app/appearance_preferences.dart';
import 'package:hatucampushub/app/brand.dart';
import 'package:hatucampushub/app/ui_localizations.dart';
import 'package:hatucampushub/data/app/app_controller.dart';
import 'package:hatucampushub/data/app/app_providers.dart';
import 'package:hatucampushub/data/app/app_state.dart';
import 'package:hatucampushub/data/app/app_store.dart';
import 'package:hatucampushub/data/core/course.dart';
import 'package:hatucampushub/data/core/school_errors.dart';
import 'package:hatucampushub/data/core/week_date.dart';
import 'package:hatucampushub/data/core/week_timetable.dart';
import 'package:hatucampushub/data/plugins/plugin_manager.dart';
import 'package:hatucampushub/data/plugins/plugin_package.dart';
import 'package:hatucampushub/data/reminder/reminder_identity.dart';
import 'package:hatucampushub/data/reminder/reminder_timetable_target.dart';
import 'package:hatucampushub/data/schedule/schedule_controller.dart';
import 'package:hatucampushub/data/schedule/schedule_models.dart';
import 'package:hatucampushub/data/schedule/schedule_provider.dart';
import 'package:hatucampushub/data/schedule/schedule_store.dart';
import 'package:hatucampushub/data/timetable/timetable_preferences.dart';
import 'package:hatucampushub/l10n/l10n.dart';
import 'package:hatucampushub/ui/icons/icons.dart';
import 'package:hatucampushub/ui/page/collapsing_bar_switcher.dart';
import 'package:hatucampushub/ui/page/page_scaffold.dart';
import 'package:hatucampushub/ui/shell/destination.dart';
import 'package:hatucampushub/views/settings/plugins_view.dart';
import 'package:hatucampushub/views/timetable/timetable_format.dart';
import 'package:hatucampushub/views/timetable/timetable_grid_view.dart';
import 'package:hatucampushub/views/timetable/timetable_timeline_view.dart';
import 'package:hatucampushub/views/timetable/timetable_view.dart';
import 'package:prism_ui/prism_ui.dart';

import 'helpers/official_plugin_suites.dart';

final _l10n = lookupAppLocalizations(const Locale('zh'));

// 2026-10-14 08:30 Asia/Shanghai（周三，第 1-2 节 08:00-09:40 进行中，进度 0.3）
final _fixedNow = DateTime.utc(2026, 10, 14, 0, 30);

List<WeekDate> _weekDates(String mondayIso) {
  final start = WeekDate.parse(mondayIso);
  return [for (var i = 0; i < 7; i++) start.addDays(i)];
}

WeekTimetable _sampleWeek({
  int week = 7,
  int currentWeek = 7,
  String mondayIso = '2026-10-12',
  List<Course>? courses,
  String notes = '未安排上课的课程：劳动教育1-17;形势与政策(线上);',
}) => WeekTimetable(
  semesterId: '2026-2027-1',
  week: week,
  currentWeek: currentWeek,
  maxWeek: 18,
  dates: _weekDates(mondayIso),
  periods: const [1, 2, 3, 4, 5, 6, 7, 8],
  courses:
      courses ??
      [
        Course(
          id: 'c-mon-1',
          courseId: 'cs101',
          name: '数据结构',
          teacher: '王老师',
          location: '一教 302',
          dayOfWeek: DateTime.monday,
          periods: const [1, 2],
          startTime: '08:00',
          endTime: '09:40',
          teachingWeeks: '1-16周',
          weekNumbers: const {1, 2, 3, 4, 5, 6, 7},
        ),
        Course(
          id: 'c-mon-conflict',
          courseId: 'cs102',
          name: '软件工程实验',
          teacher: '李老师',
          location: '实验楼 B201',
          dayOfWeek: DateTime.monday,
          periods: const [1, 2],
          startTime: '08:00',
          endTime: '09:40',
          teachingWeeks: '7-14周',
        ),
        Course(
          id: 'c-wed-now',
          courseId: 'math201',
          name: '高等数学',
          teacher: '',
          location: '二教 105',
          dayOfWeek: DateTime.wednesday,
          periods: const [1, 2],
          startTime: '08:00',
          endTime: '09:40',
          teachingWeeks: '',
          weekNumbers: const {7, 8},
        ),
      ],
  notes: notes,
  syncedAt: _fixedNow.millisecondsSinceEpoch,
);

WeekTimetable _weekEight() => _sampleWeek(
  week: 8,
  currentWeek: 7,
  mondayIso: '2026-10-19',
  courses: [
    Course(
      id: 'c-w8-1',
      courseId: 'phy101',
      name: '大学物理',
      teacher: '赵老师',
      location: '理学院 401',
      dayOfWeek: DateTime.tuesday,
      periods: const [3, 4],
      startTime: '10:00',
      endTime: '11:40',
      teachingWeeks: '8-16周',
    ),
  ],
  notes: '',
);

Future<(_FakeTimetableController, _MemoryStore)> _pumpTimetable(
  WidgetTester tester, {
  AppState? state,
  Size size = const Size(390, 844),
  double textScale = 1.0,
  ThemeGlass glass = ThemeGlass.none,
  TimetableGridAnimation gridAnimation = TimetableGridAnimation.sharedAxis,
  TimetableTimelineAnimation timelineAnimation =
      TimetableTimelineAnimation.axisGrowth,
  TimetableDayAnimation dayAnimation = TimetableDayAnimation.directionalPage,
  String? initialStoredView,
  bool failViewWrite = false,
  DateTime Function()? clock,
  bool hatuCampus = true,
  bool aiScheduleDemo = false,
  Map<String, SuiteToggleConfig> suiteToggles = const {},
  InstalledPluginsState? pluginsState,
  ScheduleController? schedule,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

  final controller = _FakeTimetableController(
    state: state ?? const AppState(restoring: false),
  );
  final store = _MemoryStore(
    initialView: initialStoredView,
    failWrite: failViewWrite,
  );
  if (pluginsState != null) {
    store.values[installedPluginsPreferenceKey] = jsonEncode(
      pluginsState.toJson(),
    );
  } else if (hatuCampus || aiScheduleDemo) {
    store.values[installedPluginsPreferenceKey] = encodeOfficialSuitesState(
      hatuCampus: hatuCampus,
      homework: false,
      aiScheduleDemo: aiScheduleDemo,
      toggles: suiteToggles,
    );
  }
  addTearDown(() async {
    await tester.pumpWidget(const SizedBox.shrink());
    await controller.events.close();
  });

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        appearancePreferenceProvider.overrideWith(
          () => _FixedAppearance(
            AppearanceSettings(
              glass: glass,
              timetableGridAnimation: gridAnimation,
              timetableTimelineAnimation: timelineAnimation,
              timetableDayAnimation: dayAnimation,
            ),
          ),
        ),
        appControllerProvider.overrideWith((_) => controller),
        appStoreProvider.overrideWith((_) => store),
        timetableNowProvider.overrideWithValue(clock ?? () => _fixedNow),
        if (schedule != null)
          scheduleControllerProvider.overrideWith((_) async => schedule),
      ],
      child: const HatuApp(),
    ),
  );
  await _settle(tester);
  return (controller, store);
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 12; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

class _FixedAppearance extends AppearancePreference {
  _FixedAppearance(this._settings);

  final AppearanceSettings _settings;

  @override
  Future<AppearanceSettings> build() async => _settings;
}

class _MemoryStore implements AppStore {
  _MemoryStore({String? initialView, this.failWrite = false}) {
    if (initialView != null) {
      values['timetable-view'] = initialView;
    }
  }

  final values = <String, String>{};
  final bool failWrite;

  @override
  Future<String?> readDevicePreference(String key) async => values[key];

  @override
  Future<void> writeDevicePreference(String key, String value) async {
    if (failWrite) throw StateError('device preference is read-only');
    values[key] = value;
  }

  @override
  Future<void> deleteDevicePreference(String key) async {
    if (failWrite) throw StateError('device preference is read-only');
    values.remove(key);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _MemoryScheduleStore implements ScheduleStore {
  _MemoryScheduleStore([ScheduleData? initial])
    : data = initial ?? ScheduleData();

  ScheduleData data;
  var writes = 0;

  @override
  Future<ScheduleSnapshot> read(ScheduleOwner owner) async =>
      (revision: writes, data: data);

  @override
  Future<int> save(
    ScheduleOwner owner,
    int revision,
    ScheduleData next,
    bool Function() current,
  ) async {
    data = next;
    return ++writes;
  }

  @override
  Future<int> guestContentCount() async => 0;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeTimetableController implements AppController {
  _FakeTimetableController({required this.state});

  final events = StreamController<AppState>.broadcast();
  var refreshCalls = 0;
  var lastForce = false;
  var todayCalls = 0;

  @override
  AppState state;

  @override
  Stream<AppState> get changes => events.stream;

  void emit(AppState next) {
    state = next;
    events.add(next);
  }

  @override
  void setWebLoginOpen(bool open) => emit(state.copyWith(webLoginOpen: open));

  @override
  void selectWeek(int week) {
    if (state.availableWeeks.contains(week)) {
      emit(state.copyWith(selectedWeek: week, reminderTarget: null));
    }
  }

  @override
  void today() {
    todayCalls++;
    emit(
      state.copyWith(
        selectedWeek: state.currentWeek ?? state.selectedWeek,
        todayNavigationVersion: state.todayNavigationVersion + 1,
        reminderTarget: null,
      ),
    );
  }

  @override
  Future<void> refresh({bool force = false}) async {
    refreshCalls++;
    lastForce = force;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  testWidgets('访客空态不显示视图名称，切换按钮图标反映当前模式', (tester) async {
    await _pumpTimetable(tester);
    var label = _l10n.timetableViewWeekGrid;
    for (final (nextLabel, glyph) in [
      (_l10n.timetableViewWeekTimeline, AppGlyphs.clock),
      (timetableViewLabel(_l10n, TimetableView.day), HatuGlyphs.calendar),
      (_l10n.timetableViewWeekGrid, AppGlyphs.dashboard),
    ]) {
      await tester.tap(find.byTooltip(_l10n.timetableViewSwitchCurrent(label)));
      await _settle(tester);
      await tester.tap(find.text(nextLabel));
      await _settle(tester);
      label = nextLabel;
      final button = find.byTooltip(_l10n.timetableViewSwitchCurrent(label));
      expect(
        find.descendant(
          of: button,
          matching: find.byWidgetPredicate(
            (widget) => widget is GlyphIcon && widget.glyph == glyph,
          ),
        ),
        findsOneWidget,
      );
      expect(
        tester.widget<NullStatus>(find.byType(NullStatus)).description,
        isNull,
      );
    }
  });

  testWidgets('访客未登录显示登录引导，点击登录打开网页登录状态', (tester) async {
    final (controller, _) = await _pumpTimetable(tester);

    expect(find.byType(NullStatus), findsOneWidget);
    expect(find.byType(LiquidGlassCapsule), findsNothing);
    expect(find.text(_l10n.timetableEmptyGuest), findsOneWidget);
    expect(find.text(_l10n.timetableSchoolFallback), findsOneWidget);

    await tester.tap(find.text(_l10n.coreProfileLogin));
    expect(controller.state.webLoginOpen, isTrue);
  });

  testWidgets('已登录本周无课表显示同步入口，本周无课程显示空态', (tester) async {
    final (controller, _) = await _pumpTimetable(
      tester,
      state: const AppState(
        restoring: false,
        authenticated: true,
        account: '20260001',
        semesterId: '2026-2027-1',
        availableWeeks: [7, 8],
        currentWeek: 7,
        selectedWeek: 7,
      ),
    );

    expect(find.text(_l10n.timetableEmptyNoData), findsOneWidget);
    expect(find.text('2026-2027-1'), findsOneWidget);

    await tester.tap(
      find.widgetWithText(FilledButton, _l10n.timetableSyncAction),
    );
    await _settle(tester);
    expect(controller.refreshCalls, 1);
    expect(controller.lastForce, isTrue);

    controller.emit(
      controller.state.copyWith(
        timetables: {7: _sampleWeek(courses: const [], notes: '')},
      ),
    );
    await _settle(tester);
    expect(find.text(_l10n.timetableEmptyNoCourses), findsOneWidget);
  });

  testWidgets('三视图渲染与顶栏视图切换锚定菜单持久化写入偏好', (tester) async {
    final week7 = _sampleWeek();
    final (_, store) = await _pumpTimetable(
      tester,
      state: AppState(
        restoring: false,
        authenticated: true,
        account: '20260001',
        semesterId: week7.semesterId,
        timetables: {7: week7},
        availableWeeks: const [7, 8],
        currentWeek: 7,
        selectedWeek: 7,
      ),
    );

    // 默认周网格
    expect(find.text('数据结构'), findsOneWidget);
    expect(find.text('高等数学'), findsOneWidget);
    expect(find.text(_l10n.timetableConflictBadge(2)), findsOneWidget);

    // 切换到时间线按周
    await tester.tap(
      find.byWidgetPredicate(
        (widget) =>
            widget is IconButton &&
            widget.tooltip ==
                _l10n.timetableViewSwitchCurrent(_l10n.timetableViewWeekGrid),
      ),
    );
    await _settle(tester);
    expect(find.byType(PopupMenu), findsOneWidget);
    await tester.tap(find.text(_l10n.timetableViewWeekTimeline));
    await _settle(tester);

    expect(
      store.values['timetable-view'],
      TimetableView.weekTimeline.storedName,
    );
    expect(find.text('软件工程实验'), findsOneWidget);
    expect(find.text(_l10n.timetableDayEmpty), findsWidgets);
    expect(find.text(_l10n.timetableCourseInProgress), findsOneWidget);

    // 切换到时间线按天
    await tester.tap(
      find.byWidgetPredicate(
        (widget) =>
            widget is IconButton &&
            widget.tooltip ==
                _l10n.timetableViewSwitchCurrent(
                  _l10n.timetableViewWeekTimeline,
                ),
      ),
    );
    await _settle(tester);
    await tester.tap(find.text(_l10n.timetableViewDayTimeline));
    await _settle(tester);

    expect(store.values['timetable-view'], TimetableView.day.storedName);
    // 默认选中今天（周三），显示正在进行的「高等数学」与进度条
    expect(find.text('高等数学'), findsOneWidget);
    expect(find.text(_l10n.timetableCourseInProgress), findsOneWidget);
    final indicator = tester.widget<LinearProgressIndicator>(
      find.byType(LinearProgressIndicator),
    );
    expect(indicator.value, closeTo(0.3, 0.01));

    // 点击周二日期条，当天无课
    await tester.tap(
      find.text(_l10n.timetableWeekdayTemplate(_l10n.coreWeekdayShort2)),
    );
    await _settle(tester);
    expect(find.text(_l10n.timetableDayEmpty), findsOneWidget);

    // 点击周一日期条，显示两门课
    await tester.tap(
      find.text(_l10n.timetableWeekdayTemplate(_l10n.coreWeekdayShort1)),
    );
    await _settle(tester);
    expect(find.text('数据结构'), findsOneWidget);
    expect(find.text('软件工程实验'), findsOneWidget);
  });

  testWidgets('重叠课角标点击弹冲突列表 sheet，再点任一门查看课程详情与缺项兜底', (tester) async {
    final week7 = _sampleWeek();
    await _pumpTimetable(
      tester,
      state: AppState(
        restoring: false,
        authenticated: true,
        account: '20260001',
        semesterId: week7.semesterId,
        timetables: {7: week7},
        availableWeeks: const [7],
        currentWeek: 7,
        selectedWeek: 7,
      ),
    );

    // 格内显示第一门和「2 门」角标，第二门先不直接展示
    expect(find.text('数据结构'), findsOneWidget);
    expect(find.text(_l10n.timetableConflictBadge(2)), findsOneWidget);
    expect(find.text('软件工程实验'), findsNothing);

    await tester.tap(find.text('数据结构'));
    await _settle(tester);

    // 冲突课程列表 sheet
    expect(find.text(_l10n.timetableConflictTitle), findsOneWidget);
    expect(find.text('数据结构'), findsWidgets);
    expect(find.text('软件工程实验'), findsOneWidget);

    // 点击第二门课查看详情
    await tester.tap(find.text('软件工程实验'));
    await _settle(tester);

    expect(find.text('软件工程实验'), findsOneWidget);
    expect(find.text('2026年10月12日'), findsOneWidget);
    expect(find.text('实验楼 B201'), findsOneWidget);
    expect(find.text('李老师'), findsOneWidget);
    expect(find.text('7-14周'), findsOneWidget);

    // 关闭详情，点击缺教师与教学周字符串的「高等数学」核对兜底
    await tester.binding.handlePopRoute();
    await _settle(tester);
    await tester.tap(find.text('高等数学'));
    await _settle(tester);
    expect(find.text(_l10n.timetableFieldMissing), findsOneWidget);
    expect(find.text('7、8'), findsOneWidget);
  });

  testWidgets('未排节次课程区显示说明，点击条目可看课程详情', (tester) async {
    final week7 = _sampleWeek(
      courses: [
        ..._sampleWeek().courses,
        Course(
          id: 'c-unscheduled',
          courseId: 'pe999',
          name: '自主体育锻炼',
          teacher: '陈老师',
          location: '',
          dayOfWeek: 0,
          periods: const [],
          startTime: '',
          endTime: '',
          teachingWeeks: '1-16周',
        ),
      ],
    );
    await _pumpTimetable(
      tester,
      state: AppState(
        restoring: false,
        authenticated: true,
        account: '20260001',
        semesterId: week7.semesterId,
        timetables: {7: week7},
        availableWeeks: const [7],
        currentWeek: 7,
        selectedWeek: 7,
      ),
    );

    final unscheduledHeading = find.text(_l10n.timetableUnscheduledTitle);
    await tester.ensureVisible(unscheduledHeading);
    await _settle(tester);
    expect(unscheduledHeading, findsOneWidget);
    expect(find.text(_l10n.timetableUnscheduledDescription), findsOneWidget);
    expect(find.text('劳动教育1-17'), findsOneWidget);
    expect(find.text('自主体育锻炼'), findsOneWidget);

    await tester.ensureVisible(find.text('劳动教育1-17'));
    await tester.tap(find.text('劳动教育1-17'));
    await _settle(tester);
    expect(find.text(_l10n.timetableDetailLocation), findsOneWidget);
    expect(find.text(_l10n.timetableFieldMissing), findsWidgets);
  });

  testWidgets('选教学周菜单、前后周箭头、左右滑与「今」按钮协同切周', (tester) async {
    final week7 = _sampleWeek();
    final week8 = _weekEight();
    final (controller, _) = await _pumpTimetable(
      tester,
      state: AppState(
        restoring: false,
        authenticated: true,
        account: '20260001',
        semesterId: week7.semesterId,
        timetables: {7: week7, 8: week8},
        availableWeeks: const [7, 8],
        currentWeek: 7,
        selectedWeek: 7,
      ),
    );

    // 下一周箭头
    await tester.tap(
      find.byWidgetPredicate(
        (widget) =>
            widget is IconButton && widget.tooltip == _l10n.timetableNextWeek,
      ),
    );
    await _settle(tester);
    expect(controller.state.selectedWeek, 8);
    expect(find.text('大学物理'), findsOneWidget);

    // 「今」按钮回到第 7 周
    await tester.tap(
      find.byWidgetPredicate(
        (widget) =>
            widget is IconButton && widget.tooltip == _l10n.timetableToday,
      ),
    );
    await _settle(tester);
    expect(controller.todayCalls, 1);
    expect(controller.state.selectedWeek, 7);
    expect(find.text('数据结构'), findsOneWidget);

    // 选教学周锚定菜单跳到第 8 周
    await tester.tap(find.text(_l10n.timetableWeekCurrentTemplate(7)));
    await _settle(tester);
    expect(find.byType(PopupMenu), findsOneWidget);
    await tester.tap(find.text(_l10n.timetableWeekTemplate(8)));
    await _settle(tester);
    expect(controller.state.selectedWeek, 8);

    // 「今」滚动到周三后横向滚动条已离开左边缘：第一次右滑先回到左边缘，第二次右滑切回第 7 周
    await tester.dragFrom(const Offset(100, 420), const Offset(140, 0));
    await _settle(tester);
    expect(controller.state.selectedWeek, 8);

    await tester.dragFrom(const Offset(100, 420), const Offset(140, 0));
    await _settle(tester);
    expect(controller.state.selectedWeek, 7);

    // 切到周时间线，使用 WeekSwipeSequence 连续两次同向左滑才切到第 8 周
    await tester.tap(
      find.byWidgetPredicate(
        (widget) =>
            widget is IconButton &&
            widget.tooltip ==
                _l10n.timetableViewSwitchCurrent(_l10n.timetableViewWeekGrid),
      ),
    );
    await _settle(tester);
    await tester.tap(find.text(_l10n.timetableViewWeekTimeline));
    await _settle(tester);

    await tester.dragFrom(const Offset(300, 420), const Offset(-140, 0));
    await _settle(tester);
    expect(controller.state.selectedWeek, 7);

    await tester.dragFrom(const Offset(300, 420), const Offset(-140, 0));
    await _settle(tester);
    expect(controller.state.selectedWeek, 8);
  });

  testWidgets('同步失败保留旧课表并可打开同步说明弹窗触发继续同步与重新登录', (tester) async {
    final week7 = _sampleWeek();
    final (controller, _) = await _pumpTimetable(
      tester,
      state: AppState(
        restoring: false,
        authenticated: true,
        account: '20260001',
        semesterId: week7.semesterId,
        timetables: {7: week7},
        availableWeeks: const [7],
        currentWeek: 7,
        selectedWeek: 7,
        error: const SchoolNetworkException(),
      ),
    );

    // 同步失败时旧课表仍在
    expect(find.text('数据结构'), findsOneWidget);
    expect(find.text(_l10n.schoolErrorNetwork), findsOneWidget);

    // 点同步状态按钮弹出说明弹窗
    await tester.tap(
      find.byWidgetPredicate(
        (widget) =>
            widget is IconButton &&
            widget.tooltip == _l10n.coreSyncErrorDescription,
      ),
    );
    await _settle(tester);
    expect(find.text(_l10n.coreSyncExplanationTitle), findsOneWidget);
    expect(
      find.text(_l10n.coreSyncFailedTemplate(_l10n.schoolErrorNetwork)),
      findsOneWidget,
    );

    await tester.tap(find.text(_l10n.coreSyncContinue));
    await _settle(tester);
    expect(controller.refreshCalls, 1);

    // 会话失效警告态，点重新登录打开网页登录
    controller.emit(
      controller.state.copyWith(
        authenticated: false,
        requiresLogin: true,
        error: null,
      ),
    );
    await _settle(tester);
    expect(find.text('数据结构'), findsOneWidget);
    await tester.tap(
      find.byWidgetPredicate(
        (widget) =>
            widget is IconButton &&
            widget.tooltip == _l10n.coreSyncWarningDescription,
      ),
    );
    await _settle(tester);
    expect(find.text(_l10n.coreSyncWarningSessionExpired), findsWidgets);
    await tester.tap(find.text(_l10n.coreActionRelogin));
    expect(controller.state.webLoginOpen, isTrue);
  });

  testWidgets('提醒定位目标高亮课程并在切周后清除', (tester) async {
    final week7 = _sampleWeek();
    final week8 = _weekEight();
    final target = ReminderTimetableTarget.parse({
      'action': ReminderTimetableTarget.action,
      'reminder_account_key': reminderAccountKey('20260001'),
      'reminder_semester': week7.semesterId,
      'reminder_week': 7,
      'reminder_date': '2026-10-12',
      'reminder_course_ids': const ['c-mon-1'],
    })!;

    final (controller, _) = await _pumpTimetable(
      tester,
      state: AppState(
        restoring: false,
        authenticated: true,
        account: '20260001',
        semesterId: week7.semesterId,
        timetables: {7: week7, 8: week8},
        availableWeeks: const [7, 8],
        currentWeek: 7,
        selectedWeek: 7,
        reminderTarget: target,
      ),
    );

    await tester.tap(
      find.byWidgetPredicate(
        (w) =>
            w is IconButton &&
            w.tooltip ==
                _l10n.timetableViewSwitchCurrent(_l10n.timetableViewWeekGrid),
      ),
    );
    await _settle(tester);
    await tester.tap(find.text(_l10n.timetableViewDayTimeline));
    await _settle(tester);
    // 日视图自动定位到提醒目标所在的周一，并高亮提醒定位标签
    expect(find.text('数据结构'), findsOneWidget);
    expect(find.text(_l10n.timetableReminderHighlighted), findsOneWidget);

    // 切到下一周后清除 reminderTarget
    await tester.tap(
      find.byWidgetPredicate(
        (widget) =>
            widget is IconButton && widget.tooltip == _l10n.timetableNextWeek,
      ),
    );
    await _settle(tester);
    expect(controller.state.selectedWeek, 8);
    expect(controller.state.reminderTarget, isNull);
    expect(find.text(_l10n.timetableReminderHighlighted), findsNothing);
  });

  testWidgets('课表加载前点今，挂载网格后定位到同步提示下方的当天节次', (tester) async {
    final (controller, _) = await _pumpTimetable(
      tester,
      size: const Size(360, 520),
      state: const AppState(
        restoring: false,
        authenticated: true,
        account: '20260001',
        availableWeeks: [7],
        selectedWeek: 7,
        currentWeek: 7,
        error: SchoolNetworkException(),
      ),
    );
    expect(find.byType(TimetableGridView), findsNothing);
    await tester.tap(
      find.byWidgetPredicate(
        (w) => w is IconButton && w.tooltip == _l10n.timetableToday,
      ),
    );
    await _settle(tester);
    controller.emit(
      controller.state.copyWith(
        timetables: {
          7: _sampleWeek(
            courses: [
              Course(
                id: 'late',
                courseId: '',
                name: '下午课程',
                teacher: '',
                location: '',
                dayOfWeek: DateTime.wednesday,
                periods: [5, 6],
                startTime: '',
                endTime: '',
                teachingWeeks: '',
              ),
            ],
          ),
        },
      ),
    );
    await _settle(tester);
    final grid = tester.widget<TimetableGridView>(
      find.byType(TimetableGridView),
    );
    expect(grid.horizontalController.offset, greaterThan(0));
    final viewport = tester.getRect(find.byType(TimetableGridView));
    final row = tester.getRect(find.text('05'));
    expect(
      row.top,
      closeTo(viewport.top + (viewport.height - 72) * 0.3 + 12, 2),
    );
    expect(find.text('下午课程').hitTestable(), findsOneWidget);
  });

  for (final view in [TimetableView.weekGrid, TimetableView.weekTimeline]) {
    testWidgets('${view.name} 提醒课程稍后加载，保留定位请求', (tester) async {
      final week = _sampleWeek(courses: []);
      final target = ReminderTimetableTarget.parse({
        'action': ReminderTimetableTarget.action,
        'reminder_account_key': reminderAccountKey('20260001'),
        'reminder_semester': week.semesterId,
        'reminder_week': 7,
        'reminder_date': '2026-10-18',
        'reminder_course_ids': ['sun'],
      })!;
      final (controller, _) = await _pumpTimetable(
        tester,
        size: const Size(360, 560),
        initialStoredView: view.storedName,
        state: AppState(
          restoring: false,
          authenticated: true,
          account: '20260001',
          currentWeek: 7,
          selectedWeek: 7,
          availableWeeks: const [7],
          timetables: {7: week},
          reminderTarget: target,
        ),
      );
      controller.emit(
        controller.state.copyWith(
          timetables: {
            7: _sampleWeek(
              courses: [
                Course(
                  id: 'sun',
                  courseId: '',
                  name: '周日课程',
                  teacher: '',
                  location: '',
                  dayOfWeek: 7,
                  periods: [7, 8],
                  startTime: '',
                  endTime: '',
                  teachingWeeks: '',
                ),
              ],
            ),
          },
        ),
      );
      await _settle(tester);
      expect(find.text('周日课程').hitTestable(), findsOneWidget);
    });
  }

  testWidgets('窄屏日视图首次显示与从周时间线进入都露出选中周日', (tester) async {
    final (controller, _) = await _pumpTimetable(
      tester,
      initialStoredView: TimetableView.day.storedName,
      clock: () => _fixedNow.add(const Duration(days: 4)),
      state: const AppState(
        restoring: false,
        authenticated: true,
        selectedWeek: 7,
        availableWeeks: [7],
        currentWeek: 7,
      ),
    );
    controller.emit(controller.state.copyWith(timetables: {7: _sampleWeek()}));
    await _settle(tester);
    final sunday = find.text(
      _l10n.timetableWeekdayTemplate(_l10n.coreWeekdayShort7),
    );
    void expectSundayVisible() {
      final controller = tester
          .widget<TimetableTimelineView>(find.byType(TimetableTimelineView))
          .dayStripController;
      expect(controller.offset, greaterThan(0));
      final viewport = tester.getRect(
        find.byWidgetPredicate(
          (w) => w is SingleChildScrollView && w.controller == controller,
        ),
      );
      expect(viewport.contains(tester.getCenter(sunday)), isTrue);
    }

    expectSundayVisible();
    Future<void> changeView(String from, String to) async {
      await tester.tap(
        find.byWidgetPredicate(
          (w) =>
              w is IconButton &&
              w.tooltip == _l10n.timetableViewSwitchCurrent(from),
        ),
      );
      await _settle(tester);
      await tester.tap(find.text(to));
      await _settle(tester);
    }

    tester
        .widget<TimetableTimelineView>(find.byType(TimetableTimelineView))
        .dayStripController
        .jumpTo(0);
    await changeView(
      _l10n.timetableViewDayTimeline,
      _l10n.timetableViewWeekTimeline,
    );
    await changeView(
      _l10n.timetableViewWeekTimeline,
      _l10n.timetableViewDayTimeline,
    );
    expectSundayVisible();
  });

  testWidgets('进行中课程跨分钟更新，离屏暂停计时并在返回后恢复', (tester) async {
    var reads = 0;
    final start = tester.binding.clock.now();
    final week = _sampleWeek();
    await _pumpTimetable(
      tester,
      initialStoredView: TimetableView.day.storedName,
      clock: () {
        reads++;
        return DateTime.utc(
          2026,
          10,
          14,
          1,
          39,
          55,
        ).add(tester.binding.clock.now().difference(start));
      },
      state: AppState(
        restoring: false,
        authenticated: true,
        currentWeek: 7,
        selectedWeek: 7,
        availableWeeks: const [7],
        timetables: {7: week},
      ),
    );
    expect(find.text(_l10n.timetableCourseInProgress), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
    expect(find.text(_l10n.timetableCourseInProgress), findsNothing);
    tester
        .widget<NavigationDock>(find.byType(NavigationDock))
        .onSelected(AppDestination.profile.index);
    await _settle(tester);
    final hiddenReads = reads;
    await tester.pump(const Duration(minutes: 2));
    expect(reads, hiddenReads);
    tester
        .widget<NavigationDock>(find.byType(NavigationDock))
        .onSelected(AppDestination.timetable.index);
    await _settle(tester);
    final visibleReads = reads;
    await tester.pump(const Duration(minutes: 1));
    expect(reads, greaterThan(visibleReads));
  });

  testWidgets('大字号下周网格渲染不溢出，PageScaffold 溢出菜单与标题菜单正常工作', (tester) async {
    final week7 = _sampleWeek();
    await _pumpTimetable(
      tester,
      textScale: 1.5,
      state: AppState(
        restoring: false,
        authenticated: true,
        account: '20260001',
        semesterId: week7.semesterId,
        timetables: {7: week7},
        availableWeeks: const [7],
        currentWeek: 7,
        selectedWeek: 7,
      ),
    );
    expect(tester.takeException(), isNull);
    expect(find.text('数据结构'), findsOneWidget);

    var pickedTitle = false;
    var pickedOverflow = false;
    await tester.pumpWidget(
      PrismApp(
        localizationsDelegates: const [
          AppLocalizations.delegate,
          AppUiLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        home: ViewScope(
          size: const Size(390, 844),
          isMobile: true,
          child: PageScaffold(
            title: '测试页',
            subtitle: '副标题',
            titleMenuItems: [
              PopupMenuItem(label: '标题项', onPressed: () => pickedTitle = true),
            ],
            iconActions: [
              IconButtonData(
                glyph: AppGlyphs.add,
                tooltip: '动作一',
                onPressed: () {},
              ),
              IconButtonData(
                glyph: AppGlyphs.refresh,
                tooltip: '动作二',
                onPressed: () {},
              ),
              IconButtonData(
                glyph: AppGlyphs.settings,
                tooltip: '动作三',
                onPressed: () {},
              ),
              IconButtonData(
                glyph: AppGlyphs.info,
                tooltip: '溢出动作',
                onPressed: () => pickedOverflow = true,
              ),
            ],
            body: const SizedBox.expand(),
          ),
        ),
      ),
    );
    await _settle(tester);

    expect(find.text('副标题'), findsOneWidget);
    await tester.tap(find.text('测试页'));
    await _settle(tester);
    await tester.tap(find.text('标题项'));
    await _settle(tester);
    expect(pickedTitle, isTrue);

    await tester.tap(
      find.byWidgetPredicate(
        (widget) =>
            widget is IconButton &&
            widget.icon is BarItemGlyph &&
            ((widget.icon as BarItemGlyph).child as GlyphIcon).glyph ==
                Glyphs.more,
      ),
    );
    await _settle(tester);
    await tester.tap(find.text('溢出动作'));
    await _settle(tester);
    expect(pickedOverflow, isTrue);
  });

  testWidgets('课表透明模糊顶栏穿透与周次胶囊滚动联动收拢、可交互并可滚回还原', (tester) async {
    final week7 = _sampleWeek();
    final week8 = _weekEight();
    final (controller, _) = await _pumpTimetable(
      tester,
      size: const Size(390, 640),
      state: AppState(
        restoring: false,
        authenticated: true,
        account: '20260001',
        semesterId: week7.semesterId,
        timetables: {7: week7, 8: week8},
        availableWeeks: const [7, 8],
        currentWeek: 7,
        selectedWeek: 7,
      ),
    );

    final scaffold = tester.widget<PageScaffold>(find.byType(PageScaffold));
    expect(scaffold.headerBuilder, isNull);
    final headerFinder = find.byType(FloatingHeader);
    expect(
      find.descendant(of: headerFinder, matching: find.byType(BackdropFilter)),
      findsOneWidget,
    );

    final headerRect = tester.getRect(headerFinder);
    final capsuleFinder = find.byType(LiquidGlassCapsule);
    final titleFinder = find.byType(CollapsingBarTitle);
    final viewButtonFinder = find.byWidgetPredicate(
      (w) =>
          w is IconButton &&
          w.tooltip ==
              _l10n.timetableViewSwitchCurrent(_l10n.timetableViewWeekGrid),
    );
    final todayButtonFinder = find.byWidgetPredicate(
      (w) => w is IconButton && w.tooltip == _l10n.timetableToday,
    );

    double titleOpacity() => tester
        .widget<Opacity>(
          find.descendant(of: titleFinder, matching: find.byType(Opacity)),
        )
        .opacity;

    final expandedCapsule = tester.getRect(capsuleFinder);
    final viewRect = tester.getRect(viewButtonFinder);
    final todayRect = tester.getRect(todayButtonFinder);
    expect(titleOpacity(), closeTo(1.0, 0.01));
    expect(expandedCapsule.top, greaterThanOrEqualTo(headerRect.bottom));
    expect(expandedCapsule.height, closeTo(collapsingBarExpandedHeight, 0.5));
    expect(find.text(_l10n.timetableWeekCurrentTemplate(7)), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('数据结构')).dy,
      greaterThan(expandedCapsule.bottom),
    );

    final grid = tester.widget<TimetableGridView>(
      find.byType(TimetableGridView),
    );
    // 滚动联动仅局部更新标题与胶囊，严禁触发整页或网格重建；中间态不与右侧按钮重叠。
    final rebuilt = <Type>[];
    final previousRebuildHook = debugOnRebuildDirtyWidget;
    debugOnRebuildDirtyWidget = (element, builtOnce) {
      rebuilt.add(element.widget.runtimeType);
    };
    try {
      for (final offset in [24.0, 36.0, 54.0, 72.0]) {
        grid.verticalController.jumpTo(offset);
        await tester.pump();
        final current = tester.getRect(capsuleFinder);
        if (current.top < viewRect.bottom) {
          expect(current.right, lessThanOrEqualTo(viewRect.left));
        }
      }
    } finally {
      debugOnRebuildDirtyWidget = previousRebuildHook;
    }
    expect(rebuilt, isNot(contains(TimetablePage)));
    expect(rebuilt, isNot(contains(TimetableGridView)));

    // 完全收拢后：课程穿透至模糊顶栏下方，标题淡出且屏蔽点击，胶囊入栏并与「今」按钮齐平。
    grid.verticalController.jumpTo(160);
    await tester.pump();
    expect(
      tester.getTopLeft(find.text('数据结构')).dy,
      lessThan(headerRect.bottom),
    );
    expect(titleOpacity(), closeTo(0.0, 0.01));
    expect(
      tester
          .widget<IgnorePointer>(
            find.descendant(
              of: titleFinder,
              matching: find.byType(IgnorePointer),
            ),
          )
          .ignoring,
      isTrue,
    );

    final collapsedCapsule = tester.getRect(capsuleFinder);
    expect(collapsedCapsule.width, lessThan(expandedCapsule.width));
    expect(collapsedCapsule.top, closeTo(todayRect.top, 0.5));
    expect(collapsedCapsule.height, closeTo(todayRect.height, 0.5));
    expect(collapsedCapsule.right, lessThanOrEqualTo(viewRect.left));
    expect(find.text(_l10n.timetableWeekTemplate(7)), findsOneWidget);

    // 收拢态下仍可点击下一周与选周菜单。
    await tester.tap(
      find.byWidgetPredicate(
        (w) => w is IconButton && w.tooltip == _l10n.timetableNextWeek,
      ),
    );
    await _settle(tester);
    expect(controller.state.selectedWeek, 8);
    expect(find.text(_l10n.timetableWeekTemplate(8)), findsOneWidget);

    await tester.tap(find.text(_l10n.timetableWeekTemplate(8)));
    await _settle(tester);
    expect(find.byType(PopupMenu), findsOneWidget);
    await tester.tap(find.text(_l10n.timetableWeekCurrentTemplate(7)));
    await _settle(tester);
    expect(controller.state.selectedWeek, 7);

    // 滚回顶部后完整还原展开态与标题。
    grid.verticalController.jumpTo(0);
    await tester.pump();
    expect(titleOpacity(), closeTo(1.0, 0.01));
    final restoredCapsule = tester.getRect(capsuleFinder);
    expect(restoredCapsule.top, closeTo(expandedCapsule.top, 0.5));
    expect(restoredCapsule.width, closeTo(expandedCapsule.width, 0.5));
    expect(find.text(_l10n.timetableWeekCurrentTemplate(7)), findsOneWidget);
  });

  testWidgets('横向滚动课表网格与日视图日期条不触发顶栏收拢，切换视图同步进度', (tester) async {
    final week7 = _sampleWeek();
    await _pumpTimetable(
      tester,
      size: const Size(360, 600),
      state: AppState(
        restoring: false,
        authenticated: true,
        account: '20260001',
        semesterId: week7.semesterId,
        timetables: {7: week7},
        availableWeeks: const [7],
        currentWeek: 7,
        selectedWeek: 7,
      ),
    );

    final capsuleFinder = find.byType(LiquidGlassCapsule);
    final titleFinder = find.byType(CollapsingBarTitle);
    double titleOpacity() => tester
        .widget<Opacity>(
          find.descendant(of: titleFinder, matching: find.byType(Opacity)),
        )
        .opacity;

    final expandedCapsule = tester.getRect(capsuleFinder);
    final grid = tester.widget<TimetableGridView>(
      find.byType(TimetableGridView),
    );
    expect(grid.horizontalController.position.maxScrollExtent, greaterThan(0));
    grid.horizontalController.jumpTo(40);
    await tester.pump();
    expect(titleOpacity(), closeTo(1.0, 0.01));
    expect(
      tester.getRect(capsuleFinder).top,
      closeTo(expandedCapsule.top, 0.5),
    );
    expect(
      tester.getRect(capsuleFinder).width,
      closeTo(expandedCapsule.width, 0.5),
    );

    // 垂直滚到底部收拢，再切至周时间线（顶部）自动还原展开态。
    grid.verticalController.jumpTo(120);
    await tester.pump();
    expect(titleOpacity(), closeTo(0.0, 0.01));

    await tester.tap(
      find.byWidgetPredicate(
        (w) =>
            w is IconButton &&
            w.tooltip ==
                _l10n.timetableViewSwitchCurrent(_l10n.timetableViewWeekGrid),
      ),
    );
    await _settle(tester);
    await tester.tap(find.text(_l10n.timetableViewWeekTimeline));
    await _settle(tester);
    expect(titleOpacity(), closeTo(1.0, 0.01));
    expect(
      tester.getRect(capsuleFinder).top,
      closeTo(expandedCapsule.top, 0.5),
    );

    // 切至日视图并横向滚动日期条，顶栏仍保持展开。
    await tester.tap(
      find.byWidgetPredicate(
        (w) =>
            w is IconButton &&
            w.tooltip ==
                _l10n.timetableViewSwitchCurrent(
                  _l10n.timetableViewWeekTimeline,
                ),
      ),
    );
    await _settle(tester);
    await tester.tap(find.text(_l10n.timetableViewDayTimeline));
    await _settle(tester);
    final timeline = tester.widget<TimetableTimelineView>(
      find.byType(TimetableTimelineView),
    );
    expect(
      timeline.dayStripController.position.maxScrollExtent,
      greaterThan(0),
    );
    timeline.dayStripController.jumpTo(
      timeline.dayStripController.position.maxScrollExtent,
    );
    await tester.pump();
    expect(titleOpacity(), closeTo(1.0, 0.01));
    expect(
      tester.getRect(capsuleFinder).top,
      closeTo(expandedCapsule.top, 0.5),
    );
  });

  for (final scenario in [
    (width: 320.0, textScale: 1.3, glass: ThemeGlass.none),
    (width: 360.0, textScale: 1.3, glass: ThemeGlass.none),
    (width: 320.0, textScale: 1.0, glass: ThemeGlass.ultra),
  ]) {
    testWidgets(
      '课表在 ${scenario.width.toInt()}px / ${scenario.textScale}x / ${scenario.glass.name} 展开与收拢零溢出',
      (tester) async {
        final week7 = _sampleWeek(week: 18, currentWeek: 18);
        await _pumpTimetable(
          tester,
          size: Size(scenario.width, 640),
          textScale: scenario.textScale,
          glass: scenario.glass,
          suiteToggles: {
            loadHatuExportSuite().id: SuiteToggleConfig(
              disabledExtensionIds: const {'hatu.ext.timetable_ics'},
            ),
          },
          state: AppState(
            restoring: false,
            authenticated: true,
            account: '20260001',
            semesterId: week7.semesterId,
            timetables: {18: week7},
            availableWeeks: const [17, 18],
            currentWeek: 18,
            selectedWeek: 18,
          ),
        );
        expect(tester.takeException(), isNull);
        final capsuleFinder = find.byType(LiquidGlassCapsule);
        if (scenario.glass != ThemeGlass.none) {
          expect(
            find.descendant(
              of: capsuleFinder,
              matching: find.byType(LiquidGlass),
            ),
            findsOneWidget,
          );
        }

        final grid = tester.widget<TimetableGridView>(
          find.byType(TimetableGridView),
        );
        grid.verticalController.jumpTo(120);
        await tester.pump();
        expect(tester.takeException(), isNull);

        final capsuleRect = tester.getRect(capsuleFinder);
        final barGroup = find.byType(TonalButtonGroup);
        expect(barGroup, findsOneWidget);
        final barButtons = tester
            .widgetList<IconButton>(
              find.descendant(of: barGroup, matching: find.byType(IconButton)),
            )
            .toList();
        expect(barButtons.map((button) => button.tooltip), [
          _l10n.featureEntryNotices,
          _l10n.timetableViewSwitchCurrent(_l10n.timetableViewWeekGrid),
          _l10n.timetableSyncAction,
        ]);
        final noticeRect = tester.getRect(
          find.byWidgetPredicate(
            (w) => w is IconButton && w.tooltip == _l10n.featureEntryNotices,
          ),
        );
        final todayRect = tester.getRect(
          find.byWidgetPredicate(
            (w) => w is IconButton && w.tooltip == _l10n.timetableToday,
          ),
        );
        expect(capsuleRect.top, closeTo(todayRect.top, 0.5));
        expect(capsuleRect.height, closeTo(todayRect.height, 0.5));
        expect(capsuleRect.right, lessThanOrEqualTo(noticeRect.left));
      },
    );
  }

  testWidgets('视图偏好写入失败时提示，并按当前视图的滚动位置恢复收拢进度', (tester) async {
    final week7 = _sampleWeek();
    await _pumpTimetable(
      tester,
      size: const Size(390, 640),
      failViewWrite: true,
      state: AppState(
        restoring: false,
        authenticated: true,
        account: '20260001',
        semesterId: week7.semesterId,
        timetables: {7: week7},
        availableWeeks: const [7],
        currentWeek: 7,
        selectedWeek: 7,
      ),
    );

    final grid = tester.widget<TimetableGridView>(
      find.byType(TimetableGridView),
    );
    final capsuleFinder = find.byType(LiquidGlassCapsule);
    grid.verticalController.jumpTo(36);
    await tester.pump();
    final collapsed = tester.getRect(capsuleFinder);

    await tester.tap(
      find.byWidgetPredicate(
        (widget) =>
            widget is IconButton &&
            widget.tooltip ==
                _l10n.timetableViewSwitchCurrent(_l10n.timetableViewWeekGrid),
      ),
    );
    await _settle(tester);
    await tester.tap(find.text(_l10n.timetableViewWeekTimeline));
    await _settle(tester);

    // 切换失败：保留原视图并提示，收拢进度按仍在显示的网格滚回原位置而不是归零。
    expect(find.text(_l10n.timetableViewSaveFailed), findsOneWidget);
    expect(find.byType(TimetableGridView), findsOneWidget);
    final restored = tester.getRect(capsuleFinder);
    expect(restored.width, closeTo(collapsed.width, 0.5));
    expect(restored.top, closeTo(collapsed.top, 0.5));
    expect(restored.left, closeTo(collapsed.left, 0.5));
  });

  for (final rtl in [false, true]) {
    testWidgets('顶栏收拢胶囊避开外侧安全区且不压住操作按钮（RTL $rtl）', (tester) async {
      final progress = ValueNotifier<double>(1.0);
      addTearDown(progress.dispose);
      const safe = 44.0;
      const width = 420.0;
      const trailing = 200.0;
      tester.view.physicalSize = const Size(width, 600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        PrismApp(
          home: Directionality(
            textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
            child: MediaQuery(
              data: const MediaQueryData(
                size: Size(width, 600),
                padding: EdgeInsets.only(left: safe, right: safe, top: 24),
              ),
              child: ViewScope(
                size: const Size(width, 600),
                isMobile: false,
                child: CollapsingBarOverlay(
                  controller: progress,
                  trailingReservedWidth: trailing,
                  maxCollapsedWidth: 208,
                  switcherBuilder: (context, metrics) =>
                      const SizedBox(key: ValueKey('capsule')),
                  child: const SizedBox.expand(),
                ),
              ),
            ),
          ),
        ),
      );

      final box = tester.getRect(find.byKey(const ValueKey('capsule')));
      // start 侧贴住安全区；宽度让开另一侧的安全区与操作按钮，绝不重叠。
      final startEdge = rtl ? width - safe : safe;
      expect(rtl ? box.right : box.left, closeTo(startEdge, 0.5));
      expect(box.width, lessThan(208));
      if (rtl) {
        expect(box.left, greaterThanOrEqualTo(safe + trailing));
      } else {
        expect(box.right, lessThanOrEqualTo(width - safe - trailing));
      }
    });
  }

  testWidgets('打开课程详情弹层时顶栏操作与周次胶囊保持可见（不透明度 1.0），关闭后复原正常', (tester) async {
    final week7 = _sampleWeek();
    await _pumpTimetable(
      tester,
      state: AppState(
        restoring: false,
        authenticated: true,
        account: '20260001',
        semesterId: week7.semesterId,
        timetables: {7: week7},
        availableWeeks: const [7],
        currentWeek: 7,
        selectedWeek: 7,
      ),
    );

    double effectiveOpacity(Finder target) {
      var opacity = 1.0;
      for (final widget in tester.widgetList(
        find.ancestor(of: target, matching: find.byType(Widget)),
      )) {
        if (widget is LiquidGlassFade) {
          opacity *= widget.opacity.value;
        } else if (widget is FadeTransition) {
          opacity *= widget.opacity.value;
        } else if (widget is Opacity) {
          opacity *= widget.opacity;
        }
      }
      return opacity;
    }

    final capsuleFinder = find.byType(LiquidGlassCapsule);
    final actionGroupFinder = find.byType(TonalButtonGroup).first;

    expect(effectiveOpacity(capsuleFinder), closeTo(1.0, 0.01));
    expect(effectiveOpacity(actionGroupFinder), closeTo(1.0, 0.01));

    await tester.tap(find.text('高等数学'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 120));
    expect(effectiveOpacity(capsuleFinder), closeTo(1.0, 0.01));
    expect(effectiveOpacity(actionGroupFinder), closeTo(1.0, 0.01));

    await _settle(tester);
    expect(find.text(_l10n.timetableDetailLocation), findsOneWidget);
    expect(effectiveOpacity(capsuleFinder), closeTo(1.0, 0.01));
    expect(effectiveOpacity(actionGroupFinder), closeTo(1.0, 0.01));

    await tester.binding.handlePopRoute();
    await _settle(tester);
    expect(effectiveOpacity(capsuleFinder), closeTo(1.0, 0.01));
    expect(effectiveOpacity(actionGroupFinder), closeTo(1.0, 0.01));
  });

  testWidgets('周网格连续多次切周（下周 -> 上周 -> 下周）每次均真实播放过渡动画', (tester) async {
    final week7 = _sampleWeek();
    final week8 = _weekEight();
    await _pumpTimetable(
      tester,
      gridAnimation: TimetableGridAnimation.sharedAxis,
      state: AppState(
        restoring: false,
        authenticated: true,
        account: '20260001',
        semesterId: week7.semesterId,
        timetables: {7: week7, 8: week8},
        availableWeeks: const [7, 8],
        currentWeek: 7,
        selectedWeek: 7,
      ),
    );
    final nextBtn = find.byWidgetPredicate(
      (w) => w is IconButton && w.tooltip == _l10n.timetableNextWeek,
    );
    final prevBtn = find.byWidgetPredicate(
      (w) => w is IconButton && w.tooltip == _l10n.timetablePrevWeek,
    );

    for (final (step, goNext) in [(1, true), (2, false), (3, true)]) {
      await tester.tap(goNext ? nextBtn : prevBtn);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 120));
      expect(
        find.text('数据结构'),
        findsOneWidget,
        reason: '周网格第 $step 次切周中帧应保留旧/新周数据结构',
      );
      expect(
        find.text('大学物理'),
        findsOneWidget,
        reason: '周网格第 $step 次切周中帧应保留旧/新周大学物理',
      );
      await _settle(tester);
      expect(find.text(goNext ? '大学物理' : '数据结构'), findsOneWidget);
      expect(find.text(goNext ? '数据结构' : '大学物理'), findsNothing);
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('周时间线连续多次切周每次均播放动画，且大字号空日展示动态插画零溢出', (tester) async {
    final week7 = _sampleWeek();
    final week8 = _weekEight();
    await _pumpTimetable(
      tester,
      initialStoredView: TimetableView.weekTimeline.storedName,
      timelineAnimation: TimetableTimelineAnimation.axisGrowth,
      textScale: 1.3,
      state: AppState(
        restoring: false,
        authenticated: true,
        account: '20260001',
        semesterId: week7.semesterId,
        timetables: {7: week7, 8: week8},
        availableWeeks: const [7, 8],
        currentWeek: 7,
        selectedWeek: 7,
      ),
    );
    expect(find.byType(EmptyIllustration), findsWidgets);
    expect(tester.takeException(), isNull);

    final nextBtn = find.byWidgetPredicate(
      (w) => w is IconButton && w.tooltip == _l10n.timetableNextWeek,
    );
    final prevBtn = find.byWidgetPredicate(
      (w) => w is IconButton && w.tooltip == _l10n.timetablePrevWeek,
    );

    for (final (step, goNext) in [(1, true), (2, false), (3, true)]) {
      await tester.tap(goNext ? nextBtn : prevBtn);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 80));
      expect(
        find.text('数据结构'),
        findsOneWidget,
        reason: '周时间线第 $step 次切周中帧应存在数据结构',
      );
      expect(
        find.text('大学物理'),
        findsOneWidget,
        reason: '周时间线第 $step 次切周中帧应存在大学物理',
      );
      await _settle(tester);
      expect(find.text(goNext ? '大学物理' : '数据结构'), findsOneWidget);
      expect(find.text(goNext ? '数据结构' : '大学物理'), findsNothing);
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('日视图与日期条连续多次切周（下周 -> 上周 -> 下周）每次均真实播放过渡动画', (tester) async {
    final week7 = _sampleWeek();
    final week8 = _weekEight();
    await _pumpTimetable(
      tester,
      initialStoredView: TimetableView.day.storedName,
      dayAnimation: TimetableDayAnimation.directionalPage,
      state: AppState(
        restoring: false,
        authenticated: true,
        account: '20260001',
        semesterId: week7.semesterId,
        timetables: {7: week7, 8: week8},
        availableWeeks: const [7, 8],
        currentWeek: 7,
        selectedWeek: 7,
      ),
    );
    await tester.tap(
      find.text(_l10n.timetableWeekdayTemplate(_l10n.coreWeekdayShort2)),
    );
    await _settle(tester);
    expect(find.text(_l10n.timetableDayEmpty), findsOneWidget);
    expect(find.text('10/13'), findsOneWidget);

    final nextBtn = find.byWidgetPredicate(
      (w) => w is IconButton && w.tooltip == _l10n.timetableNextWeek,
    );
    final prevBtn = find.byWidgetPredicate(
      (w) => w is IconButton && w.tooltip == _l10n.timetablePrevWeek,
    );

    for (final (step, goNext) in [(1, true), (2, false), (3, true)]) {
      await tester.tap(goNext ? nextBtn : prevBtn);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 120));
      expect(
        find.text('10/13'),
        findsOneWidget,
        reason: '日视图日期条第 $step 次切周中帧应保留旧/新日期 10/13',
      );
      expect(
        find.text('10/20'),
        findsOneWidget,
        reason: '日视图日期条第 $step 次切周中帧应保留旧/新日期 10/20',
      );
      expect(
        find.text('大学物理'),
        findsOneWidget,
        reason: '日视图正文第 $step 次切周中帧应同时包含大学物理',
      );
      expect(
        find.text(_l10n.timetableDayEmpty),
        findsOneWidget,
        reason: '日视图正文第 $step 次切周中帧应同时包含空日视图',
      );
      await _settle(tester);
      expect(
        find.text(goNext ? '大学物理' : _l10n.timetableDayEmpty),
        findsOneWidget,
      );
      expect(
        find.text(goNext ? _l10n.timetableDayEmpty : '大学物理'),
        findsNothing,
      );
      expect(find.text(goNext ? '10/20' : '10/13'), findsOneWidget);
      expect(find.text(goNext ? '10/13' : '10/20'), findsNothing);
    }
    expect(tester.takeException(), isNull);
  });

  for (final style in TimetableGridAnimation.values) {
    testWidgets('周网格动画 ${style.name} 前后切周及快速打断平稳收束', (tester) async {
      final week7 = _sampleWeek();
      final week8 = _weekEight();
      await _pumpTimetable(
        tester,
        gridAnimation: style,
        state: AppState(
          restoring: false,
          authenticated: true,
          account: '20260001',
          semesterId: week7.semesterId,
          timetables: {7: week7, 8: week8},
          availableWeeks: const [7, 8],
          currentWeek: 7,
          selectedWeek: 7,
        ),
      );

      final nextBtn = find.byWidgetPredicate(
        (w) => w is IconButton && w.tooltip == _l10n.timetableNextWeek,
      );
      final prevBtn = find.byWidgetPredicate(
        (w) => w is IconButton && w.tooltip == _l10n.timetablePrevWeek,
      );

      await tester.tap(nextBtn);
      await tester.pump(const Duration(milliseconds: 120));
      await tester.pump(const Duration(milliseconds: 120));
      // 中途快速切回第 7 周验证可打断性
      await tester.tap(prevBtn);
      await _settle(tester);
      expect(find.text('数据结构'), findsOneWidget);
      expect(find.text('大学物理'), findsNothing);

      // 再次完整切到第 8 周
      await tester.tap(nextBtn);
      await _settle(tester);
      expect(find.text('大学物理'), findsOneWidget);
      expect(find.text('数据结构'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }

  for (final style in TimetableTimelineAnimation.values) {
    testWidgets('周时间线动画 ${style.name} 切周平稳收束', (tester) async {
      final week7 = _sampleWeek();
      final week8 = _weekEight();
      await _pumpTimetable(
        tester,
        initialStoredView: TimetableView.weekTimeline.storedName,
        timelineAnimation: style,
        state: AppState(
          restoring: false,
          authenticated: true,
          account: '20260001',
          semesterId: week7.semesterId,
          timetables: {7: week7, 8: week8},
          availableWeeks: const [7, 8],
          currentWeek: 7,
          selectedWeek: 7,
        ),
      );

      final nextBtn = find.byWidgetPredicate(
        (w) => w is IconButton && w.tooltip == _l10n.timetableNextWeek,
      );
      final prevBtn = find.byWidgetPredicate(
        (w) => w is IconButton && w.tooltip == _l10n.timetablePrevWeek,
      );

      await tester.tap(nextBtn);
      await tester.pump(const Duration(milliseconds: 160));
      await _settle(tester);
      expect(find.text('大学物理'), findsOneWidget);
      expect(find.text('数据结构'), findsNothing);

      await tester.tap(prevBtn);
      await _settle(tester);
      expect(find.text('数据结构'), findsOneWidget);
      expect(find.text('大学物理'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }

  for (final style in TimetableDayAnimation.values) {
    testWidgets('日视图动画 ${style.name} 切日与切周平稳收束', (tester) async {
      final week7 = _sampleWeek();
      final week8 = _weekEight();
      await _pumpTimetable(
        tester,
        initialStoredView: TimetableView.day.storedName,
        dayAnimation: style,
        state: AppState(
          restoring: false,
          authenticated: true,
          account: '20260001',
          semesterId: week7.semesterId,
          timetables: {7: week7, 8: week8},
          availableWeeks: const [7, 8],
          currentWeek: 7,
          selectedWeek: 7,
        ),
      );

      // 切到周一（后退）
      await tester.tap(
        find.text(_l10n.timetableWeekdayTemplate(_l10n.coreWeekdayShort1)),
      );
      await tester.pump(const Duration(milliseconds: 150));
      await _settle(tester);
      expect(find.text('数据结构'), findsOneWidget);

      // 切到周二（前进，空日）
      await tester.tap(
        find.text(_l10n.timetableWeekdayTemplate(_l10n.coreWeekdayShort2)),
      );
      await tester.pump(const Duration(milliseconds: 150));
      await _settle(tester);
      expect(find.text(_l10n.timetableDayEmpty), findsOneWidget);

      // 切到第 8 周（周二有「大学物理」）
      await tester.tap(
        find.byWidgetPredicate(
          (w) => w is IconButton && w.tooltip == _l10n.timetableNextWeek,
        ),
      );
      await tester.pump(const Duration(milliseconds: 160));
      await _settle(tester);
      expect(find.text('大学物理'), findsOneWidget);

      // 切回第 7 周（后退）
      await tester.tap(
        find.byWidgetPredicate(
          (w) => w is IconButton && w.tooltip == _l10n.timetablePrevWeek,
        ),
      );
      await _settle(tester);
      expect(find.text(_l10n.timetableDayEmpty), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('纯空宿主未安装插件时显示空态、隐藏通知铃且管理按钮可导航进入 PluginsView', (tester) async {
    await _pumpTimetable(tester, hatuCampus: false);

    expect(find.text(_l10n.timetableEmptyNoPluginLabel), findsOneWidget);
    expect(find.text(_l10n.timetableEmptyNoPluginDesc), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (w) => w is IconButton && w.tooltip == _l10n.featureEntryNotices,
      ),
      findsNothing,
    );

    await tester.tap(
      find.widgetWithText(FilledButton, _l10n.pluginsGoManageAction),
    );
    await _settle(tester);

    expect(find.byType(PluginsView), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('仅含 staticOnly 静态数据且缺日历与节次时间的插件展示静态降级横幅与课程卡片', (tester) async {
    final parsed = HatuPluginSuite.parseJson(
      jsonEncode({
        'schemaVersion': 2,
        'id': 'test.timetable.static_only',
        'category': 'academic',
        'name': '纯静态课表插件',
        'author': '测试工程',
        'version': '1.0.0',
        'description': '缺少周历日期与作息时刻的静态课表验证插件',
        'contributes': {
          'timetable': {
            'driver': 'static',
            'schoolName': '静态测试学院',
            'maxWeek': 18,
            'staticData': {
              'semesterId': '2026-2027-1',
              'currentWeek': 1,
              'maxWeek': 18,
              'courses': [
                {
                  'id': 'static-c1',
                  'name': '静态展示课程',
                  'teacher': '刘老师',
                  'location': '一教 101',
                  'dayOfWeek': 1,
                  'periods': [1, 2],
                  'weekNumbers': [1, 2],
                },
              ],
            },
          },
        },
      }),
    );
    expect(parsed.error, isNull);
    final staticSuite = parsed.suite!;

    await _pumpTimetable(
      tester,
      hatuCampus: false,
      pluginsState: InstalledPluginsState(
        suites: [staticSuite],
        activeTimetableSuiteId: staticSuite.id,
      ),
    );

    expect(find.text('静态展示课程'), findsOneWidget);
    expect(find.textContaining('当前课表仅以静态模式展示'), findsOneWidget);
    final todayBtn = tester.widget<IconButton>(
      find.byWidgetPredicate(
        (w) => w is IconButton && w.tooltip == _l10n.timetableToday,
      ),
    );
    expect(todayBtn.onPressed, isNull);
    expect(tester.takeException(), isNull);
  });

  testWidgets('挂载官方 AISchedule 示范插件以 fullLive 模式渲染示范课程且不显示静态降级横幅', (
    tester,
  ) async {
    await _pumpTimetable(tester, hatuCampus: false, aiScheduleDemo: true);

    final container = ProviderScope.containerOf(
      tester.element(find.byType(TimetablePage)),
    );
    container.read(pluginSelectedWeekProvider.notifier).state = 1;
    await _settle(tester);

    expect(find.text('2026-2027-1'), findsOneWidget);
    expect(find.text('数据结构与算法'), findsOneWidget);
    expect(find.text('概率论与数理统计'), findsOneWidget);
    expect(find.textContaining('当前课表仅以静态模式展示'), findsNothing);
    expect(
      find.byWidgetPredicate(
        (w) => w is IconButton && w.tooltip == _l10n.featureEntryNotices,
      ),
      findsNothing,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('课程详情弹窗展示关联待办、支持勾选完成并通过快录预填课程添加待办', (tester) async {
    final week7 = _sampleWeek();
    final today = DateTime.utc(2026, 10, 14);
    final scheduleStore = _MemoryScheduleStore(
      ScheduleData([
        ScheduleTask(
          id: 'cs-todo-1',
          title: '预习树与二叉树',
          when: ScheduleOnDay(today, time: '19:00'),
          courseId: 'cs101',
          courseName: '数据结构',
          category: '作业',
          reminderMinutes: 15,
        ),
        ScheduleTask(
          id: 'cs-todo-done',
          title: '完成链表练习',
          when: ScheduleOnDay(today.subtract(const Duration(days: 1))),
          courseId: 'cs101',
          courseName: '数据结构',
          done: true,
        ),
        ScheduleTask(
          id: 'other-course-todo',
          title: '高数习题课',
          when: ScheduleOnDay(today),
          courseId: 'math201',
          courseName: '高等数学',
        ),
      ]),
    );
    final schedule = ScheduleController(
      ScheduleOwner.fromAccount('20260001'),
      scheduleStore,
      (_, _) async => (tasks: const <ScheduleTask>[], raw: ''),
      current: () => true,
    );
    await schedule.load();
    addTearDown(schedule.dispose);

    await _pumpTimetable(
      tester,
      schedule: schedule,
      state: AppState(
        restoring: false,
        authenticated: true,
        account: '20260001',
        semesterId: week7.semesterId,
        timetables: {7: week7},
        availableWeeks: const [7],
        currentWeek: 7,
        selectedWeek: 7,
      ),
    );

    // 打开「数据结构」详情弹窗（周一第 1-2 节与软件工程实验重叠，先经冲突列表选中）。
    await tester.tap(find.text('数据结构'));
    await _settle(tester);
    await tester.tap(find.text('数据结构').last);
    await _settle(tester);

    expect(find.text(_l10n.timetableCourseSchedulesTitle), findsOneWidget);
    expect(find.text('预习树与二叉树'), findsOneWidget);
    expect(find.text('完成链表练习'), findsOneWidget);
    expect(find.text('高数习题课'), findsNothing);

    final pendingRow = find.ancestor(
      of: find.text('预习树与二叉树'),
      matching: find.byType(DecorationListItem),
    );
    final doneRow = find.ancestor(
      of: find.text('完成链表练习'),
      matching: find.byType(DecorationListItem),
    );
    expect(
      tester
          .widget<Checkbox>(
            find.descendant(of: pendingRow, matching: find.byType(Checkbox)),
          )
          .value,
      isFalse,
    );
    expect(
      tester
          .widget<Checkbox>(
            find.descendant(of: doneRow, matching: find.byType(Checkbox)),
          )
          .value,
      isTrue,
    );

    // 勾选关联待办完成。
    await tester.tap(
      find.bySemanticsLabel(_l10n.scheduleMarkDoneSemantics('预习树与二叉树')),
    );
    await _settle(tester);
    expect(
      schedule.data.tasks.firstWhere((t) => t.id == 'cs-todo-1').done,
      isTrue,
    );
    expect(scheduleStore.writes, 1);

    // 点击「添加本课待办」拉起离线快录并预填当前课程，保存后立即在课程详情列表可见。
    final addAction = find.text(_l10n.timetableAddCourseScheduleAction);
    await Scrollable.ensureVisible(tester.element(addAction), alignment: 0.5);
    await _settle(tester);
    await tester.tap(addAction);
    await _settle(tester);

    expect(find.text(_l10n.scheduleAddAction), findsOneWidget);
    await tester.enterText(
      find.widgetWithText(TextField, _l10n.scheduleQuickAddHint),
      '明天下午3点完成课程实验报告',
    );
    await _settle(tester);

    // 验证快录实时识别出明天与 15:00。
    expect(find.text(_l10n.classroomDateTomorrow), findsWidgets);
    expect(find.text('15:00'), findsOneWidget);

    await tester.tap(find.text(_l10n.coreActionSave));
    await _settle(tester);

    expect(find.text(_l10n.scheduleAddedToast), findsOneWidget);
    expect(scheduleStore.writes, 2);
    final added = schedule.data.tasks.firstWhere((t) => t.title == '完成课程实验报告');
    expect(added.courseId, 'cs101');
    expect(added.courseName, '数据结构');
    expect(
      added.when,
      ScheduleOnDay(DateTime.utc(2026, 10, 15), time: '15:00'),
    );
    expect(find.text('完成课程实验报告'), findsOneWidget);

    await tester.pump(const Duration(seconds: 4));
    await _settle(tester);
  });
}
