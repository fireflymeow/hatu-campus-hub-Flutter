import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hatucampushub/data/app/app_providers.dart';
import 'package:hatucampushub/data/app/app_store.dart';
import 'package:hatucampushub/data/plugins/bundled_plugin_suites.dart';
import 'package:hatucampushub/data/plugins/plugin_manager.dart';
import 'package:hatucampushub/data/plugins/plugin_package.dart';
import 'package:hatucampushub/data/reminder/reminder_ports.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// 官方套组原件路径；含中文文件名的教务套组在资产侧以 id 命名。
const _sourcePluginFiles = <String>[
  'plugins/湖应教务.hatuplugin.json',
  'plugins/chaoxing_homework_suite.hatuplugin.json',
  'plugins/ityxb_homework_suite.hatuplugin.json',
];

/// 已从随包默认集合中移除的官方套组：原件仍在 `plugins/`，但不得随包播种。
const _excludedSuiteId = 'com.hatu.feature.homework_tools';

File _repoFile(String relativePath) {
  final direct = File(relativePath);
  if (direct.existsSync()) return direct;
  final nested = File('worker/hatu-campus-hub/$relativePath');
  if (nested.existsSync()) return nested;
  throw StateError('无法定位测试资源文件: $relativePath');
}

/// 按仓库内真实布局读取随包资产，等价于 APK 内 assets/plugins/ 的字节。
Future<String> _bundledAssetLoader(String assetKey) =>
    _repoFile(assetKey).readAsString();

final _bundledSuites = [
  for (final asset in bundledPluginSuiteAssets)
    HatuPluginSuite.parseJson(_repoFile(asset).readAsStringSync()).suite!,
];

class _MemoryAppStore implements AppStore {
  final values = <String, String>{};
  var installedWrites = 0;
  final academicCleanupAttempts = <String>[];

  @override
  Future<void> clearAcademicSuiteData(
    String id,
    ReminderPlatform platform,
  ) async {
    academicCleanupAttempts.add(id);
  }

  @override
  Future<String?> readDevicePreference(String key) async => values[key];

  @override
  Future<void> writeDevicePreference(String key, String value) async {
    if (key == installedPluginsPreferenceKey) installedWrites++;
    values[key] = value;
  }

