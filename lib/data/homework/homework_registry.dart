import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';

import '../app/app_providers.dart';
import '../app/app_store.dart';
import '../plugins/plugin_manager.dart';
import 'homework_platform_runner.dart';
import 'homework_plugin.dart';
import 'homework_providers.dart';
import 'plugins/chaoxing_plugin.dart';
import 'plugins/ityxb_plugin.dart';

export 'homework_providers.dart' show homeworkVaultStoreProvider;

const homeworkAllSourceId = 'all';
const homeworkEnabledPluginsPreferenceKey = 'homework-enabled-plugins';

Future<void> _initialPluginLoad(Future<void> request) async {
  try {
    await request;
  } on DioException catch (e) {
    if (!CancelToken.isCancel(e)) rethrow;
  }
}

Set<String> _defaultEnabledIds(List<HomeworkPluginManifest> manifests) =>
    Set.unmodifiable({
      for (final manifest in manifests)
        if (manifest.enabledByDefault) manifest.id,
    });

/// 同步解析当前启用的插件集合：在 [AppStore] 尚未就绪或加载失败时安全回退到默认启用集合，
/// 避免阻塞 UI 首帧渲染。
Set<String> resolveEnabledPluginIds(
  AsyncValue<Set<String>> state,
  List<HomeworkPluginManifest> manifests,
) {
  final valid = {for (final manifest in manifests) manifest.id};
  if (state.hasValue) {
    return Set.unmodifiable(state.value!.intersection(valid));
  }
  return _defaultEnabledIds(manifests);
}

final homeworkClockProvider = Provider<DateTime Function()>(
  (_) => DateTime.now,
);

/// 扩展作业平台插件注册表：可供测试直接注入额外的 [HomeworkPlugin]。
final homeworkExtraPluginsProvider = Provider<List<HomeworkPlugin>>(
  (_) => const [],
);

List<HomeworkPlugin> _mergeExtraHomeworkPlugins(
  List<HomeworkPlugin> imported,
  List<HomeworkPlugin> extras, {
  required Set<String> reservedIds,
}) {
  final seen = <String>{...reservedIds};
  final merged = <HomeworkPlugin>[];
  for (final plugin in [...imported, ...extras]) {
    if (seen.add(plugin.manifest.id)) {
      merged.add(plugin);
    }
  }
  return List.unmodifiable(merged);
}

/// 按当前已安装并启用的套组动态装配作业平台清单；未安装任何作业套组时返回空列表 `[]`。
final homeworkPluginManifestsProvider = Provider<List<HomeworkPluginManifest>>((
  ref,
) {
  final driverConfigs = ref.watch(activeHomeworkDriverConfigsProvider);
  final reservedIds = <String>{
    if (driverConfigs.hasChaoxing) chaoxingPluginId,
    if (driverConfigs.hasItyxb) ityxbPluginId,
  };
  final merged = _mergeExtraHomeworkPlugins(
    ref.watch(importedHomeworkPluginsProvider),
    ref.watch(homeworkExtraPluginsProvider),
    reservedIds: reservedIds,
  );
  return List.unmodifiable([
    if (driverConfigs.hasChaoxing) chaoxingPluginManifest,
    if (driverConfigs.hasItyxb) ityxbPluginManifest,
    for (final plugin in merged) plugin.manifest,
  ]);
});

class HomeworkEnabledPluginsNotifier extends AsyncNotifier<Set<String>> {
  @override
  FutureOr<Set<String>> build() {
    final manifests = ref.watch(homeworkPluginManifestsProvider);
    final defaults = _defaultEnabledIds(manifests);
    final store = ref.watch(appStoreProvider.select((s) => s.value));
    if (store == null) return defaults;
    return _loadEnabledIds(store, manifests, defaults);
  }

  Future<Set<String>> _loadEnabledIds(
    AppStore store,
    List<HomeworkPluginManifest> manifests,
    Set<String> defaults,
  ) async {
    try {
      final raw = await store.readDevicePreference(
        homeworkEnabledPluginsPreferenceKey,
      );
      if (raw == null || raw.trim().isEmpty) return defaults;
      final decoded = jsonDecode(raw);
      if (decoded is! List) return defaults;
      final valid = {for (final manifest in manifests) manifest.id};
      return Set.unmodifiable({
        for (final item in decoded)
          if (item is String && valid.contains(item)) item,
      });
    } on Object {
      return defaults;
    }
  }

  bool isEnabled(String pluginId) {
    final manifests = ref.read(homeworkPluginManifestsProvider);
    return resolveEnabledPluginIds(state, manifests).contains(pluginId);
  }

