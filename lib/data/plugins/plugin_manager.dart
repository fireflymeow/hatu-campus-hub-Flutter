import 'dart:async';
import 'dart:convert';
import 'dart:ui' show Locale;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';

import '../../l10n/l10n.dart';

import '../app/app_providers.dart';
import '../homework/homework_plugin.dart';
import '../homework/homework_providers.dart';
import '../homework/homework_registry.dart' show homeworkPluginSessionsProvider;
import '../homework/homework_vault_store.dart';
import 'bundled_plugin_suites.dart' show bundledPluginSeedPreferenceKey;
import 'declarative_homework_plugin.dart';
import 'plugin_package.dart';
import 'runtime/plugin_js_sandbox.dart';
import 'runtime/plugin_timetable_store.dart';

part 'plugin_change_plan.dart';

const installedPluginsPreferenceKey = 'hatu-installed-plugins';

AppLocalizations get _l10n => lookupAppLocalizations(const Locale('zh'));

/// 悬浮球相对屏幕锚点（0.0~1.0 比例坐标）。
class FloatingBallPosition {
  const FloatingBallPosition({required this.xRatio, required this.yRatio});

  final double xRatio;
  final double yRatio;

  Map<String, dynamic> toJson() => {'xRatio': xRatio, 'yRatio': yRatio};

