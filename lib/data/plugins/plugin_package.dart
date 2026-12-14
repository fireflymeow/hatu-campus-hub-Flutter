import 'dart:convert';
import 'dart:ui' show Locale;

import 'package:flutter/foundation.dart';

import '../../l10n/l10n.dart';

import 'specs/feature_node_spec.dart';
import 'specs/homework_spec.dart';
import 'specs/timetable_spec.dart';

export 'specs/feature_node_spec.dart';
export 'specs/homework_spec.dart';
export 'specs/timetable_spec.dart';

/// 当前插件套组格式版本号（Schema v2）。
const int hatuPluginSchemaVersion = 2;

const int _maxPluginJsonBytes = 2 * 1024 * 1024;
final _suiteIdPattern = RegExp(r'^[a-zA-Z0-9][a-zA-Z0-9._-]{1,63}$');
final _extIdPattern = RegExp(r'^[a-zA-Z0-9][a-zA-Z0-9._-]{1,63}$');
final _prefKeyPattern = RegExp(r'^[a-zA-Z0-9][a-zA-Z0-9._-]{0,47}$');
final _semverPattern = RegExp(
  r'^\d+\.\d+\.\d+(?:-[0-9A-Za-z.-]+)?(?:\+[0-9A-Za-z.-]+)?$',
);
final _sha256HexPattern = RegExp(r'^[0-9a-fA-F]{64}$');
final _filePrefixPattern = RegExp(r'^[a-zA-Z0-9_-]{1,48}$');
final _permissionTagPattern = RegExp(r'^[a-z][a-z0-9_]*:[a-z][a-z0-9_]*$');
final _permissionControlCharsPattern = RegExp(r'[\x00-\x1f\x7f]');
const _maxPermissionTagLength = 64;
const _reservedSuiteIds = {'chaoxing', 'ityxb', 'all'};

/// 校验插件权限标签格式：
/// - 禁止控制字符与超长文本（1..64）；
/// - `network:<host>` 复用安全域名校验（自动拦截内网 IP / localhost / 宽泛公共后缀通配符）；
/// - 其余能力标签须满足 `^[a-z][a-z0-9_]*:[a-z][a-z0-9_]*$`。
bool isValidPermissionTag(String raw) {
  if (_permissionControlCharsPattern.hasMatch(raw)) return false;
  final trimmed = raw.trim();
  if (trimmed.isEmpty || trimmed.length > _maxPermissionTagLength) {
    return false;
  }
  if (trimmed.startsWith('network:')) {
    final host = trimmed.substring('network:'.length);
    return host.isNotEmpty &&
        host == host.toLowerCase() &&
        isValidHostName(host);
  }
  return _permissionTagPattern.hasMatch(trimmed);
}

bool _isExportExtensionAction(ExtensionActionType action) => switch (action) {
  ExtensionActionType.exportHomeworkTxt ||
  ExtensionActionType.exportTimetableTxt ||
  ExtensionActionType.exportTimetableIcs ||
  ExtensionActionType.exportScheduleIcs ||
  ExtensionActionType.exportGradesCsv => true,
  ExtensionActionType.quickJump || ExtensionActionType.openWebPage => false,
};

/// 计算套组 [contributes] 对应的高敏能力必选权限集合（与 `permissions` 强绑定）。
Set<String> requiredPermissionsForContributes(PluginContributes contributes) {
  final required = <String>{};
  final tt = contributes.timetable;
  if (tt != null) {
    if (tt.driver == 'aischedule_js') {
      required.add('script:sandbox_js');
    }
    if (tt.webLoginUrl.isNotEmpty) {
      required.add('webview:login');
    }
  }
  for (final hw in contributes.homeworkProviders) {
    if (hw.driver == HomeworkDriverKind.js) {
      required.add('script:sandbox_js');
    }
    if (hw.loginUrl.isNotEmpty) {
      required.add('webview:login');
    }
  }
  for (final section in contributes.featureSections) {
    for (final node in section.nodes) {
      if (node.template == FeatureTemplateKind.webview) {
        required.add('webview:login');
      }
    }
  }
  final allActions = <FeatureExtensionPluginSpec>[
    ...contributes.extensions,
    for (final hook in contributes.hooks)
      if (hook.click != null) hook.click!,
  ];
  for (final ext in allActions) {
    if (ext.action == ExtensionActionType.openWebPage) {
      required.add('webview:login');
    } else if (_isExportExtensionAction(ext.action)) {
      required.add('storage:export');
    } else if (ext.action == ExtensionActionType.quickJump) {
      required.add('navigation:jump');
    }
  }
  return Set.unmodifiable(required);
}

AppLocalizations get _l10n => lookupAppLocalizations(const Locale('zh'));

/// 插件套组分类标签。
enum HatuPluginType {
  homework,
  academic,
  feature;

  const HatuPluginType();

  String get label => switch (this) {
    HatuPluginType.homework => _l10n.pluginTypeHomeworkLabel,
    HatuPluginType.academic => _l10n.pluginTypeAcademicLabel,
    HatuPluginType.feature => _l10n.pluginTypeFeatureLabel,
  };

  String get shortLabel => switch (this) {
    HatuPluginType.homework => _l10n.pluginTypeHomeworkShortLabel,
    HatuPluginType.academic => _l10n.pluginTypeAcademicShortLabel,
    HatuPluginType.feature => _l10n.pluginTypeFeatureShortLabel,
  };

  static HatuPluginType? fromWire(Object? raw) => switch (raw) {
    'homework' => HatuPluginType.homework,
    'academic' => HatuPluginType.academic,
    'feature' => HatuPluginType.feature,
    _ => null,
  };
}

