import 'dart:convert';
import 'dart:ui' show Locale;

import 'package:flutter/foundation.dart';

import '../../../l10n/l10n.dart';

import 'timetable_spec.dart';

AppLocalizations get _l10n => lookupAppLocalizations(const Locale('zh'));

/// 功能页节点渲染模板类型。
enum FeatureTemplateKind {
  queryList,
  filterAction,
  webview,
  guidePage,
  externalLink;

  const FeatureTemplateKind();

  String get label => switch (this) {
    FeatureTemplateKind.queryList => _l10n.featureTemplateQueryListLabel,
    FeatureTemplateKind.filterAction => _l10n.featureTemplateFilterActionLabel,
    FeatureTemplateKind.webview => _l10n.featureTemplateWebviewLabel,
    FeatureTemplateKind.guidePage => _l10n.featureTemplateGuidePageLabel,
    FeatureTemplateKind.externalLink => _l10n.featureTemplateExternalLinkLabel,
  };

  static FeatureTemplateKind? fromWire(Object? raw) => switch (raw) {
    'queryList' => FeatureTemplateKind.queryList,
    'filterAction' => FeatureTemplateKind.filterAction,
    'webview' => FeatureTemplateKind.webview,
    'guidePage' => FeatureTemplateKind.guidePage,
    'externalLink' => FeatureTemplateKind.externalLink,
    _ => null,
  };
}

const _allowedDeepLinkSchemes = {'https', 'dingtalk', 'weixin'};
const _maxDeepLinkLength = 2048;
final _controlCharsPattern = RegExp(r'[\x00-\x20\x7f]');
final _rawControlCharsPattern = RegExp(r'[\x00-\x1f\x7f]');

bool isValidDeepLinkUrl(String raw) {
  if (_rawControlCharsPattern.hasMatch(raw)) return false;
  final trimmed = raw.trim();
  if (trimmed.isEmpty ||
      trimmed.length > _maxDeepLinkLength ||
      _controlCharsPattern.hasMatch(trimmed)) {
    return false;
  }
  final uri = Uri.tryParse(trimmed);
  if (uri == null || !uri.hasScheme) return false;
  final scheme = uri.scheme.toLowerCase();
  if (!_allowedDeepLinkSchemes.contains(scheme)) return false;
  if (scheme == 'https') return isValidHttpsUrl(trimmed);
  return uri.host.isNotEmpty || uri.path.isNotEmpty;
}

String? _validateConfigUrls(
  Object? value, {
  String path = 'config',
  int depth = 0,
}) {
  if (depth > maxPluginJsonNestingDepth) {
    return '插件节点配置 JSON 嵌套层级超过上限（$path）';
  }
  if (value is Map) {
    for (final entry in value.entries) {
      final key = entry.key.toString();
      final val = entry.value;
      final nextPath = '$path.$key';
      if (val is String) {
        final trimmed = val.trim();
        if (trimmed.isEmpty) continue;
        if (key == 'url' ||
            key == 'loginUrl' ||
            key == 'endpoint' ||
            key == 'fallbackUrl') {
          if (!isValidHttpsUrl(trimmed)) {
            return _l10n.pluginFeatureSpecNextPathInvalidHttpsUrl(nextPath);
          }
        } else if (key == 'deepLinkUrl') {
          if (!isValidDeepLinkUrl(trimmed)) {
            return _l10n.pluginFeatureSpecNextPathUnsupportedScheme(nextPath);
          }
        }
      } else if (val is Map || val is List) {
        final nestedError = _validateConfigUrls(
          val,
          path: nextPath,
          depth: depth + 1,
        );
        if (nestedError != null) return nestedError;
      }
    }
  } else if (value is List) {
    for (var i = 0; i < value.length; i++) {
      final nestedError = _validateConfigUrls(
        value[i],
        path: '$path[$i]',
        depth: depth + 1,
      );
      if (nestedError != null) return nestedError;
    }
  }
  return null;
}

Map<String, dynamic> _freezeConfigMap(
  Map<dynamic, dynamic> raw, {
  int depth = 0,
}) {
  if (depth > maxPluginJsonNestingDepth) {
    throw const FormatException('插件节点配置 JSON 嵌套层级超过上限');
  }
  return Map<String, dynamic>.unmodifiable({
    for (final entry in raw.entries)
      entry.key.toString(): _freezeConfigValue(entry.value, depth: depth + 1),
  });
}

Object? _freezeConfigValue(Object? value, {int depth = 0}) {
  if (depth > maxPluginJsonNestingDepth) {
    throw const FormatException('插件节点配置 JSON 嵌套层级超过上限');
  }
  return switch (value) {
    Map() => _freezeConfigMap(value, depth: depth),
    List() => List<Object?>.unmodifiable(
      value.map((item) => _freezeConfigValue(item, depth: depth + 1)),
    ),
    _ => value,
  };
}

