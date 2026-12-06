import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hatucampushub/app/app.dart';
import 'package:hatucampushub/app/appearance_preferences.dart';
import 'package:hatucampushub/data/app/app_controller.dart';
import 'package:hatucampushub/data/app/app_providers.dart';
import 'package:hatucampushub/data/app/app_state.dart';
import 'package:hatucampushub/data/app/app_store.dart';
import 'package:hatucampushub/data/core/feature_cache.dart';
import 'package:hatucampushub/data/core/feature_response.dart';
import 'package:hatucampushub/data/core/response_meta.dart';
import 'package:hatucampushub/data/notice/notice_provider.dart';
import 'package:hatucampushub/data/notice/notices.dart';
import 'package:hatucampushub/data/plugins/plugin_manager.dart';
import 'package:hatucampushub/l10n/l10n.dart';
import 'package:hatucampushub/ui/page/collapsing_bar_switcher.dart';
import 'package:hatucampushub/views/features/notice_view.dart';
import 'package:prism_ui/prism_ui.dart';

import 'helpers/official_plugin_suites.dart';

final _l10n = lookupAppLocalizations(const Locale('zh'));

FeatureResponse _noticeResponse(List<Map<String, Object?>> rows) =>
    FeatureResponse({
      'code': '1',
      'data': rows,
    }, meta: const ResponseMeta(cachedAt: 1700000000000));

Map<String, Object?> _noticeRow(String id, String title) => {
  'msgId': id,
  'msgTitle': title,
  'msgDes': '<p>$title 正文内容</p>',
  'msgTime': '2026-10-14 09:00',
};

class _MemoryStore implements AppStore {
  @override
  Future<String?> readAcademicPreference(String key) =>
      readDevicePreference(key);
  @override
  Future<void> writeAcademicPreference(String key, String value) =>
      writeDevicePreference(key, value);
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

class _FakeNoticeAppController implements AppController {
  _FakeNoticeAppController({
    required this.state,
    required this.onRequestNotice,
  });

  final events = StreamController<AppState>.broadcast();
  final Future<FeatureResponse> Function(String msgType) onRequestNotice;

  @override
  AppState state;

  @override
  Stream<AppState> get changes => events.stream;

  @override
  int get featureGeneration => 1;

  @override
  bool get accountTransitioning => false;

  void emit(AppState next) {
    state = next;
    events.add(next);
  }

  @override
  Future<FeatureResponse?> cachedFeature(
    String path,
    Map<String, String> params, {
    required ValidateFeature validate,
  }) async => null;

