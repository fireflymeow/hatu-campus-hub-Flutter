import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hatucampushub/data/app/app_providers.dart';
import 'package:hatucampushub/data/app/app_state.dart';
import 'package:hatucampushub/data/app/app_store.dart';
import 'package:hatucampushub/data/core/school_cache_database.dart';
import 'package:hatucampushub/data/core/week_date.dart';
import 'package:hatucampushub/data/core/week_timetable.dart';
import 'package:hatucampushub/data/plugins/plugin_manager.dart';
import 'package:hatucampushub/data/plugins/plugin_package.dart';

import '../../helpers/official_plugin_suites.dart';

/// 记录学术分区读取，用于证明首次恢复没有落到空套组作用域。
final class _RecordingDatabase extends SchoolCacheDatabase {
  _RecordingDatabase(super.executor);

  final academicScopes = <String>{};

  @override
  Future<({int revision, String? body})> readEntry(
    String account,
    String key, {
    String scope = '',
  }) {
    academicScopes.add(scope);
    return super.readEntry(account, key, scope: scope);
  }

  @override
  Future<int> readRevision(String account, String key, {String scope = ''}) {
    academicScopes.add(scope);
    return super.readRevision(account, key, scope: scope);
  }
}

class _DelayedInstalledPlugins extends InstalledPluginsNotifier {
  _DelayedInstalledPlugins(this._ready);

  final Future<InstalledPluginsState> _ready;

  @override
  Future<InstalledPluginsState> build() => _ready;
}

/// 可在测试中切换活动套组的插件清单。
class _SwitchableInstalledPlugins extends InstalledPluginsNotifier {
  _SwitchableInstalledPlugins(this._initial);

  final InstalledPluginsState _initial;

  @override
  Future<InstalledPluginsState> build() async => _initial;

  void replace(InstalledPluginsState next) => state = AsyncData(next);
}

/// 逐次可控的插件清单加载，用于验证首次失败与重试恢复。
class _ScriptedInstalledPlugins extends InstalledPluginsNotifier {
  final _attempts = <Completer<InstalledPluginsState>>[];

  int get attempts => _attempts.length;

  @override
  Future<InstalledPluginsState> build() {
    final attempt = Completer<InstalledPluginsState>();
    _attempts.add(attempt);
    return attempt.future;
  }

  void failCurrent(Object error) => _attempts.last.completeError(error);

  void succeedCurrent(InstalledPluginsState state) =>
      _attempts.last.complete(state);
}

/// 每个测试用独立套组 id，避免共享的套组运行时在测试之间互相等待退出。
HatuPluginSuite _suiteWithId(HatuPluginSuite source, String id) {
  final json = source.toJson()..['id'] = id;
  return HatuPluginSuite.tryParseMap(json).suite!;
}

WeekTimetable _week(String semester, WeekDate monday) => WeekTimetable(
  semesterId: semester,
  week: 1,
  currentWeek: 1,
  maxWeek: 3,
  dates: List.generate(7, monday.addDays),
  periods: const [1, 2],
  courses: const [],
  syncedAt: 1,
);

Future<String> _seedAccount(_RecordingDatabase database, String suiteId) async {
  const account = 'scope-account';
  final scoped = AppStore(database).forAcademicSuite(suiteId);
  final today = WeekDate.today();
  await scoped.setActiveAccount(account);
  await scoped.timetable.saveBatch(account, [
    _week('scope-semester', today.addDays(1 - today.dayOfWeek)),
  ]);
  await scoped.recordAttempt(account, DateTime.now().millisecondsSinceEpoch);
  return account;
}

Future<void> _pumpUntil(WidgetTester tester, bool Function() done) async {
  for (var i = 0; i < 300; i++) {
    await tester.pump(const Duration(milliseconds: 5));
    if (done()) return;
  }
}