/// 单个功能入口节点声明。
class FeatureNodeSpec {
  FeatureNodeSpec({
    required this.id,
    required this.title,
    this.glyph = 'sparkle',
    required this.template,
    this.driver,
    this.requiresAuth = false,
    this.openHook = false,
    this.badgeKind,
    Map<String, dynamic> config = const {},
  }) : config = _freezeConfigMap(config);

  factory FeatureNodeSpec.fromMap(Object? raw) {
    final parsed = tryParse(raw);
    if (parsed.error != null || parsed.node == null) {
      throw FormatException(parsed.error ?? 'Invalid FeatureNodeSpec');
    }
    return parsed.node!;
  }

  final String id;
  final String title;
  final String glyph;
  final FeatureTemplateKind template;
  final String? driver;
  final bool requiresAuth;
  final bool openHook;
  final String? badgeKind;
  final Map<String, dynamic> config;

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'glyph': glyph,
    'template': template.name,
    if (driver != null && driver!.isNotEmpty) 'driver': driver,
    'requiresAuth': requiresAuth,
    if (openHook) 'openHook': true,
    if (badgeKind != null && badgeKind!.isNotEmpty) 'badgeKind': badgeKind,
    if (config.isNotEmpty) 'config': config,
  };

  static ({FeatureNodeSpec? node, String? error}) tryParse(Object? raw) {
    if (raw is! Map) {
      return (
        node: null,
        error: _l10n.pluginFeatureSpecFeatureNodeJSONMustBeObject,
      );
    }
    final id = (raw['id'] as String?)?.trim() ?? '';
    final title = (raw['title'] as String?)?.trim() ?? '';
    if (id.isEmpty) {
      return (node: null, error: _l10n.pluginFeatureSpecFeatureNodeIdMissing);
    }
    if (title.isEmpty) {
      return (
        node: null,
        error: _l10n.pluginFeatureSpecFeatureNodeTitleMissing(id),
      );
    }
    if (raw.containsKey('openHook') &&
        (raw['openHook'] is! bool ||
            raw['openHook'] == true &&
                !RegExp(r'^[a-zA-Z0-9._-]+$').hasMatch(id))) {
      return (node: null, error: _l10n.pluginFeatureSpecOpenHookInvalid);
    }
    final template = FeatureTemplateKind.fromWire(raw['template']);
    if (template == null) {
      return (
        node: null,
        error: _l10n.pluginFeatureSpecFeatureNodeTemplateQueryListInvalid(id),
      );
    }
    final glyphRaw = raw['glyph'];
    final glyph = glyphRaw is String && glyphRaw.trim().isNotEmpty
        ? glyphRaw.trim()
        : 'sparkle';
    final driverRaw = raw['driver'];
    final driver = driverRaw is String && driverRaw.trim().isNotEmpty
        ? driverRaw.trim()
        : null;
    final requiresAuth = raw['requiresAuth'] is bool
        ? raw['requiresAuth'] as bool
        : false;
    final badgeRaw = raw['badgeKind'];
    final badgeKind = badgeRaw is String && badgeRaw.trim().isNotEmpty
        ? badgeRaw.trim()
        : null;

    final rawConfig = raw['config'];
    if (rawConfig != null && rawConfig is! Map) {
      return (
        node: null,
        error: _l10n.pluginFeatureSpecFeatureNodeConfigMustBeObject(id),
      );
    }
    final Map<String, dynamic> config;
    try {
      config = rawConfig is Map
          ? _freezeConfigMap(rawConfig)
          : const <String, dynamic>{};
    } on FormatException catch (e) {
      return (node: null, error: e.message);
    }
    final urlError = _validateConfigUrls(config);
    if (urlError != null) {
      return (
        node: null,
        error: _l10n.pluginFeatureSpecNodeUrlInvalidWrapper(id, urlError),
      );
    }

    return (
      node: FeatureNodeSpec(
        id: id,
        title: title,
        glyph: glyph,
        template: template,
        driver: driver,
        requiresAuth: requiresAuth,
        openHook: raw['openHook'] == true,
        badgeKind: badgeKind,
        config: config,
      ),
      error: null,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is FeatureNodeSpec &&
          other.id == id &&
          other.title == title &&
          other.glyph == glyph &&
          other.template == template &&
          other.driver == driver &&
          other.requiresAuth == requiresAuth &&
          other.openHook == openHook &&
          other.badgeKind == badgeKind &&
          jsonEncode(other.config) == jsonEncode(config);

  @override
  int get hashCode => Object.hash(
    id,
    title,
    glyph,
    template,
    driver,
    requiresAuth,
    openHook,
    badgeKind,
    jsonEncode(config),
  );
}

/// 功能分组声明。
class FeatureSectionSpec {
  FeatureSectionSpec({
    required this.id,
    required this.title,
    this.order = 0,
    required Iterable<FeatureNodeSpec> nodes,
  }) : nodes = List.unmodifiable(nodes);

  factory FeatureSectionSpec.fromMap(Object? raw) {
    final parsed = tryParse(raw);
    if (parsed.error != null || parsed.section == null) {
      throw FormatException(parsed.error ?? 'Invalid FeatureSectionSpec');
    }
    return parsed.section!;
  }

  final String id;
  final String title;
  final int order;
  final List<FeatureNodeSpec> nodes;

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'order': order,
    'nodes': [for (final n in nodes) n.toJson()],
  };

  static ({FeatureSectionSpec? section, String? error}) tryParse(Object? raw) {
    if (raw is! Map) {
      return (
        section: null,
        error: _l10n.pluginFeatureSpecFeatureSectionJSONMustBeObject,
      );
    }
    final id = (raw['id'] as String?)?.trim() ?? '';
    final title = (raw['title'] as String?)?.trim() ?? '';
    if (id.isEmpty) {
      return (
        section: null,
        error: _l10n.pluginFeatureSpecFeatureSectionIdMissing,
      );
    }
    if (title.isEmpty) {
      return (
        section: null,
        error: _l10n.pluginFeatureSpecFeatureSectionTitleMissing(id),
      );
    }
    final rawOrder = raw['order'];
    final order = rawOrder is int
        ? rawOrder
        : rawOrder is num
        ? rawOrder.toInt()
        : 0;
    final rawNodes = raw['nodes'];
    if (rawNodes is! List) {
      return (
        section: null,
        error: _l10n.pluginFeatureSpecFeatureSectionNodesMissing(id),
      );
    }
    final nodes = <FeatureNodeSpec>[];
    final seenIds = <String>{};
    for (final item in rawNodes) {
      final parsedNode = FeatureNodeSpec.tryParse(item);
      if (parsedNode.error != null || parsedNode.node == null) {
        return (section: null, error: parsedNode.error);
      }
      if (!seenIds.add(parsedNode.node!.id)) {
        return (
          section: null,
          error: _l10n.pluginFeatureSpecFeatureSectionParsedNodeDuplicate(
            id,
            parsedNode.node!.id,
          ),
        );
      }
      nodes.add(parsedNode.node!);
    }
    if (nodes.isEmpty) {
      return (
        section: null,
        error: _l10n.pluginFeatureSpecFeatureSectionNodesRequired(id),
      );
    }

    return (
      section: FeatureSectionSpec(
        id: id,
        title: title,
        order: order,
        nodes: nodes,
      ),
      error: null,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is FeatureSectionSpec &&
          other.id == id &&
          other.title == title &&
          other.order == order &&
          listEquals(other.nodes, nodes);

  @override
  int get hashCode => Object.hash(id, title, order, Object.hashAll(nodes));
}

/// 经套组上下文解析后的可渲染功能节点。
class ResolvedFeatureNode {
  ResolvedFeatureNode({
    required this.suiteId,
    required this.suiteName,
    required this.sectionId,
    required this.sectionTitle,
    required this.node,
    Iterable<String> allowedHosts = const [],
    Map<String, Object?> suitePreferences = const {},
  }) : allowedHosts = List.unmodifiable(allowedHosts),
       suitePreferences = Map.unmodifiable(suitePreferences);

  final String suiteId;
  final String suiteName;
  final String sectionId;
  final String sectionTitle;
  final FeatureNodeSpec node;
  final List<String> allowedHosts;
  final Map<String, Object?> suitePreferences;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ResolvedFeatureNode &&
          other.suiteId == suiteId &&
          other.suiteName == suiteName &&
          other.sectionId == sectionId &&
          other.sectionTitle == sectionTitle &&
          other.node == node &&
          listEquals(other.allowedHosts, allowedHosts) &&
          jsonEncode(other.suitePreferences) == jsonEncode(suitePreferences);

  @override
  int get hashCode => Object.hash(
    suiteId,
    suiteName,
    sectionId,
    sectionTitle,
    node,
    Object.hashAll(allowedHosts),
    jsonEncode(suitePreferences),
  );
}

/// 经套组与开关聚合过滤后的功能分组。
class ResolvedFeatureSection {
  ResolvedFeatureSection({
    required this.suiteId,
    required this.suiteName,
    required this.section,
    required Iterable<ResolvedFeatureNode> nodes,
    Iterable<String> allowedHosts = const [],
    Map<String, Object?> suitePreferences = const {},
  }) : nodes = List.unmodifiable(nodes),
       allowedHosts = List.unmodifiable(allowedHosts),
       suitePreferences = Map.unmodifiable(suitePreferences);

  final String suiteId;
  final String suiteName;
  final FeatureSectionSpec section;
  final List<ResolvedFeatureNode> nodes;
  final List<String> allowedHosts;
  final Map<String, Object?> suitePreferences;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ResolvedFeatureSection &&
          other.suiteId == suiteId &&
          other.suiteName == suiteName &&
          other.section == section &&
          listEquals(other.nodes, nodes) &&
          listEquals(other.allowedHosts, allowedHosts) &&
          jsonEncode(other.suitePreferences) == jsonEncode(suitePreferences);

  @override
  int get hashCode => Object.hash(
    suiteId,
    suiteName,
    section,
    Object.hashAll(nodes),
    Object.hashAll(allowedHosts),
    jsonEncode(suitePreferences),
  );
}
