import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hatucampushub/app/appearance_preferences.dart';
import 'package:hatucampushub/data/ai/ai_assistant_controller.dart';
import 'package:hatucampushub/data/app/app_controller.dart';
import 'package:hatucampushub/data/app/app_providers.dart';
import 'package:hatucampushub/data/app/app_state.dart';
import 'package:hatucampushub/data/core/course.dart';
import 'package:hatucampushub/data/core/week_date.dart';
import 'package:hatucampushub/data/core/week_timetable.dart';
import 'package:hatucampushub/data/homework/homework_aggregator.dart';
import 'package:hatucampushub/data/plugins/plugin_manager.dart';
import 'package:hatucampushub/data/plugins/plugin_package.dart';
import 'package:hatucampushub/data/plugins/runtime/plugin_timetable_store.dart';
import 'package:hatucampushub/data/reminder/reminder_identity.dart';
import 'package:hatucampushub/data/reminder/reminder_timetable_target.dart';
import 'package:hatucampushub/data/reminder/schedule_focus_target.dart';
import 'package:hatucampushub/data/schedule/schedule_controller.dart';
import 'package:hatucampushub/data/schedule/schedule_models.dart';
import 'package:hatucampushub/data/schedule/schedule_provider.dart';
import 'package:hatucampushub/data/schedule/schedule_store.dart';
import 'package:hatucampushub/data/widget/android_widget_platform.dart';
import 'package:hatucampushub/data/widget/widget_models.dart';
import 'package:hatucampushub/data/widget/widget_sync_connector.dart';
import 'package:hatucampushub/ui/shell/destination.dart';
import 'package:hatucampushub/ui/shell/navigation_state.dart';
import 'package:prism_ui/prism_ui.dart';

class _RecordingWidgetPlatform implements WidgetPlatform {
  final List<String> snapshots = [];

  @override
  Future<void> ready() async {}

  @override
  Future<void> pushSnapshot(String jsonPayload) async {
    snapshots.add(jsonPayload);
  }

  @override
  Future<List<WidgetInstanceConfig>> listWidgetInstances() async => const [];

  @override
  Future<WidgetInstanceConfig?> getWidgetConfig(int appWidgetId) async => null;

  @override
  Future<WidgetInstanceConfig?> saveWidgetConfig(
    WidgetInstanceConfig config,
  ) async => config;

  @override
  Future<WidgetInstanceConfig?> pickWidgetBackgroundImage(
    int appWidgetId,
  ) async => null;

  @override
  Future<WidgetInstanceConfig?> clearWidgetBackgroundImage(
    int appWidgetId,
  ) async => null;

  @override
  Future<Uint8List?> loadArtPreviewBytes({
    required WidgetArtStyle artStyle,
    required String artKey,
  }) async => null;

  @override
  Future<bool> requestPinWidget(WidgetKind kind) async => false;
}

class _MemoryScheduleStore extends Fake implements ScheduleStore {
  _MemoryScheduleStore(this.data);

  ScheduleData data;
  int revision = 1;

  @override
  Future<ScheduleSnapshot> read(ScheduleOwner owner) async =>
      (revision: revision, data: data);

  @override
  Future<int> guestContentCount() async => 0;

  @override
  Future<int> save(
    ScheduleOwner owner,
    int expectedRevision,
    ScheduleData next,
    bool Function() current,
  ) async {
    revision = expectedRevision + 1;
    data = next;
    return revision;
  }
}

class _FakeAppController extends Fake implements AppController {
  final List<Map<Object?, Object?>> openedReminderPayloads = [];

  @override
  Future<bool> openReminderPayload(Map<Object?, Object?> payload) async {
    openedReminderPayloads.add(payload);
    return true;
  }
}

class _StaticAppearance extends AppearancePreference {
  _StaticAppearance([this.settings = const AppearanceSettings(), this.delay]);

  final AppearanceSettings settings;
  final Duration? delay;

  @override
  Future<AppearanceSettings> build() async {
    if (delay != null) await Future<void>.delayed(delay!);
    return settings;
  }
}

class _StaticPluginTimetable extends PluginTimetableNotifier {
  _StaticPluginTimetable([this.value, this.delay]);

  final PluginTimetableData? value;
  final Duration? delay;

  @override
  Future<PluginTimetableData?> build() async {
    if (delay != null) await Future<void>.delayed(delay!);
    return value;
  }
}

class _StaticInstalledPlugins extends InstalledPluginsNotifier {
  @override
  Future<InstalledPluginsState> build() async => InstalledPluginsState();
}

class _FakePluginTimetableSuite extends Fake implements HatuPluginSuite {
  @override
  String get id => 'demo.static.timetable';