/// 扩展插件在 UI 上的挂载点。
enum ExtensionMountPoint {
  homeworkAction,
  timetableAction,
  scheduleAction,
  scheduleMenu,
  gradesAction,
  floatingBall,
  manualOnly;

  const ExtensionMountPoint();

  String get label => switch (this) {
    ExtensionMountPoint.homeworkAction => _l10n.pluginMountHomeworkQuickLabel,
    ExtensionMountPoint.timetableAction => _l10n.pluginMountTimetableQuickLabel,
    ExtensionMountPoint.scheduleAction => _l10n.pluginMountScheduleQuickLabel,
    ExtensionMountPoint.scheduleMenu => _l10n.pluginMountScheduleMenuLabel,
    ExtensionMountPoint.gradesAction => _l10n.pluginMountGradesQuickLabel,
    ExtensionMountPoint.floatingBall => _l10n.pluginMountGlobalBubbleLabel,
    ExtensionMountPoint.manualOnly => _l10n.pluginMountManualOnlyLabel,
  };

  static ExtensionMountPoint? fromWire(Object? raw) => switch (raw) {
    'homeworkAction' => ExtensionMountPoint.homeworkAction,
    'timetableAction' => ExtensionMountPoint.timetableAction,
    'scheduleAction' => ExtensionMountPoint.scheduleAction,
    'scheduleMenu' => ExtensionMountPoint.scheduleMenu,
    'gradesAction' => ExtensionMountPoint.gradesAction,
    'floatingBall' => ExtensionMountPoint.floatingBall,
    'manualOnly' => ExtensionMountPoint.manualOnly,
    _ => null,
  };
}

/// 扩展插件可执行的安全动作类型（白名单动作，不包含任意原生执行）。
enum ExtensionActionType {
  exportHomeworkTxt,
  exportTimetableTxt,
  exportTimetableIcs,
  exportScheduleIcs,
  exportGradesCsv,
  quickJump,
  openWebPage;

  const ExtensionActionType();

  String get label => switch (this) {
    ExtensionActionType.exportHomeworkTxt =>
      _l10n.extensionActionExportHomeworkTxtLabel,
    ExtensionActionType.exportTimetableTxt =>
      _l10n.extensionActionExportTimetableTxtLabel,
    ExtensionActionType.exportTimetableIcs =>
      _l10n.extensionActionExportTimetableIcsLabel,
    ExtensionActionType.exportScheduleIcs =>
      _l10n.extensionActionExportScheduleIcsLabel,
    ExtensionActionType.exportGradesCsv =>
      _l10n.extensionActionExportGradesCsvLabel,
    ExtensionActionType.quickJump => _l10n.extensionActionQuickJumpLabel,
    ExtensionActionType.openWebPage => _l10n.extensionActionOpenWebPageLabel,
  };

  static ExtensionActionType? fromWire(Object? raw) => switch (raw) {
    'exportHomeworkTxt' => ExtensionActionType.exportHomeworkTxt,
    'exportTimetableTxt' => ExtensionActionType.exportTimetableTxt,
    'exportTimetableIcs' => ExtensionActionType.exportTimetableIcs,
    'exportScheduleIcs' => ExtensionActionType.exportScheduleIcs,
    'exportGradesCsv' => ExtensionActionType.exportGradesCsv,
    'quickJump' => ExtensionActionType.quickJump,
    'openWebPage' => ExtensionActionType.openWebPage,
    _ => null,
  };
}

/// 套组可声明的设置项控件类型。
enum PluginPreferenceType {
  text,
  number,
  select,
  boolean;

  const PluginPreferenceType();

  String get label => switch (this) {
    PluginPreferenceType.text => _l10n.pluginPreferenceTypeTextLabel,
    PluginPreferenceType.number => _l10n.pluginPreferenceTypeNumberLabel,
    PluginPreferenceType.select => _l10n.pluginPreferenceTypeSelectLabel,
    PluginPreferenceType.boolean => _l10n.pluginPreferenceTypeBooleanLabel,
  };

  static PluginPreferenceType? fromWire(Object? raw) => switch (raw) {
    'text' => PluginPreferenceType.text,
    'number' => PluginPreferenceType.number,
    'select' => PluginPreferenceType.select,
    'boolean' => PluginPreferenceType.boolean,
    _ => null,
  };
}

/// 单选设置项候选项。
class PluginPreferenceOption {
  const PluginPreferenceOption({required this.label, required this.value});

  factory PluginPreferenceOption.fromMap(Object? raw) {
    final parsed = tryParse(raw);
    if (parsed.error != null || parsed.option == null) {
      throw FormatException(parsed.error ?? 'Invalid PluginPreferenceOption');
    }
    return parsed.option!;
  }

  final String label;
  final String value;

  Map<String, dynamic> toJson() => {'label': label, 'value': value};

