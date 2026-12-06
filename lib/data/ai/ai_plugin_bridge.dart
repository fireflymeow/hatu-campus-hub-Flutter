import 'dart:convert';
import 'dart:math';
import 'dart:ui' show Locale;

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/l10n.dart';
import '../plugins/plugin_manager.dart';
import '../plugins/plugin_package.dart';
import 'ai_assistant_models.dart';
import 'ai_conversation_models.dart';

AppLocalizations get _l10n => lookupAppLocalizations(const Locale('zh'));

/// 单次本地工具或插件工具执行返回（脱敏 JSON 文本 + 可选伴随服务卡片）。
class AiToolExecutionOutcome {
  const AiToolExecutionOutcome({required this.result, this.cards = const []});

  final AiToolResult result;
  final List<AiServiceCard> cards;
}

/// 面向可插拔智能体能力的统一工具协议。
abstract interface class AiToolPlugin {
  String get id;
  bool isEnabled(Ref ref);
  List<AiToolSpec> buildToolSpecs(Ref ref);
  String? buildSystemPromptSection(Ref ref);
  Future<AiToolExecutionOutcome?> tryExecute(
    Ref ref,
    AiToolCall call, {
    required DateTime Function() now,
    CancelToken? cancelToken,
  });
}

/// 外部扩展 AI 工具注册入口（可供其他模块声明式注入额外工具与系统提示段）。
final aiExternalToolPluginsProvider = Provider<List<AiToolPlugin>>(
  (_) => const [],
);

/// 湖应通 Schema v2 插件套组生态与 AI 超级助手的桥接工具插件。
///
/// 严格遵守 `HatuPluginSuite.enabled` 与 `SuiteToggleConfig` 细粒度开关，
/// 仅暴露已启用能力、脱敏偏好与受控模板静态内容，绝不泄露密钥或脚本源码。
class HatuSuiteBridgeToolPlugin implements AiToolPlugin {
  const HatuSuiteBridgeToolPlugin();

  static const String pluginId = 'hatu.builtin.suite_bridge';

  static final Random _random = Random.secure();

  static const int _maxGuideBlocks = 20;
  static const int _maxListItems = 25;
  static const int _maxSuitesOutput = 20;
  static const int _maxFeatureNodesOutput = 40;
  static const int _maxExtensionsOutput = 30;

  static const List<String> _sensitivePrefTokens = [
    'password',
    'token',
    'cookie',
    'secret',
    'key',
  ];

  static const List<AiToolSpec> specs = [
    AiToolSpec(
      name: 'query_plugin_capabilities',
      description:
          '只读查询当前已安装且已启用的 Schema v2 插件、功能节点、作业源与扩展动作。'
          '当传入 node_id 或带关键词搜索 features 时，自动提取指南页（guidePage）与列表页（queryList/filterAction）的静态内容。',
      parametersSchema: {
        'type': 'object',
        'properties': {
          'domain': {
            'type': 'string',
            'enum': ['all', 'suites', 'features', 'homework', 'extensions'],
            'description': '查询能力域，默认 all',
          },
          'keyword': {
            'type': 'string',
            'description': '关键词过滤（匹配插件名、功能标题或静态内容条目）',
          },
          'node_id': {
            'type': 'string',
            'description': '精确读取指定已启用功能节点的详情与静态内容（可选）',
          },
        },
      },
    ),
    AiToolSpec(
      name: 'invoke_plugin_capability',
      description:
          '生成插件交互动作卡片（打开功能节点、执行已启用扩展动作、或引导前往「设置 → 插件」管理中心）。'
          '严禁执行或暴露未安装或已关闭的插件能力。',
      parametersSchema: {
        'type': 'object',
        'required': ['action_kind'],
        'properties': {
          'action_kind': {
            'type': 'string',
            'enum': [
              'open_feature_node',
              'run_extension',
              'open_plugin_center',
            ],
            'description': '动作卡片类型',
          },
          'target_id': {
            'type': 'string',
            'description':
                '目标功能节点 id 或扩展项 id（open_feature_node / run_extension 必填）',
          },
          'suite_id': {
            'type': 'string',
            'description': '所属插件 id（多个插件存在同名 id 时用于消歧）',
          },
          'reason': {'type': 'string', 'description': '展示给用户的快捷说明副标题（可选）'},
        },
      },
    ),
  ];

