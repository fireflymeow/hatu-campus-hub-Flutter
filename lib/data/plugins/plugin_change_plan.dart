part of 'plugin_manager.dart';

typedef ActivePluginHook = ({HatuPluginSuite suite, PluginHookSpec spec});

/// 同一份不可变快照生成查询、确认清单和最终写入值。
class PluginChangePlan {
  PluginChangePlan._(
    this._before,
    this._after, {
    Set<String> disabled = const {},
    Set<String> missing = const {},
    this.error,
    this._retiredHomework,
    String? removedId,
  }) : disabledSuiteIds = Set.unmodifiable(disabled),
       missingTargets = Set.unmodifiable(missing),
       // 保持对外形参名 removedId 且不扩大字段可见性，故不复用初始化形参。
       // ignore: prefer_initializing_formals
       _removedId = removedId;

  final InstalledPluginsState _before;
  final InstalledPluginsState _after;
  final String? _removedId;
  final ({String suiteId, HomeworkProviderPluginSpec spec})? _retiredHomework;
  final Set<String> disabledSuiteIds;
  final Set<String> missingTargets;
  final String? error;
  bool get canApply => missingTargets.isEmpty && error == null;
}

extension PluginStatePlans on InstalledPluginsState {
  bool contributesToHost(HatuPluginSuite suite) =>
      isSuiteEnabled(suite.id) &&
      (suite.type != HatuPluginType.academic ||
          activeTimetableSuiteId == suite.id);

  Set<String> get availableHookTargets => {
    ...hostHookTargets,
    for (final suite in suites)
      if (contributesToHost(suite))
        for (final section in suite.contributes.featureSections)
          for (final node in section.nodes)
            if (node.openHook &&
                !toggleFor(suite.id).disabledFeatureNodeIds.contains(node.id))
              featureNodeHookTarget(suite.id, node.id),
  };

  ActivePluginHook? hookFor(String target, HookChannel channel) {
    if (!availableHookTargets.contains(target)) return null;
    for (final suite in suites) {
      if (!isSuiteEnabled(suite.id)) continue;
      for (final spec in suite.contributes.hooks) {
        if (spec.target == target && spec.claims(channel)) {
          return (suite: suite, spec: spec);
        }
      }
    }
    return null;
  }

  InstalledPluginsState _withToggle(
    String id,
    SuiteToggleConfig value, {
    bool? enabled,
    String? select,
  }) => InstalledPluginsState(
    suites: enabled == null
        ? suites
        : [
            for (final s in suites)
              s.id == id ? s.copyWith(enabled: enabled) : s,
          ],
    activeTimetableSuiteId: select ?? activeTimetableSuiteId,
    toggles: {...toggles, id: value},
    repositories: repositories,
    floatingBallPosition: floatingBallPosition,
  );

  PluginChangePlan _finish(
    InstalledPluginsState next, {
    String? enabling,
    String? removedId,
    ({String suiteId, HomeworkProviderPluginSpec spec})? retiredHomework,
    Set<String> disabled = const {},
  }) {
    final affected = {...disabled};
    final activating = enabling == null ? null : next.findById(enabling);
    if (activating != null) {
      final available = availableHookTargets;
      final missing = {
        for (final hook in activating.contributes.hooks)
          if (!available.contains(hook.target)) hook.target,
      };
      if (missing.isNotEmpty) {
        return PluginChangePlan._(this, this, missing: missing);
      }
      for (final hook in activating.contributes.hooks) {
        for (final channel in HookChannel.values) {
          if (!hook.claims(channel)) continue;
          final owner = hookFor(hook.target, channel)?.suite.id;
          if (owner != null && owner != enabling) affected.add(owner);
        }
      }
      for (final id in affected) {
        next = next._withToggle(
          id,
          next.toggleFor(id).copyWith(enabled: false),
          enabled: false,
        );
      }
    }
    // 按轮剔除失去目标的整包，直到剩余提供方和依赖方形成稳定集合。
    while (true) {
      final available = next.availableHookTargets;
      final invalid = {
        for (final suite in next.suites)
          if (next.isSuiteEnabled(suite.id) &&
              suite.contributes.hooks.any((h) => !available.contains(h.target)))
            suite.id,
      };
      if (invalid.isEmpty) break;
      if (enabling != null && invalid.contains(enabling)) {
        return PluginChangePlan._(
          this,
          this,
          disabled: affected,
          missing: {
            for (final hook in activating!.contributes.hooks)
              if (!available.contains(hook.target)) hook.target,
          },
        );
      }
      for (final id in invalid) {
        affected.add(id);
        next = next._withToggle(
          id,
          next.toggleFor(id).copyWith(enabled: false),
          enabled: false,
        );
      }
    }
    return PluginChangePlan._(
      this,
      next,
      disabled: affected,
      removedId: removedId,
      retiredHomework: retiredHomework,
    );
  }

