import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hatucampushub/app/app_login_flow.dart';
import 'package:hatucampushub/app/app_reminder_guide.dart';
import 'package:hatucampushub/app/ui_localizations.dart';
import 'package:hatucampushub/data/app/app_controller.dart';
import 'package:hatucampushub/data/app/app_providers.dart';
import 'package:hatucampushub/data/app/app_state.dart';
import 'package:hatucampushub/data/core/school_cache_database.dart';
import 'package:hatucampushub/data/reminder/course_reminder_scheduler.dart';
import 'package:hatucampushub/data/reminder/reminder_controller.dart';
import 'package:hatucampushub/data/reminder/reminder_identity.dart';
import 'package:hatucampushub/data/reminder/reminder_providers.dart';
import 'package:hatucampushub/data/reminder/reminder_store.dart';
import 'package:hatucampushub/data/reminder/schedule_reminder_scheduler.dart';
import 'package:hatucampushub/data/schedule/schedule_store.dart';
import 'package:hatucampushub/l10n/l10n.dart';
import 'package:prism_ui/prism_ui.dart';

import 'data/reminder/fake_reminder_platform.dart';

const _account = 'B4A-001';
final _l10n = lookupAppLocalizations(const Locale('zh'));

typedef _Env = ({
  ReminderStore store,
  FakeReminderPlatform platform,
  _FakeApp app,
});

