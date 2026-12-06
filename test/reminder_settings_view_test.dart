import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hatucampushub/app/ui_localizations.dart';
import 'package:hatucampushub/data/core/school_cache_database.dart';
import 'package:hatucampushub/data/reminder/course_reminder_scheduler.dart';
import 'package:hatucampushub/data/reminder/reminder_controller.dart';
import 'package:hatucampushub/data/reminder/reminder_models.dart';
import 'package:hatucampushub/data/reminder/reminder_ports.dart';
import 'package:hatucampushub/data/reminder/reminder_providers.dart';
import 'package:hatucampushub/data/reminder/reminder_store.dart';
import 'package:hatucampushub/data/reminder/schedule_reminder_scheduler.dart';
import 'package:hatucampushub/data/schedule/schedule_store.dart';
import 'package:hatucampushub/l10n/l10n.dart';
import 'package:hatucampushub/views/settings/reminder_settings_view.dart';
import 'package:prism_ui/prism_ui.dart';

import 'data/reminder/fake_reminder_platform.dart';

const _account = 'B4A-001';
final _l10n = lookupAppLocalizations(const Locale('zh'));

typedef _Env = ({
  ReminderController controller,
  ReminderStore store,
  FakeReminderPlatform platform,
});

typedef _ControllerFactory = ReminderController Function(
  CourseReminderScheduler,
  ScheduleReminderScheduler,
);

