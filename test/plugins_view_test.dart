import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hatucampushub/app/appearance_preferences.dart';
import 'package:hatucampushub/app/ui_localizations.dart';
import 'package:hatucampushub/data/app/app_controller.dart';
import 'package:hatucampushub/data/app/app_providers.dart';
import 'package:hatucampushub/data/app/app_state.dart';
import 'package:hatucampushub/data/app/app_store.dart';
import 'package:hatucampushub/data/chaoxing/chaoxing_controller.dart';
import 'package:hatucampushub/data/chaoxing/chaoxing_parser.dart';
import 'package:hatucampushub/data/core/native_bridge.dart';
import 'package:hatucampushub/data/homework/homework_providers.dart';
import 'package:hatucampushub/data/homework/homework_registry.dart';
import 'package:hatucampushub/data/homework/homework_vault_store.dart';
import 'package:hatucampushub/data/ityxb/ityxb_controller.dart';
import 'package:hatucampushub/data/plugins/plugin_manager.dart';
import 'package:hatucampushub/data/plugins/plugin_package.dart';
import 'package:hatucampushub/data/plugins/runtime/plugin_timetable_store.dart';
import 'package:hatucampushub/data/reminder/reminder_providers.dart';
import 'package:hatucampushub/data/schedule/schedule_controller.dart';
import 'package:hatucampushub/data/schedule/schedule_models.dart';
import 'package:hatucampushub/data/schedule/schedule_provider.dart';
import 'package:hatucampushub/data/schedule/schedule_store.dart';
import 'package:hatucampushub/data/security/password_protection.dart';
import 'package:hatucampushub/data/security/secure_secret_store.dart';
import 'package:hatucampushub/data/timetable/timetable_preferences.dart';
import 'package:hatucampushub/l10n/l10n.dart';
import 'package:hatucampushub/ui/shell/destination.dart';
import 'package:hatucampushub/ui/shell/home_page.dart';
import 'package:hatucampushub/ui/shell/navigation_state.dart';
import 'package:hatucampushub/views/homework/homework_view.dart';
import 'package:hatucampushub/views/settings/plugin_suite_sheets.dart';
import 'package:hatucampushub/views/settings/plugins_view.dart';
import 'package:hatucampushub/views/settings/settings_view.dart';
import 'package:prism_ui/prism_ui.dart';

import 'helpers/official_plugin_suites.dart';

class _MemoryStore implements AppStore {
  final values = <String, String>{};

  @override
  Future<String?> readDevicePreference(String key) async => values[key];

  @override
  Future<void> writeDevicePreference(String key, String value) async {
    values[key] = value;
  }

