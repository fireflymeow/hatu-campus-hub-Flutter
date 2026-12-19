import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hatucampushub/app/ui_localizations.dart';
import 'package:hatucampushub/data/widget/android_widget_platform.dart';
import 'package:hatucampushub/data/widget/widget_models.dart';
import 'package:hatucampushub/l10n/l10n.dart';
import 'package:hatucampushub/views/settings/widget_editor_view.dart';
import 'package:hatucampushub/views/settings/widget_settings_view.dart';
import 'package:prism_ui/prism_ui.dart';

final _l10n = lookupAppLocalizations(const Locale('zh'));

// 合法 1×1 透明 PNG，用于校验实时预览卡片正确加载并绘制原生传回的贴图字节。
final Uint8List _validPngBytes = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==',
);

class _FakeWidgetPlatform implements WidgetPlatform {
  _FakeWidgetPlatform({this.instances = const []});

  List<WidgetInstanceConfig> instances;
  bool pinSupported = true;
  final List<WidgetKind> pinnedKinds = [];
  final List<WidgetInstanceConfig> savedConfigs = [];
  final List<(WidgetArtStyle, String)> requestedArtPreviews = [];
  final List<int> pickedImageIds = [];
  final List<int> clearedImageIds = [];

  @override
  Future<void> ready() async {}

  @override
  Future<void> pushSnapshot(String jsonPayload) async {}

  @override
  Future<List<WidgetInstanceConfig>> listWidgetInstances() async => instances;

  @override
  Future<WidgetInstanceConfig?> getWidgetConfig(int appWidgetId) async {
    for (final item in instances) {
      if (item.appWidgetId == appWidgetId) return item;
    }
    return null;
  }

  @override
  Future<WidgetInstanceConfig?> saveWidgetConfig(
    WidgetInstanceConfig config,
  ) async {
    savedConfigs.add(config);
    instances = [
      for (final item in instances)
        if (item.appWidgetId == config.appWidgetId) config else item,
    ];
    return config;
  }

  @override
  Future<WidgetInstanceConfig?> pickWidgetBackgroundImage(
    int appWidgetId,
  ) async {
    pickedImageIds.add(appWidgetId);
    final current = await getWidgetConfig(appWidgetId);
    if (current == null) return null;
    final next = current.copyWith(
      backgroundMode: WidgetBackgroundMode.image,
      backgroundImagePath: '/virtual/widget_$appWidgetId.jpg',
      scrimAlpha: 0.28,
    );
    return saveWidgetConfig(next);
  }

  @override
  Future<WidgetInstanceConfig?> clearWidgetBackgroundImage(
    int appWidgetId,
  ) async {
    clearedImageIds.add(appWidgetId);
    final current = await getWidgetConfig(appWidgetId);
    if (current == null) return null;
    final next = current.copyWith(
      backgroundMode: WidgetBackgroundMode.theme,
      clearBackgroundImagePath: true,
      scrimAlpha: 0.0,
    );
    return saveWidgetConfig(next);
  }

  @override
  Future<Uint8List?> loadArtPreviewBytes({
    required WidgetArtStyle artStyle,
    required String artKey,
  }) async {
    requestedArtPreviews.add((artStyle, artKey));
    if (artStyle == WidgetArtStyle.none) return null;
    return _validPngBytes;
  }

  @override
  Future<bool> requestPinWidget(WidgetKind kind) async {
    pinnedKinds.add(kind);
    return pinSupported;
  }
}