  @override
  Future<void> deleteDevicePreference(String key) async {
    values.remove(key);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _MemoryAppStore store;
  late ProviderContainer container;

  setUp(() {
    store = _MemoryAppStore();
    container = ProviderContainer(
      overrides: [appStoreProvider.overrideWith((_) async => store)],
    );
  });
  tearDown(() => container.dispose());

  Future<InstalledPluginsState> read() =>
      container.read(installedPluginsProvider.future);

  test('默认集合固定为 3 个官方 id，且随包资产与 plugins/ 原件解析出同一批 id', () {
    expect(bundledPluginSuiteIds, [
      'edu.hatu.campus.suite',
      'com.hatu.homework.chaoxing',
      'com.hatu.homework.ityxb',
    ]);
    expect(bundledPluginSuiteIds, isNot(contains(_excludedSuiteId)));
    expect(
      bundledPluginSuiteAssets.where(
        (asset) => asset.contains(_excludedSuiteId),
      ),
      isEmpty,
      reason: '已移出默认集合的套组不得继续随包',
    );
    expect(bundledPluginSuiteAssets.length, bundledPluginSuiteIds.length);
    expect(_sourcePluginFiles.length, bundledPluginSuiteIds.length);
    expect(_bundledSuites.map((suite) => suite.id), bundledPluginSuiteIds);
    expect([
      for (final path in _sourcePluginFiles)
        HatuPluginSuite.parseJson(_repoFile(path).readAsStringSync()).suite!.id,
    ], bundledPluginSuiteIds);
  });

  test('随包资产可通过 rootBundle 以 ASCII key 读取', () async {
    for (final asset in bundledPluginSuiteAssets) {
      final raw = await rootBundle.loadString(asset);
      expect(HatuPluginSuite.parseJson(raw).suite?.id, isNotNull);
    }
  });

  test('首次启动播种 3 个官方套组：全部已安装已启用，教务成为主教务', () async {
    await seedBundledPluginSuites(container, loadAsset: _bundledAssetLoader);
    final state = await read();

    expect(state.suites.map((suite) => suite.id), bundledPluginSuiteIds);
    expect(state.findById(_excludedSuiteId), isNull, reason: '已移出默认集合的套组不得被播种');
    for (final id in bundledPluginSuiteIds) {
      expect(state.isSuiteEnabled(id), isTrue, reason: '$id 应默认启用');
    }
    expect(state.activeTimetableSuiteId, 'edu.hatu.campus.suite');
    expect(
      store.values[bundledPluginSeedPreferenceKey],
      isNotNull,
      reason: '播种完成后必须落标记',
    );
    expect(store.values[installedPluginsPreferenceKey], isNotNull);
    expect(store.installedWrites, 1);
    expect(
      jsonDecode(store.values[installedPluginsPreferenceKey]!)
          as Map<String, dynamic>,
      contains('suites'),
    );
  });

  test('标记已存在时不再读取资产、不再播种', () async {
    store.values[bundledPluginSeedPreferenceKey] = '1';
    var loads = 0;
    await seedBundledPluginSuites(
      container,
      loadAsset: (key) async {
        loads++;
        return _bundledAssetLoader(key);
      },
    );
    expect(loads, 0);
    expect((await read()).suites, isEmpty);
  });

  test('用户已有插件选择（状态偏好存在）时完全不播种', () async {
    store.values[installedPluginsPreferenceKey] = jsonEncode(
      const InstalledPluginsState.empty().toJson(),
    );
    await seedBundledPluginSuites(container, loadAsset: _bundledAssetLoader);
    expect((await read()).suites, isEmpty);
    expect(store.values[bundledPluginSeedPreferenceKey], isNull);
  });

  test('重复启动不重复安装，也不覆盖用户已调整的开关', () async {
    await seedBundledPluginSuites(container, loadAsset: _bundledAssetLoader);
    final notifier = container.read(installedPluginsProvider.notifier);
    await notifier.setSuiteEnabled('com.hatu.homework.ityxb', false);
    final before = await read();

    await seedBundledPluginSuites(container, loadAsset: _bundledAssetLoader);
    final after = await read();

    expect(after.suites.length, 3);
    expect(after.suites.map((suite) => suite.id), bundledPluginSuiteIds);
    expect(after, before);
  });

  test('用户卸载某个套组后不回装', () async {
    await seedBundledPluginSuites(container, loadAsset: _bundledAssetLoader);
    final notifier = container.read(installedPluginsProvider.notifier);
    // 选不带作业供应商的教务套组，避免卸载时触发保险库安全存储依赖。
    await notifier.uninstall('edu.hatu.campus.suite');
    expect((await read()).findById('edu.hatu.campus.suite'), isNull);

    await seedBundledPluginSuites(container, loadAsset: _bundledAssetLoader);
    final state = await read();
    expect(state.findById('edu.hatu.campus.suite'), isNull);
    expect(state.suites.length, 2);
    expect(store.values[bundledPluginSeedPreferenceKey], isNotNull);
    expect(store.academicCleanupAttempts, ['edu.hatu.campus.suite']);
  });

  test('老用户已装的 homework_tools 不会被播种逻辑移除或改写', () async {
    // 模拟旧版本已播种过 4 个套组、并保留了用户自装的 homework_tools。
    await seedBundledPluginSuites(container, loadAsset: _bundledAssetLoader);
    final notifier = container.read(installedPluginsProvider.notifier);
    final legacy = HatuPluginSuite.parseJson(
      _repoFile('plugins/homework_tools_suite.hatuplugin.json')
          .readAsStringSync(),
    ).suite!;
    await notifier.install(legacy);
    final before = await read();
    expect(before.findById(_excludedSuiteId), isNotNull);

    // 升级后重启：已播种标记仍存在，播种直接跳过，不得卸载用户已有的套组。
    await seedBundledPluginSuites(container, loadAsset: _bundledAssetLoader);
    final after = await read();
    expect(after.findById(_excludedSuiteId), isNotNull);
    expect(after, before);

    // 即使标记丢失再次播种，也不触碰清单外的既有套组。
    store.values.remove(bundledPluginSeedPreferenceKey);
    store.values.remove(installedPluginsPreferenceKey);
    await seedBundledPluginSuites(container, loadAsset: _bundledAssetLoader);
    final reseeded = await read();
    expect(reseeded.findById(_excludedSuiteId), isNotNull);
    expect(reseeded.suites.map((suite) => suite.id), [
      ...bundledPluginSuiteIds,
      _excludedSuiteId,
    ]);
  });

  test('已有同 id 套组时保留现有版本，不重复安装', () async {
    await seedBundledPluginSuites(container, loadAsset: _bundledAssetLoader);
    // 模拟标记与状态键同时丢失，但内存态仍保有已安装套组。
    store.values.remove(bundledPluginSeedPreferenceKey);
    store.values.remove(installedPluginsPreferenceKey);

    await seedBundledPluginSuites(container, loadAsset: _bundledAssetLoader);
    final state = await read();
    expect(state.suites.length, 3);
    expect(state.suites.map((suite) => suite.id), bundledPluginSuiteIds);
  });

  test('第二个套组解析失败时整套暂缓安装，下次启动可完整重试', () async {
    final broken = bundledPluginSuiteAssets[1];
    await seedBundledPluginSuites(
      container,
      loadAsset: (key) async =>
          key == broken ? '{ not json' : _bundledAssetLoader(key),
    );
    expect((await read()).suites, isEmpty);
    expect(store.values, isEmpty);

    await seedBundledPluginSuites(container, loadAsset: _bundledAssetLoader);
    expect(
      (await read()).suites.map((suite) => suite.id),
      bundledPluginSuiteIds,
    );
    expect(store.installedWrites, 1);
  });

  test('资产读取异常时降级为未安装、不写标记、不抛出', () async {
    await expectLater(
      seedBundledPluginSuites(
        container,
        loadAsset: (key) async => throw const FileSystemException('模拟读取失败'),
      ),
      completes,
    );
    expect((await read()).suites, isEmpty);
    expect(store.values[bundledPluginSeedPreferenceKey], isNull);
  });

  test('播种失败后下次启动可重试补装', () async {
    await seedBundledPluginSuites(
      container,
      loadAsset: (key) async => throw const FileSystemException('模拟读取失败'),
    );
    await seedBundledPluginSuites(container, loadAsset: _bundledAssetLoader);
    expect(
      (await read()).suites.map((suite) => suite.id),
      bundledPluginSuiteIds,
    );
  });

  test('准备播种期间完成手动安装，播种让出用户已有选择', () async {
    final firstAsset = Completer<void>();
    final continueLoading = Completer<void>();
    final seed = seedBundledPluginSuites(
      container,
      loadAsset: (key) async {
        if (!firstAsset.isCompleted) {
          firstAsset.complete();
          await continueLoading.future;
        }
        return _bundledAssetLoader(key);
      },
    );
    await firstAsset.future;
    try {
      final selected = _bundledSuites.first.copyWith(version: '2.0.1');
      await container.read(installedPluginsProvider.notifier).install(selected);
      expect((await read()).suites, [selected]);
    } finally {
      continueLoading.complete();
      await seed;
    }

    expect((await read()).suites.single.version, '2.0.1');
    expect(store.installedWrites, 1);
    expect(store.values[bundledPluginSeedPreferenceKey], isNull);
  });
}