  @override
  Future<void> deleteDevicePreference(String key) async {
    values.remove(key);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _MemorySecretStorage implements SecretStorage {
  final values = <SecretPurpose, String>{};

  @override
  Future<String?> read(SecretPurpose purpose) async => values[purpose];

  @override
  Future<void> write(SecretPurpose purpose, String value) async {
    values[purpose] = value;
  }

  @override
  Future<void> delete(SecretPurpose purpose) async {
    values.remove(purpose);
  }
}

class _MemoryScheduleStore implements ScheduleStore {
  @override
  Future<ScheduleSnapshot> read(ScheduleOwner owner) async =>
      (revision: 0, data: ScheduleData());

  @override
  Future<int> guestContentCount() async => 0;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _DefaultAppearance extends AppearancePreference {
  @override
  Future<AppearanceSettings> build() async => const AppearanceSettings();
}

class _DefaultTimetableView extends TimetableViewPreference {
  @override
  Future<TimetableView> build() async => TimetableView.weekGrid;
}

class _FakeAppController implements AppController {
  @override
  AppState state = const AppState(
    restoring: false,
    authenticated: true,
    account: '20260001',
  );

  @override
  Stream<AppState> get changes => const Stream<AppState>.empty();

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _SilentChaoxingController extends ChaoxingController {
  _SilentChaoxingController()
    : super(
        storage: _MemorySecretStorage(),
        clock: () => DateTime.utc(2026, 4, 20, 4, 0),
      );

  @override
  Future<void> refresh({String? replacement}) async {}

  void seed(List<HomeworkCourse> value) {
    courses = value;
    needLogin = false;
    loaded = true;
    notifyListeners();
  }
}

class _SilentItyxbController extends ItyxbController {
  _SilentItyxbController()
    : super(
        storage: _MemorySecretStorage(),
        clock: () => DateTime.utc(2026, 4, 20, 4, 0),
      );

  @override
  Future<void> refresh({String? replacement}) async {}
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _drainToast(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 4));
  await _settle(tester);
}

Future<ProviderContainer> _pumpPage(
  WidgetTester tester,
  Widget home, {
  required _MemoryStore store,
  ChaoxingController? chaoxing,
  ItyxbController? ityxb,
}) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  final cx = chaoxing ?? _SilentChaoxingController();
  final yx = ityxb ?? _SilentItyxbController();
  final appController = _FakeAppController();
  final vault = HomeworkVaultStore(storage: _MemorySecretStorage());
  final schedule = ScheduleController(
    ScheduleOwner.fromAccount(appController.state.account),
    _MemoryScheduleStore(),
    (_, _) async => (tasks: const <ScheduleTask>[], raw: ''),
    current: () => true,
  );
  await schedule.load();
  addTearDown(schedule.dispose);

  addTearDown(() async {
    await tester.pumpWidget(const SizedBox.shrink());
  });

  final container = ProviderContainer(
    overrides: [
      appStoreProvider.overrideWith((_) async => store),
      academicStoreProvider.overrideWith((_) => store),
      appControllerProvider.overrideWith((_) => appController),
      appearancePreferenceProvider.overrideWith(_DefaultAppearance.new),
      timetableViewPreferenceProvider.overrideWith(_DefaultTimetableView.new),
      scheduleControllerProvider.overrideWith((_) async => schedule),
      scheduleAiConfiguredProvider.overrideWith((_) async => false),
      chaoxingControllerProvider.overrideWith((_) => cx),
      ityxbControllerProvider.overrideWith((_) => yx),
      homeworkVaultStoreProvider.overrideWith((_) => vault),
      homeworkClockProvider.overrideWithValue(
        () => DateTime.utc(2026, 4, 20, 4, 0),
      ),
      reminderPermissionGuideProvider.overrideWith((_) async => false),
    ],
  );
  addTearDown(container.dispose);

  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: PrismApp(
        locale: const Locale('zh'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: const [
          AppLocalizations.delegate,
          AppUiLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
        ],
        builder: (context, child) {
          final size = MediaQuery.sizeOf(context);
          return ViewScope(
            size: size,
            isMobile: size.width < 600,
            child: child!,
          );
        },
        home: home,
      ),
    ),
  );
  await _settle(tester);
  return container;
}

Future<void> _openPasteImportFlow(WidgetTester tester, String rawJson) async {
  final importAction = find.byWidgetPredicate(
    (widget) => widget is AppBarActionButton && widget.data.tooltip == '导入插件',
  );
  expect(importAction, findsOneWidget);
  await tester.tap(importAction);
  await _settle(tester);

  expect(find.text('粘贴插件 JSON 导入'), findsOneWidget);
  await tester.tap(find.text('粘贴插件 JSON 导入'));
  await _settle(tester);

  await tester.enterText(find.byType(TextField), rawJson);
  await _settle(tester);

  await Scrollable.ensureVisible(
    find.text('解析并继续').evaluate().first,
    alignment: 0.5,
  );
  await _settle(tester);

  await tester.tap(find.text('解析并继续'));
  await _settle(tester);
}

Future<void> _scrollToAndTap(
  WidgetTester tester, {
  required Finder scrollable,
  required Finder target,
}) async {
  await tester.scrollUntilVisible(target, 240, scrollable: scrollable);
  await Scrollable.ensureVisible(target.evaluate().first, alignment: 0.5);
  await _settle(tester);
  await tester.tap(target);
  await _settle(tester);
}

Finder _switchInSheet(String semanticLabel) => find.descendant(
  of: find.byType(PluginSuiteDetailSheet),
  matching: find.byWidgetPredicate(
    (w) => w is Switch && w.semanticLabel == semanticLabel,
  ),
);

Future<void> _confirmChange(WidgetTester tester) async {
  await tester.tap(
    find.descendant(of: find.byType(AlertDialog), matching: find.text('确定')),
  );
  await _settle(tester);
}

void main() {
  for (final (width, scale) in [
    (320.0, 1.0),
    (360.0, 1.5),
    (1080 / 2.625, 1.0),
  ]) {
    testWidgets('导入技术词在 $width 宽度与 $scale 字号下保持单行完整', (tester) async {
      await _pumpPage(tester, const PluginsView(), store: _MemoryStore());
      tester.view.devicePixelRatio = 2.625;
      tester.view.physicalSize = Size(width * 2.625, 2400);
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await _settle(tester);
      await tester.tap(
        find.byWidgetPredicate(
          (widget) =>
              widget is AppBarActionButton && widget.data.tooltip == '导入插件',
        ),
      );
      await _settle(tester);
      for (final token in [
        '.hatuplugin.json',
        '.hatuplugin',
        '.json',
        'https',
        'schemaVersion: 2',
      ]) {
        final finder = find.text(token);
        expect(finder, findsOneWidget);
        final paragraph = tester.renderObject<RenderParagraph>(finder);
        final boxes = paragraph.getBoxesForSelection(
          TextSelection(baseOffset: 0, extentOffset: token.length),
        );
        expect(boxes, hasLength(1), reason: token);
        expect(paragraph.didExceedMaxLines, isFalse, reason: token);
        final bounds = tester.getRect(finder);
        final line = tester.getRect(
          find.ancestor(of: finder, matching: find.byType(RichText)).first,
        );
        expect(
          bounds.left,
          greaterThanOrEqualTo(line.left - 0.01),
          reason: token,
        );
        expect(
          bounds.right,
          lessThanOrEqualTo(line.right + 0.01),
          reason: token,
        );
      }
      final l10n = lookupAppLocalizations(const Locale('zh'));
      for (final original in [
        l10n.pluginsImportFromFileSubtitle,
        l10n.pluginsImportFromUrlSubtitle,
        l10n.pluginsImportPasteSubtitle,
        l10n.pluginsImportRepoSubtitle,
      ]) {
        expect(
          find.byWidgetPredicate(
            (widget) =>
                widget is Semantics && widget.properties.label == original,
          ),
          findsOneWidget,
        );
      }
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('详情正文视口避开固定头部，节点间空隙不触发相邻开关', (tester) async {
    final store = _MemoryStore();
    final suite = loadOfficialHatuCampusSuite();
    store.values[installedPluginsPreferenceKey] = InstalledPluginsState(
      suites: [suite],
      activeTimetableSuiteId: suite.id,
    ).toStored();
    await _pumpPage(tester, const PluginsView(), store: store);
    await tester.tap(
      find.text(
        lookupAppLocalizations(const Locale('zh')).pluginsActionDetails,
      ),
    );
    await _settle(tester);

    final sheet = find.byType(PluginSuiteDetailSheet);
    final list = find.byKey(const ValueKey('plugin-detail-list'));
    final toolbar = find.descendant(
      of: sheet,
      matching: find.byType(SheetToolBar),
    );
    var viewport = tester.getRect(list);
    expect(viewport.top, greaterThanOrEqualTo(tester.getRect(toolbar).bottom));
    final scrollable = find
        .descendant(of: list, matching: find.byType(Scrollable))
        .first;
    final hosts = suite.effectiveAllowedHosts.toList();
    await tester.scrollUntilVisible(
      find.text(hosts.first),
      240,
      scrollable: scrollable,
    );
    await _settle(tester);
    for (var index = 1; index < hosts.length; index++) {
      final previous = tester.getRect(find.text(hosts[index - 1]));
      final current = tester.getRect(find.text(hosts[index]));
      final scale =
          current.height / tester.getSize(find.text(hosts[index])).height;
      expect(current.left, previous.left);
      expect(
        current.top - previous.bottom,
        closeTo(infoSectionContentGap * scale, 0.01),
      );
    }
    final grades = _switchInSheet('成绩查询');
    await tester.scrollUntilVisible(grades, 240, scrollable: scrollable);
    await Scrollable.ensureVisible(tester.element(grades), alignment: 0.5);
    await _settle(tester);
    viewport = tester.getRect(list);
    expect(viewport.top, greaterThanOrEqualTo(tester.getRect(toolbar).bottom));
    final plan = _switchInSheet('执行计划');
    final gradeBounds = tester.getRect(grades);
    final planBounds = tester.getRect(plan);
    expect(gradeBounds.center.dy, greaterThan(viewport.top));
    expect(
      planBounds.center.dy - gradeBounds.center.dy,
      greaterThanOrEqualTo(48),
    );
    final before = store.values[installedPluginsPreferenceKey];
    await tester.tapAt(
      Offset(
        gradeBounds.center.dx,
        (gradeBounds.center.dy + planBounds.center.dy) / 2,
      ),
    );
    await _settle(tester);
    expect(store.values[installedPluginsPreferenceKey], before);
    await tester.drag(list, const Offset(0, -200));
    await _settle(tester);
    expect(
      tester.getRect(list).top,
      greaterThanOrEqualTo(tester.getRect(toolbar).bottom),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('安装新教务一次确认切换和受影响的 Hook，取消保留原状态', (tester) async {
    final store = _MemoryStore();
    final school = loadOfficialHatuCampusSuite();
    final hook = HatuPluginSuite.fromMap({
      ...loadHatuExportSuite().toJson(),
      'id': 'test.school_hook',
      'name': '成绩按钮外观',
      'contributes': {
        'hooks': [
          {
            'target': featureNodeHookTarget(school.id, 'hatu.grades'),
            'appearance': {'label': '查询成绩', 'iconName': 'calendar'},
          },
        ],
      },
    });
    final before = InstalledPluginsState(
      suites: [school, hook],
      toggles: {hook.id: SuiteToggleConfig(enabled: true)},
      activeTimetableSuiteId: school.id,
    );
    store.values[installedPluginsPreferenceKey] = before.toStored();
    final container = await _pumpPage(
      tester,
      const PluginsView(),
      store: store,
    );
    final demo = loadOfficialAiScheduleDemoSuite();
    for (final action in ['取消', '安装']) {
      await _openPasteImportFlow(tester, jsonEncode(demo.toJson()));
      final dialog = find.byType(AlertDialog);
      expect(dialog, findsOneWidget);
      expect(
        find.descendant(of: dialog, matching: find.text(hook.name)),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: dialog,
          matching: find.textContaining('从「${school.name}」切换为「${demo.name}」'),
        ),
        findsOneWidget,
      );
      await tester.tap(
        find.descendant(of: dialog, matching: find.text(action)),
      );
      await _settle(tester);
      if (action == '取消') {
        expect(store.values[installedPluginsPreferenceKey], before.toStored());
        expect(container.read(installedPluginsProvider).requireValue, before);
      }
    }
    final after = container.read(installedPluginsProvider).requireValue;
    expect(after.activeTimetableSuiteId, demo.id);
    expect(after.isSuiteEnabled(hook.id), isFalse);
    await _drainToast(tester);
  });

  testWidgets('零内置默认空宿主：空白 AppStore 进入插件中心默认无插件，支持四分段标签切换', (tester) async {
    final store = _MemoryStore();
    await _pumpPage(tester, const SettingsView(), store: store);

    expect(find.text('插件'), findsOneWidget);
    await tester.tap(find.text('插件'));
    await _settle(tester);

    expect(find.byType(PluginsView), findsOneWidget);
    expect(find.text('全部'), findsOneWidget);
    expect(find.text('教务'), findsOneWidget);
    expect(find.text('功能'), findsOneWidget);
    expect(find.text('作业'), findsOneWidget);

    // 空白容器下无任何内置套组、无旧教务硬编码与规划中占位文案。
    expect(find.text('这里还空空的'), findsOneWidget);
    expect(find.text('导入插件'), findsOneWidget);
    expect(find.text('学习通'), findsNothing);
    expect(find.text('传智'), findsNothing);
    expect(find.text('湖南应用技术学院（强智教务）'), findsNothing);
    expect(find.textContaining('规划中'), findsNothing);
    expect(find.textContaining('多校扩展引擎'), findsNothing);

    // 切换四分段标签。
    for (final tabLabel in const ['教务', '功能', '作业', '全部']) {
      await tester.tap(find.text(tabLabel));
      await _settle(tester);
      expect(find.text('这里还空空的'), findsOneWidget);
    }
  });

  testWidgets('粘贴插件 JSON → 安全确认弹窗校验贡献/域名/权限 → 安装持久化，并支持四分段按插件类别筛选', (
    tester,
  ) async {
    final store = _MemoryStore();
    final rawJson = File('plugins/湖应教务.hatuplugin.json').readAsStringSync();
    final container = await _pumpPage(
      tester,
      const PluginsView(),
      store: store,
    );

    await _openPasteImportFlow(tester, rawJson);

    // 校验安装确认 AlertDialog 展示完整元信息、贡献明细、allowedHosts 与声明权限。
    expect(find.text('要安装这个插件吗？'), findsOneWidget);
    expect(find.text('湖应教务'), findsOneWidget);
    expect(find.text('edu.hatu.campus.suite'), findsOneWidget);
    expect(find.text('湖应通官方'), findsOneWidget);
    expect(find.text('v1.2.0'), findsOneWidget);
    expect(find.text('装好后，它能做这些事'), findsOneWidget);
    expect(find.text('课表和教务：湖南应用技术学院'), findsOneWidget);
    expect(find.text('课表顶栏通知铃铛：站内通知'), findsOneWidget);
    expect(find.textContaining('功能页节点：22 个'), findsOneWidget);
    expect(find.textContaining('拓展入口：'), findsNothing);
    expect(find.textContaining('将成为主教务'), findsOneWidget);
    expect(find.text('允许访问域名'), findsOneWidget);
    expect(find.text('mjwxt.hatu.edu.cn'), findsOneWidget);
    expect(find.text('mfindhatu.libsp.cn'), findsOneWidget);
    expect(find.text('zhxg.hatu.edu.cn'), findsOneWidget);
    expect(find.text('声明权限'), findsOneWidget);
    expect(find.text('联网访问 *.hatu.edu.cn'), findsOneWidget);
    expect(find.text('查看和整理你的课表'), findsOneWidget);

    await tester.tap(
      find.descendant(of: find.byType(AlertDialog), matching: find.text('安装')),
    );
    await _settle(tester);

    expect(find.text('已安装插件「湖应教务」'), findsOneWidget);
    expect(find.text('湖应教务'), findsOneWidget);
    expect(
      container
          .read(installedPluginsProvider)
          .requireValue
          .activeTimetableSuiteId,
      'edu.hatu.campus.suite',
    );
    expect(find.text('主教务'), findsOneWidget);

    final restored = InstalledPluginsState.fromStored(
      store.values[installedPluginsPreferenceKey],
    );
    expect(restored.suites.map((s) => s.id), ['edu.hatu.campus.suite']);
    expect(restored.activeTimetableSuiteId, 'edu.hatu.campus.suite');
    expect(
      container.read(installedPluginsProvider).value!.activeTimetableSuiteId,
      'edu.hatu.campus.suite',
    );

    // 教务套组仅在所属分类和全部列表中可见。
    await tester.tap(find.text('教务'));
    await _settle(tester);
    expect(find.text('湖应教务'), findsOneWidget);

    await tester.tap(find.text('功能'));
    await _settle(tester);
    expect(find.text('湖应教务'), findsNothing);
    expect(find.text('这个分类还空着'), findsOneWidget);

    await tester.tap(find.text('作业'));
    await _settle(tester);
    expect(find.text('这个分类还空着'), findsOneWidget);

    await _drainToast(tester);
  });

  testWidgets('PluginSuiteDetailSheet 切换全量细粒度开关并落盘，且拦截 number 非法输入', (
    tester,
  ) async {
    final store = _MemoryStore();
    final academic = loadOfficialHatuCampusSuite();
    store.values[installedPluginsPreferenceKey] = InstalledPluginsState(
      suites: [
        academic,
        loadOfficialHomeworkSuite(),
        loadOfficialHomeworkToolsSuite(),
      ],
      activeTimetableSuiteId: academic.id,
    ).toStored();

    final container = await _pumpPage(
      tester,
      const PluginsView(),
      store: store,
    );

    // 打开校园全功能套组详情页：测试课表、通知铃、功能节点、扩展及总开关。
    await tester.tap(find.text('管理功能和设置').first);
    await _settle(tester);
    expect(find.byType(PluginSuiteDetailSheet), findsOneWidget);

    final detailScrollable = find
        .descendant(
          of: find.byType(PluginSuiteDetailSheet),
          matching: find.byType(Scrollable),
        )
        .first;

    // 1) 课表开关
    await _scrollToAndTap(
      tester,
      scrollable: detailScrollable,
      target: _switchInSheet('启用课表与教务接入'),
    );
    await _confirmChange(tester);
    expect(
      InstalledPluginsState.fromStored(
        store.values[installedPluginsPreferenceKey],
      ).toggleFor('edu.hatu.campus.suite').timetableEnabled,
      isFalse,
    );

    // 2) 通知铃铛开关
    await _scrollToAndTap(
      tester,
      scrollable: detailScrollable,
      target: _switchInSheet('课表顶栏显示站内通知铃铛'),
    );
    expect(
      InstalledPluginsState.fromStored(
        store.values[installedPluginsPreferenceKey],
      ).toggleFor('edu.hatu.campus.suite').noticeBellEnabled,
      isFalse,
    );

    // 3) 功能节点开关
    await _scrollToAndTap(
      tester,
      scrollable: detailScrollable,
      target: _switchInSheet('成绩查询'),
    );
    await _confirmChange(tester);
    expect(
      InstalledPluginsState.fromStored(
        store.values[installedPluginsPreferenceKey],
      ).toggleFor('edu.hatu.campus.suite').disabledFeatureNodeIds,
      contains('hatu.grades'),
    );

    expect(_switchInSheet('导出课表 ICS'), findsNothing);

    // 5) 回到顶部切换套组总开关
    await tester.scrollUntilVisible(
      _switchInSheet('湖应教务'),
      -240,
      scrollable: detailScrollable,
    );
    await Scrollable.ensureVisible(
      _switchInSheet('湖应教务').evaluate().first,
      alignment: 0.5,
    );
    await _settle(tester);
    await tester.tap(_switchInSheet('湖应教务'));
    await _settle(tester);
    await _confirmChange(tester);
    expect(
      InstalledPluginsState.fromStored(
        store.values[installedPluginsPreferenceKey],
      ).isSuiteEnabled('edu.hatu.campus.suite'),
      isFalse,
    );

    await tester.tap(find.byTooltip('关闭'));
    await _settle(tester);
    expect(find.byType(PluginSuiteDetailSheet), findsNothing);

    // 打开学习通套组详情，验证独立作业源开关。
    await tester.tap(find.text('作业'));
    await _settle(tester);
    final pluginsScrollable = find
        .descendant(
          of: find.byType(PluginsView),
          matching: find.byType(Scrollable),
        )
        .first;
    await _scrollToAndTap(
      tester,
      scrollable: pluginsScrollable,
      target: find.descendant(
        of: find
            .ancestor(of: find.text('学习通作业'), matching: find.byType(Card))
            .first,
        matching: find.text(
          lookupAppLocalizations(const Locale('zh')).pluginsActionDetails,
        ),
      ),
    );
    expect(find.byType(PluginSuiteDetailSheet), findsOneWidget);

    final hwScrollable = find
        .descendant(
          of: find.byType(PluginSuiteDetailSheet),
          matching: find.byType(Scrollable),
        )
        .first;

    await _scrollToAndTap(
      tester,
      scrollable: hwScrollable,
      target: _switchInSheet('学习通'),
    );
    expect(
      InstalledPluginsState.fromStored(
        store.values[installedPluginsPreferenceKey],
      ).toggleFor('com.hatu.homework.chaoxing').disabledHomeworkIds,
      contains('chaoxing'),
    );
    expect(
      container
          .read(homeworkEnabledPluginIdsProvider)
          .value
          ?.contains('chaoxing'),
      isFalse,
    );

    await tester.tap(find.byTooltip('关闭'));
    await _settle(tester);
    await tester.tap(find.text('功能'));
    await _settle(tester);
    await _scrollToAndTap(
      tester,
      scrollable: pluginsScrollable,
      target: find.descendant(
        of: find
            .ancestor(of: find.text('作业工具箱'), matching: find.byType(Card))
            .first,
        matching: find.text(
          lookupAppLocalizations(const Locale('zh')).pluginsActionDetails,
        ),
      ),
    );

    // 编辑 number 偏好：输入非法字符被拒绝且不落盘；合法数字保存落盘。
    await _scrollToAndTap(
      tester,
      scrollable: hwScrollable,
      target: find.text('临期作业提醒窗口（小时）'),
    );
    expect(find.byType(AlertDialog), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'not_a_number');
    await _settle(tester);
    await tester.tap(find.text('保存参数'));
    await _settle(tester);

    expect(find.text('请输入合法的数字'), findsOneWidget);
    expect(find.byType(AlertDialog), findsOneWidget);
    expect(
      InstalledPluginsState.fromStored(
            store.values[installedPluginsPreferenceKey],
          )
          .toggleFor('com.hatu.feature.homework_tools')
          .preferences
          .containsKey('dueSoonWindowHours'),
      isFalse,
    );

    await tester.enterText(find.byType(TextField), '24');
    await _settle(tester);
    await tester.tap(find.text('保存参数'));
    await _settle(tester);

    expect(find.byType(AlertDialog), findsNothing);
    expect(
      InstalledPluginsState.fromStored(
            store.values[installedPluginsPreferenceKey],
          )
          .toggleFor('com.hatu.feature.homework_tools')
          .preferences['dueSoonWindowHours'],
      24,
    );

    await _drainToast(tester);
  });

  testWidgets(
    'PluginSuiteDetailSheet 修改 exportPrefix 后在 PluginExtensionExecutor 中立即生效',
    (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);

      String? savedFileName;
      String? savedContent;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(nativeBridgeChannel, (call) async {
            if (call.method == 'saveTextFile') {
              final args = call.arguments as Map<Object?, Object?>;
              savedFileName = args['fileName'] as String?;
              savedContent = args['content'] as String?;
              return true;
            }
            return null;
          });
      addTearDown(() {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(nativeBridgeChannel, null);
      });

      final store = _MemoryStore();
      await seedOfficialSuites(
        store,
        hatuCampus: false,
        homework: false,
        aiScheduleDemo: true,
      );

      final container = await _pumpPage(
        tester,
        const PluginsView(),
        store: store,
      );
      await container.read(pluginTimetableProvider.future);

      await tester.tap(find.text('管理功能和设置').last);
      await _settle(tester);

      final detailScrollable = find
          .descendant(
            of: find.byType(PluginSuiteDetailSheet),
            matching: find.byType(Scrollable),
          )
          .first;

      // 修改 exportPrefix 偏好设置。
      await _scrollToAndTap(
        tester,
        scrollable: detailScrollable,
        target: find.text('课表导出文件名开头'),
      );
      await tester.enterText(find.byType(TextField), 'my_custom_prefix');
      await _settle(tester);
      await tester.tap(find.text('保存参数'));
      await _settle(tester);

      // 触发同一套组的「立即执行」导出 ICS 动作，验证新前缀生效。
      await tester.drag(detailScrollable, const Offset(0, 800));
      await _settle(tester);
      await _scrollToAndTap(
        tester,
        scrollable: detailScrollable,
        target: find.text('立即执行'),
      );

      expect(savedFileName, isNotNull);
      expect(savedFileName, startsWith('my_custom_prefix_'));
      expect(savedFileName, endsWith('.ics'));
      expect(savedContent, contains('BEGIN:VCALENDAR'));
      expect(savedContent, contains('数据结构与算法'));

      await _scrollToAndTap(
        tester,
        scrollable: detailScrollable,
        target: _switchInSheet('导出课表 ICS'),
      );
      final restored = InstalledPluginsState.fromStored(
        store.values[installedPluginsPreferenceKey],
      );
      expect(
        restored.toggleFor(loadDemoExportSuite().id).disabledExtensionIds,
        {'demo.ext.timetable_ics'},
      );
      expect(
        restored.activeTimetableSuiteId,
        loadOfficialAiScheduleDemoSuite().id,
      );
      await _drainToast(tester);
    },
  );

  testWidgets('HomeworkView 顶栏 hw.ext.export_txt 挂载并可导出作业 TXT 至剪贴板', (
    tester,
  ) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);

    final store = _MemoryStore();
    await seedOfficialSuites(store, hatuCampus: false, homework: true);

    String? copiedText;
    final bridgeCalls = <String>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'Clipboard.setData') {
            final args = call.arguments as Map<Object?, Object?>;
            copiedText = args['text'] as String?;
            return null;
          }
          if (call.method == 'Clipboard.getData') {
            return <String, dynamic>{'text': copiedText};
          }
          return null;
        });
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(nativeBridgeChannel, (call) async {
          bridgeCalls.add(call.method);
          return false;
        });
    addTearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null);
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(nativeBridgeChannel, null);
    });

    const course = (
      courseId: 'c1',
      classId: 'cls1',
      title: '数据结构',
      teacher: '张老师',
      coverUrl: '',
      cpi: '100',
    );
    final cx = _SilentChaoxingController()
      ..seed([
        (
          course: course,
          works: [
            CxTask(
              course,
              CxKind.work,
              '链表实验报告',
              '未交',
              'https://mooc1.chaoxing.com/work/t1',
              deadline: DateTime(2026, 4, 25, 23, 59),
            ),
          ],
          exams: const [],
          failed: false,
        ),
      ]);

    await _pumpPage(tester, const HomeworkView(), store: store, chaoxing: cx);

    final exportButton = find.byWidgetPredicate(
      (widget) =>
          widget is AppBarActionButton && widget.data.tooltip == '导出 TXT',
    );
    expect(exportButton, findsOneWidget);

    await tester.tap(exportButton);
    await _settle(tester);

    expect(bridgeCalls, contains('saveTextFile'));
    expect(copiedText, isNotNull);
    expect(copiedText, contains('湖应通 · 当前待办作业清单'));
    expect(copiedText, contains('链表实验报告'));
    expect(copiedText, contains('数据结构'));
    expect(
      find.text(
        lookupAppLocalizations(const Locale('zh')).exportHomeworkCopiedToast(1),
      ),
      findsOneWidget,
    );

    await _drainToast(tester);
  });

  testWidgets(
    'PluginFloatingBall 多悬浮球聚合为 PopupAnchor+PopupMenu（含角标），拖拽吸附边缘后持久化位置',
    (tester) async {
      final ballOne = loadOfficialHomeworkToolsSuite();
      final ballTwo = HatuPluginSuite.parseJson(
        jsonEncode({
          'schemaVersion': 2,
          'id': 'com.hatu.example.features_ball',
          'category': 'feature',
          'name': '校园功能悬浮球',
          'author': '湖应通社区示例',
          'version': '1.0.0',
          'description': '快捷跳转至功能页。',
          'permissions': ['navigation:jump'],
          'contributes': {
            'extensions': [
              {
                'id': 'com.hatu.example.features_ball.jump',
                'mount': 'floatingBall',
                'action': 'quickJump',
                'label': '快捷功能',
                'iconName': 'dashboard',
                'target': 'features',
              },
            ],
          },
        }),
      ).suite!;

      final store = _MemoryStore();
      store.values[installedPluginsPreferenceKey] = InstalledPluginsState(
        suites: [ballOne, ballTwo],
      ).toStored();

      final container = await _pumpPage(tester, const HomePage(), store: store);

      final ballFinder = find.byKey(const ValueKey('plugin_floating_ball'));
      expect(ballFinder, findsOneWidget);
      expect(find.text('2'), findsOneWidget);

      // 多个悬浮球扩展激活时，点击弹出 PopupMenu 展示所有菜单项。
      await tester.tap(ballFinder);
      await _settle(tester);
      expect(find.byType(PopupMenu), findsOneWidget);
      final featuresMenuItem = find.descendant(
        of: find.byType(PopupMenu),
        matching: find.text('快捷功能'),
      );
      expect(
        find.descendant(of: find.byType(PopupMenu), matching: find.text('作业')),
        findsOneWidget,
      );
      expect(featuresMenuItem, findsOneWidget);

      // 点击菜单项定位到「我的」功能区。
      await tester.tap(featuresMenuItem);
      await tester.pumpAndSettle();
      expect(find.byType(PopupMenu), findsNothing);
      expect(
        container.read(currentDestinationProvider),
        AppDestination.profile,
      );
      expect(
        find
            .text(
              lookupAppLocalizations(const Locale('zh'))
                  .featuresEmptyNoPluginLabel,
            )
            .hitTestable(),
        findsOneWidget,
      );
      expect(container.read(profileFeatureRequestProvider), isFalse);

      // 拖拽悬浮球至左侧并松手，自动吸附左边缘并持久化 floatingBallPosition。
      await tester.drag(ballFinder, const Offset(-260, -120));
      await _settle(tester);
      final leftPersisted = InstalledPluginsState.fromStored(
        store.values[installedPluginsPreferenceKey],
      ).floatingBallPosition;
      expect(leftPersisted, isNotNull);
      expect(leftPersisted!.xRatio, 0.0);
      expect(leftPersisted.yRatio, inInclusiveRange(0.0, 1.0));

      // 拖拽回右侧并松手，自动吸附右边缘并更新持久化坐标。
      await tester.drag(ballFinder, const Offset(280, 60));
      await _settle(tester);
      final rightPersisted = InstalledPluginsState.fromStored(
        store.values[installedPluginsPreferenceKey],
      ).floatingBallPosition;
      expect(rightPersisted, isNotNull);
      expect(rightPersisted!.xRatio, 1.0);

      // 停用一个悬浮球后角标消失；全部停用后悬浮球完全隐藏。
      await container
          .read(installedPluginsProvider.notifier)
          .setSuiteEnabled(ballTwo.id, false);
      await _settle(tester);
      expect(ballFinder, findsOneWidget);
      expect(find.text('2'), findsNothing);

      await container
          .read(installedPluginsProvider.notifier)
          .setSuiteEnabled(ballOne.id, false);
      await _settle(tester);
      expect(ballFinder, findsNothing);

      await _drainToast(tester);
    },
  );
}