  @override
  String get id => pluginId;

  @override
  bool isEnabled(Ref ref) => true;

  @override
  List<AiToolSpec> buildToolSpecs(Ref ref) => specs;

  @override
  String? buildSystemPromptSection(Ref ref) {
    final pluginsState = ref.read(installedPluginsProvider).value;
    if (pluginsState == null || pluginsState.suites.isEmpty) {
      return '当前插件能力状态：尚未安装任何 Schema v2 插件。'
          '若用户需要教务查询、第三方作业平台、校历指南或导出扩展，'
          '可调用 invoke_plugin_capability(action_kind: "open_plugin_center") '
          '生成快捷入口，引导前往「设置 → 插件」导入插件。';
    }

    final enabledSuites = [
      for (final suite in pluginsState.suites)
        if (pluginsState.isSuiteEnabled(suite.id)) suite,
    ];
    if (enabledSuites.isEmpty) {
      return '当前插件能力状态：已安装 ${pluginsState.suites.length} 个插件，但目前均已停用。'
          '若用户需使用插件能力，可提醒并在必要时调用 '
          'invoke_plugin_capability(action_kind: "open_plugin_center") 引导前往插件中心开启。';
    }

    final activeTimetable = ref.read(activeTimetableSuiteProvider);
    final featureSections = ref.read(activeFeatureSectionsProvider);
    final hwConfigs = ref.read(activeHomeworkDriverConfigsProvider);
    final extensions = ref.read(activeExtensionPluginsProvider);

    final hwLabels = <String>[
      if (hwConfigs.hasChaoxing)
        '${hwConfigs.chaoxingSpec?.name.isNotEmpty == true ? hwConfigs.chaoxingSpec!.name : '学习通'}(chaoxing)',
      if (hwConfigs.hasItyxb)
        '${hwConfigs.ityxbSpec?.name.isNotEmpty == true ? hwConfigs.ityxbSpec!.name : '传智'}(ityxb)',
      for (final entry in hwConfigs.genericEntries)
        '${entry.spec.name.isNotEmpty ? entry.spec.name : entry.spec.id}(${entry.spec.id})',
    ];

    final featureNodes = <ResolvedFeatureNode>[
      for (final sec in featureSections) ...sec.nodes,
    ];
    final nodePreview = [
      for (final n in featureNodes.take(16))
        '${n.node.title}(id=${n.node.id}, template=${n.node.template.name})',
    ];
    final extPreview = [
      for (final ext in extensions.take(12))
        '${ext.spec.label}(id=${ext.spec.id}, action=${ext.spec.action.name})',
    ];

    final buf = StringBuffer()
      ..writeln('当前已安装并启用的插件能力摘要（仅限已开启节点）：')
      ..writeln(
        '- 已启用插件（${enabledSuites.length} 个）：'
        '${enabledSuites.map((s) => '${s.name}(v${s.version})').join('、')}',
      )
      ..writeln(
        '- 激活课表插件：'
        '${activeTimetable != null ? '${activeTimetable.name}（驱动：${activeTimetable.contributes.timetable?.driver}）' : '未启用'}',
      )
      ..writeln('- 已启用作业源：${hwLabels.isEmpty ? '无' : hwLabels.join('、')}')
      ..writeln(
        '- 已启用功能节点（共 ${featureNodes.length} 项）：'
        '${nodePreview.isEmpty ? '无' : nodePreview.join('；')}'
        '${featureNodes.length > 16 ? ' 等' : ''}',
      )
      ..writeln(
        '- 已启用扩展动作（共 ${extensions.length} 项）：'
        '${extPreview.isEmpty ? '无' : extPreview.join('；')}'
        '${extensions.length > 12 ? ' 等' : ''}',
      )
      ..write(
        '提示：如需读取插件指南/校历/常用电话等静态内容或完整能力清单，'
        '请调用 query_plugin_capabilities；如需引导用户打开功能页、执行导出/快捷扩展或打开插件中心，'
        '请调用 invoke_plugin_capability 生成交互卡片。',
      );
    return buf.toString();
  }