Future<void> _pumpView(
  WidgetTester tester, {
  required _FakeWidgetPlatform platform,
  required Widget child,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(412, 915);
  addTearDown(() {
    tester.view.resetDevicePixelRatio();
    tester.view.resetPhysicalSize();
  });

  await tester.pumpWidget(
    ProviderScope(
      overrides: [widgetPlatformProvider.overrideWithValue(platform)],
      child: PrismApp(
        locale: const Locale('zh'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: const [
          AppLocalizations.delegate,
          AppUiLocalizations.delegate,
        ],
        builder: (context, inner) => ViewScope(
          size: MediaQuery.sizeOf(context),
          isMobile: true,
          child: inner!,
        ),
        onGenerateRoute: (route) => HomeRoute(
          settings: route,
          builder: (_) => BannerHost(stacked: false, topInset: 0, child: child),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('WidgetSettingsView 展示空状态、三套模板并支持一键添加到桌面与进入编辑页', (tester) async {
    final platform = _FakeWidgetPlatform(instances: const []);
    await _pumpView(
      tester,
      platform: platform,
      child: const WidgetSettingsView(),
    );

    expect(find.text(_l10n.widgetSettingsActiveEmptyTitle), findsOneWidget);
    expect(find.text(_l10n.widgetKindNextCourseTitle), findsOneWidget);
    expect(find.text(_l10n.widgetKindTodayHubTitle), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text(_l10n.widgetKindWeekGridTitle),
      260,
    );
    expect(find.text(_l10n.widgetKindWeekGridTitle), findsOneWidget);

    // 点击「添加到桌面」触发 requestPinWidget 并展示 Toast
    final pinButtons = find.text(_l10n.widgetPinToDesktopAction);
    await tester.tap(pinButtons.first);
    await tester.pumpAndSettle();
    expect(platform.pinnedKinds, hasLength(1));
    expect(find.text(_l10n.widgetPinRequestedToast), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
  });

  testWidgets('WidgetSettingsView 展示已添加实例并可压栈进入实时编辑页', (tester) async {
    const instance = WidgetInstanceConfig(
      appWidgetId: 21,
      widgetKind: WidgetKind.todayHub,
      artStyle: WidgetArtStyle.clay,
      shortcutSlot1: 'classroom',
    );
    final platform = _FakeWidgetPlatform(instances: [instance]);
    await _pumpView(
      tester,
      platform: platform,
      child: const WidgetSettingsView(),
    );

    final rowTitle = _l10n.widgetInstanceTitleTemplate(
      _l10n.widgetKindTodayHubTitle,
      21,
    );
    expect(find.text(rowTitle), findsOneWidget);

    await tester.tap(find.text(rowTitle));
    await tester.pumpAndSettle();

    // 进入编辑页并加载 3D 黏土与潮玩贴纸两套真实预览图
    expect(find.text(_l10n.widgetEditorSaveAction), findsOneWidget);
    expect(
      platform.requestedArtPreviews.any((e) => e.$1 == WidgetArtStyle.clay),
      isTrue,
    );
    expect(
      platform.requestedArtPreviews.any((e) => e.$1 == WidgetArtStyle.sticker),
      isTrue,
    );
    expect(find.byType(Image), findsWidgets);
  });

  testWidgets('WidgetEditorView 支持贴图切换、快捷槽配置与保存应用到桌面', (tester) async {
    const initial = WidgetInstanceConfig(
      appWidgetId: 33,
      widgetKind: WidgetKind.todayHub,
      artStyle: WidgetArtStyle.clay,
      shortcutSlot1: '',
      shortcutSlot2: '',
    );
    final platform = _FakeWidgetPlatform(instances: [initial]);
    await _pumpView(
      tester,
      platform: platform,
      child: const WidgetEditorView(
        appWidgetId: 33,
        initialKind: WidgetKind.todayHub,
        initialConfig: initial,
      ),
    );

    // 切换贴图风格为「潮玩贴纸」
    await tester.tap(find.text(_l10n.widgetEditorArtSticker));
    await tester.pumpAndSettle();

    // 滚动到快捷槽 1 并选择「空教室」
    await tester.scrollUntilVisible(
      find.text(_l10n.widgetEditorShortcutSlot1),
      240,
    );
    await tester.tap(find.text(_l10n.widgetEditorShortcutSlot1));
    await tester.pumpAndSettle();

    await tester.tap(find.text(_l10n.widgetShortcutClassroom).last);
    await tester.pumpAndSettle();

    // 滚回顶部点击保存并应用
    await tester.drag(find.byType(ListView), const Offset(0, 800));
    await tester.pumpAndSettle();
    await tester.tap(find.text(_l10n.widgetEditorSaveAction));
    await tester.pumpAndSettle();

    expect(platform.savedConfigs, hasLength(1));
    expect(platform.savedConfigs.single.artStyle, WidgetArtStyle.sticker);
    expect(platform.savedConfigs.single.shortcutSlot1, 'classroom');
    expect(platform.savedConfigs.single.shortcutSlot2, '');
    expect(find.text(_l10n.widgetEditorSavedToast), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
  });

  testWidgets('WidgetEditorView 4×4 周课表支持 5/7 天切换并保存', (tester) async {
    const initial = WidgetInstanceConfig(
      appWidgetId: 44,
      widgetKind: WidgetKind.weekGrid,
      showWeekend: true,
    );
    final platform = _FakeWidgetPlatform(instances: [initial]);
    await _pumpView(
      tester,
      platform: platform,
      child: const WidgetEditorView(
        appWidgetId: 44,
        initialKind: WidgetKind.weekGrid,
        initialConfig: initial,
      ),
    );

    await tester.scrollUntilVisible(
      find.text(_l10n.widgetEditorShowWeekendTitle),
      260,
    );
    await tester.tap(find.text(_l10n.widgetEditorShowWeekendTitle));
    await tester.pumpAndSettle();

    await tester.drag(find.byType(ListView), const Offset(0, 900));
    await tester.pumpAndSettle();
    await tester.tap(find.text(_l10n.widgetEditorSaveAction));
    await tester.pumpAndSettle();

    expect(platform.savedConfigs, hasLength(1));
    expect(platform.savedConfigs.single.showWeekend, isFalse);
    expect(find.text(_l10n.widgetEditorSavedToast), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
  });
}