  Future<void> setEnabled(String pluginId, bool enabled) async {
    final manifests = ref.read(homeworkPluginManifestsProvider);
    final valid = {for (final manifest in manifests) manifest.id};
    if (!valid.contains(pluginId)) return;
    final next = {...resolveEnabledPluginIds(state, manifests)};
    if (enabled) {
      next.add(pluginId);
    } else {
      next.remove(pluginId);
    }
    final frozen = Set<String>.unmodifiable(next);
    state = AsyncData(frozen);
    final store = ref.read(appStoreProvider).value;
    if (store != null) {
      try {
        final sorted = frozen.toList()..sort();
        await store.writeDevicePreference(
          homeworkEnabledPluginsPreferenceKey,
          jsonEncode(sorted),
        );
      } on Object {
        // 持久化失败不阻断本次开关切换。
      }
    }
  }
}

final homeworkEnabledPluginIdsProvider =
    AsyncNotifierProvider<HomeworkEnabledPluginsNotifier, Set<String>>(
      HomeworkEnabledPluginsNotifier.new,
    );

/// 仅按已安装并启用套组中的作业源动态装配运行会话；空插件状态返回 `const []`。
final homeworkPluginSessionsProvider = Provider<List<HomeworkPlatformSession>>((
  ref,
) {
  final driverConfigs = ref.watch(activeHomeworkDriverConfigsProvider);
  final reservedIds = <String>{
    if (driverConfigs.hasChaoxing) chaoxingPluginId,
    if (driverConfigs.hasItyxb) ityxbPluginId,
  };
  final extras = _mergeExtraHomeworkPlugins(
    ref.watch(importedHomeworkPluginsProvider),
    ref.watch(homeworkExtraPluginsProvider),
    reservedIds: reservedIds,
  );
  if (driverConfigs.isEmpty && extras.isEmpty) {
    return const [];
  }

  final vault = ref.watch(homeworkVaultStoreProvider);
  final clock = ref.watch(homeworkClockProvider);
  final initialStore = ref.read(appStoreProvider.select((s) => s.value));

  final genericRunners = <String, GenericHomeworkPlatformRunner>{};
  final sessions = <HomeworkPlatformSession>[
    if (driverConfigs.hasChaoxing)
      ChaoxingPlatformSession(ref.watch(chaoxingControllerProvider.notifier)),
    if (driverConfigs.hasItyxb)
      ItyxbPlatformSession(ref.watch(ityxbControllerProvider.notifier)),
    for (final plugin in extras)
      genericRunners[plugin.manifest.id] = GenericHomeworkPlatformRunner(
        plugin,
        vault: vault,
        clock: clock,
        metaStore: initialStore,
      ),
  ];

  if (initialStore != null) {
    for (final session in sessions) {
      session.attachMetaStore(initialStore);
    }
  }

  ref.listen<AppStore?>(appStoreProvider.select((s) => s.value), (_, next) {
    if (next == null) return;
    for (final session in sessions) {
      session.attachMetaStore(next);
    }
  });

  final manifests = [for (final session in sessions) session.manifest];
  final startedExtraIds = <String>{};
  void startEnabledExtras(AsyncValue<Set<String>> enabledState) {
    if (genericRunners.isEmpty) return;
    final enabledIds = resolveEnabledPluginIds(enabledState, manifests);
    for (final entry in genericRunners.entries) {
      if (enabledIds.contains(entry.key) && startedExtraIds.add(entry.key)) {
        unawaited(_initialPluginLoad(entry.value.refresh()));
      }
    }
  }

  startEnabledExtras(ref.read(homeworkEnabledPluginIdsProvider));
  ref.listen<AsyncValue<Set<String>>>(homeworkEnabledPluginIdsProvider, (
    _,
    next,
  ) {
    startEnabledExtras(next);
  });

  ref.onDispose(() {
    for (final session in sessions) {
      session.dispose();
    }
  });

  return List.unmodifiable(sessions);
});

final homeworkEnabledSessionsProvider = Provider<List<HomeworkPlatformSession>>(
  (ref) {
    final sessions = ref.watch(homeworkPluginSessionsProvider);
    if (sessions.isEmpty) return const [];
    final manifests = [for (final session in sessions) session.manifest];
    final enabledState = ref.watch(homeworkEnabledPluginIdsProvider);
    final enabledIds = resolveEnabledPluginIds(enabledState, manifests);
    return List.unmodifiable([
      for (final session in sessions)
        if (enabledIds.contains(session.manifest.id)) session,
    ]);
  },
);

final homeworkSelectedSourceIdProvider = StateProvider<String>(
  (_) => homeworkAllSourceId,
);