  @override
  Future<AiToolExecutionOutcome?> tryExecute(
    Ref ref,
    AiToolCall call, {
    required DateTime Function() now,
    CancelToken? cancelToken,
  }) async {
    switch (call.name) {
      case 'query_plugin_capabilities':
        return _queryCapabilities(ref, call);
      case 'invoke_plugin_capability':
        return _invokeCapability(ref, call, now: now);
      default:
        return null;
    }
  }

  Future<AiToolExecutionOutcome> _queryCapabilities(
    Ref ref,
    AiToolCall call,
  ) async {
    final args = call.decodeArguments();
    final domain = (_asString(args['domain']) ?? 'all').toLowerCase();
    const validDomains = {
      'all',
      'suites',
      'features',
      'homework',
      'extensions',
    };
    if (!validDomains.contains(domain)) {
      return _errOutcome(
        call,
        '无效的 domain：$domain（仅支持 all / suites / features / homework / extensions）',
      );
    }
    final keyword = _asString(args['keyword']) ?? '';
    final nodeId = _asString(args['node_id']) ?? '';

    final pluginsState =
        ref.read(installedPluginsProvider).value ??
        await ref.read(installedPluginsProvider.future);
    if (!ref.mounted) {
      return _errOutcome(call, '已取消');
    }

    final featureSections = ref.read(activeFeatureSectionsProvider);
    final hwConfigs = ref.read(activeHomeworkDriverConfigsProvider);
    final extensions = ref.read(activeExtensionPluginsProvider);

    // 若明确指定了 node_id，则精确查询该已启用功能节点并返回完整静态详情。
    if (nodeId.isNotEmpty) {
      ResolvedFeatureNode? matchedNode;
      for (final section in featureSections) {
        for (final node in section.nodes) {
          if (node.node.id == nodeId) {
            matchedNode = node;
            break;
          }
        }
        if (matchedNode != null) break;
      }
      if (matchedNode == null) {
        return _okOutcome(call, {
          'found': false,
          'nodeId': nodeId,
          'message': '未找到已启用的功能节点 "$nodeId"（可能尚未安装或已在插件设置中关闭）。',
        });
      }
      return _okOutcome(call, {
        'found': true,
        'node': _serializeFeatureNode(
          matchedNode,
          includeStaticDetails: true,
          keyword: keyword,
        ),
      });
    }

    final lowerKw = keyword.toLowerCase();
    final result = <String, dynamic>{
      'domain': domain,
      if (keyword.isNotEmpty) 'keyword': keyword,
    };

    if (domain == 'all' || domain == 'suites') {
      final enabledSuites = <Map<String, dynamic>>[];
      if (pluginsState != null) {
        for (final suite in pluginsState.suites) {
          if (!pluginsState.isSuiteEnabled(suite.id)) continue;
          if (lowerKw.isNotEmpty &&
              !suite.name.toLowerCase().contains(lowerKw) &&
              !suite.id.toLowerCase().contains(lowerKw) &&
              !suite.description.toLowerCase().contains(lowerKw)) {
            continue;
          }
          final toggle = pluginsState.toggleFor(suite.id);
          final resolvedPrefs = <String, Object?>{};
          for (final field in suite.preferences) {
            if (_isSensitivePrefKey(field.key)) continue;
            if (field.defaultValue != null) {
              resolvedPrefs[field.key] = field.defaultValue;
            }
          }
          for (final entry in toggle.preferences.entries) {
            if (_isSensitivePrefKey(entry.key)) continue;
            resolvedPrefs[entry.key] = entry.value;
          }
          enabledSuites.add({
            'id': suite.id,
            'name': suite.name,
            'type': suite.type.name,
            'version': suite.version,
            'author': suite.author,
            'description': suite.description,
            'isActiveTimetable':
                pluginsState.activeTimetableSuiteId == suite.id &&
                toggle.timetableEnabled,
            if (suite.hasTimetable)
              'timetable': {
                'driver': suite.contributes.timetable!.driver,
                'schoolName': suite.contributes.timetable!.schoolName,
                'enabled': toggle.timetableEnabled,
                'capabilities': suite.contributes.timetable!.capabilities,
              },
            if (resolvedPrefs.isNotEmpty) 'preferences': resolvedPrefs,
          });
          if (enabledSuites.length >= _maxSuitesOutput) break;
        }
      }
      result['suites'] = enabledSuites;
    }

    if (domain == 'all' || domain == 'features') {
      final includeStatic = domain == 'features' && keyword.isNotEmpty;
      final nodesOut = <Map<String, dynamic>>[];
      for (final section in featureSections) {
        for (final node in section.nodes) {
          if (lowerKw.isNotEmpty && !_featureNodeMatches(node, lowerKw)) {
            continue;
          }
          nodesOut.add(
            _serializeFeatureNode(
              node,
              includeStaticDetails: includeStatic,
              keyword: keyword,
            ),
          );
          if (nodesOut.length >= _maxFeatureNodesOutput) break;
        }
        if (nodesOut.length >= _maxFeatureNodesOutput) break;
      }
      result['features'] = nodesOut;
    }

    if (domain == 'all' || domain == 'homework') {
      final hwOut = <Map<String, dynamic>>[];
      if (hwConfigs.hasChaoxing) {
        final spec = hwConfigs.chaoxingSpec!;
        final name = spec.name.isNotEmpty ? spec.name : '学习通';
        if (lowerKw.isEmpty ||
            name.toLowerCase().contains(lowerKw) ||
            'chaoxing'.contains(lowerKw)) {
          hwOut.add({
            'id': spec.id.isNotEmpty ? spec.id : 'chaoxing',
            'name': name,
            'driver': spec.driver.name,
            'suiteId': hwConfigs.chaoxingSuite?.id,
            'suiteName': hwConfigs.chaoxingSuite?.name,
          });
        }
      }
      if (hwConfigs.hasItyxb) {
        final spec = hwConfigs.ityxbSpec!;
        final name = spec.name.isNotEmpty ? spec.name : '传智';
        if (lowerKw.isEmpty ||
            name.toLowerCase().contains(lowerKw) ||
            'ityxb'.contains(lowerKw)) {
          hwOut.add({
            'id': spec.id.isNotEmpty ? spec.id : 'ityxb',
            'name': name,
            'driver': spec.driver.name,
            'suiteId': hwConfigs.ityxbSuite?.id,
            'suiteName': hwConfigs.ityxbSuite?.name,
          });
        }
      }
      for (final entry in hwConfigs.genericEntries) {
        final name = entry.spec.name.isNotEmpty
            ? entry.spec.name
            : entry.spec.id;
        if (lowerKw.isNotEmpty &&
            !name.toLowerCase().contains(lowerKw) &&
            !entry.spec.id.toLowerCase().contains(lowerKw) &&
            !entry.suite.name.toLowerCase().contains(lowerKw)) {
          continue;
        }
        hwOut.add({
          'id': entry.spec.id,
          'name': name,
          'driver': entry.spec.driver.name,
          'suiteId': entry.suite.id,
          'suiteName': entry.suite.name,
        });
      }
      result['homeworkProviders'] = hwOut;
    }

    if (domain == 'all' || domain == 'extensions') {
      final extOut = <Map<String, dynamic>>[];
      for (final item in extensions) {
        if (lowerKw.isNotEmpty &&
            !item.spec.label.toLowerCase().contains(lowerKw) &&
            !item.spec.id.toLowerCase().contains(lowerKw) &&
            !item.spec.action.name.toLowerCase().contains(lowerKw) &&
            !item.suite.name.toLowerCase().contains(lowerKw)) {
          continue;
        }
        extOut.add({
          'id': item.spec.id,
          'label': item.spec.label,
          'action': item.spec.action.name,
          'actionLabel': item.spec.action.label,
          'mount': item.spec.mount.name,
          'iconName': item.spec.iconName,
          'suiteId': item.suite.id,
          'suiteName': item.suite.name,
        });
        if (extOut.length >= _maxExtensionsOutput) break;
      }
      result['extensions'] = extOut;
    }

    return _okOutcome(call, result);
  }