void main() {
  testWidgets('清单就绪前不建空作用域控制器，首次恢复只发布一次就绪状态', (tester) async {
    final suite = _suiteWithId(
      loadOfficialHatuCampusSuite(),
      'edu.hatu.campus.scope.first',
    );
    final database = _RecordingDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final account = await _seedAccount(database, suite.id);
    _mockEmptySecureStorage();

    final ready = Completer<InstalledPluginsState>();
    final container = ProviderContainer(
      overrides: [
        appStoreProvider.overrideWith((_) => AppStore(database)),
        installedPluginsProvider.overrideWith(
          () => _DelayedInstalledPlugins(ready.future),
        ),
      ],
    );
    addTearDown(container.dispose);

    final states = <AppState>[];
    final subscription = container.listen(appStateProvider, (previous, next) {
      final value = next.value;
      if (value != null) states.add(value);
    }, fireImmediately: true);
    addTearDown(subscription.close);

    await tester.pump();
    expect(
      database.academicScopes,
      isNot(contains(AcademicCacheEntries.prefixFor(''))),
    );

    ready.complete(
      InstalledPluginsState(suites: [suite], activeTimetableSuiteId: suite.id),
    );
    await _pumpUntil(tester, () => states.any((state) => !state.restoring));
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 5));
    }

    // 空套组作用域从未被读取：旧实现会先用 academic:0:: 跑一次恢复再丢弃重建。
    expect(
      database.academicScopes,
      isNot(contains(AcademicCacheEntries.prefixFor(''))),
    );
    expect(
      database.academicScopes,
      contains(AcademicCacheEntries.prefixFor(suite.id)),
    );
    // 第一个就绪状态就必须是恢复后的账号；旧实现会先闪一次空账号空课表空态。
    expect(
      states.where((state) => !state.restoring && state.account.isEmpty),
      isEmpty,
    );
    final readyStates = states.where((state) => !state.restoring).toList();
    expect(readyStates, isNotEmpty);
    expect(readyStates.first.account, account);
    expect(readyStates.last.timetables, isNotEmpty);
  });

  testWidgets('活动套组切换后按新作用域重建并恢复账号', (tester) async {
    final suite = _suiteWithId(
      loadOfficialHatuCampusSuite(),
      'edu.hatu.campus.scope.switch',
    );
    final database = _RecordingDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final account = await _seedAccount(database, suite.id);
    _mockEmptySecureStorage();

    final switchable = _SwitchableInstalledPlugins(
      InstalledPluginsState(suites: [suite], activeTimetableSuiteId: suite.id),
    );
    final container = ProviderContainer(
      overrides: [
        appStoreProvider.overrideWith((_) => AppStore(database)),
        installedPluginsProvider.overrideWith(() => switchable),
      ],
    );
    addTearDown(container.dispose);
    final states = <AppState>[];
    final subscription = container.listen(appStateProvider, (previous, next) {
      final value = next.value;
      if (value != null) states.add(value);
    }, fireImmediately: true);
    addTearDown(subscription.close);

    await _pumpUntil(
      tester,
      () => states.any((state) => !state.restoring && state.account == account),
    );
    expect(states.lastWhere((state) => !state.restoring).account, account);

    // 停用活动课表套组：作用域退化为空套组，账号不可见。
    states.clear();
    switchable.replace(
      InstalledPluginsState(
        suites: [suite],
        activeTimetableSuiteId: suite.id,
        toggles: {suite.id: SuiteToggleConfig(timetableEnabled: false)},
      ),
    );
    await _pumpUntil(
      tester,
      () => states.any((state) => !state.restoring && state.account.isEmpty),
    );
    expect(states.lastWhere((state) => !state.restoring).account, isEmpty);

    // 重新启用：按套组作用域重建并恢复账号。
    states.clear();
    switchable.replace(
      InstalledPluginsState(suites: [suite], activeTimetableSuiteId: suite.id),
    );
    await _pumpUntil(
      tester,
      () => states.any((state) => !state.restoring && state.account == account),
    );
    final ready = states.lastWhere((state) => !state.restoring);
    expect(ready.account, account);
    expect(ready.timetables, isNotEmpty);
  });

  testWidgets('清单首次加载失败不会卡死，重试成功后恢复账号', (tester) async {
    final suite = _suiteWithId(
      loadOfficialHatuCampusSuite(),
      'edu.hatu.campus.scope.error',
    );
    final database = _RecordingDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final account = await _seedAccount(database, suite.id);
    _mockEmptySecureStorage();

    final scripted = _ScriptedInstalledPlugins();
    final container = ProviderContainer(
      overrides: [
        appStoreProvider.overrideWith((_) => AppStore(database)),
        installedPluginsProvider.overrideWith(() => scripted),
      ],
    );
    addTearDown(container.dispose);
    final states = <AppState>[];
    final subscription = container.listen(appStateProvider, (previous, next) {
      final value = next.value;
      if (value != null) states.add(value);
    }, fireImmediately: true);
    addTearDown(subscription.close);

    await tester.pump();
    expect(scripted.attempts, 1);
    scripted.failCurrent(StateError('plugin preference unreadable'));
    await _pumpUntil(
      tester,
      () => container.read(appControllerProvider).hasError,
    );
    expect(container.read(appControllerProvider).hasError, isTrue);

    container.invalidate(installedPluginsProvider);
    container.read(installedPluginsProvider);
    await _pumpUntil(tester, () => scripted.attempts == 2);
    expect(scripted.attempts, 2);
    scripted.succeedCurrent(
      InstalledPluginsState(suites: [suite], activeTimetableSuiteId: suite.id),
    );
    // 错误态由原有重试入口（重新创建控制器）恢复，恢复后落到正确套组作用域。
    container.invalidate(appControllerProvider);
    await _pumpUntil(
      tester,
      () => states.any((state) => !state.restoring && state.account == account),
    );
    final ready = states.lastWhere((state) => !state.restoring);
    expect(ready.account, account);
    expect(ready.timetables, isNotEmpty);
  });
}

/// 安全存储通道替身：无会话、无凭证，避免真实 Keystore。
void _mockEmptySecureStorage() {
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  Future<Object?> noSecret(MethodCall call) async => switch (call.method) {
    'hasStoredNamespace' => false,
    'commit' => true,
    'keySecurityLevel' => 'tee',
    _ => null,
  };
  messenger.setMockMethodCallHandler(
    const MethodChannel('hatucampushub/secure_storage'),
    noSecret,
  );
  messenger.setMockMethodCallHandler(
    const MethodChannel('plugins.flutter.io/secure_storage'),
    (_) async => null,
  );
  addTearDown(() {
    messenger.setMockMethodCallHandler(
      const MethodChannel('hatucampushub/secure_storage'),
      null,
    );
    messenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/secure_storage'),
      null,
    );
  });
}