Future<_Env> _pumpSettings(
  WidgetTester tester, {
  ReminderDiagnostics? diagnostics,
  ReminderSettings? settings,
  bool failUpdates = false,
  _ControllerFactory? controllerFactory,
  double textScale = 1,
  Size size = const Size(390, 844),
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(() {
    tester.view.resetDevicePixelRatio();
    tester.view.resetPhysicalSize();
  });

  final db = SchoolCacheDatabase(NativeDatabase.memory());
  addTearDown(db.close);
  final store = ReminderStore(db);
  if (settings != null) await store.saveSettings(settings);
  final platform = FakeReminderPlatform();
  final courses = CourseReminderScheduler(
    store: store,
    platform: platform,
    activeAccount: () async => _account,
    readTimetable: (_) async => null,
  );
  final schedules = ScheduleReminderScheduler(
    store: store,
    schedules: ScheduleStore(db),
    platform: platform,
    activeAccount: () async => _account,
  );
  final controller =
      controllerFactory?.call(courses, schedules) ??
      (failUpdates
          ? _FailingController(courses, schedules)
          : ReminderController(courses, schedules));
  addTearDown(controller.dispose);

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        reminderControllerProvider.overrideWith((_) async => controller),
        reminderPlatformProvider.overrideWithValue(platform),
        if (diagnostics != null)
          reminderDiagnosticsProvider.overrideWith((_) async => diagnostics),
      ],
      child: PrismApp(
        locale: const Locale('zh'),
        textScale: textScale,
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: const [
          AppLocalizations.delegate,
          AppUiLocalizations.delegate,
        ],
        builder: (context, child) => ViewScope(
          size: MediaQuery.sizeOf(context),
          isMobile: true,
          child: child!,
        ),
        onGenerateRoute: (route) => HomeRoute(
          settings: route,
          builder: (_) => const ReminderSettingsView(),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return (controller: controller, store: store, platform: platform);
}

Future<void> _expectLiveStatus(
  WidgetTester tester, {
  required ReminderSettings settings,
  ReminderDiagnostics? diagnostics,
  required String status,
}) async {
  await _pumpSettings(tester, settings: settings, diagnostics: diagnostics);
  await _reveal(tester, find.text(status));
  expect(find.text(status), findsOneWidget);
}

String _selectedNodes(List<int> minutes) => _l10n.reminderNodesSelectedTemplate(
  minutes
      .map(_l10n.scheduleReminderBeforeTemplate)
      .join(_l10n.reminderNodesSeparator),
);

/// 设置页较长且 ListView 延迟构建，先滚动到目标再操作。
Future<void> _reveal(WidgetTester tester, Finder finder) async {
  if (finder.evaluate().isEmpty) {
    await tester.dragUntilVisible(
      finder,
      find.byType(Scrollable).first,
      const Offset(0, -160),
    );
  }
  await Scrollable.ensureVisible(tester.element(finder.first), alignment: 0.5);
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await _reveal(tester, finder);
  await tester.tap(finder.first);
  await tester.pumpAndSettle();
}

/// 节点选择走锚定弹出菜单：先展开，再点选项；keepsOpen 项不关闭菜单。
Future<void> _openNodeMenu(WidgetTester tester) async {
  final picker = find.byKey(const ValueKey('reminder-nodes-picker'));
  await _reveal(tester, picker);
  await tester.tap(picker);
  await tester.pumpAndSettle();
}

Future<void> _closeNodeMenu(WidgetTester tester) async {
  await tester.tapAt(const Offset(8, 8));
  await tester.pumpAndSettle();
}

Future<void> _tapNodeItem(WidgetTester tester, int minutes) async {
  await tester.tap(find.text(_l10n.scheduleReminderBeforeTemplate(minutes)));
  await tester.pumpAndSettle();
}

Future<void> _openCustomDialog(WidgetTester tester) async {
  await _openNodeMenu(tester);
  await tester.tap(find.text(_l10n.reminderNodeCustomLabel));
  await tester.pumpAndSettle();
}

Future<void> _submitCustomNode(WidgetTester tester, String text) async {
  await tester.enterText(
    find.byKey(const ValueKey('reminder-custom-minute-field')),
    text,
  );
  await tester.testTextInput.receiveAction(TextInputAction.done);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('总开关关闭后节点与实时活动不可点击且配置保持', (tester) async {
    final env = await _pumpSettings(
      tester,
      settings: ReminderSettings(enabled: false),
    );
    final before = await env.store.settings();
    final picker = find.byKey(const ValueKey('reminder-nodes-picker'));
    await Scrollable.ensureVisible(tester.element(picker));
    await tester.pumpAndSettle();
    await tester.tap(picker, warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(find.text(_l10n.scheduleReminderBeforeTemplate(30)), findsNothing);
    final live = find.text(_l10n.reminderLiveUpdates);
    await Scrollable.ensureVisible(tester.element(live));
    await tester.pumpAndSettle();
    await tester.tap(live, warnIfMissed: false);
    await tester.pumpAndSettle();
    final after = await env.store.settings();
    expect(after.enabled, isFalse);
    expect(after.nodesMinutes, before.nodesMinutes);
    expect(after.liveUpdatesEnabled, before.liveUpdatesEnabled);
  });

  test('节点输入只接受 1–120 的整数分钟并限制 4 个', () {
    expect(addReminderNode(const [15], '30').nodes, const [30, 15]);
    for (final input in ['0', '121', '999', '-5', '7.5', '']) {
      expect(
        addReminderNode(const [15], input).issue,
        ReminderNodeIssue.minuteRange,
        reason: input,
      );
    }
    expect(
      addReminderNode(const [15], '15').issue,
      ReminderNodeIssue.duplicate,
    );
    expect(
      addReminderNode(const [30, 15, 10, 5], '45').issue,
      ReminderNodeIssue.limit,
    );
  });

  testWidgets('总开关整行可点并落盘，说明文案随状态变化', (tester) async {
    final env = await _pumpSettings(tester);
    expect(find.text(_l10n.reminderMasterEnabledHint), findsOneWidget);

    await _tap(tester, find.text(_l10n.reminderMasterSwitch));
    expect((await env.store.settings()).enabled, isFalse);
    expect(find.text(_l10n.reminderMasterDisabledHint), findsOneWidget);

    await _tap(tester, find.text(_l10n.reminderMasterSwitch));
    expect((await env.store.settings()).enabled, isTrue);
    expect(find.text(_l10n.reminderMasterEnabledHint), findsOneWidget);
  });

  testWidgets('快捷节点增删并同步已选摘要，至少保留一个节点', (tester) async {
    final env = await _pumpSettings(tester);
    expect(
      find.text(
        _l10n.reminderNodesSelectedTemplate(
          _l10n.scheduleReminderBeforeTemplate(15),
        ),
      ),
      findsOneWidget,
    );

    await _openNodeMenu(tester);
    await _tapNodeItem(tester, 30);
    expect((await env.store.settings()).nodesMinutes, const [30, 15]);
    expect(
      find.text(
        _l10n.reminderNodesSelectedTemplate(
          [
            _l10n.scheduleReminderBeforeTemplate(30),
            _l10n.scheduleReminderBeforeTemplate(15),
          ].join(_l10n.reminderNodesSeparator),
        ),
      ),
      findsOneWidget,
    );

    await _tapNodeItem(tester, 30);
    expect((await env.store.settings()).nodesMinutes, const [15]);

    // 仅剩一个节点时该选项被禁用，点击不改变配置也不报错。
    await _tapNodeItem(tester, 15);
    expect((await env.store.settings()).nodesMinutes, const [15]);
    expect(find.text(_l10n.reminderNodeEmpty), findsNothing);
    await _closeNodeMenu(tester);
  });

  testWidgets('自定义节点按边界校验，节点可移除，最多 4 个', (tester) async {
    final env = await _pumpSettings(tester);

    // 输入错误在弹窗内联提示，弹窗不关闭。
    await _openCustomDialog(tester);
    await _submitCustomNode(tester, '0');
    expect(find.text(_l10n.reminderNodeMinuteRange), findsOneWidget);
    await _submitCustomNode(tester, '121');
    expect(find.text(_l10n.reminderNodeMinuteRange), findsOneWidget);
    await _submitCustomNode(tester, '15');
    expect(find.text(_l10n.reminderNodeDuplicate), findsOneWidget);
    expect((await env.store.settings()).nodesMinutes, const [15]);

    // 回车提交成功后弹窗关闭，分钟值并入节点且保持选中。
    await _submitCustomNode(tester, '45');
    expect(
      find.byKey(const ValueKey('reminder-custom-minute-field')),
      findsNothing,
    );
    expect((await env.store.settings()).nodesMinutes, const [45, 15]);
    expect(
      find.text(
        _l10n.reminderNodesSelectedTemplate(
          [
            _l10n.scheduleReminderBeforeTemplate(45),
            _l10n.scheduleReminderBeforeTemplate(15),
          ].join(_l10n.reminderNodesSeparator),
        ),
      ),
      findsOneWidget,
    );

    // 自定义节点成为菜单勾选项，取消勾选即移除。
    await _openNodeMenu(tester);
    expect(find.text(_l10n.scheduleReminderBeforeTemplate(45)), findsOneWidget);
    await _tapNodeItem(tester, 45);
    expect((await env.store.settings()).nodesMinutes, const [15]);

    for (final minutes in [30, 10, 5]) {
      await _tapNodeItem(tester, minutes);
    }
    expect((await env.store.settings()).nodesMinutes, const [30, 15, 10, 5]);
    await _closeNodeMenu(tester);

    await _openCustomDialog(tester);
    await _submitCustomNode(tester, '60');
    expect(find.text(_l10n.reminderNodeLimit), findsOneWidget);
    expect((await env.store.settings()).nodesMinutes, const [30, 15, 10, 5]);
  });

  testWidgets('已达 4 个节点时未选预设项被禁用而无法突破上限', (tester) async {
    final env = await _pumpSettings(
      tester,
      settings: ReminderSettings(nodesMinutes: const [60, 45, 40, 35]),
    );

    await _openNodeMenu(tester);
    await _tapNodeItem(tester, 30);
    expect((await env.store.settings()).nodesMinutes, const [60, 45, 40, 35]);
    expect(find.text(_l10n.reminderNodeLimit), findsNothing);
    await _closeNodeMenu(tester);
  });

  testWidgets('实时活动与锁屏隐藏详情开关落盘', (tester) async {
    final env = await _pumpSettings(tester);

    await _tap(tester, find.text(_l10n.reminderLiveUpdates));
    var saved = await env.store.settings();
    expect(saved.liveUpdatesEnabled, isFalse);
    expect(saved.hideLockScreenDetails, isFalse);

    await _tap(tester, find.text(_l10n.reminderHideDetails));
    saved = await env.store.settings();
    expect(saved.liveUpdatesEnabled, isFalse);
    expect(saved.hideLockScreenDetails, isTrue);
  });

  testWidgets('未授权时申请通知，授权后改为系统通知设置入口', (tester) async {
    final env = await _pumpSettings(tester);
    env.platform.notificationsAllowed = false;
    final container = ProviderScope.containerOf(
      tester.element(find.byType(ReminderSettingsView)),
    );
    container.invalidate(reminderDiagnosticsProvider);
    await tester.pumpAndSettle();

    expect(find.text(_l10n.reminderNotificationsDenied), findsOneWidget);
    await _tap(tester, find.text(_l10n.reminderNotificationsAllow));
    expect(env.platform.requests, 1);
    expect(find.text(_l10n.reminderNotificationsAllowed), findsOneWidget);
    expect(find.text(_l10n.reminderNotificationsSettings), findsOneWidget);
    expect(find.text(_l10n.reminderNotificationsAllow), findsNothing);
  });

  testWidgets('告警行跳系统权限入口，精确提醒与实时活动各一处', (tester) async {
    final env = await _pumpSettings(tester);
    env.platform
      ..exactAlarmsAllowed = false
      ..promotionSupported = true
      ..promotionAllowed = true;
    final container = ProviderScope.containerOf(
      tester.element(find.byType(ReminderSettingsView)),
    );
    container.invalidate(reminderDiagnosticsProvider);
    await tester.pumpAndSettle();

    expect(find.text(_l10n.reminderExactAlarmDenied), findsOneWidget);
    await _tap(tester, find.text(_l10n.reminderExactAlarmSettings));
    expect(env.platform.openedPermissions, [ReminderPermission.exactAlarms]);

    expect(find.text(_l10n.reminderLiveAllowed), findsOneWidget);
    await _tap(tester, find.text(_l10n.reminderLiveSettings));
    expect(env.platform.openedPermissions, [
      ReminderPermission.exactAlarms,
      ReminderPermission.promotion,
    ]);
    expect(find.text(_l10n.reminderSystemSettingsUnavailable), findsNothing);
  });

  testWidgets('系统提升与数据问题在说明区块内按状态展示', (tester) async {
    await _pumpSettings(
      tester,
      diagnostics: const ReminderDiagnostics(
        notificationsAllowed: true,
        channelEnabled: false,
        scheduleChannelEnabled: false,
        exactAlarmsAllowed: true,
        promotionSupported: false,
        promotable: false,
        missingTimeCount: 2,
        dataIssue: ReminderDataIssue.noSnapshot,
      ),
    );

    await _reveal(tester, find.text(_l10n.reminderLiveUnsupported));
    expect(find.text(_l10n.reminderLiveSettings), findsNothing);
    expect(find.text(_l10n.reminderDataNoSnapshot), findsOneWidget);
    expect(find.text(_l10n.reminderMissingTimeTemplate(2)), findsOneWidget);
    expect(find.text(_l10n.reminderWhyBody), findsNothing);

    await _tap(tester, find.text(_l10n.reminderWhyTitle));
    await _reveal(tester, find.text(_l10n.reminderWhyBody));
    expect(find.text(_l10n.reminderChannelDisabled), findsOneWidget);
    expect(find.text(_l10n.reminderScheduleChannelDisabled), findsOneWidget);
    expect(find.text(_l10n.reminderPromotableNo), findsOneWidget);
    expect(find.text(_l10n.reminderPromotedNo), findsOneWidget);

    await _tap(tester, find.text(_l10n.reminderWhyTitle));
    expect(find.text(_l10n.reminderWhyBody), findsNothing);
    expect(find.text(_l10n.reminderChannelDisabled), findsNothing);
    expect(find.text(_l10n.reminderScheduleChannelDisabled), findsNothing);
  });

  testWidgets('保存失败时回到已保存设置并提示', (tester) async {
    final env = await _pumpSettings(tester, failUpdates: true);

    await _tap(tester, find.text(_l10n.reminderMasterSwitch));
    expect(find.text(_l10n.reminderSettingsSaveFailed), findsOneWidget);
    expect(find.text(_l10n.reminderMasterEnabledHint), findsOneWidget);
    expect((await env.store.settings()).enabled, isTrue);
  });

  testWidgets('连续切换时过期请求的失败不覆盖最新设置', (tester) async {
    final env = await _pumpSettings(
      tester,
      controllerFactory: _ScriptedController.new,
    );
    final controller = env.controller as _ScriptedController;

    await _openNodeMenu(tester);
    await _tapNodeItem(tester, 30);
    await _tapNodeItem(tester, 10);
    await _closeNodeMenu(tester);
    expect(controller.calls, hasLength(2));
    expect(find.text(_selectedNodes([30, 15, 10])), findsOneWidget);

    // 后发请求先成功，先发请求的失败晚到，都不能把界面打回旧设置。
    controller.succeed(1);
    await tester.pump();
    controller.fail(0);
    await tester.pumpAndSettle();

    expect(find.text(_l10n.reminderSettingsSaveFailed), findsNothing);
    expect(find.text(_selectedNodes([30, 15, 10])), findsOneWidget);
  });

  testWidgets('回到前台时在途写入不回退，权限诊断刷新', (tester) async {
    final env = await _pumpSettings(
      tester,
      controllerFactory: _ScriptedController.new,
    );
    final controller = env.controller as _ScriptedController;

    await _openNodeMenu(tester);
    await _tapNodeItem(tester, 30);
    await _closeNodeMenu(tester);
    env.platform.notificationsAllowed = false;
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();

    expect(find.text(_selectedNodes([30, 15])), findsOneWidget);
    await _reveal(tester, find.text(_l10n.reminderNotificationsDenied));
    expect(find.text(_l10n.reminderNotificationsDenied), findsOneWidget);

    controller.succeed(0);
    await tester.pumpAndSettle();
    await _reveal(tester, find.text(_selectedNodes([30, 15])));
    expect(find.text(_selectedNodes([30, 15])), findsOneWidget);
  });

  testWidgets('实时活动：总开关关闭时不请求提升', (tester) async {
    await _expectLiveStatus(
      tester,
      settings: ReminderSettings(enabled: false),
      status: _l10n.reminderLiveMasterOff,
    );
  });

  testWidgets('实时活动：用户关闭时状态独立于总开关', (tester) async {
    await _expectLiveStatus(
      tester,
      settings: ReminderSettings(liveUpdatesEnabled: false),
      status: _l10n.reminderLiveDisabled,
    );
  });

  testWidgets('实时活动：系统已支持但未允许', (tester) async {
    await _expectLiveStatus(
      tester,
      settings: const ReminderSettings.defaults(),
      diagnostics: const ReminderDiagnostics(
        notificationsAllowed: true,
        channelEnabled: true,
        exactAlarmsAllowed: true,
        promotionSupported: true,
      ),
      status: _l10n.reminderLiveNotAllowed,
    );
  });

  testWidgets('实时活动：已允许且 promotable 未知', (tester) async {
    await _expectLiveStatus(
      tester,
      settings: const ReminderSettings.defaults(),
      diagnostics: const ReminderDiagnostics(
        notificationsAllowed: true,
        channelEnabled: true,
        exactAlarmsAllowed: true,
        promotionSupported: true,
        promotionAllowed: true,
      ),
      status: _l10n.reminderLiveAllowed,
    );
    await _reveal(tester, find.text(_l10n.reminderWhyTitle));
    await _tap(tester, find.text(_l10n.reminderWhyTitle));
    await _reveal(tester, find.text(_l10n.reminderPromotableUnknown));
    expect(find.text(_l10n.reminderPromotableUnknown), findsOneWidget);
  });

  testWidgets('大字号窄屏下权限操作按钮不溢出', (tester) async {
    await _pumpSettings(
      tester,
      size: const Size(320, 640),
      textScale: 1.5,
      diagnostics: const ReminderDiagnostics(
        notificationsAllowed: false,
        channelEnabled: true,
        exactAlarmsAllowed: false,
        promotionSupported: true,
        promotionAllowed: true,
      ),
    );

    for (final action in [
      _l10n.reminderNotificationsAllow,
      _l10n.reminderExactAlarmSettings,
      _l10n.reminderLiveSettings,
    ]) {
      await _reveal(tester, find.text(action));
      final rect = tester.getRect(find.text(action));
      expect(rect.width, greaterThan(0));
      expect(rect.right, lessThanOrEqualTo(320));
    }
    // 按钮落在状态说明下方，不再挤在尾槽里。
    final status = tester.getRect(find.text(_l10n.reminderNotificationsDenied));
    final button = tester.getRect(find.text(_l10n.reminderNotificationsAllow));
    expect(button.top, greaterThan(status.bottom));
    expect(tester.takeException(), isNull);
  });

  testWidgets('为什么没收到提醒是低权重文字入口而非卡片行', (tester) async {
    await _pumpSettings(
      tester,
      diagnostics: const ReminderDiagnostics(
        notificationsAllowed: true,
        channelEnabled: true,
        exactAlarmsAllowed: true,
        promotionSupported: true,
        promotionAllowed: true,
      ),
    );

    final toggle = find.byKey(const ValueKey('reminder-help-toggle'));
    await _reveal(tester, toggle);
    // 不再是分组卡片里的列表行，只是底部文字入口。
    expect(
      find.ancestor(
        of: find.text(_l10n.reminderWhyTitle),
        matching: find.byType(DecorationListItem),
      ),
      findsNothing,
    );
    expect(find.text(_l10n.reminderWhyBody), findsNothing);

    await tester.tap(toggle);
    await tester.pumpAndSettle();
    await _reveal(tester, find.text(_l10n.reminderWhyBody));
    expect(find.text(_l10n.reminderWhyBody), findsOneWidget);
    expect(find.text(_l10n.reminderChannelEnabled), findsWidgets);
  });

  testWidgets('总开关卡整合标题、状态说明与开关', (tester) async {
    await _pumpSettings(tester);
    final card = find.byKey(const ValueKey('reminder-master-card'));
    expect(card, findsOneWidget);
    expect(
      find.descendant(
        of: card,
        matching: find.text(_l10n.reminderMasterSwitch),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: card,
        matching: find.text(_l10n.reminderMasterEnabledHint),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(of: card, matching: find.byType(Switch)),
      findsOneWidget,
    );
  });

  testWidgets('提醒节点选择器收起为摘要行，展开为锚定多选菜单', (tester) async {
    await _pumpSettings(tester);
    final selector = find.byKey(const ValueKey('reminder-nodes-selector'));
    expect(selector, findsOneWidget);
    // 收起态：行内即已选摘要，页面上不再有独立的 chips 网格与输入框。
    expect(
      find.descendant(
        of: selector,
        matching: find.text(
          _l10n.reminderNodesSelectedTemplate(
            _l10n.scheduleReminderBeforeTemplate(15),
          ),
        ),
      ),
      findsOneWidget,
    );
    expect(find.byType(TextField), findsNothing);
    expect(find.byKey(const ValueKey('reminder-nodes-card')), findsNothing);
    expect(find.text(_l10n.scheduleReminderBeforeTemplate(30)), findsNothing);

    // 展开态：预设节点与自定义入口都在锚定菜单里。
    await _openNodeMenu(tester);
    for (final minutes in reminderQuickNodes) {
      expect(
        find.text(_l10n.scheduleReminderBeforeTemplate(minutes)),
        findsOneWidget,
        reason: '$minutes',
      );
    }
    expect(find.text(_l10n.reminderNodeCustomLabel), findsOneWidget);

    // 自定义入口打开输入弹窗，回车提交后该分钟值成为菜单选项。
    await tester.tap(find.text(_l10n.reminderNodeCustomLabel));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('reminder-custom-minute-field')),
      findsOneWidget,
    );
    await _submitCustomNode(tester, '45');
    await _openNodeMenu(tester);
    expect(find.text(_l10n.scheduleReminderBeforeTemplate(45)), findsOneWidget);
    await _closeNodeMenu(tester);
  });

  testWidgets('分组顺序：总开关在上，帮助入口在权限区块之后', (tester) async {
    await _pumpSettings(
      tester,
      diagnostics: const ReminderDiagnostics(
        notificationsAllowed: true,
        channelEnabled: true,
        exactAlarmsAllowed: true,
        promotionSupported: true,
        promotionAllowed: true,
      ),
    );

    final master = tester.getRect(
      find.byKey(const ValueKey('reminder-master-card')),
    );
    final nodesTitle = tester.getRect(
      find.text(_l10n.reminderNodesTitle).first,
    );
    expect(master.bottom, lessThanOrEqualTo(nodesTitle.top + 1));

    final toggle = find.byKey(const ValueKey('reminder-help-toggle'));
    await _reveal(tester, toggle);
    final help = tester.getRect(toggle);
    final liveStatus = find.text(_l10n.reminderLiveLabel);
    if (liveStatus.evaluate().isNotEmpty) {
      expect(tester.getRect(liveStatus.first).top, lessThan(help.top));
    }
    // 帮助入口不再是分组卡片：它上方不存在包裹它的 Card。
    expect(
      find.ancestor(of: toggle, matching: find.byType(Card)),
      findsNothing,
    );
  });

  testWidgets('正常宽度下权限入口是垂直居中的 trailing action', (tester) async {
    await _pumpSettings(
      tester,
      diagnostics: const ReminderDiagnostics(
        notificationsAllowed: false,
        channelEnabled: true,
        exactAlarmsAllowed: false,
        promotionSupported: true,
        promotionAllowed: true,
      ),
    );

    await _reveal(tester, find.text(_l10n.reminderNotificationsAllow));
    final row = find.ancestor(
      of: find.text(_l10n.reminderNotificationsLabel),
      matching: find.byType(DecorationListItem),
    );
    final rowRect = tester.getRect(row.first);
    final button = tester.getRect(find.text(_l10n.reminderNotificationsAllow));
    final status = tester.getRect(find.text(_l10n.reminderNotificationsDenied));

    // trailing：按钮与状态文本纵向重叠而非落在下方，垂直居中于整行。
    expect(button.top, lessThan(status.bottom));
    expect(button.center.dy, closeTo(rowRect.center.dy, 12));
    // 靠行右侧收边，且与左侧文本保持间距不重叠。
    expect(rowRect.right - button.right, lessThan(40));
    expect(button.left, greaterThan(status.right));
    // 精确提醒与实时活动两行同样是 trailing 布局。
    for (final action in [
      _l10n.reminderExactAlarmSettings,
      _l10n.reminderLiveSettings,
    ]) {
      await _reveal(tester, find.text(action));
      final rect = tester.getRect(find.text(action));
      expect(rect.right, greaterThan(320 - 1), reason: action);
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('大字号下权限入口降级为行内堆叠但动作可用', (tester) async {
    final env = await _pumpSettings(
      tester,
      textScale: 1.5,
      diagnostics: const ReminderDiagnostics(
        notificationsAllowed: false,
        channelEnabled: true,
        exactAlarmsAllowed: false,
        promotionSupported: true,
        promotionAllowed: true,
      ),
    );
    env.platform.notificationsAllowed = false;
    final container = ProviderScope.containerOf(
      tester.element(find.byType(ReminderSettingsView)),
    );
    container.invalidate(reminderDiagnosticsProvider);
    await tester.pumpAndSettle();

    // 390dp 宽度本身不窄，纯大字号触发降级：按钮落到状态说明下方。
    await _reveal(tester, find.text(_l10n.reminderNotificationsAllow));
    final status = tester.getRect(find.text(_l10n.reminderNotificationsDenied));
    final button = tester.getRect(find.text(_l10n.reminderNotificationsAllow));
    expect(button.top, greaterThan(status.bottom - 1));
    expect(button.right, lessThanOrEqualTo(390));

    await tester.tap(find.text(_l10n.reminderNotificationsAllow));
    await tester.pumpAndSettle();
    expect(env.platform.requests, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('提醒展示分组标题存在并集中两个系统开关', (tester) async {
    await _pumpSettings(tester);
    await _reveal(tester, find.text(_l10n.reminderDisplaySectionTitle));
    expect(find.text(_l10n.reminderDisplaySectionTitle), findsOneWidget);
    final titleRect = tester.getRect(
      find.text(_l10n.reminderDisplaySectionTitle),
    );
    final liveRect = tester.getRect(find.text(_l10n.reminderLiveUpdates));
    expect(liveRect.top, greaterThan(titleRect.bottom - 1));
  });
  testWidgets('失效诊断用 warning 强调色与加粗字重，正常状态保持克制', (tester) async {
    await _pumpSettings(
      tester,
      diagnostics: const ReminderDiagnostics(
        notificationsAllowed: true,
        channelEnabled: false,
        scheduleChannelEnabled: true,
        exactAlarmsAllowed: true,
        promotionSupported: false,
        promotable: false,
        missingTimeCount: 2,
        dataIssue: ReminderDataIssue.noSnapshot,
      ),
    );

    // 权限区内：课表数据缺失与实时活动受限为 warning 强调。
    await _reveal(tester, find.text(_l10n.reminderDataNoSnapshot));
    final dataText = tester.firstWidget<Text>(
      find.text(_l10n.reminderDataNoSnapshot),
    );
    final liveText = tester.firstWidget<Text>(
      find.text(_l10n.reminderLiveUnsupported),
    );
    final normalStatus = tester.firstWidget<Text>(
      find.text(_l10n.reminderNotificationsAllowed),
    );
    expect(dataText.style?.color, isNot(normalStatus.style?.color));
    expect(liveText.style?.color, isNot(normalStatus.style?.color));
    expect(
      dataText.style?.fontWeight,
      isNot(equals(normalStatus.style?.fontWeight)),
    );

    // 展开的诊断里：通道关闭与不可提升强调，未提升保持克制。
    await _tap(tester, find.text(_l10n.reminderWhyTitle));
    await _reveal(tester, find.text(_l10n.reminderChannelDisabled));
    final channelText = tester.firstWidget<Text>(
      find.text(_l10n.reminderChannelDisabled),
    );
    final enabledText = tester.firstWidget<Text>(
      find.text(_l10n.reminderScheduleChannelEnabled),
    );
    final promotedText = tester.firstWidget<Text>(
      find.text(_l10n.reminderPromotedNo),
    );
    expect(channelText.style?.color, isNot(enabledText.style?.color));
    expect(
      channelText.style?.fontWeight,
      isNot(equals(enabledText.style?.fontWeight)),
    );
    expect(promotedText.style?.color, enabledText.style?.color);
    expect(promotedText.style?.fontWeight, enabledText.style?.fontWeight);
  });
}

class _FailingController extends ReminderController {
  _FailingController(super.courses, super.schedules);

  @override
  Future<void> updateSettings(ReminderSettings settings) async =>
      throw StateError('fixture');
}

/// 写入由测试手动完成，用来构造失败晚于成功、在途写等时序。
class _ScriptedController extends ReminderController {
  _ScriptedController(super.courses, super.schedules);

  final calls = <ReminderSettings>[];
  final _pending = <Completer<void>>[];

  @override
  Future<void> updateSettings(ReminderSettings settings) {
    calls.add(settings);
    final completer = Completer<void>();
    _pending.add(completer);
    return completer.future;
  }

  void succeed(int index) => _pending[index].complete();

  void fail(int index) => _pending[index].completeError(StateError('fixture'));
}