  @override
  PluginContributes get contributes => const PluginContributes(
    timetable: TimetableProviderSpec(
      driver: 'static',
      schoolName: '示范高校',
      maxWeek: 16,
    ),
  );
}

HatuPluginSuite _staticTimetableSuite() => _FakePluginTimetableSuite();

void main() {
  final fixedNow = DateTime.utc(2026, 9, 28, 1, 0);
  final today = DateTime.utc(2026, 9, 28);
  final yesterday = DateTime.utc(2026, 9, 27);

  Future<ScheduleController> makeScheduleController(
    ScheduleOwner owner,
    ScheduleData initial,
  ) async {
    final store = _MemoryScheduleStore(initial);
    final controller = ScheduleController(
      owner,
      store,
      (_, _) async => (tasks: const <ScheduleTask>[], raw: ''),
      current: () => true,
    );
    await controller.load();
    return controller;
  }

  test('WidgetSyncConnector 防抖合并推送并按内容签名去重', () async {
    final platform = _RecordingWidgetPlatform();
    final scheduleController = await makeScheduleController(
      const GuestScheduleOwner(),
      ScheduleData([
        ScheduleTask(
          id: 't1',
          title: '背单词',
          when: ScheduleOnDay(today, time: '09:00'),
        ),
      ]),
    );

    final container = ProviderContainer(
      overrides: [
        widgetPlatformProvider.overrideWithValue(platform),
        appStateProvider.overrideWith(
          (ref) => Stream.value(const AppState(restoring: false)),
        ),
        activeTimetableSuiteProvider.overrideWithValue(null),
        pluginTimetableProvider.overrideWith(_StaticPluginTimetable.new),
        scheduleControllerProvider.overrideWith(
          (ref) async => scheduleController,
        ),
        homeworkAggregatedTodosProvider.overrideWithValue(const []),
        appearancePreferenceProvider.overrideWith(_StaticAppearance.new),
      ],
    );
    addTearDown(() {
      container.dispose();
      scheduleController.dispose();
    });

    final connector = WidgetSyncConnector(
      container,
      debounce: const Duration(milliseconds: 20),
      now: () => fixedNow,
    );
    addTearDown(connector.dispose);

    // 等待初始异步 provider 就绪并完成首次防抖合并推送
    await container.read(appStateProvider.future);
    await container.read(scheduleControllerProvider.future);
    await container.read(appearancePreferenceProvider.future);
    connector.scheduleSync();
    connector.scheduleSync();
    await Future<void>.delayed(const Duration(milliseconds: 60));
    expect(platform.snapshots, hasLength(1));

    // 内容未变且非 force 不重复推送
    await connector.syncNow();
    expect(platform.snapshots, hasLength(1));

    // force 强制重推
    await connector.syncNow(force: true);
    expect(platform.snapshots, hasLength(2));

    // 日程变更后触发新推送
    await scheduleController.toggle('t1', today);
    await Future<void>.delayed(const Duration(milliseconds: 60));
    expect(platform.snapshots, hasLength(3));
    final latest = jsonDecode(platform.snapshots.last) as Map<String, dynamic>;
    expect(latest['pendingTodoCount'], 0);
  });

  test('后台直勾日程校验失败时回推权威快照，校验通过时支持 dateText 且不读作业 provider', () async {
    final platform = _RecordingWidgetPlatform();
    var homeworkProviderRead = false;
    final owner = AccountScheduleOwner('20260001');
    final validAccountKey = scheduleReminderOwnerKey(owner);
    final scheduleController = await makeScheduleController(
      owner,
      ScheduleData([
        ScheduleTask(
          id: 'task-daily',
          title: '每日打卡',
          when: ScheduleOnDay(yesterday, time: '18:00'),
          repeat: RepeatRule(RepeatKind.daily),
        ),
      ]),
    );

    final container = ProviderContainer(
      overrides: [
        widgetPlatformProvider.overrideWithValue(platform),
        appStateProvider.overrideWith(
          (ref) => Stream.value(
            const AppState(account: '20260001', restoring: false),
          ),
        ),
        installedPluginsProvider.overrideWith(_StaticInstalledPlugins.new),
        activeTimetableSuiteProvider.overrideWithValue(null),
        pluginTimetableProvider.overrideWith(_StaticPluginTimetable.new),
        scheduleControllerProvider.overrideWith(
          (ref) async => scheduleController,
        ),
        homeworkAggregatedTodosProvider.overrideWith((ref) {
          homeworkProviderRead = true;
          return const [];
        }),
        appearancePreferenceProvider.overrideWith(_StaticAppearance.new),
      ],
    );
    addTearDown(() {
      container.dispose();
      scheduleController.dispose();
    });

    // 1. 错误 accountKey：拒绝修改但回推权威快照以纠正桌面乐观勾选态
    await handleWidgetToggleScheduleTask(
      container,
      accountKey: '0' * 64,
      taskId: 'task-daily',
      now: () => fixedNow,
    );
    expect(scheduleController.data.tasks.single.isDoneOn(today), isFalse);
    expect(platform.snapshots, hasLength(1));
    expect(
      (jsonDecode(platform.snapshots.last)
          as Map<String, dynamic>)['pendingTodoCount'],
      1,
    );

    // 2. 不存在的 taskId：同样拒绝修改并回推权威快照
    await handleWidgetToggleScheduleTask(
      container,
      accountKey: validAccountKey,
      taskId: 'missing-task',
      now: () => fixedNow,
    );
    expect(scheduleController.data.tasks.single.isDoneOn(today), isFalse);
    expect(platform.snapshots, hasLength(2));

    // 3. 合法归属 + 跨日 dateText：仅勾选昨天实例，不影响今日完成态
    await handleWidgetToggleScheduleTask(
      container,
      accountKey: validAccountKey,
      taskId: 'task-daily',
      dateText: '2026-09-27',
      now: () => fixedNow,
    );
    expect(scheduleController.data.tasks.single.isDoneOn(yesterday), isTrue);
    expect(scheduleController.data.tasks.single.isDoneOn(today), isFalse);

    // 4. 合法归属 + 今日 dateText：勾选今日并推送快照且不触发作业抓取
    await handleWidgetToggleScheduleTask(
      container,
      accountKey: validAccountKey,
      taskId: 'task-daily',
      dateText: '2026-09-28',
      now: () => fixedNow,
    );
    expect(scheduleController.data.tasks.single.isDoneOn(today), isTrue);
    expect(homeworkProviderRead, isFalse);
    expect(platform.snapshots, hasLength(4));
    final decoded = jsonDecode(platform.snapshots.last) as Map<String, dynamic>;
    expect(decoded['homeworkIncluded'], isFalse);
    expect(decoded['pendingTodoCount'], 0);
  });

  test('后台刷新等待 restoring 结束并异步等待插件课表与外观设置就绪', () async {
    final platform = _RecordingWidgetPlatform();
    final stateStream = StreamController<AppState>.broadcast();
    final scheduleController = await makeScheduleController(
      const GuestScheduleOwner(),
      ScheduleData(),
    );
    final pluginWeek = WeekTimetable(
      semesterId: 'plugin-2026',
      week: 4,
      currentWeek: 4,
      maxWeek: 16,
      dates: [
        for (var i = 0; i < 7; i++) WeekDate.parse('2026-09-28').addDays(i),
      ],
      periods: const [1, 2, 3, 4, 5, 6, 7, 8],
      courses: [
        Course(
          id: 'p-course',
          courseId: 'PC1',
          name: '操作系统',
          teacher: '刘老师',
          location: '实验楼402',
          dayOfWeek: DateTime.monday,
          periods: const [1, 2],
          startTime: '08:00',
          endTime: '09:40',
          teachingWeeks: '1-16周',
        ),
      ],
      syncedAt: 1000,
    );
    final pluginData = PluginTimetableData(
      suiteId: 'demo.static.timetable',
      payload: TimetableSpecPayload(
        semesterId: 'plugin-2026',
        currentWeek: 4,
        maxWeek: 16,
      ),
      report: TimetableValidationReport(
        level: TimetableComplianceLevel.fullLive,
        hasCalendarDates: true,
        hasSectionTimes: true,
        tables: {4: pluginWeek},
        semesterId: 'plugin-2026',
        currentWeek: 4,
        maxWeek: 16,
      ),
      syncedAt: 1000,
    );

    final container = ProviderContainer(
      overrides: [
        widgetPlatformProvider.overrideWithValue(platform),
        appStateProvider.overrideWith((ref) => stateStream.stream),
        installedPluginsProvider.overrideWith(_StaticInstalledPlugins.new),
        activeTimetableSuiteProvider.overrideWithValue(_staticTimetableSuite()),
        pluginTimetableProvider.overrideWith(
          () => _StaticPluginTimetable(
            pluginData,
            const Duration(milliseconds: 25),
          ),
        ),
        scheduleControllerProvider.overrideWith(
          (ref) async => scheduleController,
        ),
        appearancePreferenceProvider.overrideWith(
          () => _StaticAppearance(
            const AppearanceSettings(mode: ThemeMode.dark, pureBlack: true),
            const Duration(milliseconds: 25),
          ),
        ),
      ],
    );
    addTearDown(() async {
      container.dispose();
      scheduleController.dispose();
      await stateStream.close();
    });

    final refreshFuture = handleWidgetRefreshRequested(
      container,
      now: () => fixedNow,
    );
    // 先发 restoring=true，再切 restoring=false
    stateStream.add(const AppState(restoring: true));
    await Future<void>.delayed(const Duration(milliseconds: 10));
    expect(platform.snapshots, isEmpty);

    stateStream.add(const AppState(restoring: false));
    await refreshFuture;

    expect(platform.snapshots, hasLength(1));
    final decoded =
        jsonDecode(platform.snapshots.single) as Map<String, dynamic>;
    expect(decoded['hasTimetable'], isTrue);
    expect(decoded['isPluginTimetable'], isTrue);
    expect(decoded['semesterId'], 'plugin-2026');
    expect(decoded['currentWeek'], 4);
    final theme = decoded['theme'] as Map<String, dynamic>;
    expect(theme['pureBlack'], isTrue);
    expect(theme['themeMode'], 'dark');
  });

  test(
    'handleWidgetOpenTarget 正确路由 course/timetable/schedule/homework',
    () async {
      final fakeApp = _FakeAppController();
      final container = ProviderContainer(
        overrides: [appControllerProvider.overrideWith((ref) async => fakeApp)],
      );
      addTearDown(container.dispose);

      // homework
      await handleWidgetOpenTarget(
        container,
        targetType: 'homework',
        payload: const {},
      );
      expect(
        container.read(currentDestinationProvider),
        AppDestination.homework,
      );

      // schedule（带聚焦参数）
      final accountKey = reminderAccountKey('20260001');
      await handleWidgetOpenTarget(
        container,
        targetType: 'schedule',
        payload: {
          'accountKey': accountKey,
          'taskId': 't1',
          'dateText': '2026-09-28',
        },
      );
      expect(
        container.read(currentDestinationProvider),
        AppDestination.schedule,
      );
      final focus = container.read(scheduleFocusTargetProvider);
      expect(focus?.accountKey, accountKey);
      expect(focus?.itemId, 't1');
      expect(focus?.dateText, '2026-09-28');

      // course（含有效强智提醒 payload）
      final validCoursePayload = {
        'action': ReminderTimetableTarget.action,
        'reminder_account_key': accountKey,
        'reminder_semester': '2026-2027-1',
        'reminder_week': 3,
        'reminder_date': '2026-09-28',
        'reminder_course_ids': ['c1'],
      };
      await handleWidgetOpenTarget(
        container,
        targetType: 'course',
        payload: validCoursePayload,
      );
      expect(
        container.read(currentDestinationProvider),
        AppDestination.timetable,
      );
      expect(fakeApp.openedReminderPayloads, hasLength(1));

      // course（无强智 payload，直接切课表）
      await handleWidgetOpenTarget(
        container,
        targetType: 'course',
        payload: const {},
      );
      expect(
        container.read(currentDestinationProvider),
        AppDestination.timetable,
      );
      expect(fakeApp.openedReminderPayloads, hasLength(1));

      // configure_widget（带 appWidgetId 与空槽索引）
      await handleWidgetOpenTarget(
        container,
        targetType: 'configure_widget',
        payload: {'appWidgetId': 77, 'widgetKind': 'today_hub', 'slotIndex': 2},
      );
      final configReq = container.read(widgetConfigureRequestProvider);
      expect(configReq?.appWidgetId, 77);
      expect(configReq?.widgetKind, WidgetKind.todayHub);
      expect(configReq?.slotIndex, 2);

      // configure_widget（非法 id 忽略）
      container.read(widgetConfigureRequestProvider.notifier).consume();
      await handleWidgetOpenTarget(
        container,
        targetType: 'configure_widget',
        payload: {'appWidgetId': 0},
      );
      expect(container.read(widgetConfigureRequestProvider), isNull);

      // shortcut: ai 直接打开 AI 浮层
      await handleWidgetOpenTarget(
        container,
        targetType: 'shortcut',
        payload: {'shortcutId': 'ai'},
      );
      expect(container.read(aiOverlayControllerProvider).isOpen, isTrue);

      // shortcut: homework / timetable 直接切换主目的地
      await handleWidgetOpenTarget(
        container,
        targetType: 'shortcut',
        payload: {'shortcutId': 'homework'},
      );
      expect(
        container.read(currentDestinationProvider),
        AppDestination.homework,
      );
      await handleWidgetOpenTarget(
        container,
        targetType: 'shortcut',
        payload: {'shortcutId': 'timetable'},
      );
      expect(
        container.read(currentDestinationProvider),
        AppDestination.timetable,
      );

      // shortcut: classroom 写入待消费快捷路由请求
      await handleWidgetOpenTarget(
        container,
        targetType: 'shortcut',
        payload: {'shortcutId': 'classroom'},
      );
      expect(
        container.read(widgetShortcutRequestProvider)?.shortcutId,
        'classroom',
      );
    },
  );
}
