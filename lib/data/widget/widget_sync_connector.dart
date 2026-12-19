import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/appearance_preferences.dart';
import '../../ui/shell/destination.dart';
import '../../ui/shell/navigation_state.dart';
import '../ai/ai_assistant_controller.dart';
import '../ai/ai_assistant_models.dart';
import '../app/app_providers.dart';
import '../app/app_state.dart';
import '../homework/homework_aggregator.dart';
import '../plugins/plugin_manager.dart';
import '../plugins/runtime/plugin_timetable_store.dart';
import '../reminder/reminder_identity.dart';
import '../reminder/reminder_timetable_target.dart';
import '../reminder/schedule_focus_target.dart';
import '../schedule/schedule_controller.dart';
import '../schedule/schedule_models.dart';
import '../schedule/schedule_provider.dart';
import 'android_widget_platform.dart';
import 'widget_models.dart';
import 'widget_snapshot_builder.dart';

const Duration _widgetSyncDebounce = Duration(milliseconds: 250);
const Duration _restoreWaitTimeout = Duration(seconds: 6);

/// 桌面配置入口或 4×2 空快捷槽触发的小组件编辑页跳转请求。
final widgetConfigureRequestProvider =
    NotifierProvider<WidgetConfigureRequestNotifier, WidgetConfigureRequest?>(
      WidgetConfigureRequestNotifier.new,
    );

class WidgetConfigureRequestNotifier extends Notifier<WidgetConfigureRequest?> {
  int _nonce = 0;

  @override
  WidgetConfigureRequest? build() => null;

  void request({
    required int appWidgetId,
    WidgetKind? widgetKind,
    int? slotIndex,
  }) {
    state = WidgetConfigureRequest(
      appWidgetId: appWidgetId,
      widgetKind: widgetKind,
      slotIndex: slotIndex,
      nonce: ++_nonce,
    );
  }

  void consume() {
    state = null;
  }
}

/// 桌面 4×2 快捷槽触发的校园功能跳转请求（需 UI 上下文压栈或弹出面板时消费）。
final widgetShortcutRequestProvider =
    NotifierProvider<WidgetShortcutRequestNotifier, WidgetShortcutRequest?>(
      WidgetShortcutRequestNotifier.new,
    );

class WidgetShortcutRequestNotifier extends Notifier<WidgetShortcutRequest?> {
  int _nonce = 0;

  @override
  WidgetShortcutRequest? build() => null;

  void request(String shortcutId) {
    state = WidgetShortcutRequest(shortcutId: shortcutId, nonce: ++_nonce);
  }

  void consume() {
    state = null;
  }
}

/// 前台小组件快照同步连接器：订阅课表、日程、作业与外观状态，防抖并按内容签名去重推送。
class WidgetSyncConnector {
  WidgetSyncConnector(
    this._container, {
    this.debounce = _widgetSyncDebounce,
    this.now = DateTime.now,
  }) {
    _subscriptions.add(
      _container.listen(appStateProvider, (_, _) => scheduleSync()),
    );
    _subscriptions.add(
      _container.listen(activeTimetableSuiteProvider, (_, _) => scheduleSync()),
    );
    _subscriptions.add(
      _container.listen(pluginTimetableProvider, (_, _) => scheduleSync()),
    );
    _subscriptions.add(
      _container.listen<AsyncValue<ScheduleController>>(
        scheduleControllerProvider,
        (_, next) => _bindScheduleController(next.value),
        fireImmediately: true,
      ),
    );
    _subscriptions.add(
      _container.listen(
        homeworkAggregatedTodosProvider,
        (_, _) => scheduleSync(),
      ),
    );
    _subscriptions.add(
      _container.listen(appearancePreferenceProvider, (_, _) => scheduleSync()),
    );
    scheduleSync();
  }

  final ProviderContainer _container;
  final Duration debounce;
  final DateTime Function() now;
  final List<ProviderSubscription<Object?>> _subscriptions = [];

  ScheduleController? _boundSchedule;
  Timer? _timer;
  String? _lastSignature;
  bool _disposed = false;
  Future<void> _pushChain = Future.value();