  PluginChangePlan planSetSuiteEnabled(String id, bool enabled) {
    if (findById(id) == null) return _unknown(id);
    return _finish(
      _withToggle(
        id,
        toggleFor(id).copyWith(enabled: enabled),
        enabled: enabled,
      ),
      enabling: enabled ? id : null,
    );
  }

  PluginChangePlan planSelectTimetableSuite(String id) {
    if (findById(id)?.hasTimetable != true) return _unknown(id);
    return _finish(
      _withToggle(
        id,
        toggleFor(id).copyWith(enabled: true, timetableEnabled: true),
        enabled: true,
        select: id,
      ),
    );
  }

  PluginChangePlan planSetTimetableEnabled(String id, bool enabled) {
    if (findById(id)?.hasTimetable != true) return _unknown(id);
    return _finish(
      _withToggle(id, toggleFor(id).copyWith(timetableEnabled: enabled)),
    );
  }

  PluginChangePlan planSetFeatureNodeEnabled(
    String id,
    String nodeId,
    bool enabled,
  ) {
    if (findById(id)?.contributes.featureSections
            .any((s) => s.nodes.any((n) => n.id == nodeId)) !=
        true) {
      return _unknown(nodeId);
    }
    final toggle = toggleFor(id);
    final disabled = {...toggle.disabledFeatureNodeIds};
    if (enabled) {
      disabled.remove(nodeId);
    } else {
      disabled.add(nodeId);
    }
    return _finish(
      _withToggle(id, toggle.copyWith(disabledFeatureNodeIds: disabled)),
    );
  }

  PluginChangePlan _unknown(String id) => PluginChangePlan._(
    this,
    this,
    error: _l10n.pluginChangeContributionMissing(id),
  );

  PluginChangePlan planUninstall(String id) {
    if (findById(id) == null) return _unknown(id);
    return _finish(
      InstalledPluginsState(
        suites: [
          for (final s in suites)
            if (s.id != id) s,
        ],
        toggles: Map.of(toggles)..remove(id),
        activeTimetableSuiteId: activeTimetableSuiteId,
        repositories: repositories,
        floatingBallPosition: floatingBallPosition,
      ),
      removedId: id,
    );
  }

  PluginChangePlan planInstall(HatuPluginSuite suite) {
    final id = suite.id;
    final old = findById(id);
    final c = suite.contributes;
    final platforms = {for (final p in c.homeworkProviders) p.id};
    if (suites.any(
      (s) =>
          s.id != id &&
          s.contributes.homeworkProviders.any((p) => platforms.contains(p.id)),
    )) {
      return PluginChangePlan._(
        this,
        this,
        error: _l10n.pluginChangeHomeworkOwnerExists,
      );
    }
    if (old != null && old.type != suite.type) {
      return PluginChangePlan._(
        this,
        this,
        error: _l10n.pluginChangeCategoryMismatch,
      );
    }
    final changed = old != null && _securityScope(old) != _securityScope(suite);
    final oldHomework = old?.contributes.homeworkProviders.firstOrNull;
    final nextHomework = c.homeworkProviders.firstOrNull;
    final newAcademic = old == null && suite.type == HatuPluginType.academic;
    final enabled =
        newAcademic ||
        suite.enabled &&
            (old == null ? c.hooks.isEmpty : isSuiteEnabled(id) && !changed);
    final oldToggle = toggleFor(id);
    final nextToggle = oldToggle.copyWith(
      enabled: enabled,
      disabledFeatureNodeIds: oldToggle.disabledFeatureNodeIds.intersection({
        for (final sec in c.featureSections)
          for (final n in sec.nodes) n.id,
      }),
      disabledHomeworkIds: oldToggle.disabledHomeworkIds.intersection(
        platforms,
      ),
      disabledExtensionIds: oldToggle.disabledExtensionIds.intersection({
        for (final e in c.extensions) e.id,
      }),
      preferences: {
        for (final field in suite.preferences)
          if (oldToggle.preferences.containsKey(field.key))
            field.key: oldToggle.preferences[field.key],
      },
    );
    final installed = suite.copyWith(enabled: enabled);
    return _finish(
      InstalledPluginsState(
        suites: [
          for (final s in suites) s.id == id ? installed : s,
          if (old == null) installed,
        ],
        toggles: {...toggles, id: nextToggle},
        activeTimetableSuiteId: newAcademic ? id : activeTimetableSuiteId,
        repositories: repositories,
        floatingBallPosition: floatingBallPosition,
      ),
      disabled: {if (old != null && isSuiteEnabled(id) && !enabled) id},
      retiredHomework:
          oldHomework != null && (oldHomework.id != nextHomework?.id || changed)
          ? (suiteId: id, spec: oldHomework)
          : null,
    );
  }

