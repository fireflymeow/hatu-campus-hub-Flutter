import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/app_providers.dart';
import 'plugin_manager.dart';
import 'plugin_package.dart';

/// 随包内置的 3 个官方套组资源（ASCII 文件名，与 `plugins/` 下原件逐字节一致）。
///
/// 顺序即安装顺序：教务套组最先落库，保证首启时主教务不被作业套组拖后。
const bundledPluginSuiteAssets = <String>[
  'assets/plugins/edu.hatu.campus.suite.hatuplugin.json',
  'assets/plugins/com.hatu.homework.chaoxing.hatuplugin.json',
  'assets/plugins/com.hatu.homework.ityxb.hatuplugin.json',
];

/// 随包播种允许且仅允许安装的官方套组 id 清单。
const bundledPluginSuiteIds = <String>[
  'edu.hatu.campus.suite',
  'com.hatu.homework.chaoxing',
  'com.hatu.homework.ityxb',
];

/// 「已播种」标记：写入后无论用户后续卸载还是禁用，都不再自动回装。
const bundledPluginSeedPreferenceKey = 'hatu-bundled-plugins-seeded';

/// 资源读取器，便于单元测试注入假资源。
typedef PluginAssetLoader = Future<String> Function(String assetKey);

/// 首次启动时把随包官方套组播种为「已安装且已启用」。
///
/// 只在用户从未做过任何插件选择时执行一次：已播种标记与插件状态偏好只要存在
/// 任意一个就整体跳过，因此用户卸载/禁用后不会回装。单套组失败或解析失败
/// 只打诊断日志并继续，绝不向上抛异常阻塞启动；已有同 id 套组（含更高版本）
/// 一律保留用户现有版本。调用方不应 await 本函数阻塞首帧。
Future<void> seedBundledPluginSuites(
  ProviderContainer container, {
  PluginAssetLoader? loadAsset,
}) async {
  final load = loadAsset ?? rootBundle.loadString;
  try {
    final store = await container.read(appStoreProvider.future);
    if (await store.readDevicePreference(bundledPluginSeedPreferenceKey) !=
        null) {
      return;
    }
    if (await store.readDevicePreference(installedPluginsPreferenceKey) !=
        null) {
      // 用户已导入/安装/卸载过插件，任何默认播种都会覆盖用户选择。
      return;
    }
    final notifier = container.read(installedPluginsProvider.notifier);
    await container.read(installedPluginsProvider.future);

    for (var index = 0; index < bundledPluginSuiteAssets.length; index++) {
      final asset = bundledPluginSuiteAssets[index];
      final expectedId = bundledPluginSuiteIds[index];
      final parsed = HatuPluginSuite.parseJson(await load(asset));
      final suite = parsed.suite;
      if (suite == null) {
        debugPrint('[bundled-plugins] 跳过 $asset：解析失败（${parsed.error}）');
        continue;
      }
      if (suite.id != expectedId) {
        debugPrint(
          '[bundled-plugins] 跳过 $asset：id 为 ${suite.id}，与清单 $expectedId 不符',
        );
        continue;
      }
      final current = container.read(installedPluginsProvider).value;
      if (current?.findById(suite.id) != null) continue;
      try {
        await notifier.install(suite);
      } on Object catch (error) {
        debugPrint('[bundled-plugins] 安装 ${suite.id} 失败，按未安装处理：$error');
      }
    }

    await store.writeDevicePreference(bundledPluginSeedPreferenceKey, '1');
  } on Object catch (error, stack) {
    // 播种属于首启便利路径，任何异常都只能降级为「没装」。
    debugPrint('[bundled-plugins] 首启播种失败，降级为未安装：$error\n$stack');
  }
}