  void _bindScheduleController(ScheduleController? controller) {
    if (identical(_boundSchedule, controller)) return;
    _boundSchedule?.removeListener(_onScheduleChanged);
    _boundSchedule = controller;
    _boundSchedule?.addListener(_onScheduleChanged);
    scheduleSync();
  }

  void _onScheduleChanged() {
    scheduleSync();
  }

  void scheduleSync({bool force = false}) {
    if (_disposed) return;
    _timer?.cancel();
    _timer = Timer(debounce, () {
      _timer = null;
      if (_disposed) return;
      unawaited(syncNow(force: force));
    });
  }

  Future<void> syncNow({bool force = false, bool readHomework = true}) {
    final task = _pushChain.then((_) async {
      if (_disposed) return;
      final appState = _container.read(appStateProvider).value;
      if (appState == null || appState.restoring) return;
      final snapshot = _buildCurrentSnapshot(
        _container,
        appState: appState,
        now: now(),
        readHomework: readHomework,
      );
      final signature = snapshot.contentSignature();
      if (!force && signature == _lastSignature) return;
      await _container
          .read(widgetPlatformProvider)
          .pushSnapshot(snapshot.toJsonString());
      if (!_disposed) {
        _lastSignature = signature;
      }
    });
    _pushChain = task.then<void>((_) {}, onError: (Object _, StackTrace _) {});
    return task;
  }

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _timer?.cancel();
    _timer = null;
    _boundSchedule?.removeListener(_onScheduleChanged);
    _boundSchedule = null;
    for (final sub in _subscriptions) {
      sub.close();
    }
    _subscriptions.clear();
  }
}

/// 在 `startApp(container)` 中接入 Android 小组件后台冷启动与桌面点击回调。
Future<void> connectAndroidWidgets(
  ProviderContainer container, {
  DateTime Function() now = DateTime.now,
}) async {
  final platform = container.read(widgetPlatformProvider);
  if (platform is! AndroidWidgetPlatform) return;
  await platform.connect(
    onToggleScheduleTask: (accountKey, taskId, dateText) =>
        handleWidgetToggleScheduleTask(
          container,
          accountKey: accountKey,
          taskId: taskId,
          dateText: dateText,
          now: now,
        ),
    onRefreshRequested: () => handleWidgetRefreshRequested(container, now: now),
    onOpenTarget: (targetType, payload) => handleWidgetOpenTarget(
      container,
      targetType: targetType,
      payload: payload,
    ),
  );
}

Future<AppState?> _waitUntilRestored(ProviderContainer container) async {
  final current = container.read(appStateProvider).value;
  if (current != null && !current.restoring) return current;
  final completer = Completer<AppState?>();
  late final ProviderSubscription<AsyncValue<AppState>> sub;
  sub = container.listen(appStateProvider, (_, next) {
    final value = next.value;
    if (value != null && !value.restoring && !completer.isCompleted) {
      completer.complete(value);
    }
  }, fireImmediately: true);
  try {
    return await completer.future.timeout(
      _restoreWaitTimeout,
      onTimeout: () => container.read(appStateProvider).value,
    );
  } finally {
    sub.close();
  }
}

Future<
  ({
    AppearanceSettings appearance,
    PluginTimetableData? pluginTimetable,
    bool isPluginTimetable,
  })
>
_resolveAsyncSnapshotInputs(ProviderContainer container) async {
  try {
    if (container.read(installedPluginsProvider).isLoading) {
      await container.read(installedPluginsProvider.future);
    }
  } on Object {
    // 插件清单读取失败时按默认教务模式降级。
  }
  final activeSuite = container.read(activeTimetableSuiteProvider);
  final driver = activeSuite?.contributes.timetable?.driver;
  final isPluginTimetable = driver != null && driver != 'qiangzhi_app';

  AppearanceSettings appearance = const AppearanceSettings();
  try {
    appearance = await container.read(appearancePreferenceProvider.future);
  } on Object {
    appearance =
        container.read(appearancePreferenceProvider).value ??
        const AppearanceSettings();
  }

  PluginTimetableData? pluginTimetable;
  if (isPluginTimetable) {
    try {
      pluginTimetable = await container.read(pluginTimetableProvider.future);
    } on Object {
      pluginTimetable = container.read(pluginTimetableProvider).value;
    }
  }

  return (
    appearance: appearance,
    pluginTimetable: pluginTimetable,
    isPluginTimetable: isPluginTimetable,
  );
}