  Future<AiToolExecutionOutcome> _invokeCapability(
    Ref ref,
    AiToolCall call, {
    required DateTime Function() now,
  }) async {
    final args = call.decodeArguments();
    final rawActionKind = _asString(args['action_kind']);
    final actionKind = _tryParseActionKind(rawActionKind);
    if (actionKind == null) {
      return _errOutcome(
        call,
        'action_kind 无效（仅支持 open_feature_node / run_extension / open_plugin_center）',
      );
    }

    final targetId = _asString(args['target_id']) ?? '';
    final suiteId = _asString(args['suite_id']) ?? '';
    final reason = _asString(args['reason']) ?? '';

    String nextCardId() {
      final ts = now().microsecondsSinceEpoch;
      final rand = _random.nextInt(1 << 24).toRadixString(36);
      return 'card-plugin-$ts-$rand';
    }

    if (actionKind == AiPluginActionKind.openPluginCenter) {
      final card = AiPluginActionCard(
        cardId: nextCardId(),
        actionKind: AiPluginActionKind.openPluginCenter,
        title: _l10n.aiPluginOpenCenterTitle,
        subtitle: reason.isNotEmpty ? reason : _l10n.aiPluginOpenCenterSubtitle,
        iconName: 'puzzle',
      );
      return AiToolExecutionOutcome(
        result: _okResult(call, {
          'status': 'action_card_created',
          'cardId': card.cardId,
          'actionKind': actionKind.name,
        }),
        cards: [card],
      );
    }

    // 确保插件列表状态已从磁盘恢复。
    if (ref.read(installedPluginsProvider).value == null) {
      await ref.read(installedPluginsProvider.future);
      if (!ref.mounted) {
        return _errOutcome(call, '已取消');
      }
    }

    if (actionKind == AiPluginActionKind.openFeatureNode) {
      if (targetId.isEmpty) {
        return _errOutcome(call, 'open_feature_node 必须提供 target_id');
      }
      final sections = ref.read(activeFeatureSectionsProvider);
      final matches = <ResolvedFeatureNode>[];
      for (final section in sections) {
        for (final node in section.nodes) {
          if (node.node.id == targetId &&
              (suiteId.isEmpty || node.suiteId == suiteId)) {
            matches.add(node);
          }
        }
      }
      if (matches.isEmpty) {
        final fallbackCard = AiPluginActionCard(
          cardId: nextCardId(),
          actionKind: AiPluginActionKind.openPluginCenter,
          title: _l10n.aiPluginOpenCenterTitle,
          subtitle: _l10n.aiPluginNodeUnavailableSubtitle(targetId),
          iconName: 'puzzle',
        );
        return AiToolExecutionOutcome(
          result: AiToolResult(
            callId: call.id,
            name: call.name,
            outputJson: jsonEncode({
              'error': '功能节点 "$targetId" 当前未启用或未安装',
              'fallbackCardId': fallbackCard.cardId,
            }),
            isError: true,
          ),
          cards: [fallbackCard],
        );
      }
      if (matches.length > 1) {
        return _okOutcome(call, {
          'status': 'ambiguous',
          'message': '存在多个同名功能节点，请提供 suite_id 消歧',
          'candidates': [
            for (final m in matches)
              {
                'suiteId': m.suiteId,
                'suiteName': m.suiteName,
                'targetId': m.node.id,
                'title': m.node.title,
              },
          ],
        });
      }
      final target = matches.first;
      final card = AiPluginActionCard(
        cardId: nextCardId(),
        actionKind: AiPluginActionKind.openFeatureNode,
        suiteId: target.suiteId,
        suiteName: target.suiteName,
        targetId: target.node.id,
        title: target.node.title,
        subtitle: reason.isNotEmpty
            ? reason
            : '${target.suiteName} · ${target.sectionTitle}',
        iconName: target.node.glyph,
      );
      return AiToolExecutionOutcome(
        result: _okResult(call, {
          'status': 'action_card_created',
          'cardId': card.cardId,
          'actionKind': actionKind.name,
          'suiteId': target.suiteId,
          'targetId': target.node.id,
          'title': target.node.title,
        }),
        cards: [card],
      );
    }

    // runExtension
    if (targetId.isEmpty) {
      return _errOutcome(call, 'run_extension 必须提供 target_id');
    }
    final extensions = ref.read(activeExtensionPluginsProvider);
    final extMatches = <ActiveExtensionItem>[
      for (final ext in extensions)
        if (ext.spec.id == targetId &&
            (suiteId.isEmpty || ext.suite.id == suiteId))
          ext,
    ];
    if (extMatches.isEmpty) {
      final fallbackCard = AiPluginActionCard(
        cardId: nextCardId(),
        actionKind: AiPluginActionKind.openPluginCenter,
        title: _l10n.aiPluginOpenCenterTitle,
        subtitle: _l10n.aiPluginExtensionUnavailableSubtitle(targetId),
        iconName: 'puzzle',
      );
      return AiToolExecutionOutcome(
        result: AiToolResult(
          callId: call.id,
          name: call.name,
          outputJson: jsonEncode({
            'error': '扩展动作 "$targetId" 当前未启用或未安装',
            'fallbackCardId': fallbackCard.cardId,
          }),
          isError: true,
        ),
        cards: [fallbackCard],
      );
    }
    if (extMatches.length > 1) {
      return _okOutcome(call, {
        'status': 'ambiguous',
        'message': '存在多个同名扩展动作，请提供 suite_id 消歧',
        'candidates': [
          for (final m in extMatches)
            {
              'suiteId': m.suite.id,
              'suiteName': m.suite.name,
              'targetId': m.spec.id,
              'label': m.spec.label,
            },
        ],
      });
    }
    final ext = extMatches.first;
    final card = AiPluginActionCard(
      cardId: nextCardId(),
      actionKind: AiPluginActionKind.runExtension,
      suiteId: ext.suite.id,
      suiteName: ext.suite.name,
      targetId: ext.spec.id,
      title: ext.spec.label,
      subtitle: reason.isNotEmpty
          ? reason
          : '${ext.suite.name} · ${ext.spec.action.label}',
      iconName: ext.spec.iconName,
    );
    return AiToolExecutionOutcome(
      result: _okResult(call, {
        'status': 'action_card_created',
        'cardId': card.cardId,
        'actionKind': actionKind.name,
        'suiteId': ext.suite.id,
        'targetId': ext.spec.id,
        'title': ext.spec.label,
      }),
      cards: [card],
    );
  }

