import 'dart:async';

import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hatucampushub/app/ui_localizations.dart';
import 'package:hatucampushub/data/ai/ai_models.dart';
import 'package:hatucampushub/data/ai/ai_providers.dart';
import 'package:hatucampushub/data/app/app_controller.dart';
import 'package:hatucampushub/data/app/app_providers.dart';
import 'package:hatucampushub/data/app/app_state.dart';
import 'package:hatucampushub/data/app/app_store.dart';
import 'package:hatucampushub/data/core/course.dart';
import 'package:hatucampushub/data/core/week_date.dart';
import 'package:hatucampushub/data/core/week_timetable.dart';
import 'package:hatucampushub/data/homework/homework_aggregator.dart';
import 'package:hatucampushub/data/homework/homework_platform_runner.dart';
import 'package:hatucampushub/data/homework/homework_plugin.dart';
import 'package:hatucampushub/data/homework/homework_registry.dart';
import 'package:hatucampushub/data/homework/homework_transport.dart';
import 'package:hatucampushub/data/reminder/reminder_identity.dart';
import 'package:hatucampushub/data/reminder/schedule_focus_target.dart';
import 'package:hatucampushub/data/schedule/schedule_controller.dart';
import 'package:hatucampushub/data/schedule/schedule_import_api.dart';
import 'package:hatucampushub/data/schedule/schedule_models.dart';
import 'package:hatucampushub/data/schedule/schedule_provider.dart';
import 'package:hatucampushub/data/schedule/schedule_store.dart';
import 'package:hatucampushub/l10n/l10n.dart';
import 'package:hatucampushub/l10n/schedule_localizations.dart';
import 'package:hatucampushub/ui/icons/icons.dart';
import 'package:hatucampushub/ui/page/collapsing_bar_switcher.dart';
import 'package:hatucampushub/ui/page/page_scaffold.dart';
import 'package:hatucampushub/views/schedule/schedule_calendar_view.dart';
import 'package:hatucampushub/views/schedule/schedule_form_sheet.dart';
import 'package:hatucampushub/views/schedule/schedule_ai_import_view.dart';
import 'package:hatucampushub/views/schedule/schedule_quadrant_view.dart';
import 'package:hatucampushub/views/schedule/schedule_task_tile.dart';
import 'package:hatucampushub/views/schedule/schedule_view.dart';
import 'package:hatucampushub/views/settings/ai_settings_view.dart';
import 'package:prism_ui/prism_ui.dart';

final _l10n = lookupAppLocalizations(const Locale('zh'));

/// 2026-11-25 10:00 Asia/Shanghai == 2026-11-25 02:00 UTC (Wednesday).
final _fixedNow = DateTime.utc(2026, 11, 25, 2, 0);
final _today = DateTime.utc(2026, 11, 25);

class _MemoryScheduleStore implements ScheduleStore {
  _MemoryScheduleStore([ScheduleData? initial, ScheduleData? guestInitial])
    : data = initial ?? ScheduleData(),
      guestData = guestInitial ?? ScheduleData();

  ScheduleData data;
  ScheduleData guestData;
  var writes = 0;
  var failNext = false;
  final mergeDecisions = <bool>[];

  @override
  Future<ScheduleSnapshot> read(ScheduleOwner owner) async =>
      (revision: writes, data: owner.isGuest ? guestData : data);

  @override
  Future<int?> reminderRevision(ScheduleOwner owner) async => writes;

  @override
  Future<void> clear(ScheduleOwner owner) async {
    if (owner.isGuest) {
      guestData = ScheduleData();
    } else {
      data = ScheduleData();
    }
  }

  @override
  Future<int> save(
    ScheduleOwner owner,
    int revision,
    ScheduleData next,
    bool Function() current,
  ) async {
    if (failNext) {
      failNext = false;
      throw StateError('write failed');
    }
    if (owner.isGuest) {
      guestData = next;
    } else {
      data = next;
    }
    return ++writes;
  }

  @override
  Future<int> guestContentCount() async =>
      guestData.tasks.length + guestData.homeworkOverlays.length;

  @override
  Future<ScheduleSnapshot> mergeGuestIntoAccount(
    String account, {
    required bool discardOnly,
    required bool Function() current,
  }) async {
    mergeDecisions.add(discardOnly);
    if (!discardOnly &&
        (guestData.tasks.isNotEmpty || guestData.homeworkOverlays.isNotEmpty)) {
      final byId = <String, ScheduleTask>{for (final t in data.tasks) t.id: t};
      for (final t in guestData.tasks) {
        byId.putIfAbsent(t.id, () => t);
      }
      final overlays = <String, HomeworkScheduleOverlay>{
        ...data.homeworkOverlays,
      };
      for (final entry in guestData.homeworkOverlays.entries) {
        overlays.putIfAbsent(entry.key, () => entry.value);
      }
      data = ScheduleData(byId.values, {
        ...data.customCategories,
        ...guestData.customCategories,
      }, overlays.values);
    }
    guestData = ScheduleData();
    writes += 1;
    return (revision: writes, data: data);
  }
}

class _StaticAiSettingsNotifier extends AiSettingsNotifier {
  @override
  Future<AiSettingsState> build() async => const AiSettingsState();
}

class _FakeAppController implements AppController {
  _FakeAppController(this.state);

  final events = StreamController<AppState>.broadcast();

  @override
  AppState state;

  @override
  Stream<AppState> get changes => events.stream;