DateTime _resolveToggleDay(String? dateText, DateTime fallbackNow) {
  final raw = dateText?.trim();
  if (raw != null && raw.isNotEmpty) {
    try {
      return parseDay(raw);
    } on FormatException {
      // 非法日期格式回退到上海当前日期。
    }
  }
  return scheduleDay(fallbackNow);
}

/// 后台冷启动或前台直勾日程项：校验归属后落盘并推送新快照，不触发作业网络抓取；
/// 若归属或任务校验拒绝，主动回推当前权威快照以纠正桌面乐观勾选态。
Future<void> handleWidgetToggleScheduleTask(
  ProviderContainer container, {
  required String accountKey,
  required String taskId,
  String? dateText,
  DateTime Function() now = DateTime.now,
}) async {
  final appState = await _waitUntilRestored(container);
  if (appState == null || appState.restoring) return;
  final scheduleSub = container.listen(scheduleControllerProvider, (_, _) {});
  try {
    final controller = await container.read(scheduleControllerProvider.future);
    final resolved = await _resolveAsyncSnapshotInputs(container);
    final ownerMatches =
        accountKey == scheduleReminderOwnerKey(controller.owner);
    final taskExists = controller.data.tasks.any((task) => task.id == taskId);
    if (ownerMatches && taskExists) {
      await controller.toggle(taskId, _resolveToggleDay(dateText, now()));
    }
    final snapshot = _buildCurrentSnapshot(
      container,
      appState: container.read(appStateProvider).value ?? appState,
      now: now(),
      readHomework: false,
      scheduleControllerOverride: controller,
      isPluginTimetableOverride: resolved.isPluginTimetable,
      pluginTimetableOverride: resolved.pluginTimetable,
      appearanceOverride: resolved.appearance,
    );
    await container
        .read(widgetPlatformProvider)
        .pushSnapshot(snapshot.toJsonString());
  } finally {
    scheduleSub.close();
  }
}

/// 桌面刷新按钮触发：等待状态恢复与异步配置/插件课表就绪后重算并推送快照。
Future<void> handleWidgetRefreshRequested(
  ProviderContainer container, {
  DateTime Function() now = DateTime.now,
}) async {
  final appState = await _waitUntilRestored(container);
  if (appState == null || appState.restoring) return;
  final scheduleSub = container.listen(scheduleControllerProvider, (_, _) {});
  try {
    final controller = await container.read(scheduleControllerProvider.future);
    final resolved = await _resolveAsyncSnapshotInputs(container);
    final snapshot = _buildCurrentSnapshot(
      container,
      appState: container.read(appStateProvider).value ?? appState,
      now: now(),
      readHomework: false,
      scheduleControllerOverride: controller,
      isPluginTimetableOverride: resolved.isPluginTimetable,
      pluginTimetableOverride: resolved.pluginTimetable,
      appearanceOverride: resolved.appearance,
    );
    await container
        .read(widgetPlatformProvider)
        .pushSnapshot(snapshot.toJsonString());
  } finally {
    scheduleSub.close();
  }
}