  static bool _isSensitivePrefKey(String key) {
    final lower = key.toLowerCase();
    for (final token in _sensitivePrefTokens) {
      if (lower.contains(token)) return true;
    }
    return false;
  }

  static bool _featureNodeMatches(
    ResolvedFeatureNode resolved,
    String lowerKw,
  ) {
    final node = resolved.node;
    if (node.title.toLowerCase().contains(lowerKw) ||
        node.id.toLowerCase().contains(lowerKw) ||
        resolved.sectionTitle.toLowerCase().contains(lowerKw) ||
        resolved.suiteName.toLowerCase().contains(lowerKw)) {
      return true;
    }
    final aiHint = _asString(node.config['aiHint']);
    if (aiHint != null && aiHint.toLowerCase().contains(lowerKw)) {
      return true;
    }
    final summary = _asString(node.config['summary']);
    if (summary != null && summary.toLowerCase().contains(lowerKw)) {
      return true;
    }
    if (node.config['blocks'] case final List blocks) {
      for (final block in blocks) {
        if (block is! Map) continue;
        final title = _asString(block['title']);
        if (title != null && title.toLowerCase().contains(lowerKw)) {
          return true;
        }
        for (final item in _extractStaticItems(block['items'])) {
          if (_itemMatches(item, lowerKw)) return true;
        }
      }
    }
    for (final item in _extractStaticItems(node.config['items'])) {
      if (_itemMatches(item, lowerKw)) return true;
    }
    return false;
  }