  Object? _canonicalSecurityValue(Object? value) {
    if (value is Map) {
      final keys = value.keys.map((k) => k.toString()).toList()..sort();
      return {for (final key in keys) key: _canonicalSecurityValue(value[key])};
    }
    if (value is List) {
      return [for (final item in value) _canonicalSecurityValue(item)];
    }
    return value;
  }

  List<String> _extractNodeSecurityUrls(
    Object? value, {
    String path = 'config',
  }) {
    final result = <String>[];
    void visit(Object? current, String currentPath) {
      if (current is Map) {
        final keys = current.keys.map((k) => k.toString()).toList()..sort();
        for (final key in keys) {
          final val = current[key];
          final nextPath = '$currentPath.$key';
          if (val is String) {
            final trimmed = val.trim();
            if (trimmed.isEmpty) continue;
            if (key == 'url' ||
                key == 'loginUrl' ||
                key == 'endpoint' ||
                key == 'fallbackUrl' ||
                key == 'deepLinkUrl' ||
                trimmed.contains('://')) {
              result.add('$nextPath=$trimmed');
            }
          } else if (val is Map || val is List) {
            visit(val, nextPath);
          }
        }
      } else if (current is List) {
        for (var i = 0; i < current.length; i++) {
          visit(current[i], '$currentPath[$i]');
        }
      }
    }

    visit(value, path);
    result.sort();
    return result;
  }

  String _securityScope(HatuPluginSuite suite) {
    final tt = suite.contributes.timetable;
    return jsonEncode({
      'permissions': suite.permissions.toSet().toList()..sort(),
      'hosts': suite.effectiveAllowedHosts.toList()..sort(),
      'timetable': tt == null
          ? null
          : {
              'driver': tt.driver,
              'webLoginUrl': tt.webLoginUrl,
              'apiBaseUrl': tt.apiBaseUrl,
              'endpoint': tt.endpoint,
              'allowedHosts': tt.allowedHosts.toSet().toList()..sort(),
              'jsScript': tt.jsScript,
              'jsProvider': tt.jsProvider,
              'jsParser': tt.jsParser,
              'jsTimer': tt.jsTimer,
              'noticeBell': tt.noticeBell == null
                  ? null
                  : {
                      'enabled': tt.noticeBell!.enabled,
                      'driver': tt.noticeBell!.driver,
                      'endpoint': tt.noticeBell!.endpoint,
                    },
            },
      'homework': [
        for (final spec in suite.contributes.homeworkProviders)
          {
            'driver': spec.driver.name,
            'login': spec.loginUrl,
            'courses': spec.coursesEndpoint,
            'tasks': spec.courseTasksEndpoint,
            'httpMethod': spec.httpMethod,
            'headers': _canonicalSecurityValue(spec.headers),
            'requestBody': _canonicalSecurityValue(spec.requestBody),
            'tasksHttpMethod': spec.tasksHttpMethod,
            'tasksHeaders': _canonicalSecurityValue(spec.tasksHeaders),
            'tasksRequestBody': _canonicalSecurityValue(spec.tasksRequestBody),
            'jsScript': spec.jsScript,
            'userAgent': spec.userAgent,
            'trustedHttpHosts': spec.trustedHttpHosts.toList()..sort(),
            'sessionCookies': spec.sessionCookies.toSet().toList()..sort(),
          },
      ],
      'featureSections': [
        for (final section in suite.contributes.featureSections)
          for (final node in section.nodes)
            {
              'id': node.id,
              'template': node.template.name,
              'driver': node.driver,
              'requiresAuth': node.requiresAuth,
              'openHook': node.openHook,
              'urls': _extractNodeSecurityUrls(node.config),
            },
      ],
      'hooks': [for (final hook in suite.contributes.hooks) hook.toJson()],
      'extensions': [
        for (final spec in suite.contributes.extensions) spec.toJson(),
      ],
      'targets': [
        for (final section in suite.contributes.featureSections)
          for (final node in section.nodes)
            if (node.openHook) node.toJson(),
      ],
    });
  }
}