  static FloatingBallPosition? tryParse(Object? raw) {
    if (raw is! Map) return null;
    final x = raw['xRatio'];
    final y = raw['yRatio'];
    if (x is! num || y is! num || !x.isFinite || !y.isFinite) return null;
    return FloatingBallPosition(
      xRatio: x.toDouble().clamp(0.0, 1.0),
      yRatio: y.toDouble().clamp(0.0, 1.0),
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is FloatingBallPosition &&
          other.xRatio == xRatio &&
          other.yRatio == yRatio;

  @override
  int get hashCode => Object.hash(xRatio, yRatio);
}

/// 单个插件套组的用户细粒度开关与偏好配置。
class SuiteToggleConfig {
  SuiteToggleConfig({
    this.enabled = true,
    this.timetableEnabled = true,
    this.noticeBellEnabled = true,
    Set<String> disabledFeatureNodeIds = const {},
    Set<String> disabledHomeworkIds = const {},
    Set<String> disabledExtensionIds = const {},
    Map<String, Object?> preferences = const {},
  }) : disabledFeatureNodeIds = Set.unmodifiable(disabledFeatureNodeIds),
       disabledHomeworkIds = Set.unmodifiable(disabledHomeworkIds),
       disabledExtensionIds = Set.unmodifiable(disabledExtensionIds),
       preferences = Map.unmodifiable(preferences);

  factory SuiteToggleConfig.fromMap(Object? raw) {
    if (raw is! Map) return SuiteToggleConfig();
    final prefs = <String, Object?>{};
    if (raw['preferences'] is Map) {
      for (final entry in (raw['preferences'] as Map).entries) {
        final key = entry.key.toString().trim();
        if (key.isNotEmpty) prefs[key] = entry.value;
      }
    }
    return SuiteToggleConfig(
      enabled: raw['enabled'] is bool ? raw['enabled'] as bool : true,
      timetableEnabled: raw['timetableEnabled'] is bool
          ? raw['timetableEnabled'] as bool
          : true,
      noticeBellEnabled: raw['noticeBellEnabled'] is bool
          ? raw['noticeBellEnabled'] as bool
          : true,
      disabledFeatureNodeIds: {
        if (raw['disabledFeatureNodeIds'] is List)
          for (final item in raw['disabledFeatureNodeIds'] as List)
            if (item is String && item.trim().isNotEmpty) item.trim(),
      },
      disabledHomeworkIds: {
        if (raw['disabledHomeworkIds'] is List)
          for (final item in raw['disabledHomeworkIds'] as List)
            if (item is String && item.trim().isNotEmpty) item.trim(),
      },
      disabledExtensionIds: {
        if (raw['disabledExtensionIds'] is List)
          for (final item in raw['disabledExtensionIds'] as List)
            if (item is String && item.trim().isNotEmpty) item.trim(),
      },
      preferences: prefs,
    );
  }

  final bool enabled;
  final bool timetableEnabled;
  final bool noticeBellEnabled;
  final Set<String> disabledFeatureNodeIds;
  final Set<String> disabledHomeworkIds;
  final Set<String> disabledExtensionIds;
  final Map<String, Object?> preferences;

  SuiteToggleConfig copyWith({
    bool? enabled,
    bool? timetableEnabled,
    bool? noticeBellEnabled,
    Set<String>? disabledFeatureNodeIds,
    Set<String>? disabledHomeworkIds,
    Set<String>? disabledExtensionIds,
    Map<String, Object?>? preferences,
  }) => SuiteToggleConfig(
    enabled: enabled ?? this.enabled,
    timetableEnabled: timetableEnabled ?? this.timetableEnabled,
    noticeBellEnabled: noticeBellEnabled ?? this.noticeBellEnabled,
    disabledFeatureNodeIds:
        disabledFeatureNodeIds ?? this.disabledFeatureNodeIds,
    disabledHomeworkIds: disabledHomeworkIds ?? this.disabledHomeworkIds,
    disabledExtensionIds: disabledExtensionIds ?? this.disabledExtensionIds,
    preferences: preferences ?? this.preferences,
  );

  Map<String, dynamic> toJson() {
    final sortedNodes = disabledFeatureNodeIds.toList()..sort();
    final sortedHomework = disabledHomeworkIds.toList()..sort();
    final sortedExt = disabledExtensionIds.toList()..sort();
    return {
      'enabled': enabled,
      'timetableEnabled': timetableEnabled,
      'noticeBellEnabled': noticeBellEnabled,
      if (sortedNodes.isNotEmpty) 'disabledFeatureNodeIds': sortedNodes,
      if (sortedHomework.isNotEmpty) 'disabledHomeworkIds': sortedHomework,
      if (sortedExt.isNotEmpty) 'disabledExtensionIds': sortedExt,
      if (preferences.isNotEmpty) 'preferences': preferences,
    };
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is SuiteToggleConfig &&
          other.enabled == enabled &&
          other.timetableEnabled == timetableEnabled &&
          other.noticeBellEnabled == noticeBellEnabled &&
          setEquals(other.disabledFeatureNodeIds, disabledFeatureNodeIds) &&
          setEquals(other.disabledHomeworkIds, disabledHomeworkIds) &&
          setEquals(other.disabledExtensionIds, disabledExtensionIds) &&
          jsonEncode(other.preferences) == jsonEncode(preferences);

  @override
  int get hashCode => Object.hash(
    enabled,
    timetableEnabled,
    noticeBellEnabled,
    Object.hashAll(disabledFeatureNodeIds.toList()..sort()),
    Object.hashAll(disabledHomeworkIds.toList()..sort()),
    Object.hashAll(disabledExtensionIds.toList()..sort()),
    jsonEncode(preferences),
  );
}

/// 订阅的第三方 HTTPS 插件仓库源。
class PluginRepositorySource {
  const PluginRepositorySource({
    required this.url,
    required this.name,
    this.lastCheckedAt,
  });

  final String url;
  final String name;
  final int? lastCheckedAt;

  PluginRepositorySource copyWith({String? name, int? lastCheckedAt}) =>
      PluginRepositorySource(
        url: url,
        name: name ?? this.name,
        lastCheckedAt: lastCheckedAt ?? this.lastCheckedAt,
      );

  Map<String, dynamic> toJson() => {
    'url': url,
    'name': name,
    if (lastCheckedAt != null) 'lastCheckedAt': lastCheckedAt,
  };

  static PluginRepositorySource? tryParse(Object? raw) {
    if (raw is! Map) return null;
    final url = (raw['url'] as String?)?.trim() ?? '';
    if (!isValidHttpsUrl(url)) return null;
    final name = (raw['name'] as String?)?.trim();
    final lastCheckedAt = raw['lastCheckedAt'] is int
        ? raw['lastCheckedAt'] as int
        : null;
    return PluginRepositorySource(
      url: url,
      name: name != null && name.isNotEmpty ? name : Uri.parse(url).host,
      lastCheckedAt: lastCheckedAt,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PluginRepositorySource &&
          other.url == url &&
          other.name == name &&
          other.lastCheckedAt == lastCheckedAt;

  @override
  int get hashCode => Object.hash(url, name, lastCheckedAt);
}

/// 已启用扩展动作的扁平化投影条目。
class ActiveExtensionItem {
  ActiveExtensionItem({
    required this.suite,
    required this.spec,
    Map<String, Object?> suitePreferences = const {},
  }) : suitePreferences = Map.unmodifiable(suitePreferences);

  final HatuPluginSuite suite;
  final FeatureExtensionPluginSpec spec;
  final Map<String, Object?> suitePreferences;

  List<String> get allowedHosts =>
      List.unmodifiable({...suite.effectiveAllowedHosts, ...spec.allowedHosts});

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ActiveExtensionItem &&
          other.suite == suite &&
          other.spec == spec &&
          jsonEncode(other.suitePreferences) == jsonEncode(suitePreferences);

  @override
  int get hashCode => Object.hash(suite, spec, jsonEncode(suitePreferences));
}

/// 从已安装套组中切片出的当前激活作业源驱动描述。
class ActiveHomeworkDriverConfigs {
  ActiveHomeworkDriverConfigs({
    this.chaoxingSuite,
    this.chaoxingSpec,
    this.ityxbSuite,
    this.ityxbSpec,
    List<({HatuPluginSuite suite, HomeworkProviderPluginSpec spec})>
        genericEntries =
        const [],
    String? signature,
  }) : genericEntries = List.unmodifiable(genericEntries),
       signature =
           signature ??
           jsonEncode({
             'chaoxing': chaoxingSpec?.toJson(),
             'ityxb': ityxbSpec?.toJson(),
             'generic': [
               for (final entry in genericEntries)
                 {'suiteId': entry.suite.id, 'spec': entry.spec.toJson()},
             ],
           });

  final HatuPluginSuite? chaoxingSuite;
  final HomeworkProviderPluginSpec? chaoxingSpec;
  final HatuPluginSuite? ityxbSuite;
  final HomeworkProviderPluginSpec? ityxbSpec;
  final List<({HatuPluginSuite suite, HomeworkProviderPluginSpec spec})>
  genericEntries;
  final String signature;

  bool get hasChaoxing => chaoxingSpec != null;
  bool get hasItyxb => ityxbSpec != null;
  bool get isEmpty => !hasChaoxing && !hasItyxb && genericEntries.isEmpty;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ActiveHomeworkDriverConfigs && other.signature == signature;

  @override
  int get hashCode => signature.hashCode;
}

/// 已安装插件套组、激活课表源、细粒度开关、订阅仓库与悬浮球状态。
///
/// 默认完全空白：不预置任何学校教务、超星/传智作业或扩展按钮。
class InstalledPluginsState {
  InstalledPluginsState({
    List<HatuPluginSuite> suites = const [],
    String? activeTimetableSuiteId,
    Map<String, SuiteToggleConfig> toggles = const {},
    List<PluginRepositorySource> repositories = const [],
    this.floatingBallPosition,
  }) : suites = List.unmodifiable(suites),
       toggles = Map.unmodifiable(toggles),
       repositories = List.unmodifiable(repositories),
       activeTimetableSuiteId = _normalizeActiveTimetableId(
         suites,
         activeTimetableSuiteId,
         toggles,
       );

  const InstalledPluginsState.empty()
    : suites = const [],
      activeTimetableSuiteId = null,
      toggles = const {},
      repositories = const [],
      floatingBallPosition = null;

  static String? _normalizeActiveTimetableId(
    List<HatuPluginSuite> suites,
    String? candidate,
    Map<String, SuiteToggleConfig> toggles,
  ) {
    if (candidate != null && candidate.isNotEmpty) {
      for (final suite in suites) {
        if (suite.id == candidate &&
            suite.hasTimetable &&
            suite.enabled &&
            (toggles[suite.id]?.enabled ?? true) &&
            (toggles[suite.id]?.timetableEnabled ?? true)) {
          return suite.id;
        }
      }
    }
    return null;
  }

  final List<HatuPluginSuite> suites;
  final String? activeTimetableSuiteId;
  final Map<String, SuiteToggleConfig> toggles;
  final List<PluginRepositorySource> repositories;
  final FloatingBallPosition? floatingBallPosition;

  HatuPluginSuite? findById(String id) {
    for (final suite in suites) {
      if (suite.id == id) return suite;
    }
    return null;
  }

  SuiteToggleConfig toggleFor(String suiteId) {
    final stored = toggles[suiteId];
    if (stored != null) return stored;
    final suite = findById(suiteId);
    return SuiteToggleConfig(
      enabled:
          (suite?.enabled ?? false) &&
          (suite?.contributes.hooks.isEmpty ?? false),
    );
  }

  bool isSuiteEnabled(String suiteId) {
    final suite = findById(suiteId);
    if (suite == null) return false;
    return suite.enabled && toggleFor(suiteId).enabled;
  }

  Map<String, dynamic> toJson() => {
    if (activeTimetableSuiteId != null)
      'activeTimetableSuiteId': activeTimetableSuiteId,
    'suites': [for (final s in suites) s.toJson()],
    if (toggles.isNotEmpty)
      'toggles': {
        for (final entry in toggles.entries) entry.key: entry.value.toJson(),
      },
    if (repositories.isNotEmpty)
      'repositories': [for (final repo in repositories) repo.toJson()],
    if (floatingBallPosition != null)
      'floatingBallPosition': floatingBallPosition!.toJson(),
  };

  String toStored() => jsonEncode(toJson());

  static InstalledPluginsState fromStored(String? raw) {
    if (raw == null || raw.trim().isEmpty || exceedsJsonNestingDepth(raw)) {
      return InstalledPluginsState();
    }
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return InstalledPluginsState();

      final rawSuites = decoded['suites'];
      final suites = <HatuPluginSuite>[];
      final seenIds = <String>{};
      final platforms = <String>{};
      if (rawSuites is List) {
        for (final item in rawSuites) {
          if (item is Map) {
            final parsed = HatuPluginSuite.tryParseMap(item);
            final suite = parsed.suite;
            if (suite != null &&
                !seenIds.contains(suite.id) &&
                !suite.contributes.homeworkProviders.any(
                  (p) => platforms.contains(p.id),
                )) {
              seenIds.add(suite.id);
              platforms.addAll(
                suite.contributes.homeworkProviders.map((p) => p.id),
              );
              suites.add(suite);
            }
          }
        }
      }

      final toggles = <String, SuiteToggleConfig>{};
      if (decoded['toggles'] is Map) {
        for (final entry in (decoded['toggles'] as Map).entries) {
          final id = entry.key.toString();
          if (seenIds.contains(id)) {
            toggles[id] = SuiteToggleConfig.fromMap(entry.value);
          }
        }
      }

      final repos = <PluginRepositorySource>[];
      final seenRepoUrls = <String>{};
      if (decoded['repositories'] is List) {
        for (final item in decoded['repositories'] as List) {
          final parsedRepo = PluginRepositorySource.tryParse(item);
          if (parsedRepo != null && seenRepoUrls.add(parsedRepo.url)) {
            repos.add(parsedRepo);
          }
        }
      }

      final ballPos = FloatingBallPosition.tryParse(
        decoded['floatingBallPosition'],
      );
      final rawActive = decoded['activeTimetableSuiteId'] as String?;

      return InstalledPluginsState(
        suites: suites,
        activeTimetableSuiteId: rawActive?.trim(),
        toggles: toggles,
        repositories: repos,
        floatingBallPosition: ballPos,
      );
    } on FormatException {
      return InstalledPluginsState();
    } on Object {
      return InstalledPluginsState();
    }
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is InstalledPluginsState &&
          other.activeTimetableSuiteId == activeTimetableSuiteId &&
          listEquals(other.suites, suites) &&
          mapEquals(other.toggles, toggles) &&
          listEquals(other.repositories, repositories) &&
          other.floatingBallPosition == floatingBallPosition;

  @override
  int get hashCode => Object.hash(
    activeTimetableSuiteId,
    Object.hashAll(suites),
    jsonEncode({for (final e in toggles.entries) e.key: e.value.toJson()}),
    Object.hashAll(repositories),
    floatingBallPosition,
  );
}

class InstalledPluginsNotifier extends AsyncNotifier<InstalledPluginsState> {
  Future<void> _pendingWrite = Future.value();

  @override
  Future<InstalledPluginsState> build() async {
    final store = await ref.watch(appStoreProvider.future);
    final raw = await store.readDevicePreference(installedPluginsPreferenceKey);
    return InstalledPluginsState.fromStored(raw);
  }

  Future<void> _mutate(
    FutureOr<InstalledPluginsState> Function(InstalledPluginsState current)
    transform,
  ) {
    final write = _pendingWrite.then((_) async {
      if (!ref.mounted) return;
      final current = await future;
      if (!ref.mounted) return;
      final next = await transform(current);
      if (next != current) {
        final store = await ref.read(appStoreProvider.future);
        await store.writeDevicePreference(
          installedPluginsPreferenceKey,
          next.toStored(),
        );
        if (ref.mounted) state = AsyncData(next);
      }
    });
    _pendingWrite = write.then<void>(
      (_) {},
      onError: (Object _, StackTrace _) {},
    );
    return write;
  }

  Future<void> applyPlan(PluginChangePlan plan, {HomeworkVaultStore? vault}) =>
      _commit((_) => plan, confirmed: true, vault: vault);

  Future<void> installBundledSuites(List<HatuPluginSuite> suites) async {
    var installed = false;
    await _mutate((current) async {
      if (current != const InstalledPluginsState.empty()) return current;
      final store = await ref.read(appStoreProvider.future);
      if (await store.readDevicePreference(bundledPluginSeedPreferenceKey) !=
              null ||
          await store.readDevicePreference(installedPluginsPreferenceKey) !=
              null) {
        return current;
      }
      var next = current;
      for (final suite in suites) {
        final plan = next.planInstall(suite);
        if (!plan.canApply) throw StateError(plan.error ?? suite.id);
        next = plan._after;
      }
      installed = next != current;
      return next;
    });
    if (installed && ref.mounted) {
      final store = await ref.read(appStoreProvider.future);
      await store.writeDevicePreference(bundledPluginSeedPreferenceKey, '1');
    }
  }

  Future<void> _commit(
    PluginChangePlan Function(InstalledPluginsState) makePlan, {
    bool confirmed = false,
    HomeworkVaultStore? vault,
  }) {
    return _mutate((current) async {
      final plan = makePlan(current);
      if (!identical(plan._before, current)) {
        throw StateError(_l10n.pluginManagerStateChanged);
      }
      if (!plan.canApply) {
        throw StateError(
          plan.error ??
              _l10n.pluginManagerMissingHookTargets(
                plan.missingTargets.join('、'),
              ),
        );
      }
      if (!confirmed && plan.disabledSuiteIds.isNotEmpty) {
        throw StateError(_l10n.pluginManagerConfirmDisableRequired);
      }
      final id = plan._removedId;
      final retired = plan._retiredHomework;
      if (id == null && retired == null) return plan._after;
      final suiteId = id ?? retired!.suiteId;
      final oldSuite = current.findById(suiteId)!;
      final oldHomework =
          retired?.spec ?? oldSuite.contributes.homeworkProviders.firstOrNull;
      // 先停用并保留清单，清理失败或进程退出后仍可再次卸载。
      final toggle = current.toggleFor(suiteId);
      final disabled = id != null || !plan._after.isSuiteEnabled(suiteId)
          ? current.planSetSuiteEnabled(suiteId, false)._after
          : current._withToggle(
              suiteId,
              toggle.copyWith(
                disabledHomeworkIds: {
                  ...toggle.disabledHomeworkIds,
                  oldHomework!.id,
                },
              ),
            );
      final store = await ref.read(appStoreProvider.future);
      if (disabled != current) {
        await store.writeDevicePreference(
          installedPluginsPreferenceKey,
          disabled.toStored(),
        );
        if (!ref.mounted) throw StateError('Plugin manager disposed');
        state = AsyncData(disabled);
      }
      if (oldHomework != null) {
        // 先应用停用状态，让旧运行器取消在途任务，再等待保险库串行清理。
        ref.invalidate(homeworkPluginSessionsProvider);
        switch (oldHomework.driver) {
          case HomeworkDriverKind.chaoxing:
            ref.invalidate(chaoxingControllerProvider);
          case HomeworkDriverKind.ityxb:
            ref.invalidate(ityxbControllerProvider);
          case HomeworkDriverKind.declarative:
          case HomeworkDriverKind.js:
            break;
        }
        final homeworkVault =
            vault ?? ref.read<HomeworkVaultStore>(homeworkVaultStoreProvider);
        await homeworkVault.clearPlugin(oldHomework.id);
      }
      if (id != null) {
        if (oldSuite.type == HatuPluginType.academic) {
          await store.clearAcademicSuiteData(
            id,
            ref.read(reminderPlatformProvider),
          );
        }
        if (oldSuite.hasTimetable) {
          await store.deleteDevicePreference(pluginTimetableStorageKey(id));
        }
      }
      return plan._after;
    });
  }

  Future<void> install(HatuPluginSuite suite) =>
      _commit((s) => s.planInstall(suite));
  Future<void> uninstall(String id, {HomeworkVaultStore? vault}) =>
      _commit((s) => s.planUninstall(id), vault: vault);
  Future<void> setSuiteEnabled(String id, bool enabled) =>
      _commit((s) => s.planSetSuiteEnabled(id, enabled));
  Future<void> selectTimetableSuite(String id) =>
      _commit((s) => s.planSelectTimetableSuite(id));
  Future<void> setTimetableEnabled(String id, bool enabled) =>
      _commit((s) => s.planSetTimetableEnabled(id, enabled));

  Future<void> setNoticeBellEnabled(String suiteId, bool enabled) =>
      _updateSuiteToggle(
        suiteId,
        (t) => t.copyWith(noticeBellEnabled: enabled),
      );

  Future<void> setFeatureNodeEnabled(
    String suiteId,
    String nodeId,
    bool enabled,
  ) => _commit((s) => s.planSetFeatureNodeEnabled(suiteId, nodeId, enabled));

  Future<void> setHomeworkEnabled(
    String suiteId,
    String providerId,
    bool enabled,
  ) => _updateSuiteToggle(suiteId, (t) {
    final next = Set<String>.from(t.disabledHomeworkIds);
    if (enabled) {
      next.remove(providerId);
    } else {
      next.add(providerId);
    }
    return t.copyWith(disabledHomeworkIds: next);
  });

  Future<void> setExtensionEnabled(
    String suiteId,
    String extensionId,
    bool enabled,
  ) => _updateSuiteToggle(suiteId, (t) {
    final next = Set<String>.from(t.disabledExtensionIds);
    if (enabled) {
      next.remove(extensionId);
    } else {
      next.add(extensionId);
    }
    return t.copyWith(disabledExtensionIds: next);
  });

  Future<void> updatePreference(String suiteId, String key, Object? value) =>
      _updateSuiteToggle(suiteId, (t) {
        final nextPrefs = Map<String, Object?>.from(t.preferences);
        if (value == null) {
          nextPrefs.remove(key);
        } else {
          nextPrefs[key] = value;
        }
        return t.copyWith(preferences: nextPrefs);
      });

  Future<void> addRepository(PluginRepositorySource repo) => _mutate((current) {
    if (!isValidHttpsUrl(repo.url)) return current;
    final next = [
      for (final item in current.repositories)
        if (item.url != repo.url) item,
      repo,
    ];
    return InstalledPluginsState(
      suites: current.suites,
      activeTimetableSuiteId: current.activeTimetableSuiteId,
      toggles: current.toggles,
      repositories: next,
      floatingBallPosition: current.floatingBallPosition,
    );
  });

  Future<void> removeRepository(String url) => _mutate((current) {
    final next = [
      for (final item in current.repositories)
        if (item.url != url) item,
    ];
    if (next.length == current.repositories.length) return current;
    return InstalledPluginsState(
      suites: current.suites,
      activeTimetableSuiteId: current.activeTimetableSuiteId,
      toggles: current.toggles,
      repositories: next,
      floatingBallPosition: current.floatingBallPosition,
    );
  });

  Future<void> saveFloatingBallPosition(double xRatio, double yRatio) =>
      _mutate((current) {
        final pos = FloatingBallPosition(
          xRatio: xRatio.clamp(0.0, 1.0),
          yRatio: yRatio.clamp(0.0, 1.0),
        );
        return InstalledPluginsState(
          suites: current.suites,
          activeTimetableSuiteId: current.activeTimetableSuiteId,
          toggles: current.toggles,
          repositories: current.repositories,
          floatingBallPosition: pos,
        );
      });

  Future<void> _updateSuiteToggle(
    String suiteId,
    SuiteToggleConfig Function(SuiteToggleConfig current) updater,
  ) => _mutate((current) {
    if (current.findById(suiteId) == null) return current;
    final nextToggles = Map<String, SuiteToggleConfig>.from(current.toggles);
    nextToggles[suiteId] = updater(current.toggleFor(suiteId));
    return InstalledPluginsState(
      suites: current.suites,
      activeTimetableSuiteId: current.activeTimetableSuiteId,
      toggles: nextToggles,
      repositories: current.repositories,
      floatingBallPosition: current.floatingBallPosition,
    );
  });
}

final installedPluginsProvider =
    AsyncNotifierProvider<InstalledPluginsNotifier, InstalledPluginsState>(
      InstalledPluginsNotifier.new,
    );

class _SuiteSignatureSlice {
  const _SuiteSignatureSlice(this.suite, this.signature);

  final HatuPluginSuite? suite;
  final String signature;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is _SuiteSignatureSlice && other.signature == signature;

  @override
  int get hashCode => signature.hashCode;
}

class _FeatureSlice {
  const _FeatureSlice(this.sections, this.signature);

  final List<ResolvedFeatureSection> sections;
  final String signature;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is _FeatureSlice && other.signature == signature;

  @override
  int get hashCode => signature.hashCode;
}

class _PackageListSlice {
  const _PackageListSlice(this.entries, this.signature);

  final List<({HatuPluginSuite suite, HomeworkProviderPluginSpec spec})>
  entries;
  final String signature;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is _PackageListSlice && other.signature == signature;

  @override
  int get hashCode => signature.hashCode;
}

class _ExtensionListSlice {
  const _ExtensionListSlice(this.items, this.signature);

  final List<ActiveExtensionItem> items;
  final String signature;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is _ExtensionListSlice && other.signature == signature;

  @override
  int get hashCode => signature.hashCode;
}

/// 当前激活的课表/教务套组（必须全局启用且课表子开关开启）。
final activeTimetableSuiteProvider = Provider<HatuPluginSuite?>((ref) {
  final slice = ref.watch(
    installedPluginsProvider.select((asyncState) {
      final state = asyncState.value;
      if (state == null || state.activeTimetableSuiteId == null) {
        return const _SuiteSignatureSlice(null, '');
      }
      final suite = state.findById(state.activeTimetableSuiteId!);
      if (suite == null || !suite.hasTimetable) {
        return const _SuiteSignatureSlice(null, '');
      }
      final toggle = state.toggleFor(suite.id);
      if (!suite.enabled || !toggle.enabled || !toggle.timetableEnabled) {
        return const _SuiteSignatureSlice(null, '');
      }
      return _SuiteSignatureSlice(
        suite,
        jsonEncode({
          'id': suite.id,
          'tt': suite.contributes.timetable?.toJson(),
          'hosts': suite.effectiveAllowedHosts,
          'notice': toggle.noticeBellEnabled,
        }),
      );
    }),
  );
  return slice.suite;
});

/// 当前激活课表套组的实机合规状态报告（优先读取已落盘抓取结果，否则校验静态内置数据）。
final activeTimetableComplianceProvider = Provider<TimetableValidationReport?>((
  ref,
) {
  final stored = ref.watch(pluginTimetableProvider).value;
  if (stored != null) return stored.report;
  final activeSuite = ref.watch(activeTimetableSuiteProvider);
  final staticData = activeSuite?.contributes.timetable?.staticData;
  if (staticData == null) return null;
  return TimetableSpecValidator.validate(staticData);
});

/// 当前激活课表是否允许展示顶栏站内通知铃铛。
final timetableNoticeBellEnabledProvider = Provider<bool>((ref) {
  return ref.watch(
    installedPluginsProvider.select((asyncState) {
      final state = asyncState.value;
      final activeId = state?.activeTimetableSuiteId;
      if (state == null || activeId == null) return false;
      final suite = state.findById(activeId);
      if (suite == null) return false;
      final toggle = state.toggleFor(activeId);
      if (!suite.enabled || !toggle.enabled || !toggle.timetableEnabled) {
        return false;
      }
      final bell = suite.contributes.timetable?.noticeBell;
      return bell != null && bell.enabled && toggle.noticeBellEnabled;
    }),
  );
});

/// 当前已启用套组贡献的全部可渲染功能分组（按 `section.order` 排序并过滤关闭节点与空分组）。
final activeFeatureSectionsProvider = Provider<List<ResolvedFeatureSection>>((
  ref,
) {
  final slice = ref.watch(
    installedPluginsProvider.select((asyncState) {
      final state = asyncState.value;
      if (state == null) return const _FeatureSlice([], '');
      final rawEntries =
          <({int order, int suiteIdx, ResolvedFeatureSection sec})>[];
      final sigList = <Object?>[];
      for (var sIdx = 0; sIdx < state.suites.length; sIdx++) {
        final suite = state.suites[sIdx];
        final toggle = state.toggleFor(suite.id);
        if (!state.contributesToHost(suite) ||
            suite.contributes.featureSections.isEmpty) {
          continue;
        }
        final resolvedPrefs = <String, Object?>{
          for (final field in suite.preferences)
            if (field.defaultValue != null) field.key: field.defaultValue,
          ...toggle.preferences,
        };
        final hosts = suite.effectiveAllowedHosts;
        for (final section in suite.contributes.featureSections) {
          final visibleNodes = <ResolvedFeatureNode>[
            for (final node in section.nodes)
              if (!toggle.disabledFeatureNodeIds.contains(node.id))
                ResolvedFeatureNode(
                  suiteId: suite.id,
                  suiteName: suite.name,
                  sectionId: section.id,
                  sectionTitle: section.title,
                  node: node,
                  allowedHosts: hosts,
                  suitePreferences: resolvedPrefs,
                ),
          ];
          if (visibleNodes.isEmpty) continue;
          final resolvedSection = ResolvedFeatureSection(
            suiteId: suite.id,
            suiteName: suite.name,
            section: section,
            nodes: visibleNodes,
            allowedHosts: hosts,
            suitePreferences: resolvedPrefs,
          );
          rawEntries.add((
            order: section.order,
            suiteIdx: sIdx,
            sec: resolvedSection,
          ));
          sigList.add({
            'suiteId': suite.id,
            'section': section.toJson(),
            'disabled': toggle.disabledFeatureNodeIds.toList()..sort(),
            'prefs': resolvedPrefs,
          });
        }
      }
      if (rawEntries.isEmpty) return const _FeatureSlice([], '');
      rawEntries.sort((a, b) {
        final cmp = a.order.compareTo(b.order);
        return cmp != 0 ? cmp : a.suiteIdx.compareTo(b.suiteIdx);
      });
      return _FeatureSlice(
        List.unmodifiable([for (final entry in rawEntries) entry.sec]),
        jsonEncode(sigList),
      );
    }),
  );
  return slice.sections;
});

/// 精细切片订阅当前激活套组下的作业供应商驱动配置（与非作业开关严格解耦）。
final activeHomeworkDriverConfigsProvider =
    Provider<ActiveHomeworkDriverConfigs>((ref) {
      return ref.watch(
        installedPluginsProvider.select((asyncState) {
          final state = asyncState.value;
          if (state == null) return ActiveHomeworkDriverConfigs();
          HatuPluginSuite? chaoxingSuite;
          HomeworkProviderPluginSpec? chaoxingSpec;
          HatuPluginSuite? ityxbSuite;
          HomeworkProviderPluginSpec? ityxbSpec;
          final genericEntries =
              <({HatuPluginSuite suite, HomeworkProviderPluginSpec spec})>[];
          final seenGenericIds = <String>{};

          for (final suite in state.suites) {
            final toggle = state.toggleFor(suite.id);
            if (!suite.enabled || !toggle.enabled) continue;
            for (final spec in suite.contributes.homeworkProviders) {
              if (toggle.disabledHomeworkIds.contains(spec.id)) continue;
              switch (spec.driver) {
                case HomeworkDriverKind.chaoxing:
                  chaoxingSuite ??= suite;
                  chaoxingSpec ??= spec;
                case HomeworkDriverKind.ityxb:
                  ityxbSuite ??= suite;
                  ityxbSpec ??= spec;
                case HomeworkDriverKind.declarative:
                case HomeworkDriverKind.js:
                  final effectiveId = spec.id.isNotEmpty ? spec.id : suite.id;
                  if (seenGenericIds.add(effectiveId)) {
                    genericEntries.add((suite: suite, spec: spec));
                  }
              }
            }
          }
          return ActiveHomeworkDriverConfigs(
            chaoxingSuite: chaoxingSuite,
            chaoxingSpec: chaoxingSpec,
            ityxbSuite: ityxbSuite,
            ityxbSpec: ityxbSpec,
            genericEntries: genericEntries,
          );
        }),
      );
    });

/// 将启用的声明式 / JS 作业源转换为可运行的 [HomeworkPlugin] 列表，并通过 JSON 签名避免无关重建。
final importedHomeworkPluginsProvider = Provider<List<HomeworkPlugin>>((ref) {
  final slice = ref.watch(
    installedPluginsProvider.select((asyncState) {
      final state = asyncState.value;
      if (state == null) return const _PackageListSlice([], '');
      final entries =
          <({HatuPluginSuite suite, HomeworkProviderPluginSpec spec})>[];
      final seenIds = <String>{};
      for (final suite in state.suites) {
        final toggle = state.toggleFor(suite.id);
        if (!suite.enabled || !toggle.enabled) continue;
        for (final spec in suite.contributes.homeworkProviders) {
          if (toggle.disabledHomeworkIds.contains(spec.id)) continue;
          if (spec.driver == HomeworkDriverKind.chaoxing ||
              spec.driver == HomeworkDriverKind.ityxb) {
            continue;
          }
          final effectiveId = spec.id.isNotEmpty ? spec.id : suite.id;
          if (seenIds.add(effectiveId)) {
            entries.add((suite: suite, spec: spec));
          }
        }
      }
      if (entries.isEmpty) return const _PackageListSlice([], '');
      return _PackageListSlice(
        List.unmodifiable(entries),
        jsonEncode([
          for (final entry in entries)
            {'suiteId': entry.suite.id, 'spec': entry.spec.toJson()},
        ]),
      );
    }),
  );
  if (slice.entries.isEmpty) return const [];
  final plugins = List<HomeworkPlugin>.unmodifiable([
    for (final entry in slice.entries)
      entry.spec.driver == HomeworkDriverKind.js
          ? JsHomeworkPlugin(entry.suite, spec: entry.spec)
          : DeclarativeHomeworkPlugin(entry.suite, spec: entry.spec),
  ]);
  ref.onDispose(() {
    for (final plugin in plugins) {
      if (plugin is JsHomeworkPlugin) {
        unawaited(plugin.dispose());
      }
    }
  });
  return plugins;
});

/// 当前所有已启用的功能增强扩展项（跨套组扁平化）。
final activeExtensionPluginsProvider = Provider<List<ActiveExtensionItem>>((
  ref,
) {
  final slice = ref.watch(
    installedPluginsProvider.select((asyncState) {
      final state = asyncState.value;
      if (state == null) return const _ExtensionListSlice([], '');
      final items = <ActiveExtensionItem>[];
      for (final suite in state.suites) {
        final toggle = state.toggleFor(suite.id);
        if (!state.contributesToHost(suite)) continue;
        final resolvedPrefs = <String, Object?>{
          for (final field in suite.preferences)
            if (field.defaultValue != null) field.key: field.defaultValue,
          ...toggle.preferences,
        };
        for (final ext in suite.contributes.extensions) {
          if (!toggle.disabledExtensionIds.contains(ext.id)) {
            items.add(
              ActiveExtensionItem(
                suite: suite,
                spec: ext,
                suitePreferences: resolvedPrefs,
              ),
            );
          }
        }
      }
      if (items.isEmpty) return const _ExtensionListSlice([], '');
      return _ExtensionListSlice(
        List.unmodifiable(items),
        jsonEncode([
          for (final item in items)
            {
              'suiteId': item.suite.id,
              'hosts': item.allowedHosts,
              'prefs': item.suitePreferences,
              'spec': item.spec.toJson(),
            },
        ]),
      );
    }),
  );
  return slice.items;
});

/// 挂载在作业页顶栏的扩展入口。
final homeworkBarExtensionsProvider = Provider<List<ActiveExtensionItem>>((
  ref,
) {
  final all = ref.watch(activeExtensionPluginsProvider);
  return List.unmodifiable([
    for (final item in all)
      if (item.spec.mount == ExtensionMountPoint.homeworkAction) item,
  ]);
});

/// 挂载在课表页顶栏的扩展入口。
final timetableBarExtensionsProvider = Provider<List<ActiveExtensionItem>>((
  ref,
) {
  final all = ref.watch(activeExtensionPluginsProvider);
  return List.unmodifiable([
    for (final item in all)
      if (item.spec.mount == ExtensionMountPoint.timetableAction) item,
  ]);
});

/// 挂载在日程页顶栏的扩展项。
final scheduleBarExtensionsProvider = Provider<List<ActiveExtensionItem>>((
  ref,
) {
  final all = ref.watch(activeExtensionPluginsProvider);
  return List.unmodifiable([
    for (final item in all)
      if (item.spec.mount == ExtensionMountPoint.scheduleAction) item,
  ]);
});

/// 挂载在成绩页顶栏的扩展项。
final gradesBarExtensionsProvider = Provider<List<ActiveExtensionItem>>((ref) {
  final all = ref.watch(activeExtensionPluginsProvider);
  return List.unmodifiable([
    for (final item in all)
      if (item.spec.mount == ExtensionMountPoint.gradesAction) item,
  ]);
});

/// 所有已启用的全局悬浮球扩展项列表。
final floatingBallExtensionsProvider = Provider<List<ActiveExtensionItem>>((
  ref,
) {
  final all = ref.watch(activeExtensionPluginsProvider);
  return List.unmodifiable([
    for (final item in all)
      if (item.spec.mount == ExtensionMountPoint.floatingBall) item,
  ]);
});

/// 用户已订阅的第三方仓库列表。
final pluginRepositoriesProvider = Provider<List<PluginRepositorySource>>((
  ref,
) {
  return ref.watch(
    installedPluginsProvider.select(
      (asyncState) => asyncState.value?.repositories ?? const [],
    ),
  );
});

/// 悬浮球持久化位置。
final floatingBallPositionProvider = Provider<FloatingBallPosition?>((ref) {
  return ref.watch(
    installedPluginsProvider.select(
      (asyncState) => asyncState.value?.floatingBallPosition,
    ),
  );
});

/// 非强智课表（`aischedule_js` / `static` / `declarative`）当前查看周次覆盖。
final pluginSelectedWeekProvider = StateProvider<int?>((ref) {
  ref.watch(activeTimetableSuiteProvider.select((s) => s?.id));
  return null;
});