  static bool _itemMatches(Map<String, dynamic> item, String lowerKw) {
    for (final val in item.values) {
      if (val is String && val.toLowerCase().contains(lowerKw)) {
        return true;
      }
    }
    return false;
  }

  static Map<String, dynamic> _serializeFeatureNode(
    ResolvedFeatureNode resolved, {
    required bool includeStaticDetails,
    String keyword = '',
  }) {
    final node = resolved.node;
    final aiHint = _asString(node.config['aiHint']);
    final map = <String, dynamic>{
      'id': node.id,
      'title': node.title,
      'template': node.template.name,
      if (node.driver != null) 'driver': node.driver,
      'requiresAuth': node.requiresAuth,
      'glyph': node.glyph,
      'suiteId': resolved.suiteId,
      'suiteName': resolved.suiteName,
      'sectionId': resolved.sectionId,
      'sectionTitle': resolved.sectionTitle,
      'aiHint': ?aiHint,
    };

    if (!includeStaticDetails) {
      return map;
    }

    if (node.template == FeatureTemplateKind.guidePage) {
      final summary = _asString(node.config['summary']);
      if (summary != null) {
        map['summary'] = summary;
      }
      final rawBlocks = node.config['blocks'];
      if (rawBlocks is List) {
        final blocksOut = <Map<String, dynamic>>[];
        for (final entry in rawBlocks) {
          if (entry is! Map) continue;
          final title = _asString(entry['title']) ?? '';
          final items = _extractStaticItems(entry['items'])
              .take(_maxListItems)
              .toList(growable: false);
          if (title.isNotEmpty || items.isNotEmpty) {
            blocksOut.add({
              if (title.isNotEmpty) 'title': title,
              'items': items,
            });
          }
          if (blocksOut.length >= _maxGuideBlocks) break;
        }
        if (blocksOut.isNotEmpty) {
          map['blocks'] = blocksOut;
        }
      }
    } else if (node.template == FeatureTemplateKind.queryList ||
        node.template == FeatureTemplateKind.filterAction) {
      final items = _extractStaticItems(node.config['items']);
      if (items.isNotEmpty) {
        final lowerKw = keyword.trim().toLowerCase();
        List<Map<String, dynamic>> selected;
        if (lowerKw.isNotEmpty) {
          final matched = [
            for (final item in items)
              if (_itemMatches(item, lowerKw)) item,
          ];
          if (matched.isNotEmpty) {
            final matchedSet = matched.toSet();
            selected = [
              ...matched,
              for (final item in items)
                if (!matchedSet.contains(item)) item,
            ].take(_maxListItems).toList(growable: false);
          } else {
            selected = items.take(_maxListItems).toList(growable: false);
          }
        } else {
          selected = items.take(_maxListItems).toList(growable: false);
        }
        map['items'] = selected;
        if (items.length > _maxListItems) {
          map['itemsTruncated'] = true;
          map['totalItemsCount'] = items.length;
        }
      }
    }

    return map;
  }