/// 桌面小组件点击路由分发。
Future<void> handleWidgetOpenTarget(
  ProviderContainer container, {
  required String targetType,
  required Map<Object?, Object?> payload,
}) async {
  switch (targetType) {
    case 'course':
      if (ReminderTimetableTarget.parse(payload) != null) {
        final app = await container.read(appControllerProvider.future);
        await app.openReminderPayload(payload);
      }
      container
          .read(currentDestinationProvider.notifier)
          .select(AppDestination.timetable);
    case 'timetable':
      container
          .read(currentDestinationProvider.notifier)
          .select(AppDestination.timetable);
    case 'schedule':
      final accountKey = payload['accountKey'];
      final taskId = payload['taskId'];
      final dateText = payload['dateText'];
      if (accountKey is String &&
          accountKey.isNotEmpty &&
          taskId is String &&
          taskId.isNotEmpty) {
        container
            .read(scheduleFocusTargetProvider.notifier)
            .focus(
              accountKey: accountKey,
              itemId: taskId,
              dateText: dateText is String && dateText.isNotEmpty
                  ? dateText
                  : null,
            );
      }
      container
          .read(currentDestinationProvider.notifier)
          .select(AppDestination.schedule);
    case 'homework':
      container
          .read(currentDestinationProvider.notifier)
          .select(AppDestination.homework);
    case 'configure_widget':
      final rawId = payload['appWidgetId'];
      final appWidgetId = rawId is num ? rawId.toInt() : 0;
      if (appWidgetId <= 0) return;
      final rawKind = payload['widgetKind'];
      final widgetKind = rawKind is String && rawKind.trim().isNotEmpty
          ? WidgetKind.fromWire(rawKind)
          : null;
      final rawSlot = payload['slotIndex'];
      final slotIndex = rawSlot is num && rawSlot.toInt() > 0
          ? rawSlot.toInt()
          : null;
      container
          .read(widgetConfigureRequestProvider.notifier)
          .request(
            appWidgetId: appWidgetId,
            widgetKind: widgetKind,
            slotIndex: slotIndex,
          );
    case 'shortcut':
      final rawId = payload['shortcutId'];
      final shortcutId = rawId is String ? rawId.trim() : '';
      if (shortcutId.isEmpty) return;
      switch (shortcutId) {
        case 'timetable':
          container
              .read(currentDestinationProvider.notifier)
              .select(AppDestination.timetable);
        case 'homework':
          container
              .read(currentDestinationProvider.notifier)
              .select(AppDestination.homework);
        case 'ai':
          container
              .read(aiOverlayControllerProvider.notifier)
              .openHalfScreen(source: AiEntrySource.timetable);
        default:
          container
              .read(widgetShortcutRequestProvider.notifier)
              .request(shortcutId);
      }
  }
}

WidgetSnapshot _buildCurrentSnapshot(
  ProviderContainer container, {
  required AppState appState,
  required DateTime now,
  required bool readHomework,
  ScheduleController? scheduleControllerOverride,
  bool? isPluginTimetableOverride,
  PluginTimetableData? pluginTimetableOverride,
  AppearanceSettings? appearanceOverride,
}) {
  final activeSuite = container.read(activeTimetableSuiteProvider);
  final driver = activeSuite?.contributes.timetable?.driver;
  final isPluginTimetable =
      isPluginTimetableOverride ?? (driver != null && driver != 'qiangzhi_app');
  final pluginTimetable = isPluginTimetable
      ? (pluginTimetableOverride ??
            container.read(pluginTimetableProvider).value)
      : null;
  final scheduleController =
      scheduleControllerOverride ??
      container.read(scheduleControllerProvider).value;
  final scheduleOwner =
      scheduleController?.owner ?? ScheduleOwner.fromAccount(appState.account);
  final scheduleData = scheduleController?.data ?? ScheduleData();
  final homeworkTodos = readHomework
      ? container.read(homeworkAggregatedTodosProvider)
      : const <AggregatedHomeworkTodo>[];
  final appearance =
      appearanceOverride ??
      container.read(appearancePreferenceProvider).value ??
      const AppearanceSettings();

  return buildWidgetSnapshot(
    appState: appState,
    isPluginTimetable: isPluginTimetable,
    pluginTimetable: pluginTimetable,
    scheduleData: scheduleData,
    scheduleOwner: scheduleOwner,
    homeworkTodos: homeworkTodos,
    appearance: appearance,
    homeworkIncluded: readHomework,
    now: now,
  );
}