Future<_Env> _pumpGuide(
  WidgetTester tester, {
  required AppState state,
  bool notificationsAllowed = false,
  bool failFinishGuide = false,
  Widget? body,
}) async {
  final db = SchoolCacheDatabase(NativeDatabase.memory());
  addTearDown(db.close);
  final store = ReminderStore(db);
  await store.savePermissionGuide(
    reminderAccountKey(state.account),
    ReminderPermissionGuide.pending,
  );
  final platform = FakeReminderPlatform()
    ..notificationsAllowed = notificationsAllowed;
  final app = _FakeApp(state);
  addTearDown(app.close);
  // 活动账号跟着假控制器走，换号后的引导状态才算数。
  final courses = CourseReminderScheduler(
    store: store,
    platform: platform,
    activeAccount: () async => app.state.account,
    readTimetable: (_) async => null,
  );
  final schedules = ScheduleReminderScheduler(
    store: store,
    schedules: ScheduleStore(db),
    platform: platform,
    activeAccount: () async => app.state.account,
  );
  final controller = failFinishGuide
      ? _FailingGuideController(courses, schedules)
      : ReminderController(courses, schedules);
  addTearDown(controller.dispose);

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        appControllerProvider.overrideWith((_) => app),
        reminderControllerProvider.overrideWith((_) async => controller),
        reminderPlatformProvider.overrideWithValue(platform),
      ],
      child: PrismApp(
        locale: const Locale('zh'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: const [
          AppLocalizations.delegate,
          AppUiLocalizations.delegate,
        ],
        onGenerateRoute: (route) => HomeRoute(
          settings: route,
          builder: (_) =>
              AppReminderGuide(child: body ?? const SizedBox.shrink()),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return (store: store, platform: platform, app: app);
}

const _synced = AppState(
  restoring: false,
  authenticated: true,
  account: _account,
  lastSuccessAt: 1760000000000,
);

Future<void> _tap(WidgetTester tester, String label) async {
  await tester.tap(find.text(label));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('首次同步成功后弹出通知授权说明', (tester) async {
    await _pumpGuide(tester, state: _synced);

    expect(find.text(_l10n.reminderGuideTitle), findsOneWidget);
    expect(find.text(_l10n.reminderGuideBody), findsOneWidget);
    expect(find.text(_l10n.reminderGuideNote), findsOneWidget);
    expect(find.text(_l10n.reminderGuideDecline), findsOneWidget);
    expect(find.text(_l10n.reminderGuideAllow), findsOneWidget);
  });

  testWidgets('允许课程通知触发系统授权并消费引导', (tester) async {
    final env = await _pumpGuide(tester, state: _synced);
    final key = reminderAccountKey(_account);

    await _tap(tester, _l10n.reminderGuideAllow);

    expect(env.platform.requests, 1);
    expect(
      await env.store.permissionGuide(key),
      ReminderPermissionGuide.consumed,
    );
    expect(find.text(_l10n.reminderGuideTitle), findsNothing);

    // 引导已消费，后续状态变化不再弹窗。
    await tester.pump(const Duration(seconds: 1));
    expect(find.text(_l10n.reminderGuideTitle), findsNothing);
  });

  testWidgets('暂不授权只消费引导，不申请系统授权', (tester) async {
    final env = await _pumpGuide(tester, state: _synced);

    await _tap(tester, _l10n.reminderGuideDecline);

    expect(env.platform.requests, 0);
    expect(
      await env.store.permissionGuide(reminderAccountKey(_account)),
      ReminderPermissionGuide.consumed,
    );
    expect(find.text(_l10n.reminderGuideTitle), findsNothing);
  });

  testWidgets('返回键关闭引导视同暂不授权并消费', (tester) async {
    final env = await _pumpGuide(tester, state: _synced);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    expect(find.text(_l10n.reminderGuideTitle), findsNothing);
    expect(env.platform.requests, 0);
    expect(
      await env.store.permissionGuide(reminderAccountKey(_account)),
      ReminderPermissionGuide.consumed,
    );
  });

  testWidgets('已获通知权限时直接消费引导不弹窗', (tester) async {
    final env = await _pumpGuide(
      tester,
      state: _synced,
      notificationsAllowed: true,
    );

    expect(find.text(_l10n.reminderGuideTitle), findsNothing);
    expect(
      await env.store.permissionGuide(reminderAccountKey(_account)),
      ReminderPermissionGuide.consumed,
    );
    expect(env.platform.requests, 0);
  });

  testWidgets('首次同步未完成时不弹窗', (tester) async {
    final env = await _pumpGuide(
      tester,
      state: const AppState(
        restoring: false,
        authenticated: true,
        account: _account,
      ),
    );
    expect(find.text(_l10n.reminderGuideTitle), findsNothing);
    expect(
      await env.store.permissionGuide(reminderAccountKey(_account)),
      ReminderPermissionGuide.pending,
    );
  });

  testWidgets('未登录时不弹窗', (tester) async {
    await _pumpGuide(
      tester,
      state: const AppState(restoring: false, account: _account),
    );
    expect(find.text(_l10n.reminderGuideTitle), findsNothing);
  });

  testWidgets('换账号后可以再提示一次', (tester) async {
    const other = 'B4A-002';
    final env = await _pumpGuide(tester, state: _synced);
    await env.store.savePermissionGuide(
      reminderAccountKey(other),
      ReminderPermissionGuide.pending,
    );
    await _tap(tester, _l10n.reminderGuideDecline);
    expect(find.text(_l10n.reminderGuideTitle), findsNothing);

    env.app.emit(
      const AppState(
        restoring: false,
        authenticated: true,
        account: other,
        lastSuccessAt: 1760000000000,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text(_l10n.reminderGuideTitle), findsOneWidget);
  });

  testWidgets('与登录流程同屏时不叠加第二层弹窗', (tester) async {
    final env = await _pumpGuide(
      tester,
      state: _synced,
      body: const AppLoginFlow(child: SizedBox.shrink()),
    );

    expect(find.text(_l10n.reminderGuideTitle), findsOneWidget);
    expect(find.byType(AlertDialog), findsOneWidget);
    expect(env.app.state.webLoginOpen, isFalse);
    expect(tester.takeException(), isNull);
  });

  testWidgets('登出时收起引导弹窗且不消费引导', (tester) async {
    final env = await _pumpGuide(tester, state: _synced);
    expect(find.text(_l10n.reminderGuideTitle), findsOneWidget);

    env.app.emit(const AppState(restoring: false, account: _account));
    await tester.pumpAndSettle();

    expect(find.text(_l10n.reminderGuideTitle), findsNothing);
    expect(
      await env.store.permissionGuide(reminderAccountKey(_account)),
      ReminderPermissionGuide.pending,
    );

    // 重新登录后仍会再提示。
    env.app.emit(_synced);
    await tester.pumpAndSettle();
    expect(find.text(_l10n.reminderGuideTitle), findsOneWidget);
  });

  testWidgets('消费引导抛错后仍可再次调度', (tester) async {
    final env = await _pumpGuide(tester, state: _synced, failFinishGuide: true);

    await _tap(tester, _l10n.reminderGuideDecline);
    expect(find.text(_l10n.reminderGuideTitle), findsNothing);
    expect(
      await env.store.permissionGuide(reminderAccountKey(_account)),
      ReminderPermissionGuide.pending,
    );

    final container = ProviderScope.containerOf(
      tester.element(find.byType(AppReminderGuide)),
    );
    container.invalidate(reminderPermissionGuideProvider);
    await tester.pumpAndSettle();

    expect(find.text(_l10n.reminderGuideTitle), findsOneWidget);
  });
}

class _FailingGuideController extends ReminderController {
  _FailingGuideController(super.courses, super.schedules);

  @override
  Future<void> finishPermissionGuide(String account, {required bool request}) =>
      throw StateError('fixture');
}

class _FakeApp implements AppController {
  _FakeApp(this.state);

  final _events = StreamController<AppState>.broadcast();

  @override
  AppState state;

  @override
  Stream<AppState> get changes => _events.stream;

  void emit(AppState next) {
    state = next;
    _events.add(next);
  }

  Future<void> close() => _events.close();

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