  static List<Map<String, dynamic>> _extractStaticItems(Object? raw) {
    if (raw is! List) return const [];
    final out = <Map<String, dynamic>>[];
    for (final entry in raw) {
      if (entry is String) {
        final text = entry.trim();
        if (text.isNotEmpty) {
          out.add({'title': text, 'value': text});
        }
        continue;
      }
      if (entry is Map) {
        final title =
            _asString(entry['title']) ??
            _asString(entry['label']) ??
            _asString(entry['name']) ??
            '';
        final subtitle =
            _asString(entry['subtitle']) ??
            _asString(entry['description']) ??
            '';
        final value =
            _asString(entry['value']) ?? _asString(entry['text']) ?? '';
        final category =
            _asString(entry['category']) ??
            _asString(entry['filter']) ??
            _asString(entry['tag']) ??
            '';
        if (title.isNotEmpty || value.isNotEmpty) {
          out.add({
            'title': title.isNotEmpty ? title : value,
            if (subtitle.isNotEmpty) 'subtitle': subtitle,
            if (value.isNotEmpty) 'value': value,
            if (category.isNotEmpty) 'category': category,
          });
        }
      }
    }
    return List.unmodifiable(out);
  }

  static AiPluginActionKind? _tryParseActionKind(String? raw) {
    final normalized = raw?.trim().toLowerCase() ?? '';
    return switch (normalized) {
      'open_feature_node' ||
      'openfeaturenode' => AiPluginActionKind.openFeatureNode,
      'run_extension' || 'runextension' => AiPluginActionKind.runExtension,
      'open_plugin_center' ||
      'openplugincenter' => AiPluginActionKind.openPluginCenter,
      _ => null,
    };
  }

  static AiToolResult _okResult(
    AiToolCall call,
    Map<String, dynamic> payload,
  ) => AiToolResult(
    callId: call.id,
    name: call.name,
    outputJson: jsonEncode(payload),
  );

  static AiToolExecutionOutcome _okOutcome(
    AiToolCall call,
    Map<String, dynamic> payload,
  ) => AiToolExecutionOutcome(result: _okResult(call, payload));

  static AiToolExecutionOutcome _errOutcome(AiToolCall call, String message) =>
      AiToolExecutionOutcome(
        result: AiToolResult(
          callId: call.id,
          name: call.name,
          outputJson: jsonEncode({'error': message}),
          isError: true,
        ),
      );

  static String? _asString(Object? value) {
    if (value == null) return null;
    final trimmed = '$value'.trim();
    return trimmed.isEmpty ? null : trimmed;
  }
}