  @override
  Future<FeatureResponse> requestFeature(
    String path,
    Map<String, String> params, {
    required ValidateFeature validate,
    bool allowFallback = true,
    CancelToken? cancelToken,
  }) async {
    final res = await onRequestNotice(params['msgType'] ?? '1');
    validate(res.body);
    return res;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FixedAppearance extends AppearancePreference {
  _FixedAppearance(this._settings);

  final AppearanceSettings _settings;

  @override
  Future<AppearanceSettings> build() async => _settings;
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 12; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  test(
    'noticeUnreadBadgeProvider 过滤已看未读、支持 markUnreadSeen 持久化与新通知复亮',
    () async {
      final store = _MemoryStore();
      store.values[noticeSeenPreferenceKey('20260001')] = jsonEncode([
        'id:n-1',
      ]);

      var unreadRows = [
        _noticeRow('n-1', '已看过的旧通知'),
        _noticeRow('n-2', '未看通知 A'),
        _noticeRow('n-3', '未看通知 B'),
      ];
      final app = _FakeNoticeAppController(
        state: const AppState(
          restoring: false,
          authenticated: true,
          account: '20260001',
        ),
        onRequestNotice: (_) async => _noticeResponse(unreadRows),
      );
      addTearDown(app.events.close);

      final container = ProviderContainer(
        overrides: [
          appStoreProvider.overrideWith((_) => store),
          academicStoreProvider.overrideWith((_) => store),
          appControllerProvider.overrideWith((_) => app),
        ],
      );
      addTearDown(container.dispose);

      // 首次监听触发后台微任务拉取
      final sub = container.listen(noticeUnreadBadgeProvider, (_, _) {});
      addTearDown(sub.close);
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(container.read(noticeUnreadBadgeProvider).unseenCount, 2);

      // 标记已浏览后角标立刻清零，并持久化到 AppStore
      final parsed = parseNotices({'code': '1', 'data': unreadRows});
      await container
          .read(noticeUnreadBadgeProvider.notifier)
          .markUnreadSeen(parsed);
      expect(container.read(noticeUnreadBadgeProvider).unseenCount, 0);
      final saved = (jsonDecode(
        store.values[noticeSeenPreferenceKey('20260001')]!,
      ) as List).cast<String>();
      expect(saved, containsAll(['id:n-1', 'id:n-2', 'id:n-3']));

      // 刷新相同列表仍为 0；新增未读通知后重新亮起 1
      await container.read(noticeUnreadBadgeProvider.notifier).refresh();
      expect(container.read(noticeUnreadBadgeProvider).unseenCount, 0);

      unreadRows = [...unreadRows, _noticeRow('n-4', '新到达通知 C')];
      await container.read(noticeUnreadBadgeProvider.notifier).refresh();
      expect(container.read(noticeUnreadBadgeProvider).unseenCount, 1);

      // 退出登录后清零
      app.emit(const AppState(restoring: false, authenticated: false));
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(container.read(noticeUnreadBadgeProvider).unseenCount, 0);
    },
  );

  testWidgets('课表顶栏显示未读数字角标（含 99+），进入 NoticeView 使用液态玻璃分段切换并清除角标', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final store = _MemoryStore();
    await seedOfficialSuites(store, hatuCampus: true, homework: false);
    var unreadRows = [_noticeRow('m-1', '期中考试安排'), _noticeRow('m-2', '体育测试通知')];
    final readRows = [_noticeRow('r-1', '已读历史公告')];
    final app = _FakeNoticeAppController(
      state: const AppState(
        restoring: false,
        authenticated: true,
        account: '20260001',
        availableWeeks: [7],
        currentWeek: 7,
        selectedWeek: 7,
      ),
      onRequestNotice: (msgType) async =>
          _noticeResponse(msgType == '2' ? readRows : unreadRows),
    );
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      await app.events.close();
    });

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appearancePreferenceProvider.overrideWith(
            () => _FixedAppearance(const AppearanceSettings()),
          ),
          appStoreProvider.overrideWith((_) => store),
          academicStoreProvider.overrideWith((_) => store),
          appControllerProvider.overrideWith((_) => app),
        ],
        child: const HatuApp(),
      ),
    );
    await _settle(tester);

    // 课表顶栏铃铛上出现未读角标 2
    expect(find.text('2'), findsOneWidget);

    // 点击铃铛进入通知页
    await tester.tap(
      find.byWidgetPredicate(
        (w) => w is IconButton && w.tooltip == _l10n.featureEntryNotices,
      ),
    );
    await _settle(tester);

    expect(find.byType(NoticeView), findsOneWidget);
    expect(
      find.byType(LiquidGlassSegmentedControl<NoticeCategory>),
      findsOneWidget,
    );
    expect(find.byType(CollapsingBarOverlay), findsWidgets);
    expect(find.text('期中考试安排'), findsOneWidget);

    // 切换到「已读」分段
    await tester.tap(find.text(_l10n.noticeTabRead));
    await _settle(tester);
    expect(find.text('已读历史公告'), findsOneWidget);

    // 返回课表页：角标已清零
    await tester.binding.handlePopRoute();
    await _settle(tester);
    expect(find.text('2'), findsNothing);

    // 超过 99 条未读时显示 99+
    unreadRows = [
      for (var i = 0; i < 105; i++) _noticeRow('bulk-$i', '批量通知 $i'),
    ];
    final element = tester.element(find.byType(HatuApp));
    final container = ProviderScope.containerOf(element);
    await container.read(noticeUnreadBadgeProvider.notifier).refresh();
    await _settle(tester);
    expect(find.text('99+'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('已安装 hatu_campus_suite 但关闭 noticeBellEnabled 时，课表顶栏不渲染通知铃按钮', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final hatuSuite = loadOfficialHatuCampusSuite();
    final store = _MemoryStore();
    await seedOfficialSuites(
      store,
      hatuCampus: true,
      homework: false,
      toggles: {hatuSuite.id: SuiteToggleConfig(noticeBellEnabled: false)},
    );
    final app = _FakeNoticeAppController(
      state: const AppState(
        restoring: false,
        authenticated: true,
        account: '20260001',
        availableWeeks: [7],
        currentWeek: 7,
        selectedWeek: 7,
      ),
      onRequestNotice: (_) async =>
          _noticeResponse([_noticeRow('m-1', '测试未读通知')]),
    );
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      await app.events.close();
    });

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appearancePreferenceProvider.overrideWith(
            () => _FixedAppearance(const AppearanceSettings()),
          ),
          appStoreProvider.overrideWith((_) => store),
          academicStoreProvider.overrideWith((_) => store),
          appControllerProvider.overrideWith((_) => app),
        ],
        child: const HatuApp(),
      ),
    );
    await _settle(tester);

    Finder bellButton() => find.byWidgetPredicate(
      (w) => w is IconButton && w.tooltip == _l10n.featureEntryNotices,
    );

    expect(bellButton(), findsNothing);
    expect(find.text('1'), findsNothing);

    // 重新打开开关后通知铃出现，再调用 setNoticeBellEnabled(false) 后立即消失。
    final container = ProviderScope.containerOf(
      tester.element(find.byType(HatuApp)),
    );
    await container
        .read(installedPluginsProvider.notifier)
        .setNoticeBellEnabled(hatuSuite.id, true);
    await _settle(tester);
    expect(bellButton(), findsOneWidget);

    await container
        .read(installedPluginsProvider.notifier)
        .setNoticeBellEnabled(hatuSuite.id, false);
    await _settle(tester);
    expect(bellButton(), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