  @override
  void setWebLoginOpen(bool open) {
    state = state.copyWith(webLoginOpen: open);
    events.add(state);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeHomeworkSession extends HomeworkPlatformSession {
  _FakeHomeworkSession({String pluginId = 'chaoxing'})
    : _manifest = HomeworkPluginManifest(
        id: pluginId,
        name: '学习通',
        shortName: '学习通',
        loginUrl: 'https://example.edu/login',
        loginTitle: '登录学习通',
        loginHint: '',
      );

  final HomeworkPluginManifest _manifest;
  final openedTasks = <(String courseId, String taskId)>[];

  @override
  List<UnifiedHomeworkCourse> get courses => const [];

  @override
  HomeworkPluginManifest get manifest => _manifest;

  @override
  bool get loading => false;

  @override
  bool get loaded => true;

  @override
  bool get needLogin => false;

  @override
  bool get hasActiveSession => true;

  @override
  int get syncedAt => 0;

  @override
  Object? get error => null;

  @override
  List<UnifiedHomeworkTask> get todos => [
    for (final course in courses) ...course.tasks,
  ];

  @override
  bool get dueSoon => false;

  @override
  HomeworkAccountInfo get accountInfo =>
      HomeworkAccountInfo(pluginId: _manifest.id, loggedIn: true);

  @override
  void attachMetaStore(AppStore store) {}

  @override
  Future<void> Function(String session) beginLoginCallback() => (_) async {};

  @override
  bool isValidSession(String rawSession) => true;

  @override
  Future<void> refresh({String? replacement}) async {}

  @override
  Future<void> refreshCourse(UnifiedHomeworkCourse course) async {}

  @override
  Future<void> openTaskDetail(
    HomeworkWebPort port,
    UnifiedHomeworkCourse course,
    UnifiedHomeworkTask task,
  ) async {
    openedTasks.add((course.courseId, task.taskId));
  }

  @override
  Future<void> logout() async {}
}

ScheduleTask _task(
  String id,
  String title, {
  ScheduleWhen? when,
  DateTime? date,
  String? time,
  bool unscheduled = false,
  Quadrant quadrant = Quadrant.important,
  String category = '作业',
  RepeatRule? repeat,
  bool done = false,
  Set<DateTime> doneDates = const {},
  bool isCountdown = false,
  String courseId = '',
  String courseName = '',
  List<ScheduleSubtask> subtasks = const [],
  int? reminderMinutes,
  int createdAt = 0,
}) => ScheduleTask(
  id: id,
  title: title,
  when:
      when ??
      (unscheduled
          ? const ScheduleUnscheduled()
          : ScheduleOnDay(date ?? _today, time: time)),
  quadrant: quadrant,
  category: category,
  repeat: repeat,
  done: done,
  doneDates: doneDates,
  isCountdown: isCountdown,
  courseId: courseId,
  courseName: courseName,
  subtasks: subtasks,
  reminderMinutes: reminderMinutes,
  createdAt: createdAt,
);

AggregatedHomeworkTodo _hwTodo({
  required HomeworkPlatformSession session,
  String pluginId = 'chaoxing',
  String courseId = 'CS201',
  String courseTitle = '数据结构',
  required String taskId,
  required String title,
  DateTime? deadline,
  String detailUrl = 'https://example.edu/hw/1',
}) {
  final task = UnifiedHomeworkTask(
    pluginId: pluginId,
    courseId: courseId,
    courseTitle: courseTitle,
    taskId: taskId,
    title: title,
    kind: HomeworkTaskKind.assignment,
    status: HomeworkTaskStatus.pending,
    deadline: deadline,
    detailUrl: detailUrl,
  );
  final course = UnifiedHomeworkCourse(
    pluginId: pluginId,
    courseId: courseId,
    title: courseTitle,
    tasks: [task],
  );
  return AggregatedHomeworkTodo(session: session, course: course, task: task);
}

WeekTimetable _sampleTimetable() => WeekTimetable(
  semesterId: '2026-2027-1',
  week: 12,
  currentWeek: 12,
  maxWeek: 20,
  syncedAt: 0,
  dates: [for (var i = 0; i < 7; i++) WeekDate.parse('2026-11-23').addDays(i)],
  periods: const [1, 2, 3, 4],
  courses: [
    Course(
      id: 'c1',
      courseId: 'MATH101',
      name: '高等数学',
      teacher: '张老师',
      location: '一教201',
      dayOfWeek: DateTime.monday,
      periods: const [1, 2],
      startTime: '08:00',
      endTime: '09:40',
      teachingWeeks: '1-16周',
    ),
    Course(
      id: 'c2',
      courseId: 'CS201',
      name: '数据结构',
      teacher: '李老师',
      location: '实验楼302',
      dayOfWeek: DateTime.wednesday,
      periods: const [3, 4],
      startTime: '10:00',
      endTime: '11:40',
      teachingWeeks: '1-16周',
    ),
  ],
  notes: '',
);

Future<
  ({
    ScheduleController schedule,
    _MemoryScheduleStore store,
    _FakeAppController app,
  })
>
_pumpSchedule(
  WidgetTester tester, {
  String account = '20250001',
  bool authenticated = true,
  List<ScheduleTask> tasks = const [],
  List<String> categories = const [],
  List<HomeworkScheduleOverlay> overlays = const [],
  List<ScheduleTask> guestTasks = const [],
  List<HomeworkPlatformSession> homeworkSessions = const [],
  List<AggregatedHomeworkTodo> homeworkTodos = const [],
  bool importConfigured = false,
  bool Function()? configReader,
  ScheduleImporter? importer,
  bool withTimetable = false,
  Size size = const Size(390, 844),
  double textScale = 1.0,
  LiquidGlassQuality? liquidGlass,
  DateTime Function()? clock,
  Future<void> Function(BuildContext context)? onOpenImportSettings,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(() {
    tester.view.resetDevicePixelRatio();
    tester.view.resetPhysicalSize();
  });

  final store = _MemoryScheduleStore(
    ScheduleData(tasks, categories, overlays),
    ScheduleData(guestTasks),
  );
  final resolvedImporter =
      importer ?? (_, _) async => (tasks: const <ScheduleTask>[], raw: '');
  final owner = ScheduleOwner.fromAccount(account);
  final schedule = ScheduleController(
    owner,
    store,
    (text, token, {List<String> courseNames = const []}) =>
        resolvedImporter(text, token),
    current: () => true,
  );
  await schedule.load();
  addTearDown(schedule.dispose);

  final appState = AppState(
    restoring: false,
    authenticated: authenticated,
    account: account,
    selectedWeek: 12,
    timetables: withTimetable ? {12: _sampleTimetable()} : const {},
  );
  final app = _FakeAppController(appState);
  addTearDown(app.events.close);

  bool current() => configReader?.call() ?? importConfigured;
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        appControllerProvider.overrideWith((_) async => app),
        scheduleControllerProvider.overrideWith((_) async => schedule),
        scheduleAiConfiguredProvider.overrideWith((_) async => current()),
        scheduleNowProvider.overrideWithValue(clock ?? () => _fixedNow),
        aiSettingsProvider.overrideWith(_StaticAiSettingsNotifier.new),
        homeworkEnabledSessionsProvider.overrideWithValue(homeworkSessions),
        homeworkAggregatedTodosProvider.overrideWithValue(homeworkTodos),
      ],
      child: PrismApp(
        locale: const Locale('zh'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: const [
          AppLocalizations.delegate,
          AppUiLocalizations.delegate,
        ],
        textScale: textScale,
        liquidGlass: liquidGlass,
        builder: (context, child) => ViewScope(
          size: MediaQuery.sizeOf(context),
          isMobile: size.width < 600,
          child: child!,
        ),
        onGenerateRoute: (settings) => HomeRoute(
          settings: settings,
          builder: (_) =>
              ScheduleView(onOpenImportSettings: onOpenImportSettings),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return (schedule: schedule, store: store, app: app);
}

Future<void> _scrollAndTap(WidgetTester tester, Finder finder) async {
  if (finder.evaluate().isEmpty) {
    final customScroll = find.byType(CustomScrollView);
    if (customScroll.evaluate().isNotEmpty) {
      await tester.dragUntilVisible(
        finder,
        customScroll.first,
        const Offset(0, -160),
      );
      await tester.pumpAndSettle();
    }
  }
  await Scrollable.ensureVisible(tester.element(finder), alignment: 0.5);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> _openAiImport(WidgetTester tester) async {
  await tester.tap(find.byKey(const ValueKey('schedule-ai-import')));
  await tester.pumpAndSettle();
}

Future<void> _submitImport(WidgetTester tester, String input) async {
  final keyboard = find.byTooltip(_l10n.aiHubSwitchToKeyboardTooltip);
  if (keyboard.evaluate().isNotEmpty) {
    await tester.tap(keyboard);
    await tester.pumpAndSettle();
  }
  final field = find.descendant(
    of: find.byType(ScheduleAiImportView),
    matching: find.byType(TextField),
  );
  await tester.enterText(field, input);
  await tester.pumpAndSettle();
  await tester.tap(find.byTooltip(_l10n.aiHubSendTooltip));
  await tester.pump();
}

Future<void> _drainToasts(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 4));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('访客态提示与登录入口，不含语音、离线模型及规则解析入口', (tester) async {
    final env = await _pumpSchedule(
      tester,
      account: '',
      authenticated: false,
      importConfigured: true,
    );

    expect(find.text(_l10n.scheduleGuestNotice), findsOneWidget);
    expect(find.text(_l10n.coreProfileLogin), findsOneWidget);

    final micIcons = tester
        .widgetList<GlyphIcon>(find.byType(GlyphIcon))
        .where((icon) => icon.glyph == HatuGlyphs.mic);
    expect(micIcons, isEmpty);
    expect(find.textContaining('语音'), findsNothing);
    expect(find.textContaining('离线模型'), findsNothing);
    expect(find.textContaining('规则解析'), findsNothing);

    await tester.tap(find.text(_l10n.coreProfileLogin));
    await tester.pumpAndSettle();
    expect(env.app.state.webLoginOpen, isTrue);

    // 打开快录并展开完整表单，依然确认没有麦克风或语音/离线模型/规则解析入口。
    await tester.tap(find.byTooltip(_l10n.scheduleAddAction));
    await tester.pumpAndSettle();
    expect(
      tester
          .widgetList<GlyphIcon>(find.byType(GlyphIcon))
          .where((icon) => icon.glyph == HatuGlyphs.mic),
      isEmpty,
    );
    expect(find.textContaining('语音'), findsNothing);
    expect(find.textContaining('离线模型'), findsNothing);
    expect(find.textContaining('规则解析'), findsNothing);

    await tester.tap(find.text(_l10n.scheduleQuickAddExpandForm));
    await tester.pumpAndSettle();
    expect(
      tester
          .widgetList<GlyphIcon>(find.byType(GlyphIcon))
          .where((icon) => icon.glyph == HatuGlyphs.mic),
      isEmpty,
    );
    expect(find.textContaining('语音'), findsNothing);
    expect(find.textContaining('离线模型'), findsNothing);
    expect(find.textContaining('规则解析'), findsNothing);
  });

  testWidgets('默认紧凑周视图含教学周标签、动态 4/5/6 行月历展开收起、跨月弱化与不显示课程及空档', (tester) async {
    final nextMonthDay = DateTime.utc(2026, 12, 2);
    await _pumpSchedule(
      tester,
      withTimetable: true,
      tasks: [
        _task('t1', '今日复习高数', date: _today, time: '14:00'),
        _task(
          't2',
          '下月实验答辩',
          date: nextMonthDay,
          time: '09:30',
          quadrant: Quadrant.importantUrgent,
        ),
      ],
    );

    // 默认紧凑周视图：仅渲染本周 7 天、含教学周「第 12 周」，且不渲染课表课程卡片或空档时间。
    expect(find.text('2026年11月'), findsOneWidget);
    expect(find.text(_l10n.scheduleTeachingWeekTemplate(12)), findsOneWidget);
    expect(
      find.byKey(const ValueKey('cal-grid:week:2026-11-23')),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('cal-grid:week:2026-11-23')),
        matching: find.byWidgetPredicate(
          (w) => w.key.toString().contains('calendar-day:'),
        ),
      ),
      findsNWidgets(7),
    );
    expect(find.text('高等数学'), findsNothing);
    expect(find.text('数据结构'), findsNothing);
    expect(find.text('一教201'), findsNothing);
    expect(find.text('实验楼302'), findsNothing);
    expect(find.text('今日复习高数'), findsOneWidget);

    // 展开月历：2026年11月为 6 行（42格），跨月日 12月2日以弱化透明度显示。
    await tester.tap(find.byTooltip(_l10n.scheduleExpandMonthTooltip));
    await tester.pumpAndSettle();
    final novGrid = find.byKey(const ValueKey('cal-grid:month:2026-10-26'));
    expect(novGrid, findsOneWidget);
    expect(
      find.descendant(
        of: novGrid,
        matching: find.byWidgetPredicate(
          (w) => w.key.toString().contains('calendar-day:'),
        ),
      ),
      findsNWidgets(42),
    );
    final crossMonthFinder = find.byKey(
      const ValueKey('calendar-day:2026-12-02'),
    );
    final crossTextBefore = tester.widget<Text>(
      find.descendant(of: crossMonthFinder, matching: find.byType(Text)),
    );
    expect(crossTextBefore.style!.color!.a, lessThan(0.6));

    // 上翻至 2026年10月为 5 行（35格）。
    await tester.tap(find.byTooltip(_l10n.classroomDatePrevMonth));
    await tester.pumpAndSettle();
    expect(find.text('2026年10月'), findsOneWidget);
    final octGrid = find.byKey(const ValueKey('cal-grid:month:2026-09-28'));
    expect(
      find.descendant(
        of: octGrid,
        matching: find.byWidgetPredicate(
          (w) => w.key.toString().contains('calendar-day:'),
        ),
      ),
      findsNWidgets(35),
    );

    // 下翻 4 次到 2027年2月（2027-02-01 周一至 2027-02-28 周日）为 4 行（28格）。
    for (var i = 0; i < 4; i++) {
      await tester.tap(find.byTooltip(_l10n.classroomDateNextMonth));
      await tester.pumpAndSettle();
    }
    expect(find.text('2027年2月'), findsOneWidget);
    final febGrid = find.byKey(const ValueKey('cal-grid:month:2027-02-01'));
    expect(
      find.descendant(
        of: febGrid,
        matching: find.byWidgetPredicate(
          (w) => w.key.toString().contains('calendar-day:'),
        ),
      ),
      findsNWidgets(28),
    );

    // 点「今」回到 11月，点击跨月日 12月2日联动选中并切至 12月，再收起为周历。
    expect(find.text(_l10n.timetableTodayShort), findsOneWidget);
    await tester.tap(find.byTooltip(_l10n.scheduleBackToToday));
    await tester.pumpAndSettle();
    expect(find.text('2026年11月'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('calendar-day:2026-12-02')));
    await tester.pumpAndSettle();
    expect(find.text('2026年12月'), findsOneWidget);
    expect(find.text('下月实验答辩'), findsOneWidget);
    expect(find.text('今日复习高数'), findsNothing);

    await tester.tap(find.byTooltip(_l10n.scheduleCollapseWeekTooltip));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('cal-grid:week:2026-11-30')),
      findsOneWidget,
    );
    expect(find.text('下月实验答辩'), findsOneWidget);

    // 水平右滑切回上周，验证今日与选中态视觉区分。
    await tester.drag(
      find.byKey(const ValueKey('calendar-day:2026-12-02')),
      const Offset(100, 0),
    );
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('cal-grid:week:2026-11-23')),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const ValueKey('calendar-day:2026-11-26')));
    await tester.pumpAndSettle();

    final todaySurface = tester.widget<PressSurface>(
      find.byKey(const ValueKey('calendar-day:2026-11-25')),
    );
    final selectedSurface = tester.widget<PressSurface>(
      find.byKey(const ValueKey('calendar-day:2026-11-26')),
    );
    final scheme = tester.element(find.byType(ScheduleView)).colorScheme;
    expect(selectedSurface.fill, scheme.primary);
    expect(todaySurface.fill, isNot(scheme.primary));
    expect(todaySurface.fill, isNot(const Color(0x00000000)));
    void expectCentered() {
      for (final day in [25, 26]) {
        final cell = find.byKey(ValueKey('calendar-day:2026-11-$day'));
        final label = find.descendant(of: cell, matching: find.text('$day'));
        final paragraph = tester.renderObject<RenderParagraph>(label);
        final textBox = paragraph
            .getBoxesForSelection(
              TextSelection(baseOffset: 0, extentOffset: '$day'.length),
            )
            .single;
        expect(
          paragraph.localToGlobal(textBox.toRect().center).dx,
          closeTo(tester.getCenter(cell).dx, 0.5),
        );
      }
    }

    expectCentered();
    await tester.tap(find.byTooltip(_l10n.scheduleExpandMonthTooltip));
    await tester.pumpAndSettle();
    expectCentered();
  });

  testWidgets('周历条跨月不弱化，切回四象限并可由今返回今天', (tester) async {
    await _pumpSchedule(tester);
    await tester.tap(find.byTooltip(_l10n.scheduleExpandMonthTooltip));
    await tester.pumpAndSettle();
    // 2026-11-01 是周日，所在周（10月26日–11月1日）跨月。
    await tester.tap(find.byKey(const ValueKey('calendar-day:2026-11-01')));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip(_l10n.scheduleCollapseWeekTooltip));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('cal-grid:week:2026-10-26')),
      findsOneWidget,
    );
    for (final key in ['calendar-day:2026-10-26', 'calendar-day:2026-11-01']) {
      final text = tester.widget<Text>(
        find.descendant(
          of: find.byKey(ValueKey(key)),
          matching: find.byType(Text),
        ),
      );
      expect(text.style!.color!.a, 1.0);
    }

    await tester.tap(find.text(_l10n.scheduleViewQuadrant));
    await tester.pumpAndSettle();
    expect(find.text(_l10n.scheduleBackToToday), findsOneWidget);
    await tester.tap(find.text(_l10n.scheduleBackToToday));
    await tester.pumpAndSettle();
    expect(find.text(_l10n.scheduleBackToToday), findsNothing);
  });

  testWidgets('今日分组、顶部倒数日胶囊、已逾期一键顺延至今天与可折叠未安排及已完成分组', (tester) async {
    final env = await _pumpSchedule(
      tester,
      tasks: [
        _task(
          'cd-today',
          '软件工程答辩',
          date: _today,
          isCountdown: true,
          quadrant: Quadrant.important,
        ),
        _task(
          'cd-future',
          '四六级考试',
          date: _today.add(const Duration(days: 5)),
          isCountdown: true,
          quadrant: Quadrant.important,
        ),
        _task(
          'late',
          '逾期实验报告',
          date: _today.subtract(const Duration(days: 2)),
          quadrant: Quadrant.importantUrgent,
        ),
        _task(
          'done-late',
          '已完成旧任务',
          date: _today.subtract(const Duration(days: 3)),
          done: true,
          quadrant: Quadrant.importantUrgent,
        ),
        _task(
          'repeat-old',
          '每周例会',
          date: _today.subtract(const Duration(days: 2)),
          repeat: RepeatRule(RepeatKind.weekly, {DateTime.monday}),
          quadrant: Quadrant.urgent,
        ),
        _task('q2', '阅读论文', date: _today, quadrant: Quadrant.important),
        _task('q3', '领快递', date: _today, quadrant: Quadrant.urgent),
        _task(
          'done-today',
          '已背单词',
          date: _today,
          done: true,
          quadrant: Quadrant.important,
        ),
        _task('unsched', '整理书架', unscheduled: true),
      ],
    );

    // 顶部倒数日胶囊。
    expect(
      find.text(_l10n.scheduleCountdownTodayTemplate('软件工程答辩')),
      findsOneWidget,
    );
    expect(
      find.text(_l10n.scheduleCountdownDaysTemplate('四六级考试', 5)),
      findsOneWidget,
    );

    // 今日分组标题与折叠默认态：已逾期、快截止与重要、今日其他、未安排(1)、已完成(1)。
    expect(find.text(_l10n.scheduleGroupOverdueTemplate(1)), findsOneWidget);
    expect(find.text(_l10n.scheduleRolloverAllAction), findsOneWidget);
    expect(find.text(_l10n.scheduleGroupUrgent), findsOneWidget);
    expect(find.text(_l10n.scheduleGroupTodayOther), findsOneWidget);
    expect(
      find.text(_l10n.scheduleGroupUnscheduledTemplate(1)),
      findsOneWidget,
    );
    expect(find.text(_l10n.scheduleGroupCompletedTemplate(1)), findsOneWidget);

    // 重复任务及已完成旧任务不出现在已逾期分组；未安排与已完成默认折叠不直接显示内部项。
    expect(find.text('逾期实验报告'), findsOneWidget);
    expect(find.text('已完成旧任务'), findsNothing);
    expect(find.text('每周例会'), findsNothing);
    expect(find.text('整理书架'), findsNothing);
    expect(find.text('已背单词'), findsNothing);

    // 展开未安排与已完成。
    await _scrollAndTap(
      tester,
      find.text(_l10n.scheduleGroupUnscheduledTemplate(1)),
    );
    expect(find.text('整理书架'), findsOneWidget);
    await _scrollAndTap(
      tester,
      find.text(_l10n.scheduleGroupCompletedTemplate(1)),
    );
    expect(find.text('已背单词'), findsOneWidget);

    // 点击「顺延至今天」：将逾期任务移至今天并展示成功提示。
    await _scrollAndTap(tester, find.text(_l10n.scheduleRolloverAllAction));
    expect(find.text(_l10n.scheduleRolloverDoneToast(1)), findsOneWidget);
    expect(find.text(_l10n.scheduleGroupOverdueTemplate(1)), findsNothing);
    final rolled = env.schedule.data.tasks.firstWhere((t) => t.id == 'late');
    expect(rolled.date, _today);
    await _drainToasts(tester);

    // 点击倒数日胶囊直接拉起该任务编辑表单。
    await _scrollAndTap(
      tester,
      find.text(_l10n.scheduleCountdownDaysTemplate('四六级考试', 5)),
    );
    expect(find.text(_l10n.scheduleEditTitle), findsOneWidget);
    await tester.tapAt(const Offset(10, 20));
    await tester.pumpAndSettle();
  });

  testWidgets('平台作业一等公民：本地勾选完成、设哪天做排期、清除排期、去交与忽略此作业', (tester) async {
    final session = _FakeHomeworkSession();
    final hw1 = _hwTodo(
      session: session,
      taskId: 'hw-1',
      title: '算法导论第三次作业',
      deadline: DateTime.utc(2026, 11, 26, 18, 0),
    );
    final hw2 = _hwTodo(
      session: session,
      courseId: 'CS202',
      taskId: 'hw-1',
      title: '数据库实验三',
      deadline: DateTime.utc(2026, 11, 26, 20, 0),
    );

    final env = await _pumpSchedule(
      tester,
      homeworkSessions: [session],
      homeworkTodos: [hw1, hw2],
    );

    final hw1Finder = find.byKey(
      const ValueKey('today-urgent:hw:chaoxing:CS201:hw-1'),
    );
    final hw2Finder = find.byKey(
      const ValueKey('today-urgent:hw:chaoxing:CS202:hw-1'),
    );
    expect(hw1Finder, findsOneWidget);
    expect(hw2Finder, findsOneWidget);

    // 1. 点击卡片触发去交 openTaskDetail。
    await _scrollAndTap(tester, find.text('算法导论第三次作业'));
    expect(session.openedTasks, [('CS201', 'hw-1')]);

    // 2. 勾选 hw-1 本地完成。
    await _scrollAndTap(
      tester,
      find.descendant(of: hw1Finder, matching: find.byType(Checkbox)),
    );
    expect(
      env.schedule.data.homeworkOverlays.values
          .firstWhere((o) => o.courseId == 'CS201')
          .disposition,
      HomeworkOverlayDisposition.manuallyDone,
    );
    // 完成后进入「已完成(1)」分组。
    expect(find.text(_l10n.scheduleGroupCompletedTemplate(1)), findsOneWidget);
    expect(hw2Finder, findsOneWidget);

    // 3. 为另一门课的同编号作业「设哪天做」并改期到明天 19:00。
    await _scrollAndTap(
      tester,
      find.descendant(of: hw2Finder, matching: find.byTooltip(_l10n.uiMore)),
    );
    await tester.tap(find.text(_l10n.scheduleHomeworkPlanAction));
    await tester.pumpAndSettle();
    expect(find.text(_l10n.scheduleHomeworkPlanSheetTitle), findsOneWidget);

    await tester.tap(find.widgetWithText(Chip, _l10n.classroomDateTomorrow));
    await tester.pumpAndSettle();
    await _scrollAndTap(tester, find.widgetWithText(Chip, '18:00'));
    await tester.tap(find.byTooltip(_l10n.coreActionSave));
    await tester.pumpAndSettle();

    final overlay2 = env.schedule.data.homeworkOverlays.values.firstWhere(
      (o) => o.courseId == 'CS202',
    );
    expect(overlay2.plannedDate, _today.add(const Duration(days: 1)));
    expect(overlay2.plannedTime, '18:00');

    // 选中明天查看计划标签，随后点菜单「恢复按截止日显示」。
    await tester.tap(find.byKey(const ValueKey('calendar-day:2026-11-26')));
    await tester.pumpAndSettle();
    final hw2Tomorrow = find.byKey(
      const ValueKey('day-pending:hw:chaoxing:CS202:hw-1'),
    );
    expect(hw2Tomorrow, findsOneWidget);
    expect(
      find.text(_l10n.scheduleHomeworkPlannedTagTemplate('明天 18:00')),
      findsOneWidget,
    );

    await _scrollAndTap(
      tester,
      find.descendant(of: hw2Tomorrow, matching: find.byTooltip(_l10n.uiMore)),
    );
    await tester.tap(find.text(_l10n.scheduleHomeworkClearPlanAction));
    await tester.pumpAndSettle();
    final clearedOverlay2 = env.schedule.data.homeworkOverlays.values
        .firstWhere((o) => o.courseId == 'CS202');
    expect(clearedOverlay2.plannedDate, isNull);
    expect(clearedOverlay2.plannedTime, isNull);

    // 4. 菜单「去交」与「忽略此作业」。
    await _scrollAndTap(
      tester,
      find.descendant(of: hw2Tomorrow, matching: find.byTooltip(_l10n.uiMore)),
    );
    await tester.tap(find.text(_l10n.scheduleHomeworkGoSubmit));
    await tester.pumpAndSettle();
    expect(session.openedTasks, [('CS201', 'hw-1'), ('CS202', 'hw-1')]);

    await _scrollAndTap(
      tester,
      find.descendant(of: hw2Tomorrow, matching: find.byTooltip(_l10n.uiMore)),
    );
    await tester.tap(find.text(_l10n.scheduleHomeworkIgnoreAction));
    await tester.pumpAndSettle();

    final ignoredOverlay2 = env.schedule.data.homeworkOverlays.values
        .firstWhere((o) => o.courseId == 'CS202');
    expect(ignoredOverlay2.disposition, HomeworkOverlayDisposition.ignored);
    expect(
      find.text(_l10n.scheduleHomeworkIgnoredToast('数据库实验三')),
      findsOneWidget,
    );
    expect(hw2Tomorrow, findsNothing);
    await _drainToasts(tester);
  });

  testWidgets('离线一句话快录实时解析胶囊、直接保存生效及带预填展开完整表单（倒计时与重复截止）', (tester) async {
    var currentNow = _fixedNow;
    final env = await _pumpSchedule(
      tester,
      withTimetable: true,
      categories: const ['竞赛'],
      clock: () => currentNow,
    );
    final tomorrow = _today.add(const Duration(days: 1));

    // 1. 直接通过一句话离线快录保存。
    await tester.tap(find.byTooltip(_l10n.scheduleAddAction));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '!! 明天下午3点 @数据结构 #竞赛 交实验报告');
    await tester.pumpAndSettle();

    // 校验实时解析胶囊与明天选中态。
    expect(
      find.text(_l10n.formatScheduleDateOrUnscheduled(tomorrow, _today)),
      findsAtLeastNWidgets(1),
    );
    expect(find.text(_l10n.formatScheduleTime('15:00')), findsOneWidget);
    expect(find.text(_l10n.scheduleCategoryLabel('竞赛')), findsOneWidget);
    expect(find.text('数据结构'), findsOneWidget);
    expect(
      find.text(_l10n.scheduleQuadrantLabel(Quadrant.importantUrgent)),
      findsOneWidget,
    );
    expect(
      tester
          .widget<Chip>(find.widgetWithText(Chip, _l10n.classroomDateTomorrow))
          .selected,
      isTrue,
    );

    await tester.tap(find.text(_l10n.coreActionSave));
    await tester.pumpAndSettle();
    expect(find.text(_l10n.scheduleAddedToast), findsOneWidget);
    expect(env.schedule.data.tasks, hasLength(1));
    final quickSaved = env.schedule.data.tasks.single;
    expect(quickSaved.title, '交实验报告');
    expect(quickSaved.when, ScheduleOnDay(tomorrow, time: '15:00'));
    expect(quickSaved.quadrant, Quadrant.importantUrgent);
    expect(quickSaved.category, '竞赛');
    expect(quickSaved.courseId, 'CS201');
    expect(quickSaved.courseName, '数据结构');
    await _drainToasts(tester);

    // 2. 快录填写内容并勾选倒计时置顶后，点「更多设置」带预填展开至完整表单并直接保存倒计时任务。
    currentNow = currentNow.add(const Duration(minutes: 1));
    await tester.tap(find.byTooltip(_l10n.scheduleAddAction));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '期末总复习');
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(Chip, _l10n.classroomDateToday));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(Chip, _l10n.scheduleFieldCountdown));
    await tester.pumpAndSettle();
    await tester.tap(find.text(_l10n.scheduleQuickAddExpandForm));
    await tester.pumpAndSettle();

    final form = find.byType(ScheduleFormSheet);
    Finder inForm(Finder matching) =>
        find.descendant(of: form, matching: matching);
    expect(form, findsOneWidget);
    expect(
      tester
          .widget<TextField>(inForm(find.byType(TextField)).first)
          .controller
          ?.text,
      '期末总复习',
    );
    expect(tester.widget<Switch>(inForm(find.byType(Switch))).value, isTrue);

    await _scrollAndTap(tester, inForm(find.text(_l10n.coreActionSave)));
    expect(find.text(_l10n.scheduleAddedToast), findsOneWidget);
    expect(env.schedule.data.tasks, hasLength(2));
    final countdownSaved = env.schedule.data.tasks.last;
    expect(countdownSaved.title, '期末总复习');
    expect(countdownSaved.isCountdown, isTrue);
    expect(countdownSaved.repeat, isNull);
    await _drainToasts(tester);

    // 3. 再次由快录勾选倒计时展开至完整表单后，切换每日重复会自动互斥关闭倒计时并保存重复截止日。
    currentNow = currentNow.add(const Duration(minutes: 1));
    await tester.tap(find.byTooltip(_l10n.scheduleAddAction));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '晨跑打卡');
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(Chip, _l10n.classroomDateToday));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(Chip, _l10n.scheduleFieldCountdown));
    await tester.pumpAndSettle();
    await tester.tap(find.text(_l10n.scheduleQuickAddExpandForm));
    await tester.pumpAndSettle();

    expect(form, findsOneWidget);
    expect(tester.widget<Switch>(inForm(find.byType(Switch))).value, isTrue);
    await _scrollAndTap(tester, inForm(find.text(_l10n.scheduleRepeatDaily)));
    expect(tester.widget<Switch>(inForm(find.byType(Switch))).value, isFalse);
    await _scrollAndTap(
      tester,
      inForm(find.widgetWithText(Chip, _l10n.scheduleFieldDate)),
    );
    await _scrollAndTap(
      tester,
      inForm(find.byKey(const ValueKey('repeat-until-day:2026-11-30'))),
    );
    await _scrollAndTap(tester, inForm(find.text(_l10n.coreActionSave)));

    expect(find.text(_l10n.scheduleAddedToast), findsOneWidget);
    expect(env.schedule.data.tasks, hasLength(3));
    final expandedSaved = env.schedule.data.tasks.last;
    expect(expandedSaved.title, '晨跑打卡');
    expect(expandedSaved.isCountdown, isFalse);
    expect(expandedSaved.repeat?.kind, RepeatKind.daily);
    expect(expandedSaved.repeat?.until, DateTime.utc(2026, 11, 30));
    await _drainToasts(tester);
  });

  testWidgets('卡片交互：右滑切换完成、左滑改期弹窗与删除撤销、行内子任务直接勾选', (tester) async {
    final env = await _pumpSchedule(
      tester,
      tasks: [
        _task('a', '早读', time: '07:30', createdAt: 1),
        _task(
          'b',
          '交实验报告',
          time: '14:00',
          createdAt: 2,
          subtasks: const [(id: 'sub-1', title: '整理图表', done: false)],
        ),
        _task('c', '晚自习', time: '19:00', createdAt: 3),
      ],
    );

    // 1. 行内子任务直接点击勾选（不跳转编辑弹窗）。
    await _scrollAndTap(tester, find.text('整理图表'));
    expect(
      env.schedule.data.tasks
          .firstWhere((t) => t.id == 'b')
          .subtasks
          .single
          .done,
      isTrue,
    );
    expect(find.byType(ScheduleFormSheet), findsNothing);

    // 2. 右滑任务卡切换完成状态。
    await tester.drag(find.text('早读'), const Offset(140, 0));
    await tester.pumpAndSettle();
    expect(env.schedule.data.tasks.firstWhere((t) => t.id == 'a').done, isTrue);
    // 重新展开已完成再右滑恢复未完成。
    await _scrollAndTap(
      tester,
      find.text(_l10n.scheduleGroupCompletedTemplate(1)),
    );
    await tester.drag(find.text('早读'), const Offset(140, 0));
    await tester.pumpAndSettle();
    expect(
      env.schedule.data.tasks.firstWhere((t) => t.id == 'a').done,
      isFalse,
    );

    // 3. 左滑露出操作胶囊并点「改期」，将「早读」改期到明天。
    await tester.drag(find.text('早读'), const Offset(-140, 0));
    await tester.pumpAndSettle();
    await tester.tap(find.text(_l10n.scheduleSwipeRescheduleAction));
    await tester.pumpAndSettle();
    expect(find.text(_l10n.scheduleRescheduleSheetTitle), findsOneWidget);
    await tester.tap(find.widgetWithText(Chip, _l10n.classroomDateTomorrow));
    await tester.pumpAndSettle();
    expect(
      env.schedule.data.tasks.firstWhere((t) => t.id == 'a').date,
      _today.add(const Duration(days: 1)),
    );

    // 再切到明天通过左滑改期设为「不设日期」。
    await tester.tap(find.byKey(const ValueKey('calendar-day:2026-11-26')));
    await tester.pumpAndSettle();
    await tester.drag(find.text('早读'), const Offset(-140, 0));
    await tester.pumpAndSettle();
    await tester.tap(find.text(_l10n.scheduleSwipeRescheduleAction));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(Chip, _l10n.scheduleDateUnscheduled));
    await tester.pumpAndSettle();
    expect(
      env.schedule.data.tasks.firstWhere((t) => t.id == 'a').when,
      const ScheduleUnscheduled(),
    );

    // 切回今天并在「未安排」检查后改回今天，测试左滑删除 5 秒撤销浮条。
    await tester.tap(find.byKey(const ValueKey('calendar-day:2026-11-25')));
    await tester.pumpAndSettle();
    await tester.drag(find.text('交实验报告'), const Offset(-140, 0));
    await tester.pumpAndSettle();
    await tester.tap(find.text(_l10n.scheduleDeleteAction));
    await tester.pumpAndSettle();

    expect(find.text('交实验报告'), findsNothing);
    expect(find.text(_l10n.scheduleDeletedTemplate('交实验报告')), findsOneWidget);
    expect(find.text(_l10n.scheduleUndoAction), findsOneWidget);
    expect(env.schedule.data.tasks.map((t) => t.id), ['a', 'c']);

    await tester.pump(const Duration(seconds: 4));
    await tester.tap(find.text(_l10n.scheduleUndoAction));
    await tester.pumpAndSettle();
    expect(env.schedule.data.tasks.map((t) => t.id), ['a', 'b', 'c']);
    expect(find.text('交实验报告'), findsOneWidget);
    expect(find.text(_l10n.scheduleUndoAction), findsNothing);

    await tester.drag(find.text('交实验报告'), const Offset(-140, 0));
    await tester.pumpAndSettle();
    await tester.tap(find.text(_l10n.scheduleDeleteAction));
    await tester.pumpAndSettle();
    expect(find.text(_l10n.scheduleUndoAction), findsOneWidget);
    await tester.pump(const Duration(seconds: 5, milliseconds: 50));
    await tester.pumpAndSettle();
    expect(find.text(_l10n.scheduleUndoAction), findsNothing);
    expect(env.schedule.data.tasks.map((t) => t.id), ['a', 'c']);
  });

  testWidgets('顶栏搜索态同时搜索个人日程与平台作业并跳过已忽略项，支持空态与退出恢复', (tester) async {
    final session = _FakeHomeworkSession();
    final hwMatch = _hwTodo(
      session: session,
      taskId: 'hw-s1',
      title: '编译原理实验一',
      deadline: DateTime.utc(2026, 11, 28, 12, 0),
    );
    final hwIgnored = _hwTodo(
      session: session,
      taskId: 'hw-s2',
      title: '编译原理已忽略作业',
      deadline: DateTime.utc(2026, 11, 28, 12, 0),
    );

    await _pumpSchedule(
      tester,
      tasks: [
        _task('t-s1', '编译原理教材预习', date: _today.add(const Duration(days: 4))),
        _task('t-s2', '线性代数练习', date: _today),
      ],
      homeworkSessions: [session],
      homeworkTodos: [hwMatch, hwIgnored],
      overlays: [
        HomeworkScheduleOverlay(
          pluginId: 'chaoxing',
          courseId: 'CS201',
          taskId: 'hw-s2',
          disposition: HomeworkOverlayDisposition.ignored,
        ),
      ],
    );

    await tester.tap(find.byTooltip(_l10n.uiSearch));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '编译原理');
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey('search:hw:chaoxing:CS201:hw-s1')),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('search:task:t-s1')), findsOneWidget);
    expect(find.text('编译原理已忽略作业'), findsNothing);
    expect(find.text('线性代数练习'), findsNothing);

    await tester.enterText(find.byType(TextField), '不存在的关键词');
    await tester.pumpAndSettle();
    expect(find.text(_l10n.scheduleSearchEmpty), findsOneWidget);

    await tester.tap(find.byTooltip(_l10n.uiCancel));
    await tester.pumpAndSettle();
    expect(find.byType(ScheduleCalendarView), findsOneWidget);
    expect(find.text('线性代数练习'), findsOneWidget);
  });

  testWidgets('访客本地有数据时登录后弹出合并确认弹窗，确认合并后保留双方日程', (tester) async {
    final mergeEnv = await _pumpSchedule(
      tester,
      account: '20250001',
      authenticated: true,
      tasks: [_task('acc-1', '账号已有任务', date: _today)],
      guestTasks: [_task('guest-1', '访客待合并任务', date: _today)],
    );

    expect(find.byType(AlertDialog), findsOneWidget);
    expect(find.text(_l10n.scheduleGuestMergeTitle), findsOneWidget);
    expect(find.text(_l10n.scheduleGuestMergeBodyTemplate(1)), findsOneWidget);

    await tester.tap(find.text(_l10n.scheduleGuestMergeConfirm));
    await tester.pumpAndSettle();
    expect(mergeEnv.store.mergeDecisions, [false]);
    expect(
      mergeEnv.schedule.data.tasks.map((t) => t.title),
      containsAll(['账号已有任务', '访客待合并任务']),
    );
    expect(find.text('访客待合并任务'), findsOneWidget);
  });

  testWidgets('访客本地有数据时登录后弹出合并确认弹窗，选择仅丢弃后不合入访客日程', (tester) async {
    final discardEnv = await _pumpSchedule(
      tester,
      account: '20250001',
      authenticated: true,
      tasks: [_task('acc-2', '账号保留任务', date: _today)],
      guestTasks: [_task('guest-2', '待丢弃访客任务', date: _today)],
    );

    expect(find.byType(AlertDialog), findsOneWidget);
    await tester.tap(find.text(_l10n.scheduleGuestMergeDiscard));
    await tester.pumpAndSettle();
    expect(discardEnv.store.mergeDecisions, [true]);
    expect(discardEnv.schedule.data.tasks.map((t) => t.title), ['账号保留任务']);
    expect(find.text('待丢弃访客任务'), findsNothing);
  });

  testWidgets('通知点击 scheduleFocusTargetProvider 支持跳转定位并高亮个人任务与平台作业', (
    tester,
  ) async {
    final session = _FakeHomeworkSession();
    final futureDay = _today.add(const Duration(days: 3));
    final hwTarget = _hwTodo(
      session: session,
      taskId: 'hw:special',
      title: '离散数学期末作业',
      deadline: DateTime.utc(2026, 11, 29, 20, 0),
    );

    await _pumpSchedule(
      tester,
      account: '20250001',
      tasks: [_task('t-focus', '集中答疑', date: futureDay, time: '14:30')],
      homeworkSessions: [session],
      homeworkTodos: [hwTarget],
    );

    // 先切至四象限视图，再注入个人任务聚焦目标。
    await tester.tap(find.text(_l10n.scheduleViewQuadrant));
    await tester.pumpAndSettle();

    final container = ProviderScope.containerOf(
      tester.element(find.byType(ScheduleView)),
    );
    final accountKey = reminderAccountKey('20250001');
    expect(
      container.read(scheduleFocusTargetProvider.notifier).focusFromPayload({
        'action': ScheduleFocusTarget.action,
        'schedule_account_key': accountKey,
        'schedule_task_id': 't-focus',
        'schedule_date': '2026-11-28',
      }),
      isTrue,
    );
    await tester.pumpAndSettle();

    // 自动切回日历视图、跳到 11月28日并高亮任务卡。
    expect(find.byType(ScheduleCalendarView), findsOneWidget);
    final taskTile = find.byWidgetPredicate(
      (w) => w is ScheduleTaskTile && w.occurrence.task.id == 't-focus',
    );
    expect(taskTile, findsOneWidget);
    expect(
      tester
          .widget<Card>(
            find.descendant(of: taskTile, matching: find.byType(Card)),
          )
          .isSelected,
      isTrue,
    );

    // 注入 hw:<encPlugin>:<encCourse>:<encTask>（不传 schedule_date，按作业截止日期定位 11月29日）。
    final encodedHwId = homeworkScheduleKey('chaoxing', 'CS201', 'hw:special');
    expect(
      container.read(scheduleFocusTargetProvider.notifier).focusFromPayload({
        'action': ScheduleFocusTarget.action,
        'schedule_account_key': accountKey,
        'schedule_task_id': encodedHwId,
      }),
      isTrue,
    );
    await tester.pumpAndSettle();

    final hwTile = find.byWidgetPredicate(
      (w) =>
          w is ScheduleHomeworkTile && w.item.todo.task.taskId == 'hw:special',
    );
    expect(hwTile, findsOneWidget);
    expect(
      tester
          .widget<Card>(
            find.descendant(of: hwTile, matching: find.byType(Card)),
          )
          .isSelected,
      isTrue,
    );
  });

  testWidgets('访客模式下通知点击 scheduleFocusTargetProvider 支持跳转定位并高亮访客待办', (
    tester,
  ) async {
    await _pumpSchedule(
      tester,
      account: '',
      authenticated: false,
      guestTasks: [
        _task(
          'guest-focus',
          '访客预约体检',
          date: _today.add(const Duration(days: 2)),
        ),
      ],
    );
    final guestContainer = ProviderScope.containerOf(
      tester.element(find.byType(ScheduleView)),
    );
    expect(
      guestContainer
          .read(scheduleFocusTargetProvider.notifier)
          .focusFromPayload({
            'action': ScheduleFocusTarget.action,
            'schedule_account_key': scheduleReminderOwnerKey(
              const GuestScheduleOwner(),
            ),
            'schedule_task_id': 'guest-focus',
            'schedule_date': '2026-11-27',
          }),
      isTrue,
    );
    await tester.pumpAndSettle();

    final guestTile = find.byWidgetPredicate(
      (w) => w is ScheduleTaskTile && w.occurrence.task.id == 'guest-focus',
    );
    expect(guestTile, findsOneWidget);
    expect(
      tester
          .widget<Card>(
            find.descendant(of: guestTile, matching: find.byType(Card)),
          )
          .isSelected,
      isTrue,
    );
  });

  testWidgets('新建与编辑日程表单保存全部字段（时间、提醒、象限、自定义分类、重复、关联课程、备注、子任务增删勾选）', (
    tester,
  ) async {
    final env = await _pumpSchedule(
      tester,
      withTimetable: true,
      size: const Size(800, 900),
    );

    // 点击 + 打开快录，再点「更多设置」进入完整新建表单。
    await tester.tap(find.byTooltip(_l10n.scheduleAddAction));
    await tester.pumpAndSettle();
    await tester.tap(find.text(_l10n.scheduleQuickAddExpandForm));
    await tester.pumpAndSettle();

    final form = find.byType(ScheduleFormSheet);
    Finder inForm(Finder matching) =>
        find.descendant(of: form, matching: matching);
    expect(inForm(find.text(_l10n.scheduleAddAction)), findsOneWidget);

    await tester.enterText(inForm(find.byType(TextField)).first, '完成数据结构实验');
    await tester.pumpAndSettle();

    await _scrollAndTap(tester, inForm(find.text(_l10n.scheduleFieldTime)));
    await _scrollAndTap(tester, inForm(find.text(_l10n.loginUaCustom)));
    await tester.enterText(
      inForm(find.widgetWithText(TextField, _l10n.scheduleTimeHour)),
      '15',
    );
    await tester.enterText(
      inForm(find.widgetWithText(TextField, _l10n.scheduleTimeMinute)),
      '30',
    );
    await tester.pumpAndSettle();
    await _scrollAndTap(tester, inForm(find.text(_l10n.scheduleTimeApply)));

    await _scrollAndTap(
      tester,
      inForm(find.text(_l10n.scheduleQuadrantImportantUrgent)),
    );
    await _scrollAndTap(
      tester,
      inForm(find.text(_l10n.scheduleReminderBeforeTemplate(30))),
    );
    await _scrollAndTap(tester, inForm(find.text(_l10n.scheduleCategoryAdd)));
    await tester.enterText(
      inForm(find.widgetWithText(TextField, _l10n.scheduleCategoryInputHint)),
      '竞赛',
    );
    await tester.pumpAndSettle();
    await _scrollAndTap(
      tester,
      inForm(find.text(_l10n.scheduleCategoryAddConfirm)).first,
    );

    await _scrollAndTap(tester, inForm(find.text(_l10n.scheduleRepeatWeekly)));
    await _scrollAndTap(tester, inForm(find.text(_l10n.coreWeekdayShort5)));

    await _scrollAndTap(tester, inForm(find.text('数据结构')));

    await tester.enterText(
      inForm(find.widgetWithText(TextField, _l10n.scheduleNoteHint)),
      '提交代码压缩包',
    );
    await tester.pumpAndSettle();

    final subtaskField = inForm(
      find.widgetWithText(TextField, _l10n.scheduleSubtaskHint),
    );
    await tester.ensureVisible(subtaskField);
    await tester.enterText(subtaskField, '写实验报告');
    await tester.pumpAndSettle();
    await _scrollAndTap(
      tester,
      inForm(find.text(_l10n.scheduleCategoryAddConfirm)).last,
    );
    await tester.enterText(subtaskField, '检查格式');
    await tester.pumpAndSettle();
    await _scrollAndTap(
      tester,
      inForm(find.text(_l10n.scheduleCategoryAddConfirm)).last,
    );

    await _scrollAndTap(
      tester,
      inForm(
        find.bySemanticsLabel(_l10n.scheduleSubtaskToggleSemantics('写实验报告')),
      ),
    );
    await _scrollAndTap(
      tester,
      inForm(find.byTooltip(_l10n.scheduleSubtaskDeleteSemantics('检查格式'))),
    );

    await _scrollAndTap(tester, inForm(find.text(_l10n.coreActionSave)));
    await _drainToasts(tester);

    expect(env.store.writes, 1);
    final saved = env.schedule.data.tasks.single;
    expect(saved.title, '完成数据结构实验');
    expect(saved.time, '15:30');
    expect(saved.quadrant, Quadrant.importantUrgent);
    expect(saved.reminderMinutes, 30);
    expect(saved.category, '竞赛');
    expect(saved.repeat?.kind, RepeatKind.weekly);
    expect(
      saved.repeat?.weekdays,
      containsAll([DateTime.wednesday, DateTime.friday]),
    );
    expect(saved.courseId, 'CS201');
    expect(saved.courseName, '数据结构');
    expect(saved.note, '提交代码压缩包');
    expect(saved.subtasks, hasLength(1));
    expect(saved.subtasks.single.title, '写实验报告');
    expect(saved.subtasks.single.done, isTrue);

    // 点击已保存任务进入编辑并直接删除（无 5 秒撤销条）。
    await tester.tap(find.text('完成数据结构实验'));
    await tester.pumpAndSettle();
    expect(find.text(_l10n.scheduleEditTitle), findsOneWidget);
    await _scrollAndTap(tester, find.text(_l10n.scheduleDeleteTaskButton));
    await _scrollAndTap(tester, find.text(_l10n.scheduleDeleteConfirmAction));

    expect(env.schedule.data.tasks, isEmpty);
    expect(env.schedule.undoTask, isNull);
    expect(env.store.writes, 2);
  });

  testWidgets('标准字号四象限采用 2×2 排布且重复任务按天独立勾选完成，1.35x 大字号单列且表面中性', (tester) async {
    final env = await _pumpSchedule(
      tester,
      size: const Size(390, 844),
      textScale: 1.0,
      tasks: [
        _task(
          'daily',
          '每日英语单词',
          date: _today,
          time: '08:00',
          quadrant: Quadrant.important,
          repeat: RepeatRule(RepeatKind.daily),
        ),
        _task('q1', '提交开题报告', date: _today, quadrant: Quadrant.importantUrgent),
        _task('q3', '取包裹', date: _today, quadrant: Quadrant.urgent),
        _task('q4', '整理笔记', date: _today, quadrant: Quadrant.neither),
      ],
    );

    await tester.tap(find.text(_l10n.scheduleViewQuadrant));
    await tester.pumpAndSettle();
    final q1 = find.byKey(const ValueKey('quadrant:importantUrgent'));
    final q2 = find.byKey(const ValueKey('quadrant:important'));
    final q3 = find.byKey(const ValueKey('quadrant:urgent'));
    final q4 = find.byKey(const ValueKey('quadrant:neither'));
    expect(tester.getTopLeft(q1).dy, tester.getTopLeft(q2).dy);
    expect(tester.getTopLeft(q1).dx, lessThan(tester.getTopLeft(q2).dx));
    expect(tester.getTopLeft(q3).dy, tester.getTopLeft(q4).dy);
    expect(tester.getTopLeft(q3).dy, greaterThan(tester.getTopLeft(q1).dy));

    final todayBox = find.descendant(of: q2, matching: find.byType(Checkbox));
    await _scrollAndTap(tester, todayBox);
    expect(tester.widget<Checkbox>(todayBox).value, isTrue);
    final tomorrow = _today.add(const Duration(days: 1));
    final dailyTask = env.schedule.data.tasks.firstWhere(
      (t) => t.id == 'daily',
    );
    expect(dailyTask.isDoneOn(_today), isTrue);
    expect(dailyTask.isDoneOn(tomorrow), isFalse);
  });

  testWidgets('1.35x 大字号下四象限按优先级单列排布、表面中性且逾期单次任务勾选后不留在今日列表', (tester) async {
    final envLarge = await _pumpSchedule(
      tester,
      textScale: 1.35,
      tasks: [
        _task(
          'late',
          '逾期实验报告',
          date: _today.subtract(const Duration(days: 2)),
          quadrant: Quadrant.importantUrgent,
        ),
        _task('q2', '阅读论文', date: _today, quadrant: Quadrant.important),
        _task('q3', '领快递', date: _today, quadrant: Quadrant.urgent),
        _task('q4', '整理书桌', date: _today, quadrant: Quadrant.neither),
      ],
    );
    await tester.tap(find.text(_l10n.scheduleViewQuadrant));
    await tester.pumpAndSettle();

    final q1 = find.byKey(const ValueKey('quadrant:importantUrgent'));
    final q2 = find.byKey(const ValueKey('quadrant:important'));
    final q3 = find.byKey(const ValueKey('quadrant:urgent'));
    final q4 = find.byKey(const ValueKey('quadrant:neither'));

    expect(tester.getTopLeft(q1).dy, lessThan(tester.getTopLeft(q2).dy));
    expect(tester.getTopLeft(q2).dy, lessThan(tester.getTopLeft(q3).dy));
    expect(tester.getTopLeft(q3).dy, lessThan(tester.getTopLeft(q4).dy));
    expect(tester.getTopLeft(q1).dx, tester.getTopLeft(q2).dx);
    final scheme = tester.element(q1).colorScheme;
    for (final cardFinder in [q1, q2, q3, q4]) {
      final surface = tester.widget<PressSurface>(
        find
            .descendant(of: cardFinder, matching: find.byType(PressSurface))
            .first,
      );
      expect(surface.fill, isNot(scheme.errorContainer));
      expect(surface.fill, isNot(scheme.warningContainer));
      expect(surface.fill, isNot(scheme.successContainer));
      expect(surface.fill, isNot(scheme.primaryContainer));
    }

    final lateCheckbox = find.descendant(
      of: q1,
      matching: find.byType(Checkbox),
    );
    await _scrollAndTap(tester, lateCheckbox);
    expect(
      envLarge.schedule.data.tasks.firstWhere((t) => t.id == 'late').done,
      isTrue,
    );
    expect(find.text('逾期实验报告'), findsNothing);
  });

  testWidgets('窄宽 340px 下四象限单列排布且优先级顺序不变', (tester) async {
    await _pumpSchedule(tester, size: const Size(340, 844));
    await tester.tap(find.text(_l10n.scheduleViewQuadrant));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    final q1 = find.byKey(const ValueKey('quadrant:importantUrgent'));
    final q2 = find.byKey(const ValueKey('quadrant:important'));
    final q3 = find.byKey(const ValueKey('quadrant:urgent'));
    final q4 = find.byKey(const ValueKey('quadrant:neither'));
    final left = tester.getTopLeft(q1).dx;
    expect(tester.getTopLeft(q2).dx, left);
    expect(tester.getTopLeft(q3).dx, left);
    expect(tester.getTopLeft(q4).dx, left);
    expect(tester.getTopLeft(q1).dy, lessThan(tester.getTopLeft(q2).dy));
    expect(tester.getTopLeft(q2).dy, lessThan(tester.getTopLeft(q3).dy));
    expect(tester.getTopLeft(q3).dy, lessThan(tester.getTopLeft(q4).dy));
  });

  testWidgets('每周重复至少保留一个已选星期，表单具备键盘避让', (tester) async {
    final env = await _pumpSchedule(tester);
    await tester.tap(find.byTooltip(_l10n.scheduleAddAction));
    await tester.pumpAndSettle();
    await tester.tap(find.text(_l10n.scheduleQuickAddExpandForm));
    await tester.pumpAndSettle();

    final form = find.byType(ScheduleFormSheet);
    Finder inForm(Finder matching) =>
        find.descendant(of: form, matching: matching);

    expect(
      tester
          .widget<PageScaffold>(inForm(find.byType(PageScaffold)))
          .resizeToAvoidBottomInset,
      isTrue,
    );

    await _scrollAndTap(tester, inForm(find.text(_l10n.scheduleRepeatWeekly)));
    final wednesday = inForm(
      find.widgetWithText(Chip, _l10n.coreWeekdayShort3),
    );
    final friday = inForm(find.widgetWithText(Chip, _l10n.coreWeekdayShort5));
    expect(tester.widget<Chip>(wednesday).selected, isTrue);

    await _scrollAndTap(tester, wednesday);
    expect(tester.widget<Chip>(wednesday).selected, isTrue);

    await _scrollAndTap(tester, friday);
    expect(tester.widget<Chip>(friday).selected, isTrue);
    await _scrollAndTap(tester, friday);
    expect(tester.widget<Chip>(friday).selected, isFalse);
    expect(tester.widget<Chip>(wednesday).selected, isTrue);

    await tester.enterText(inForm(find.byType(TextField)).first, '每周例会');
    await tester.pumpAndSettle();
    await _scrollAndTap(tester, inForm(find.text(_l10n.coreActionSave)));
    await _drainToasts(tester);

    final saved = env.schedule.data.tasks.single;
    expect(saved.repeat?.kind, RepeatKind.weekly);
    expect(saved.repeat?.weekdays, {DateTime.wednesday});
  });

  testWidgets('自定义时间面板展开直接保存：合法值写入，非法值拦截停留', (tester) async {
    final env = await _pumpSchedule(tester);
    await tester.tap(find.byTooltip(_l10n.scheduleAddAction));
    await tester.pumpAndSettle();
    await tester.tap(find.text(_l10n.scheduleQuickAddExpandForm));
    await tester.pumpAndSettle();

    final form = find.byType(ScheduleFormSheet);
    Finder inForm(Finder matching) =>
        find.descendant(of: form, matching: matching);

    await tester.enterText(inForm(find.byType(TextField)).first, '写周报');
    await tester.pumpAndSettle();
    await _scrollAndTap(tester, inForm(find.text(_l10n.scheduleFieldTime)));
    await _scrollAndTap(tester, inForm(find.text(_l10n.loginUaCustom)));

    final hourField = inForm(
      find.widgetWithText(TextField, _l10n.scheduleTimeHour),
    );
    final minuteField = inForm(
      find.widgetWithText(TextField, _l10n.scheduleTimeMinute),
    );

    await tester.enterText(hourField, '99');
    await tester.enterText(minuteField, '10');
    await tester.pumpAndSettle();
    await _scrollAndTap(tester, inForm(find.text(_l10n.coreActionSave)));
    expect(inForm(find.text(_l10n.scheduleTimeInvalid)), findsOneWidget);
    expect(find.byType(ScheduleFormSheet), findsOneWidget);
    expect(env.store.writes, 0);

    await tester.enterText(hourField, '07');
    await tester.enterText(minuteField, '45');
    await tester.pumpAndSettle();
    await _scrollAndTap(tester, inForm(find.text(_l10n.coreActionSave)));
    await _drainToasts(tester);
    expect(env.store.writes, 1);
    expect(env.schedule.data.tasks.single.time, '07:45');
  });

  testWidgets('常驻日程页跨上海 0 点自动推进今天；手动选中其他日期后保持并可点今追上', (tester) async {
    var now = DateTime.utc(2026, 11, 25, 15, 59, 30);
    await _pumpSchedule(
      tester,
      clock: () => now,
      tasks: [_task('late', '昨日未完成报告', date: _today)],
    );
    final scheme = tester.element(find.byType(ScheduleView)).colorScheme;
    expect(
      tester
          .widget<PressSurface>(
            find.byKey(const ValueKey('calendar-day:2026-11-25')),
          )
          .fill,
      scheme.primary,
    );
    expect(find.text(_l10n.scheduleGroupOverdueTemplate(1)), findsNothing);

    now = DateTime.utc(2026, 11, 25, 16, 0, 1);
    await tester.pump(const Duration(seconds: 30));
    await tester.pumpAndSettle();

    expect(
      tester
          .widget<PressSurface>(
            find.byKey(const ValueKey('calendar-day:2026-11-26')),
          )
          .fill,
      scheme.primary,
    );
    expect(find.text('昨日未完成报告'), findsOneWidget);
    expect(find.text(_l10n.scheduleGroupOverdueTemplate(1)), findsOneWidget);
    expect(find.text(_l10n.timetableToday), findsNothing);
  });

  testWidgets('手动选中其他日期后跨上海 0 点保持所选，并可由今追上新的一天', (tester) async {
    var now2 = DateTime.utc(2026, 11, 25, 15, 59, 30);
    await _pumpSchedule(tester, clock: () => now2);
    final scheme = tester.element(find.byType(ScheduleView)).colorScheme;
    await tester.tap(find.byKey(const ValueKey('calendar-day:2026-11-23')));
    await tester.pumpAndSettle();
    now2 = DateTime.utc(2026, 11, 25, 16, 0, 1);
    await tester.pump(const Duration(seconds: 30));
    await tester.pumpAndSettle();

    expect(
      tester
          .widget<PressSurface>(
            find.byKey(const ValueKey('calendar-day:2026-11-23')),
          )
          .fill,
      scheme.primary,
    );
    expect(find.text(_l10n.timetableTodayShort), findsOneWidget);
    await tester.tap(find.byTooltip(_l10n.scheduleBackToToday));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<PressSurface>(
            find.byKey(const ValueKey('calendar-day:2026-11-26')),
          )
          .fill,
      scheme.primary,
    );
  });

  testWidgets('浮动按钮打开导入页，未配置时引导到 AI 设置', (tester) async {
    await _pumpSchedule(tester);
    expect(find.byTooltip(_l10n.uiMore), findsNothing);
    final importer = find.byTooltip(_l10n.scheduleAiImportTitle);
    expect(importer, findsOneWidget);
    expect(
      tester
          .widget<GlyphIcon>(
            find.descendant(of: importer, matching: find.byType(GlyphIcon)),
          )
          .glyph,
      HatuGlyphs.calendarCheck,
    );
    await _openAiImport(tester);
    expect(find.byType(ScheduleAiImportView), findsOneWidget);
    expect(find.text(_l10n.scheduleImportErrorMissingKey), findsOneWidget);
    await tester.tap(find.text(_l10n.scheduleAiImportSettings));
    await tester.pumpAndSettle();
    expect(find.byType(AiSettingsView), findsOneWidget);
    expect(find.text('日程智能导入'), findsNothing);
  });

  testWidgets('点按例句进入键盘态并填入文字，等用户提交才解析', (tester) async {
    var attempts = 0;
    await _pumpSchedule(
      tester,
      importConfigured: true,
      importer: (_, _) async {
        attempts++;
        return (tasks: [_task('example', '例句任务')], raw: '[]');
      },
    );
    await _openAiImport(tester);
    await tester.tap(find.text(_l10n.scheduleAiImportExample));
    await tester.pumpAndSettle();
    final field = find.byType(EditableText);
    expect(
      tester.widget<EditableText>(field).controller.text,
      _l10n.scheduleAiImportExample,
    );
    expect(attempts, 0);
    await tester.tap(find.byTooltip(_l10n.aiHubSendTooltip));
    await tester.pumpAndSettle();
    expect(attempts, 1);
    final hint = find.text(_l10n.scheduleImportPreviewHint);
    final header = find.text(_l10n.scheduleAiImportTitle);
    expect(
      tester.getTopLeft(hint).dy - tester.getBottomLeft(header).dy,
      inInclusiveRange(0, 64),
    );
    expect(find.text(_l10n.scheduleAiImportExample), findsNothing);
  });

  testWidgets('语音入口可切换打字，勾选编辑删除草稿后才保存', (tester) async {
    final env = await _pumpSchedule(
      tester,
      importConfigured: true,
      importer: (_, _) async => (
        tasks: [
          _task('keep', '交报告', time: '15:00'),
          _task('skip', '高数小测'),
          _task('remove', '开会', time: '15:00'),
        ],
        raw: '[]',
      ),
    );
    await _openAiImport(tester);
    expect(find.byKey(const ValueKey('ai_voice_hold_button')), findsOneWidget);
    await _submitImport(tester, '下午三点交报告和开会，还有高数小测');
    await tester.pumpAndSettle();
    expect(find.text(_l10n.scheduleAiImportNoTime), findsOneWidget);
    expect(find.text(_l10n.scheduleAiImportConflict), findsNWidgets(2));
    expect(env.store.writes, 0);

    final skip = find.descendant(
      of: find.byKey(const ValueKey('preview:skip')),
      matching: find.byType(Checkbox),
    );
    await tester.tap(skip);
    await _scrollAndTap(
      tester,
      find.byTooltip(_l10n.scheduleDeleteTaskSemantics('开会')),
    );
    await _scrollAndTap(tester, find.text('交报告'));
    final form = find.byType(ScheduleFormSheet);
    await tester.enterText(
      find.descendant(of: form, matching: find.byType(TextField)).first,
      '提交最终报告',
    );
    tester.testTextInput.hide();
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    await _scrollAndTap(
      tester,
      find.descendant(of: form, matching: find.text(_l10n.coreActionSave)),
    );
    await tester.pumpAndSettle();
    expect(form, findsNothing);
    expect(env.store.writes, 0);

    env.store.failNext = true;
    await _scrollAndTap(tester, find.text(_l10n.scheduleImportConfirm));
    expect(env.store.writes, 0);
    expect(env.schedule.data.tasks, isEmpty);
    expect(find.text('提交最终报告'), findsOneWidget);
    await _scrollAndTap(tester, find.text(_l10n.scheduleImportConfirm));
    expect(env.store.writes, 1);
    expect(env.schedule.data.tasks.single.title, '提交最终报告');
    expect(env.schedule.preview, isNull);
    await _drainToasts(tester);
  });

  testWidgets('解析错误可重试，离开导入页会取消进行中的请求', (tester) async {
    final pending = Completer<ImportResult>();
    var attempts = 0;
    final env = await _pumpSchedule(
      tester,
      importConfigured: true,
      importer: (_, _) {
        if (attempts++ == 0) {
          throw const ImportFailure(ImportIssue.noTasks);
        }
        return pending.future;
      },
    );
    await _openAiImport(tester);
    await _submitImport(tester, '没有明确事项');
    await tester.pumpAndSettle();
    expect(find.text(_l10n.scheduleImportErrorNoTasks), findsOneWidget);
    await _submitImport(tester, '下午三点交报告');
    expect(env.schedule.importing, isTrue);
    final route = tester.element(find.byType(ScheduleAiImportView));
    Navigator.of(route).pop();
    await tester.pumpAndSettle();
    expect(env.schedule.importing, isFalse);
    pending.complete((tasks: [_task('late', '迟到结果')], raw: '[]'));
    await tester.pumpAndSettle();
    expect(env.store.writes, 0);
    expect(env.schedule.preview, isNull);
  });

  testWidgets('无关写入失败触发的 reload 不清仍在倒计时的撤销条，卸载后定时器清理', (tester) async {
    final env = await _pumpSchedule(
      tester,
      tasks: [
        _task('a', '早读', time: '07:30'),
        _task('b', '晚自习', time: '19:00'),
      ],
    );

    await tester.drag(find.text('早读'), const Offset(-140, 0));
    await tester.pumpAndSettle();
    await tester.tap(find.text(_l10n.scheduleDeleteAction));
    await tester.pumpAndSettle();
    expect(find.text(_l10n.scheduleUndoAction), findsOneWidget);

    env.store.failNext = true;
    await _scrollAndTap(
      tester,
      find.descendant(
        of: find.ancestor(
          of: find.text('晚自习'),
          matching: find.byType(ScheduleTaskTile),
        ),
        matching: find.byType(Checkbox),
      ),
    );
    expect(find.text(_l10n.scheduleSaveFailedWithReload), findsOneWidget);
    expect(find.text(_l10n.scheduleUndoAction), findsOneWidget);
    expect(env.schedule.undoTask?.id, 'a');

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 6));
    expect(find.text(_l10n.scheduleUndoAction), findsNothing);
  });

  testWidgets('日程透明模糊顶栏穿透与日历/四象限切换器滚动联动收拢、切视图同步进度并可滚回还原', (tester) async {
    final tasks = [
      for (var i = 0; i < 12; i++)
        _task(
          'scroll-$i',
          '滚动测试任务 $i',
          time: '${(8 + i).toString().padLeft(2, '0')}:00',
          quadrant: Quadrant.values[i % Quadrant.values.length],
          createdAt: i,
        ),
    ];
    await _pumpSchedule(tester, size: const Size(390, 620), tasks: tasks);

    final scaffold = tester.widget<PageScaffold>(find.byType(PageScaffold));
    expect(scaffold.headerBuilder, isNull);
    final headerFinder = find.byType(FloatingHeader);
    expect(
      find.descendant(of: headerFinder, matching: find.byType(BackdropFilter)),
      findsOneWidget,
    );

    final headerRect = tester.getRect(headerFinder);
    final switcherFinder = find.byType(LiquidGlassCapsule);
    final titleFinder = find.byType(CollapsingBarTitle);
    final searchRect = tester.getRect(find.byTooltip(_l10n.uiSearch));
    final addRect = tester.getRect(find.byTooltip(_l10n.scheduleAddAction));

    double titleOpacity() => tester
        .widget<Opacity>(
          find.descendant(of: titleFinder, matching: find.byType(Opacity)),
        )
        .opacity;

    final expandedSwitcher = tester.getRect(switcherFinder);
    expect(titleOpacity(), closeTo(1.0, 0.01));
    expect(expandedSwitcher.top, greaterThanOrEqualTo(headerRect.bottom));
    expect(expandedSwitcher.height, closeTo(collapsingBarExpandedHeight, 0.5));

    final calendar = tester.widget<ScheduleCalendarView>(
      find.byType(ScheduleCalendarView),
    );
    final calendarCard = find
        .descendant(
          of: find.byType(ScheduleCalendarView),
          matching: find.byType(Card),
        )
        .first;
    expect(
      tester.getTopLeft(calendarCard).dy,
      greaterThan(expandedSwitcher.bottom),
    );

    final rebuilt = <Type>[];
    final previousRebuildHook = debugOnRebuildDirtyWidget;
    debugOnRebuildDirtyWidget = (element, builtOnce) {
      rebuilt.add(element.widget.runtimeType);
    };
    try {
      for (final offset in [24.0, 36.0, 54.0, 72.0, 120.0]) {
        calendar.scrollController!.jumpTo(offset);
        await tester.pump();
        final current = tester.getRect(switcherFinder);
        if (current.top < searchRect.bottom) {
          expect(current.right, lessThanOrEqualTo(searchRect.left));
        }
      }
    } finally {
      debugOnRebuildDirtyWidget = previousRebuildHook;
    }
    expect(rebuilt, isNot(contains(ScheduleView)));
    expect(rebuilt, isNot(contains(ScheduleCalendarView)));
    expect(tester.getTopLeft(calendarCard).dy, lessThan(headerRect.bottom));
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

    final collapsedSwitcher = tester.getRect(switcherFinder);
    expect(collapsedSwitcher.width, lessThan(expandedSwitcher.width));
    expect(collapsedSwitcher.top, closeTo(addRect.top, 0.5));
    expect(collapsedSwitcher.height, closeTo(addRect.height, 0.5));
    expect(collapsedSwitcher.right, lessThanOrEqualTo(searchRect.left));

    await tester.tap(find.text(_l10n.scheduleViewQuadrant));
    await tester.pumpAndSettle();
    expect(find.byType(ScheduleQuadrantView), findsOneWidget);
    expect(titleOpacity(), closeTo(1.0, 0.01));
    expect(
      tester.getRect(switcherFinder).top,
      closeTo(expandedSwitcher.top, 0.5),
    );
    expect(
      tester.getRect(switcherFinder).width,
      closeTo(expandedSwitcher.width, 0.5),
    );

    final quadrant = tester.widget<ScheduleQuadrantView>(
      find.byType(ScheduleQuadrantView),
    );
    quadrant.scrollController!.jumpTo(120);
    await tester.pump();
    expect(titleOpacity(), closeTo(0.0, 0.01));
    expect(tester.getRect(switcherFinder).top, closeTo(addRect.top, 0.5));

    quadrant.scrollController!.jumpTo(0);
    await tester.pump();
    expect(titleOpacity(), closeTo(1.0, 0.01));
    expect(
      tester.getRect(switcherFinder).top,
      closeTo(expandedSwitcher.top, 0.5),
    );
  });

  for (final scenario in [
    (width: 320.0, textScale: 1.3, glass: null),
    (width: 360.0, textScale: 1.3, glass: null),
    (width: 320.0, textScale: 1.0, glass: LiquidGlassQuality.ultra),
  ]) {
    testWidgets(
      '日程在 ${scenario.width.toInt()}px / ${scenario.textScale}x / ${scenario.glass?.name ?? 'none'} 展开与收拢零溢出',
      (tester) async {
        final tasks = [
          for (var i = 0; i < 12; i++)
            _task('narrow-$i', '窄屏任务 $i', time: '09:00', createdAt: i),
        ];
        await _pumpSchedule(
          tester,
          size: Size(scenario.width, 620),
          textScale: scenario.textScale,
          liquidGlass: scenario.glass,
          tasks: tasks,
        );
        expect(tester.takeException(), isNull);
        final switcherFinder = find.byType(LiquidGlassCapsule);
        if (scenario.glass != null) {
          expect(
            find.descendant(
              of: switcherFinder,
              matching: find.byType(LiquidGlass),
            ),
            findsOneWidget,
          );
        }

        final calendar = tester.widget<ScheduleCalendarView>(
          find.byType(ScheduleCalendarView),
        );
        calendar.scrollController!.jumpTo(120);
        await tester.pump();
        expect(tester.takeException(), isNull);

        final switcherRect = tester.getRect(switcherFinder);
        final searchRect = tester.getRect(find.byTooltip(_l10n.uiSearch));
        final addRect = tester.getRect(find.byTooltip(_l10n.scheduleAddAction));
        expect(switcherRect.top, closeTo(addRect.top, 0.5));
        expect(switcherRect.height, closeTo(addRect.height, 0.5));
        expect(switcherRect.right, lessThanOrEqualTo(searchRect.left));
      },
    );
  }

  testWidgets('切到四象限前不把收拢进度提前归零，切完再按目标视图同步', (tester) async {
    final tasks = [
      for (var i = 0; i < 12; i++)
        _task(
          'switch-$i',
          '切换测试任务 $i',
          time: '${(8 + i).toString().padLeft(2, '0')}:00',
          quadrant: Quadrant.values[i % Quadrant.values.length],
          createdAt: i,
        ),
    ];
    await _pumpSchedule(tester, size: const Size(390, 620), tasks: tasks);

    final switcherFinder = find.byType(LiquidGlassCapsule);
    final calendar = tester.widget<ScheduleCalendarView>(
      find.byType(ScheduleCalendarView),
    );
    calendar.scrollController!.jumpTo(40);
    await tester.pump();
    final collapsed = tester.getRect(switcherFinder);

    await tester.tap(find.text(_l10n.scheduleViewQuadrant));
    await tester.pump();
    expect(tester.getRect(switcherFinder).width, closeTo(collapsed.width, 0.5));

    await tester.pumpAndSettle();
    expect(find.byType(ScheduleQuadrantView), findsOneWidget);
    expect(tester.getRect(switcherFinder).width, greaterThan(collapsed.width));
  });

  testWidgets('月历空态改为紧凑内联卡，周历空态仍使用 NullStatus', (tester) async {
    await _pumpSchedule(tester, size: const Size(390, 844));
    expect(find.byType(NullStatus), findsOneWidget);
    expect(find.text(_l10n.scheduleDayEmpty), findsOneWidget);

    await tester.tap(find.byTooltip(_l10n.scheduleExpandMonthTooltip));
    await tester.pumpAndSettle();
    expect(find.byType(NullStatus), findsNothing);
    expect(find.text(_l10n.scheduleDayEmpty), findsOneWidget);

    await tester.tap(find.byTooltip(_l10n.scheduleCollapseWeekTooltip));
    await tester.pumpAndSettle();
    expect(find.byType(NullStatus), findsOneWidget);
    expect(find.text(_l10n.scheduleDayEmpty), findsOneWidget);
  });

  testWidgets('四象限日期标题与卡片左对齐、勾选框列对齐且 2×2 左滑裁切不出卡外', (tester) async {
    await _pumpSchedule(
      tester,
      size: const Size(390, 844),
      textScale: 1.0,
      tasks: [
        _task('q1', '高优任务', date: _today, quadrant: Quadrant.importantUrgent),
        _task('q2', '重要任务', date: _today, quadrant: Quadrant.important),
        _task('q3', '紧急任务', date: _today, quadrant: Quadrant.urgent),
        _task('q4', '中性单行任务', date: _today, quadrant: Quadrant.neither),
      ],
    );

    await tester.tap(find.text(_l10n.scheduleViewQuadrant));
    await tester.pumpAndSettle();

    final dateTitle = _l10n.scheduleDateWithWeekdayTemplate(
      _l10n.formatScheduleDate(_today, _today),
      _l10n.timetableWeekdayTemplate(
        _l10n.scheduleWeekdayShort(_today.weekday),
      ),
    );
    final q1Card = find.byKey(const ValueKey('quadrant:importantUrgent'));
    final q2Card = find.byKey(const ValueKey('quadrant:important'));
    final q3Card = find.byKey(const ValueKey('quadrant:urgent'));
    final q4Card = find.byKey(const ValueKey('quadrant:neither'));

    expect(
      tester.getTopLeft(find.text(dateTitle)).dx,
      closeTo(tester.getTopLeft(q1Card).dx, 0.5),
    );
    expect(
      tester
          .getTopLeft(
            find.descendant(of: q1Card, matching: find.byType(Checkbox)),
          )
          .dx,
      closeTo(
        tester
            .getTopLeft(
              find.descendant(of: q3Card, matching: find.byType(Checkbox)),
            )
            .dx,
        0.5,
      ),
    );
    expect(
      tester
          .getTopLeft(
            find.descendant(of: q2Card, matching: find.byType(Checkbox)),
          )
          .dx,
      closeTo(
        tester
            .getTopLeft(
              find.descendant(of: q4Card, matching: find.byType(Checkbox)),
            )
            .dx,
        0.5,
      ),
    );

    await tester.drag(find.text('重要任务'), const Offset(-140, 0));
    await tester.pumpAndSettle();
    final tileFinder = find.ancestor(
      of: find.text('重要任务'),
      matching: find.byType(ScheduleTaskTile),
    );
    final clipRect = tester.getRect(
      find.descendant(of: tileFinder, matching: find.byType(ClipPath)),
    );
    final q2Rect = tester.getRect(q2Card);
    expect(clipRect.left, greaterThanOrEqualTo(q2Rect.left));
    expect(clipRect.right, lessThanOrEqualTo(q2Rect.right));
    expect(
      find.descendant(
        of: tileFinder,
        matching: find.text(_l10n.scheduleSwipeRescheduleAction),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: tileFinder,
        matching: find.text(_l10n.scheduleDeleteAction),
      ),
      findsOneWidget,
    );
  });

  testWidgets('完整表单重复截止展开日期面板时与长期有效芯片互斥高亮', (tester) async {
    await _pumpSchedule(tester);
    await tester.tap(find.byTooltip(_l10n.scheduleAddAction));
    await tester.pumpAndSettle();
    await tester.tap(find.text(_l10n.scheduleQuickAddExpandForm));
    await tester.pumpAndSettle();

    final form = find.byType(ScheduleFormSheet);
    Finder inForm(Finder matching) =>
        find.descendant(of: form, matching: matching);

    await _scrollAndTap(tester, inForm(find.text(_l10n.scheduleRepeatDaily)));
    expect(
      tester
          .widget<Chip>(
            inForm(find.widgetWithText(Chip, _l10n.scheduleRepeatNoEnd)),
          )
          .selected,
      isTrue,
    );
    expect(
      tester
          .widget<Chip>(
            inForm(find.widgetWithText(Chip, _l10n.scheduleFieldDate)),
          )
          .selected,
      isFalse,
    );

    await _scrollAndTap(
      tester,
      inForm(find.widgetWithText(Chip, _l10n.scheduleFieldDate)),
    );
    expect(
      tester
          .widget<Chip>(
            inForm(find.widgetWithText(Chip, _l10n.scheduleRepeatNoEnd)),
          )
          .selected,
      isFalse,
    );
    expect(
      tester
          .widget<Chip>(
            inForm(find.widgetWithText(Chip, _l10n.scheduleFieldDate)),
          )
          .selected,
      isTrue,
    );
  });

  testWidgets('搜索初始空词展示引导文案并支持按时刻搜索', (tester) async {
    await _pumpSchedule(
      tester,
      tasks: [_task('time-1', '晚间小组讨论', time: '18:30')],
    );

    await tester.tap(find.byTooltip(_l10n.uiSearch));
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byType(NullStatus),
        matching: find.text(_l10n.scheduleSearchHint),
      ),
      findsOneWidget,
    );
    expect(find.text(_l10n.scheduleSearchEmpty), findsNothing);

    await tester.enterText(find.byType(TextField), '18:30');
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('search:task:time-1')), findsOneWidget);

    await tester.enterText(find.byType(TextField), '不存在的事项');
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byType(NullStatus),
        matching: find.text(_l10n.scheduleSearchEmpty),
      ),
      findsOneWidget,
    );
  });
}
