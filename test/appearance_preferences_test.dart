import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hatucampushub/app/app.dart';
import 'package:hatucampushub/app/appearance_preferences.dart';
import 'package:hatucampushub/app/brand.dart';
import 'package:hatucampushub/data/app/app_providers.dart';
import 'package:hatucampushub/data/app/app_store.dart';
import 'package:hatucampushub/data/core/school_cache_database.dart';
import 'package:hatucampushub/ui/shell/home_page.dart';
import 'package:prism_ui/prism_ui.dart';

const _custom = AppearanceSettings(
  mode: ThemeMode.dark,
  seed: ThemeSeed.green,
  style: ColorStyle.soft,
  pureBlack: true,
  glass: ThemeGlass.ultra,
  textScale: ThemeTextScale.large,
  tabAnimation: TabAnimation.fade,
  featureLayoutMode: FeatureLayoutMode.card,
);

void main() {
  test('缺省、损坏值和未知枚举分别回退到品牌默认值', () {
    const defaults = AppearanceSettings();
    for (final stored in <String?>[null, 'malformed', 'null', '[]']) {
      expect(
        AppearanceSettings.fromStored(stored).toStored(),
        defaults.toStored(),
      );
    }
    final partial = AppearanceSettings.fromStored(
      '{"mode":"unknown","pureBlack":true,"glass":"standard","textScale":99}',
    );
    expect(partial.mode, ThemeMode.system);
    expect(partial.seed.color, brandSeedColor);
    expect(partial.style, brandColorStyle);
    expect(partial.glass, ThemeGlass.standard);
    expect(partial.pureBlack, isTrue);
    expect(partial.textScale, ThemeTextScale.system);
    expect(partial.tabAnimation, TabAnimation.slide);
    expect(
      AppearanceSettings.fromStored('{"tabAnimation":"unknown"}').tabAnimation,
      TabAnimation.slide,
    );
    expect(
      AppearanceSettings.fromStored(_custom.toStored()).tabAnimation,
      TabAnimation.fade,
    );
    expect(defaults.featureLayoutMode, FeatureLayoutMode.list);
    expect(
      AppearanceSettings.fromStored('{"featureLayoutMode":"unknown"}')
          .featureLayoutMode,
      FeatureLayoutMode.list,
    );
    expect(
      AppearanceSettings.fromStored(_custom.toStored()).featureLayoutMode,
      FeatureLayoutMode.card,
    );
  });

  test('自定义主色与调色板列表可序列化并支持清空恢复默认', () {
    const defaults = AppearanceSettings();
    expect(defaults.primaryColorValue, isNull);
    expect(defaults.primaryColors, defaultPrimaryColorValues);
    expect(defaults.effectiveSeedColor, brandSeedColor);

    final customColors = [...defaultPrimaryColorValues, 0xFF12AB56];
    final withCustom = defaults.copyWith(
      primaryColorValue: 0xFF12AB56,
      primaryColors: customColors,
    );
    final restored = AppearanceSettings.fromStored(withCustom.toStored());
    expect(restored.primaryColorValue, 0xFF12AB56);
    expect(restored.effectiveSeedColor, const Color(0xFF12AB56));
    expect(restored.primaryColors, customColors);

    final cleared = restored.copyWith(clearPrimaryColor: true);
    expect(cleared.primaryColorValue, isNull);
    expect(cleared.effectiveSeedColor, brandSeedColor);
  });

  test('装置偏好写入 Drift，重新读取并在账号清理后保留', () async {
    final database = SchoolCacheDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final store = AppStore(database);
    final first = ProviderContainer(
      overrides: [appStoreProvider.overrideWith((_) => store)],
    );
    addTearDown(first.dispose);
    expect(
      (await first.read(appearancePreferenceProvider.future)).toStored(),
      const AppearanceSettings().toStored(),
    );
    await first
        .read(appearancePreferenceProvider.notifier)
        .updateSettings((_) => _custom);
    await store.setActiveAccount('B4A-001');
    await store.clearAccount('B4A-001');
    await store.setActiveAccount('');

    final reopened = ProviderContainer(
      overrides: [appStoreProvider.overrideWith((_) => store)],
    );
    addTearDown(reopened.dispose);
    expect(
      (await reopened.read(appearancePreferenceProvider.future)).toStored(),
      _custom.toStored(),
    );
  });

  test('写入失败保留当前设置，后续并行修改按请求顺序合并', () async {
    final store = _TestStore(Future.value(null))..failNextWrite = true;
    final container = ProviderContainer(
      overrides: [appStoreProvider.overrideWith((_) => store)],
    );
    addTearDown(container.dispose);
    final notifier = container.read(appearancePreferenceProvider.notifier);
    await expectLater(
      notifier.updateSettings((_) => _custom),
      throwsStateError,
    );
    expect(
      container.read(appearancePreferenceProvider).requireValue.mode,
      ThemeMode.system,
    );

    await Future.wait([
      notifier.updateSettings(
        (settings) => settings.copyWith(mode: ThemeMode.dark),
      ),
      notifier.updateSettings(
        (settings) => settings.copyWith(glass: ThemeGlass.standard),
      ),
    ]);
    final restored = AppearanceSettings.fromStored(store.saved);
    expect(restored.mode, ThemeMode.dark);
    expect(restored.glass, ThemeGlass.standard);
  });

  testWidgets('首帧应用默认外观，读取完成后保留页面并应用保存值', (tester) async {
    final initialRead = Completer<String?>();
    final store = _TestStore(initialRead.future);
    final container = ProviderContainer(
      overrides: [appStoreProvider.overrideWith((_) => store)],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(container: container, child: const HatuApp()),
    );
    final home = find.byType(HomePage);
    final context = tester.element(home);
    expect(
      tester.widget<PrismApp>(find.byType(PrismApp)).themeMode,
      ThemeMode.system,
    );

    initialRead.complete(_custom.toStored());
    await tester.pump();
    await tester.pump();

    final app = tester.widget<PrismApp>(find.byType(PrismApp));
    expect(tester.element(home), same(context));
    final expectedDark = seededColorScheme(
      seedColor: _custom.seed.color,
      brightness: Brightness.dark,
      style: _custom.style,
    ).toPureBlack(true);
    final expectedLight = seededColorScheme(
      seedColor: _custom.seed.color,
      brightness: Brightness.light,
      style: _custom.style,
    );
    expect(app.themeMode, ThemeMode.dark);
    expect(app.theme?.colorScheme.primary, expectedLight.primary);
    expect(
      app.darkTheme?.elevatedColorScheme?.surface,
      expectedDark.elevated.surface,
    );
    expect(context.colorScheme.surface, expectedDark.surface);
    expect(context.colorScheme.primary, expectedDark.primary);
    expect(LiquidGlassScope.qualityOf(context), LiquidGlassQuality.ultra);
    expect(MediaQuery.textScalerOf(context).scale(100), closeTo(115, 0.01));

    await container
        .read(appearancePreferenceProvider.notifier)
        .updateSettings(
          (settings) => settings.copyWith(
            mode: ThemeMode.light,
            glass: ThemeGlass.none,
            textScale: ThemeTextScale.standard,
          ),
        );
    await tester.pump();
    expect(tester.element(home), same(context));
    expect(context.colorScheme.brightness, Brightness.light);
    final updatedApp = tester.widget<PrismApp>(find.byType(PrismApp));
    expect(updatedApp.theme, same(app.theme));
    expect(updatedApp.darkTheme, same(app.darkTheme));
    expect(LiquidGlassScope.of(context), isFalse);
    expect(MediaQuery.textScalerOf(context).scale(100), 100);
  });
}

class _TestStore implements AppStore {
  _TestStore(this.initial);

  final Future<String?> initial;
  String? saved;
  var failNextWrite = false;

  @override
  Future<String?> readDevicePreference(String key) => initial;

  @override
  Future<void> writeDevicePreference(String key, String value) async {
    if (failNextWrite) {
      failNextWrite = false;
      throw StateError('test write failed');
    }
    saved = value;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