  static ({PluginPreferenceOption? option, String? error}) tryParse(
    Object? raw,
  ) {
    if (raw is! Map) {
      return (option: null, error: _l10n.pluginPackageJsonMustBeObject);
    }
    final label = (raw['label'] as String?)?.trim() ?? '';
    final valueRaw = raw['value'];
    final value = valueRaw is String
        ? valueRaw.trim()
        : (valueRaw?.toString().trim() ?? '');
    if (label.isEmpty || value.isEmpty) {
      return (option: null, error: _l10n.pluginPackageLabelRequired);
    }
    return (
      option: PluginPreferenceOption(label: label, value: value),
      error: null,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PluginPreferenceOption &&
          other.label == label &&
          other.value == value;

  @override
  int get hashCode => Object.hash(label, value);
}

/// 套组暴露给插件设置面板的可配置字段声明。
class PluginPreferenceField {
  const PluginPreferenceField({
    required this.key,
    required this.label,
    required this.type,
    this.description = '',
    this.defaultValue,
    this.options = const [],
  });

  factory PluginPreferenceField.fromMap(Object? raw) {
    final parsed = tryParse(raw);
    if (parsed.error != null || parsed.field == null) {
      throw FormatException(parsed.error ?? 'Invalid PluginPreferenceField');
    }
    return parsed.field!;
  }

  final String key;
  final String label;
  final PluginPreferenceType type;
  final String description;
  final Object? defaultValue;
  final List<PluginPreferenceOption> options;

  Map<String, dynamic> toJson() => {
    'key': key,
    'label': label,
    'type': type.name,
    if (description.isNotEmpty) 'description': description,
    if (defaultValue != null) 'defaultValue': defaultValue,
    if (options.isNotEmpty)
      'options': [for (final opt in options) opt.toJson()],
  };

  static ({PluginPreferenceField? field, String? error}) tryParse(Object? raw) {
    if (raw is! Map) {
      return (field: null, error: _l10n.pluginPackagePreferencesMustBeObject);
    }
    final key = (raw['key'] as String?)?.trim() ?? '';
    if (!_prefKeyPattern.hasMatch(key)) {
      return (
        field: null,
        error: _l10n.pluginPackagePreferencesInvalidFormat(key),
      );
    }
    final label = (raw['label'] as String?)?.trim() ?? '';
    if (label.isEmpty) {
      return (
        field: null,
        error: _l10n.pluginPackagePreferencesLabelMissing(key),
      );
    }
    final type = PluginPreferenceType.fromWire(raw['type']);
    if (type == null) {
      return (
        field: null,
        error: _l10n.pluginPackagePreferencesTextNumberInvalid(key),
      );
    }
    final description = (raw['description'] as String?)?.trim() ?? '';
    final options = <PluginPreferenceOption>[];
    if (raw['options'] != null) {
      if (raw['options'] is! List) {
        return (
          field: null,
          error: _l10n.pluginPackagePreferencesOptionsMustBeArray(key),
        );
      }
      for (final item in raw['options'] as List) {
        final parsedOpt = PluginPreferenceOption.tryParse(item);
        if (parsedOpt.error != null || parsedOpt.option == null) {
          return (field: null, error: parsedOpt.error);
        }
        options.add(parsedOpt.option!);
      }
    }
    if (type == PluginPreferenceType.select && options.isEmpty) {
      return (
        field: null,
        error: _l10n.pluginPackagePreferencesSelectOptionsRequired(key),
      );
    }
    final defaultValue = raw['defaultValue'];
    if (type == PluginPreferenceType.boolean &&
        defaultValue != null &&
        defaultValue is! bool) {
      return (
        field: null,
        error: _l10n.pluginPackagePreferencesBooleanDefaultValueMustBeBoolean(
          key,
        ),
      );
    }
    if (type == PluginPreferenceType.number &&
        defaultValue != null &&
        defaultValue is! num) {
      return (
        field: null,
        error: _l10n.pluginPackagePreferencesNumberDefaultValueMustBeNumber(
          key,
        ),
      );
    }
    return (
      field: PluginPreferenceField(
        key: key,
        label: label,
        type: type,
        description: description,
        defaultValue: defaultValue,
        options: List.unmodifiable(options),
      ),
      error: null,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PluginPreferenceField &&
          other.key == key &&
          other.label == label &&
          other.type == type &&
          other.description == description &&
          other.defaultValue == defaultValue &&
          listEquals(other.options, options);

  @override
  int get hashCode => Object.hash(
    key,
    label,
    type,
    description,
    defaultValue,
    Object.hashAll(options),
  );
}

/// 功能增强扩展插件规格。
class FeatureExtensionPluginSpec {
  const FeatureExtensionPluginSpec({
    required this.id,
    required this.mount,
    required this.label,
    this.iconName = 'sparkle',
    required this.action,
    this.target,
    this.webUrl,
    this.title,
    this.fileNamePrefix,
    this.allowedHosts = const [],
  });

  factory FeatureExtensionPluginSpec.fromMap(Object? raw) {
    final parsed = tryParse(raw);
    if (parsed.error != null || parsed.spec == null) {
      throw FormatException(
        parsed.error ?? 'Invalid FeatureExtensionPluginSpec',
      );
    }
    return parsed.spec!;
  }

  final String id;
  final ExtensionMountPoint mount;
  final String label;
  final String iconName;
  final ExtensionActionType action;
  final String? target;
  final String? webUrl;
  final String? title;
  final String? fileNamePrefix;
  final List<String> allowedHosts;

  static const supportedJumpTargets = {
    'timetable',
    'homework',
    'schedule',
    'features',
    'settings',
    'profile',
  };

  Map<String, dynamic> toJson() => {
    'id': id,
    'mount': mount.name,
    'label': label,
    'iconName': iconName,
    'action': action.name,
    if (target != null && target!.isNotEmpty) 'target': target,
    if (webUrl != null && webUrl!.isNotEmpty) 'webUrl': webUrl,
    if (title != null && title!.isNotEmpty) 'title': title,
    if (fileNamePrefix != null && fileNamePrefix!.isNotEmpty)
      'fileNamePrefix': fileNamePrefix,
    if (allowedHosts.isNotEmpty) 'allowedHosts': allowedHosts,
  };

  static ({FeatureExtensionPluginSpec? spec, String? error}) tryParse(
    Object? raw,
  ) {
    if (raw is! Map) {
      return (spec: null, error: _l10n.pluginPackageExtensionMissing);
    }
    final mount = ExtensionMountPoint.fromWire(raw['mount']);
    if (mount == null) {
      return (spec: null, error: _l10n.pluginPackageExtensionMountInvalid);
    }
    final action = ExtensionActionType.fromWire(raw['action']);
    if (action == null) {
      return (spec: null, error: _l10n.pluginPackageExtensionActionInvalid);
    }
    final id = (raw['id'] as String?)?.trim() ?? '';
    if (id.isEmpty) {
      return (spec: null, error: _l10n.pluginPackageExtensionIdMissing);
    }
    if (!_extIdPattern.hasMatch(id)) {
      return (
        spec: null,
        error: _l10n.pluginPackageExtensionIdInvalidFormat(id),
      );
    }
    final labelRaw = raw['label'];
    final label = (labelRaw as String?)?.trim() ?? '';
    if (label.isEmpty) {
      return (spec: null, error: _l10n.pluginPackageExtensionLabelMissing(id));
    }
    final iconRaw = raw['iconName'];
    final iconName = iconRaw is String && iconRaw.trim().isNotEmpty
        ? iconRaw.trim()
        : 'sparkle';
    final targetRaw = raw['target'];
    final target = targetRaw is String && targetRaw.trim().isNotEmpty
        ? targetRaw.trim()
        : null;
    final webUrlRaw = raw['webUrl'];
    final webUrl = webUrlRaw is String && webUrlRaw.trim().isNotEmpty
        ? webUrlRaw.trim()
        : null;
    final titleRaw = raw['title'];
    final title = titleRaw is String && titleRaw.trim().isNotEmpty
        ? titleRaw.trim()
        : null;
    final prefixRaw = raw['fileNamePrefix'];
    final fileNamePrefix = prefixRaw is String && prefixRaw.trim().isNotEmpty
        ? prefixRaw.trim()
        : null;
    if (fileNamePrefix != null &&
        !_filePrefixPattern.hasMatch(fileNamePrefix)) {
      return (
        spec: null,
        error: _l10n.pluginPackageExtensionFileNamePrefixInvalid(id),
      );
    }

    if (action == ExtensionActionType.quickJump) {
      if (target == null ||
          !(supportedJumpTargets.contains(target) ||
              _isStableHookTarget(target))) {
        return (
          spec: null,
          error: _l10n.pluginPackageExtensionQuickJumpSupportedJumpTargetsInvalid(
            id,
            '${supportedJumpTargets.join(' / ')} / ${hostHookTargets.join(' / ')} / plugin:<suiteId>:node:<nodeId>',
          ),
        );
      }
    }
    if (action == ExtensionActionType.openWebPage) {
      if (webUrl == null || !isValidHttpsUrl(webUrl)) {
        return (
          spec: null,
          error: _l10n.pluginPackageExtensionOpenWebPageWebUrlInvalidHttpsUrl(
            id,
          ),
        );
      }
    } else if (webUrl != null && !isValidHttpsUrl(webUrl)) {
      return (
        spec: null,
        error: _l10n.pluginPackageExtensionWebUrlInvalidHttpsUrl(id),
      );
    }

    final hosts = <String>[];
    if (raw['allowedHosts'] is List) {
      for (final item in raw['allowedHosts'] as List) {
        if (item is String && item.trim().isNotEmpty) {
          final host = item.trim().toLowerCase();
          if (!isValidHostName(host)) {
            return (
              spec: null,
              error: _l10n.pluginPackageExtensionAllowedHostsInvalid(id, host),
            );
          }
          hosts.add(host);
        }
      }
    }

    return (
      spec: FeatureExtensionPluginSpec(
        id: id,
        mount: mount,
        label: label,
        iconName: iconName,
        action: action,
        target: target,
        webUrl: webUrl,
        title: title,
        fileNamePrefix: fileNamePrefix,
        allowedHosts: List.unmodifiable(hosts),
      ),
      error: null,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is FeatureExtensionPluginSpec &&
          other.id == id &&
          other.mount == mount &&
          other.label == label &&
          other.iconName == iconName &&
          other.action == action &&
          other.target == target &&
          other.webUrl == webUrl &&
          other.title == title &&
          other.fileNamePrefix == fileNamePrefix &&
          listEquals(other.allowedHosts, allowedHosts);

  @override
  int get hashCode => Object.hash(
    id,
    mount,
    label,
    iconName,
    action,
    target,
    webUrl,
    title,
    fileNamePrefix,
    Object.hashAll(allowedHosts),
  );
}

enum HookChannel { appearance, click }

const hostHookTargets = {'host:schedule:add'};

final _featureNodeHookTargetPattern = RegExp(
  r'^plugin:[a-zA-Z0-9][a-zA-Z0-9._-]{1,63}:node:[a-zA-Z0-9._-]+$',
);

bool _isStableHookTarget(String target) =>
    hostHookTargets.contains(target) ||
    _featureNodeHookTargetPattern.hasMatch(target);

String featureNodeHookTarget(String suiteId, String nodeId) =>
    'plugin:$suiteId:node:$nodeId';

typedef HookAppearance = ({String label, String? iconName, bool replaceBlock});

class PluginHookSpec {
  const PluginHookSpec._(this.target, this.appearance, this.click);
  final String target;
  final HookAppearance? appearance;
  final FeatureExtensionPluginSpec? click;

  bool claims(HookChannel channel) =>
      channel == HookChannel.appearance ? appearance != null : click != null;

  factory PluginHookSpec.fromMap(Object? raw) {
    if (raw is! Map) throw FormatException(_l10n.pluginPackageHookMustBeObject);
    final target = raw['target'];
    if (target is! String || !_isStableHookTarget(target)) {
      throw FormatException(_l10n.pluginPackageHookInvalidTarget);
    }
    HookAppearance? appearance;
    final visual = raw['appearance'];
    if (raw.containsKey('appearance')) {
      if (visual is! Map ||
          visual['label'] is! String ||
          (visual['label'] as String).trim().isEmpty ||
          visual['iconName'] != null && visual['iconName'] is! String ||
          visual['replaceBlock'] != null && visual['replaceBlock'] is! bool) {
        throw FormatException(_l10n.pluginPackageHookInvalid);
      }
      appearance = (
        label: (visual['label'] as String).trim(),
        iconName: visual['iconName'] as String?,
        replaceBlock: visual['replaceBlock'] == true,
      );
    }
    FeatureExtensionPluginSpec? click;
    if (raw.containsKey('click')) {
      final action = raw['click'];
      if (action is! Map) {
        throw FormatException(_l10n.pluginPackageHookClickActionInvalid);
      }
      click = FeatureExtensionPluginSpec.fromMap({
        ...action,
        'id': 'hook_click',
        'mount': 'manualOnly',
        'label': appearance?.label ?? target,
      });
    }
    if (appearance == null && click == null) {
      throw FormatException(_l10n.pluginPackageHookRequired);
    }
    return PluginHookSpec._(target, appearance, click);
  }

  Map<String, dynamic> toJson() => {
    'target': target,
    if (appearance case final value?)
      'appearance': {
        'label': value.label,
        if (value.iconName != null) 'iconName': value.iconName,
        if (value.replaceBlock) 'replaceBlock': true,
      },
    if (click != null) 'click': click!.toJson(),
  };

  @override
  bool operator ==(Object other) =>
      other is PluginHookSpec &&
      target == other.target &&
      appearance == other.appearance &&
      click == other.click;
  @override
  int get hashCode => Object.hash(target, appearance, click);
}

/// 插件套组所贡献的四大能力域集合。
class PluginContributes {
  const PluginContributes({
    this.timetable,
    this.featureSections = const [],
    this.homeworkProviders = const [],
    this.extensions = const [],
    this.hooks = const [],
  });

  factory PluginContributes.fromMap(Object? raw) {
    final parsed = tryParse(raw);
    if (parsed.error != null || parsed.contributes == null) {
      throw FormatException(parsed.error ?? 'Invalid PluginContributes');
    }
    return parsed.contributes!;
  }

  final TimetableProviderSpec? timetable;
  final List<FeatureSectionSpec> featureSections;
  final List<HomeworkProviderPluginSpec> homeworkProviders;
  final List<FeatureExtensionPluginSpec> extensions;
  final List<PluginHookSpec> hooks;

  bool get isEmpty =>
      timetable == null &&
      featureSections.isEmpty &&
      homeworkProviders.isEmpty &&
      extensions.isEmpty &&
      hooks.isEmpty;

  bool get isNotEmpty => !isEmpty;

  Map<String, dynamic> toJson() => {
    if (timetable != null) 'timetable': timetable!.toJson(),
    if (featureSections.isNotEmpty)
      'featureSections': [for (final s in featureSections) s.toJson()],
    if (homeworkProviders.isNotEmpty)
      'homeworkProviders': [for (final p in homeworkProviders) p.toJson()],
    if (hooks.isNotEmpty) 'hooks': [for (final hook in hooks) hook.toJson()],
    if (extensions.isNotEmpty)
      'extensions': [for (final e in extensions) e.toJson()],
  };

  static ({PluginContributes? contributes, String? error}) tryParse(
    Object? raw,
  ) {
    if (raw is! Map) {
      return (
        contributes: null,
        error: _l10n.pluginPackageJsonContributesMustBeObject,
      );
    }

    const domains = {
      'timetable',
      'featureSections',
      'homeworkProviders',
      'extensions',
      'hooks',
    };
    if (raw.keys.any((key) => !domains.contains(key))) {
      return (contributes: null, error: _l10n.pluginPackageMessageUnknown);
    }
    TimetableProviderSpec? timetable;
    if (raw['timetable'] != null) {
      final parsedTimetable = TimetableProviderSpec.tryParse(raw['timetable']);
      if (parsedTimetable.error != null) {
        return (contributes: null, error: parsedTimetable.error);
      }
      timetable = parsedTimetable.spec;
    }

    final featureSections = <FeatureSectionSpec>[];
    if (raw['featureSections'] != null) {
      if (raw['featureSections'] is! List) {
        return (
          contributes: null,
          error: _l10n.pluginPackageFeatureSectionsContributesMustBeArray,
        );
      }
      final seenSectionIds = <String>{};
      final seenNodeIds = <String>{};
      for (final item in raw['featureSections'] as List) {
        final parsedSec = FeatureSectionSpec.tryParse(item);
        if (parsedSec.error != null || parsedSec.section == null) {
          return (contributes: null, error: parsedSec.error);
        }
        final section = parsedSec.section!;
        if (!seenSectionIds.add(section.id)) {
          return (
            contributes: null,
            error: _l10n.pluginPackageFeatureSectionsContributesDuplicate(
              section.id,
            ),
          );
        }
        for (final node in section.nodes) {
          if (!seenNodeIds.add(node.id)) {
            return (
              contributes: null,
              error: _l10n.pluginPackageIdDuplicate(node.id),
            );
          }
        }
        featureSections.add(section);
      }
    }

    final homeworkProviders = <HomeworkProviderPluginSpec>[];
    if (raw['homeworkProviders'] != null) {
      if (raw['homeworkProviders'] is! List) {
        return (
          contributes: null,
          error: _l10n.pluginPackageHomeworkProvidersContributesMustBeArray,
        );
      }
      final seenHwIds = <String>{};
      for (final item in raw['homeworkProviders'] as List) {
        final parsedHw = HomeworkProviderPluginSpec.tryParse(
          item,
          requireId: true,
        );
        if (parsedHw.error != null || parsedHw.spec == null) {
          return (contributes: null, error: parsedHw.error);
        }
        final spec = parsedHw.spec!;
        if (!seenHwIds.add(spec.id)) {
          return (
            contributes: null,
            error: _l10n.pluginPackageHomeworkProvidersContributesDuplicate(
              spec.id,
            ),
          );
        }
        homeworkProviders.add(spec);
      }
    }

    final extensions = <FeatureExtensionPluginSpec>[];
    if (raw['extensions'] != null) {
      if (raw['extensions'] is! List) {
        return (
          contributes: null,
          error: _l10n.pluginPackageExtensionsContributesMustBeArray,
        );
      }
      final seenExtIds = <String>{};
      for (final item in raw['extensions'] as List) {
        final parsedExt = FeatureExtensionPluginSpec.tryParse(item);
        if (parsedExt.error != null || parsedExt.spec == null) {
          return (contributes: null, error: parsedExt.error);
        }
        final spec = parsedExt.spec!;
        if (!seenExtIds.add(spec.id)) {
          return (
            contributes: null,
            error: _l10n.pluginPackageExtensionsContributesDuplicate(spec.id),
          );
        }
        extensions.add(spec);
      }
    }

    final hooks = <PluginHookSpec>[];
    final targets = <String>{};
    if (raw.containsKey('hooks')) {
      if (raw['hooks'] is! List) {
        return (
          contributes: null,
          error: _l10n.pluginPackageHookHooksMustBeArray,
        );
      }
      try {
        for (final entry in raw['hooks'] as List) {
          final hook = PluginHookSpec.fromMap(entry);
          if (!targets.add(hook.target)) {
            throw FormatException(_l10n.pluginPackageHookDuplicate);
          }
          hooks.add(hook);
        }
      } on FormatException catch (error) {
        return (contributes: null, error: error.message);
      } on TypeError {
        return (
          contributes: null,
          error: _l10n.pluginPackageHookParameterTypeInvalid,
        );
      }
    }
    final result = PluginContributes(
      hooks: List.unmodifiable(hooks),
      timetable: timetable,
      featureSections: List.unmodifiable(featureSections),
      homeworkProviders: List.unmodifiable(homeworkProviders),
      extensions: List.unmodifiable(extensions),
    );
    if (result.isEmpty) {
      return (contributes: null, error: _l10n.pluginPackageContributesRequired);
    }

    return (contributes: result, error: null);
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PluginContributes &&
          other.timetable == timetable &&
          listEquals(other.featureSections, featureSections) &&
          listEquals(other.homeworkProviders, homeworkProviders) &&
          listEquals(other.extensions, extensions) &&
          listEquals(other.hooks, hooks);

  @override
  int get hashCode => Object.hash(
    timetable,
    Object.hashAll(featureSections),
    Object.hashAll(homeworkProviders),
    Object.hashAll(extensions),
    Object.hashAll(hooks),
  );
}

/// 湖应通插件套组包模型（Schema v2 [HatuPluginSuite]）。
class HatuPluginSuite {
  const HatuPluginSuite._raw({
    required this.schemaVersion,
    required this.id,
    required this.type,
    required this.name,
    required this.author,
    required this.version,
    required this.description,
    required this.permissions,
    required this.allowedHosts,
    required this.preferences,
    required this.contributes,
    required this.enabled,
    required this.builtIn,
    required this.sourceUrl,
    required this.sha256,
  });

  factory HatuPluginSuite.fromMap(Map<String, dynamic> map) {
    final parsed = tryParseMap(map);
    if (parsed.error != null || parsed.suite == null) {
      throw FormatException(parsed.error ?? 'Invalid HatuPluginSuite');
    }
    return parsed.suite!;
  }

  /// 解析用户粘贴或导入的 Schema v2 插件套组 JSON。
  static ({HatuPluginSuite? suite, String? error}) parseJson(
    String jsonSource,
  ) {
    final trimmed = jsonSource.trim();
    if (trimmed.isEmpty) {
      return (suite: null, error: _l10n.pluginPackagePluginJsonJSONEmpty);
    }
    if (utf8.encode(trimmed).length > _maxPluginJsonBytes) {
      return (suite: null, error: _l10n.pluginPackagePluginJsonJSONTooLarge);
    }
    if (exceedsJsonNestingDepth(trimmed)) {
      return (
        suite: null,
        error: '插件 JSON 嵌套层级超过安全上限（最大 $maxPluginJsonNestingDepth 层）',
      );
    }
    Object? decoded;
    try {
      decoded = jsonDecode(trimmed);
    } on FormatException {
      return (suite: null, error: _l10n.pluginPackageJsonInvalidFormat);
    }
    if (decoded is! Map) {
      return (
        suite: null,
        error: _l10n.pluginPackagePluginJsonJSONMustBeObject,
      );
    }
    return tryParseMap(decoded);
  }

  static ({HatuPluginSuite? suite, String? error}) tryParseMap(
    Map<dynamic, dynamic> raw,
  ) {
    if (exceedsObjectNestingDepth(raw)) {
      return (
        suite: null,
        error: '插件 JSON 嵌套层级超过安全上限（最大 $maxPluginJsonNestingDepth 层）',
      );
    }
    try {
      return _parseSuite(raw);
    } on TypeError {
      return (suite: null, error: _l10n.pluginPackageMessageInvalid);
    }
  }

  static ({HatuPluginSuite? suite, String? error}) _parseSuite(
    Map<dynamic, dynamic> raw,
  ) {
    final schemaVersion = raw['schemaVersion'];
    if (schemaVersion is! int || schemaVersion != hatuPluginSchemaVersion) {
      return (
        suite: null,
        error: _l10n
            .pluginPackageSchemaVersionHatuPluginSchemaVersionUnsupported(
              '$schemaVersion',
              '$hatuPluginSchemaVersion',
            ),
      );
    }

    final id = (raw['id'] as String?)?.trim() ?? '';
    if (!_suiteIdPattern.hasMatch(id)) {
      return (suite: null, error: _l10n.pluginPackageIdInvalid(id));
    }
    if (_reservedSuiteIds.contains(id) || id.startsWith('hatu.builtin.')) {
      return (suite: null, error: _l10n.pluginPackageIdConflict(id));
    }

    final name = (raw['name'] as String?)?.trim() ?? '';
    final author = (raw['author'] as String?)?.trim() ?? '';
    final version = (raw['version'] as String?)?.trim() ?? '';
    if (name.isEmpty || name.length > 48) {
      return (suite: null, error: _l10n.pluginPackageNameInvalidLength);
    }
    if (author.isEmpty || author.length > 48) {
      return (suite: null, error: _l10n.pluginPackageAuthorInvalidLength);
    }
    if (!_semverPattern.hasMatch(version)) {
      return (
        suite: null,
        error: _l10n.pluginPackageVersionInvalidFormat(version),
      );
    }

    final description = (raw['description'] as String?)?.trim() ?? '';
    if (description.isEmpty || description.length > 240) {
      return (suite: null, error: _l10n.pluginPackageDescriptionInvalidLength);
    }

    final type = HatuPluginType.fromWire(raw['category']);
    if (type == null || raw.containsKey('type')) {
      return (suite: null, error: _l10n.pluginPackageCategoryInvalid);
    }

    final sourceUrlRaw = raw['sourceUrl'];
    final sourceUrl = sourceUrlRaw is String && sourceUrlRaw.trim().isNotEmpty
        ? sourceUrlRaw.trim()
        : null;
    if (sourceUrl != null && !isValidHttpsUrl(sourceUrl)) {
      return (
        suite: null,
        error: _l10n.pluginPackageSourceUrlInvalidHttpsUrl(sourceUrl),
      );
    }

    final sha256Raw = raw['sha256'];
    final sha256 = sha256Raw is String && sha256Raw.trim().isNotEmpty
        ? sha256Raw.trim().toLowerCase()
        : null;
    if (sha256 != null && !_sha256HexPattern.hasMatch(sha256)) {
      return (suite: null, error: _l10n.pluginPackageSha256InvalidFormat);
    }

    final permissions = <String>[];
    if (raw['permissions'] != null) {
      if (raw['permissions'] is! List) {
        return (
          suite: null,
          error: _l10n.pluginPackagePermissionsMustBeStringArray,
        );
      }
      for (final item in raw['permissions'] as List) {
        if (item is! String || !isValidPermissionTag(item)) {
          return (suite: null, error: 'permissions 包含非法权限标签：$item');
        }
        permissions.add(item.trim());
      }
    }

    final hosts = <String>[];
    if (raw['allowedHosts'] != null) {
      if (raw['allowedHosts'] is! List) {
        return (
          suite: null,
          error: _l10n.pluginPackageAllowedHostsMustBeStringArray,
        );
      }
      for (final item in raw['allowedHosts'] as List) {
        if (item is String && item.trim().isNotEmpty) {
          final host = item.trim().toLowerCase();
          if (!isValidHostName(host)) {
            return (
              suite: null,
              error: _l10n.pluginPackageAllowedHostsInvalid(host),
            );
          }
          hosts.add(host);
        }
      }
    }

    final preferences = <PluginPreferenceField>[];
    if (raw['preferences'] != null) {
      if (raw['preferences'] is! List) {
        return (suite: null, error: _l10n.pluginPackagePreferencesMustBeArray);
      }
      final seenPrefKeys = <String>{};
      for (final item in raw['preferences'] as List) {
        final parsedPref = PluginPreferenceField.tryParse(item);
        if (parsedPref.error != null || parsedPref.field == null) {
          return (suite: null, error: parsedPref.error);
        }
        final field = parsedPref.field!;
        if (!seenPrefKeys.add(field.key)) {
          return (
            suite: null,
            error: _l10n.pluginPackagePreferencesDuplicate(field.key),
          );
        }
        preferences.add(field);
      }
    }

    final enabled = raw['enabled'] is bool ? raw['enabled'] as bool : true;

    final rawContributes = raw['contributes'];
    if (rawContributes == null) {
      return (suite: null, error: _l10n.pluginPackageContributesMissing);
    }
    final parsedContributes = PluginContributes.tryParse(rawContributes);
    if (parsedContributes.error != null ||
        parsedContributes.contributes == null) {
      return (suite: null, error: parsedContributes.error);
    }

    final contributes = parsedContributes.contributes!;
    final valid = switch (type) {
      HatuPluginType.academic =>
        contributes.timetable != null &&
            contributes.extensions.isEmpty &&
            contributes.homeworkProviders.isEmpty &&
            contributes.hooks.isEmpty,
      HatuPluginType.homework =>
        contributes.homeworkProviders.length == 1 &&
            contributes.timetable == null &&
            contributes.featureSections.isEmpty &&
            contributes.extensions.isEmpty &&
            contributes.hooks.isEmpty,
      HatuPluginType.feature =>
        contributes.timetable == null && contributes.homeworkProviders.isEmpty,
    };
    if (!valid) {
      return (suite: null, error: _l10n.pluginPackageCategoryMismatch);
    }
    final declaredPermissions = permissions.toSet();
    final requiredPermissions = requiredPermissionsForContributes(contributes);
    final missingPermissions = [
      for (final perm in requiredPermissions)
        if (!declaredPermissions.contains(perm)) perm,
    ]..sort();
    if (missingPermissions.isNotEmpty) {
      return (
        suite: null,
        error: 'permissions 缺少与贡献能力对应的必选权限声明：${missingPermissions.join('、')}',
      );
    }
    final suite = HatuPluginSuite._raw(
      schemaVersion: hatuPluginSchemaVersion,
      id: id,
      type: type,
      name: name,
      author: author,
      version: version,
      description: description,
      permissions: List.unmodifiable(permissions),
      allowedHosts: List.unmodifiable(hosts),
      preferences: List.unmodifiable(preferences),
      contributes: contributes,
      enabled: enabled,
      builtIn: false,
      sourceUrl: sourceUrl,
      sha256: sha256,
    );
    return (suite: suite, error: null);
  }

  final int schemaVersion;
  final String id;
  final HatuPluginType type;
  final String name;
  final String author;
  final String version;
  final String description;
  String get category => type.name;
  final List<String> permissions;
  final List<String> allowedHosts;
  final List<PluginPreferenceField> preferences;
  final PluginContributes contributes;
  final bool enabled;
  final bool builtIn;
  final String? sourceUrl;
  final String? sha256;

  bool get hasTimetable => contributes.timetable != null;
  bool get hasNoticeBell => contributes.timetable?.noticeBell != null;
  bool get hasFeatures => contributes.featureSections.isNotEmpty;
  bool get hasHomework => contributes.homeworkProviders.isNotEmpty;
  bool get hasExtensions => contributes.extensions.isNotEmpty;

  int get featureNodeCount => contributes.featureSections.fold(
    0,
    (sum, section) => sum + section.nodes.length,
  );

  /// 汇总套组内声明的所有 HTTPS 白名单域名（小写去重）。
  List<String> get effectiveAllowedHosts {
    final result = <String>{};
    void addHost(String raw) {
      final host = raw.trim().toLowerCase();
      if (host.isNotEmpty && isValidHostName(host)) {
        result.add(host);
      }
    }

    void addUrlHost(String? rawUrl) {
      if (rawUrl == null || !isValidHttpsUrl(rawUrl)) return;
      final host = Uri.tryParse(rawUrl.trim())?.host;
      if (host != null && host.isNotEmpty) addHost(host);
    }

    for (final host in allowedHosts) {
      addHost(host);
    }
    final tt = contributes.timetable;
    if (tt != null) {
      for (final host in tt.allowedHosts) {
        addHost(host);
      }
      addUrlHost(tt.webLoginUrl);
      addUrlHost(tt.apiBaseUrl);
    }
    for (final hw in contributes.homeworkProviders) {
      for (final host in hw.trustedHttpHosts) {
        addHost(host);
      }
      addUrlHost(hw.loginUrl);
      addUrlHost(hw.coursesEndpoint);
      addUrlHost(hw.courseTasksEndpoint);
    }
    for (final ext in [
      ...contributes.extensions,
      for (final hook in contributes.hooks)
        if (hook.click != null) hook.click!,
    ]) {
      for (final host in ext.allowedHosts) {
        addHost(host);
      }
      addUrlHost(ext.webUrl);
    }
    for (final section in contributes.featureSections) {
      for (final node in section.nodes) {
        for (final urlKey in const [
          'url',
          'loginUrl',
          'fallbackUrl',
          'endpoint',
        ]) {
          addUrlHost(node.config[urlKey]?.toString());
        }
      }
    }
    return List.unmodifiable(result);
  }

  HatuPluginSuite copyWith({
    bool? enabled,
    String? version,
    String? sourceUrl,
    String? sha256,
    List<PluginPreferenceField>? preferences,
  }) => HatuPluginSuite._raw(
    schemaVersion: schemaVersion,
    id: id,
    type: type,
    name: name,
    author: author,
    version: version ?? this.version,
    description: description,
    permissions: permissions,
    allowedHosts: allowedHosts,
    preferences: preferences ?? this.preferences,
    contributes: contributes,
    enabled: enabled ?? this.enabled,
    builtIn: builtIn,
    sourceUrl: sourceUrl ?? this.sourceUrl,
    sha256: sha256 ?? this.sha256,
  );

  Map<String, dynamic> toJson() => {
    'schemaVersion': schemaVersion,
    'id': id,
    'name': name,
    'author': author,
    'version': version,
    'description': description,
    'category': category,
    if (permissions.isNotEmpty) 'permissions': permissions,
    if (allowedHosts.isNotEmpty) 'allowedHosts': allowedHosts,
    if (preferences.isNotEmpty)
      'preferences': [for (final field in preferences) field.toJson()],
    'contributes': contributes.toJson(),
    'enabled': enabled,
    if (sourceUrl != null && sourceUrl!.isNotEmpty) 'sourceUrl': sourceUrl,
    if (sha256 != null && sha256!.isNotEmpty) 'sha256': sha256,
  };

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is HatuPluginSuite &&
          other.schemaVersion == schemaVersion &&
          other.id == id &&
          other.type == type &&
          other.name == name &&
          other.author == author &&
          other.version == version &&
          other.description == description &&
          listEquals(other.permissions, permissions) &&
          listEquals(other.allowedHosts, allowedHosts) &&
          listEquals(other.preferences, preferences) &&
          other.contributes == contributes &&
          other.enabled == enabled &&
          other.builtIn == builtIn &&
          other.sourceUrl == sourceUrl &&
          other.sha256 == sha256;

  @override
  int get hashCode => Object.hash(
    schemaVersion,
    id,
    type,
    name,
    author,
    version,
    description,
    Object.hashAll(permissions),
    Object.hashAll(allowedHosts),
    Object.hashAll(preferences),
    contributes,
    enabled,
    builtIn,
    sourceUrl,
    sha256,
  );
}
