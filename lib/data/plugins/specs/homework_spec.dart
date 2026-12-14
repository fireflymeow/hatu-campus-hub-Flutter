import 'dart:convert';
import 'dart:ui' show Locale;

import 'package:flutter/foundation.dart';

import '../../../l10n/l10n.dart';

import '../../homework/homework_transport.dart';
import 'timetable_spec.dart';

AppLocalizations get _l10n => lookupAppLocalizations(const Locale('zh'));

/// 作业供应商运行驱动类型。
enum HomeworkDriverKind {
  chaoxing,
  ityxb,
  declarative,
  js;

  const HomeworkDriverKind();

  String get label => switch (this) {
    HomeworkDriverKind.chaoxing => _l10n.homeworkDriverChaoxingLabel,
    HomeworkDriverKind.ityxb => _l10n.homeworkDriverItyxbLabel,
    HomeworkDriverKind.declarative => _l10n.homeworkDriverDeclarativeLabel,
    HomeworkDriverKind.js => _l10n.homeworkDriverJsLabel,
  };

  static HomeworkDriverKind? fromWire(Object? raw) => switch (raw) {
    'chaoxing' => HomeworkDriverKind.chaoxing,
    'ityxb' => HomeworkDriverKind.ityxb,
    'declarative' => HomeworkDriverKind.declarative,
    'js' => HomeworkDriverKind.js,
    _ => null,
  };
}

const _defaultChaoxingLoginUrl =
    'https://passport2.chaoxing.com/login?fid=&refer=https%3A%2F%2Fi.chaoxing.com';
const _defaultItyxbLoginUrl = 'https://stu.ityxb.com/Classroom/course/learning';

String _strOr(Object? value, String fallback) =>
    value is String && value.trim().isNotEmpty ? value.trim() : fallback;

String? _optStr(Object? value) =>
    value is String && value.trim().isNotEmpty ? value.trim() : null;

const _reservedPluginRequestHeaders = <String>{
  'cookie',
  'host',
  'authorization',
  'content-length',
  'transfer-encoding',
  'proxy-authorization',
};
final _headerControlCharsPattern = RegExp(r'[\x00-\x1f\x7f]');

/// 清理插件 HTTP 请求头值中的 `\r`、`\n` 及其他控制字符，防 CRLF 头注入。
String sanitizePluginHeaderValue(String raw) =>
    raw.replaceAll(_headerControlCharsPattern, '');

/// 过滤插件自定义请求头：剔除保留安全头（Cookie/Host/Authorization 等）并清理控制字符。
Map<String, String> sanitizePluginRequestHeaders(
  Map<String, String> customHeaders,
) {
  final sanitized = <String, String>{};
  for (final entry in customHeaders.entries) {
    final key = sanitizePluginHeaderValue(entry.key).trim();
    if (key.isEmpty ||
        _reservedPluginRequestHeaders.contains(key.toLowerCase())) {
      continue;
    }
    sanitized[key] = sanitizePluginHeaderValue(entry.value);
  }
  return sanitized;
}

Map<String, String> _parseStringMap(Object? raw) {
  if (raw is! Map) return const {};
  return Map<String, String>.unmodifiable({
    for (final entry in raw.entries)
      if (entry.key is String &&
          (entry.key as String).trim().isNotEmpty &&
          entry.value != null)
        (entry.key as String).trim(): entry.value.toString(),
  });
}

Object? _freezeBody(Object? raw, {int depth = 0}) {
  if (depth > maxPluginJsonNestingDepth) {
    throw const FormatException('作业请求体 JSON 嵌套层级超过上限');
  }
  return switch (raw) {
    Map() => Map<String, Object?>.unmodifiable({
      for (final entry in raw.entries)
        entry.key.toString(): _freezeBody(entry.value, depth: depth + 1),
    }),
    List() => List<Object?>.unmodifiable(
      raw.map((item) => _freezeBody(item, depth: depth + 1)),
    ),
    _ => raw,
  };
}

/// 作业供应商插件规格（套组 `contributes.homeworkProviders`）。
class HomeworkProviderPluginSpec {
  const HomeworkProviderPluginSpec({
    this.id = '',
    this.name = '',
    this.driver = HomeworkDriverKind.declarative,
    required this.loginUrl,
    required this.coursesEndpoint,
    this.courseTasksEndpoint,
    this.httpMethod = 'GET',
    this.headers = const {},
    this.requestBody,
    this.tasksHttpMethod = 'GET',
    this.tasksHeaders = const {},
    this.tasksRequestBody,
    this.jsScript,
    this.shortName,
    this.loginTitle,
    String? loginHint,
    this.userAgent = homeworkDesktopUa,
    this.trustedHttpHosts = const {},
    this.sessionCookies = const [],
    this.courseListPath = 'data',
    this.courseIdField = 'id',
    this.courseTitleField = 'title',
    this.courseTeacherField = 'teacher',
    this.taskListPath = 'tasks',
    this.taskIdField = 'id',
    this.taskTitleField = 'title',
    this.taskDeadlineField = 'deadline',
    this.taskStatusField = 'status',
    this.taskUrlField = 'url',
  }) : // 保持对外形参名 loginHint 且字段保持私有，故不复用初始化形参。
       // ignore: prefer_initializing_formals
       _loginHint = loginHint;

  factory HomeworkProviderPluginSpec.fromMap(
    Object? raw, {
    String? fallbackId,
    String? fallbackName,
    bool requireId = false,
  }) {
    final parsed = tryParse(
      raw,
      fallbackId: fallbackId,
      fallbackName: fallbackName,
      requireId: requireId,
    );
    if (parsed.error != null || parsed.spec == null) {
      throw FormatException(
        parsed.error ?? 'Invalid HomeworkProviderPluginSpec',
      );
    }
    return parsed.spec!;
  }

  final String id;
  final String name;
  final HomeworkDriverKind driver;
  final String loginUrl;
  final String coursesEndpoint;
  final String? courseTasksEndpoint;
  final String httpMethod;
  final Map<String, String> headers;
  final Object? requestBody;
  final String tasksHttpMethod;
  final Map<String, String> tasksHeaders;
  final Object? tasksRequestBody;
  final String? jsScript;
  final String? shortName;
  final String? loginTitle;
  final String? _loginHint;

  String get loginHint => _loginHint ?? _l10n.homeworkDefaultLoginHint;
  final String userAgent;
  final Set<String> trustedHttpHosts;
  final List<String> sessionCookies;
  final String courseListPath;
  final String courseIdField;
  final String courseTitleField;
  final String courseTeacherField;
  final String taskListPath;
  final String taskIdField;
  final String taskTitleField;
  final String taskDeadlineField;
  final String taskStatusField;
  final String taskUrlField;

  HomeworkProviderPluginSpec copyWith({String? id, String? name}) =>
      HomeworkProviderPluginSpec(
        id: id ?? this.id,
        name: name ?? this.name,
        driver: driver,
        loginUrl: loginUrl,
        coursesEndpoint: coursesEndpoint,
        courseTasksEndpoint: courseTasksEndpoint,
        httpMethod: httpMethod,
        headers: headers,
        requestBody: requestBody,
        tasksHttpMethod: tasksHttpMethod,
        tasksHeaders: tasksHeaders,
        tasksRequestBody: tasksRequestBody,
        jsScript: jsScript,
        shortName: shortName,
        loginTitle: loginTitle,
        loginHint: loginHint,
        userAgent: userAgent,
        trustedHttpHosts: trustedHttpHosts,
        sessionCookies: sessionCookies,
        courseListPath: courseListPath,
        courseIdField: courseIdField,
        courseTitleField: courseTitleField,
        courseTeacherField: courseTeacherField,
        taskListPath: taskListPath,
        taskIdField: taskIdField,
        taskTitleField: taskTitleField,
        taskDeadlineField: taskDeadlineField,
        taskStatusField: taskStatusField,
        taskUrlField: taskUrlField,
      );

  Map<String, dynamic> toJson() => {
    if (id.isNotEmpty) 'id': id,
    if (name.isNotEmpty) 'name': name,
    'driver': driver.name,
    'loginUrl': loginUrl,
    'coursesEndpoint': coursesEndpoint,
    if (courseTasksEndpoint != null && courseTasksEndpoint!.isNotEmpty)
      'courseTasksEndpoint': courseTasksEndpoint,
    if (httpMethod != 'GET') 'httpMethod': httpMethod,
    if (headers.isNotEmpty) 'headers': headers,
    if (requestBody != null) 'requestBody': requestBody,
    if (tasksHttpMethod != 'GET') 'tasksHttpMethod': tasksHttpMethod,
    if (tasksHeaders.isNotEmpty) 'tasksHeaders': tasksHeaders,
    if (tasksRequestBody != null) 'tasksRequestBody': tasksRequestBody,
    if (jsScript != null && jsScript!.isNotEmpty) 'jsScript': jsScript,
    if (shortName != null && shortName!.isNotEmpty) 'shortName': shortName,
    if (loginTitle != null && loginTitle!.isNotEmpty) 'loginTitle': loginTitle,
    'loginHint': loginHint,
    'userAgent': userAgent,
    'trustedHttpHosts': trustedHttpHosts.toList(),
    'sessionCookies': sessionCookies,
    'courseListPath': courseListPath,
    'courseIdField': courseIdField,
    'courseTitleField': courseTitleField,
    'courseTeacherField': courseTeacherField,
    'taskListPath': taskListPath,
    'taskIdField': taskIdField,
    'taskTitleField': taskTitleField,
    'taskDeadlineField': taskDeadlineField,
    'taskStatusField': taskStatusField,
    'taskUrlField': taskUrlField,
  };

  static final _providerIdPattern = RegExp(
    r'^[a-zA-Z0-9][a-zA-Z0-9._-]{1,63}$',
  );

  static ({HomeworkProviderPluginSpec? spec, String? error}) tryParse(
    Object? raw, {
    String? fallbackId,
    String? fallbackName,
    bool requireId = false,
  }) {
    if (raw is! Map) {
      return (
        spec: null,
        error: _l10n.pluginHomeworkSpecHomeworkProviderMissing,
      );
    }

    final driverRaw = raw['driver'];
    final HomeworkDriverKind driver;
    if (driverRaw == null) {
      driver = HomeworkDriverKind.declarative;
    } else {
      final parsedDriver = HomeworkDriverKind.fromWire(driverRaw);
      if (parsedDriver == null) {
        return (
          spec: null,
          error: _l10n.pluginHomeworkSpecHomeworkProviderDriverChaoxingInvalid,
        );
      }
      driver = parsedDriver;
    }

    final defaultId = switch (driver) {
      HomeworkDriverKind.chaoxing => 'chaoxing',
      HomeworkDriverKind.ityxb => 'ityxb',
      _ => '',
    };
    final id = _strOr(raw['id'], _strOr(fallbackId, defaultId));
    if (defaultId.isNotEmpty && id != defaultId) {
      return (
        spec: null,
        error: _l10n.pluginHomeworkSpecBuiltInDriverIdMismatch(defaultId),
      );
    }
    if (requireId && id.isEmpty) {
      return (
        spec: null,
        error: _l10n.pluginHomeworkSpecHomeworkProviderIdMissing,
      );
    }
    if (id.isNotEmpty) {
      if (!_providerIdPattern.hasMatch(id)) {
        return (
          spec: null,
          error: _l10n.pluginHomeworkSpecHomeworkProviderIdInvalid(id),
        );
      }
      if (id == 'all' || id.startsWith('hatu.builtin.')) {
        return (
          spec: null,
          error: _l10n.pluginHomeworkSpecHomeworkProviderIdConflict(id),
        );
      }
      if ((id == 'chaoxing' && driver != HomeworkDriverKind.chaoxing) ||
          (id == 'ityxb' && driver != HomeworkDriverKind.ityxb)) {
        return (
          spec: null,
          error: _l10n.pluginHomeworkSpecReservedIdDriverMismatch(id),
        );
      }
    }

    final defaultName = switch (driver) {
      HomeworkDriverKind.chaoxing => _l10n.homeworkChaoxingName,
      HomeworkDriverKind.ityxb => _l10n.homeworkItyxbName,
      _ => '',
    };
    final name = _strOr(raw['name'], _strOr(fallbackName, defaultName));
    if (requireId && (name.isEmpty || name.length > 48)) {
      return (
        spec: null,
        error: _l10n.pluginHomeworkSpecHomeworkProviderIsEmptyMissing(
          id.isEmpty ? '' : id,
        ),
      );
    }

    final defaultLogin = switch (driver) {
      HomeworkDriverKind.chaoxing => _defaultChaoxingLoginUrl,
      HomeworkDriverKind.ityxb => _defaultItyxbLoginUrl,
      _ => '',
    };
    final loginUrl = _strOr(raw['loginUrl'], defaultLogin);
    if (!isValidHttpsUrl(loginUrl)) {
      return (
        spec: null,
        error: _l10n.pluginHomeworkSpecHomeworkProviderLoginUrlInvalidHttpsUrl,
      );
    }

    final coursesEndpoint = (raw['coursesEndpoint'] as String?)?.trim() ?? '';
    if (driver == HomeworkDriverKind.declarative &&
        !isValidHttpsUrl(coursesEndpoint)) {
      return (
        spec: null,
        error: _l10n
            .pluginHomeworkSpecHomeworkProviderCoursesEndpointInvalidHttpsUrl,
      );
    }
    if (coursesEndpoint.isNotEmpty && !isValidHttpsUrl(coursesEndpoint)) {
      return (
        spec: null,
        error: _l10n
            .pluginHomeworkSpecHomeworkProviderCoursesEndpointInvalidHttpsUrl,
      );
    }

    final courseTasksEndpoint = _optStr(raw['courseTasksEndpoint']);
    if (courseTasksEndpoint != null && !isValidHttpsUrl(courseTasksEndpoint)) {
      return (
        spec: null,
        error: _l10n
            .pluginHomeworkSpecHomeworkProviderCourseTasksEndpointInvalidHttpsUrl,
      );
    }

    final httpMethod = _strOr(raw['httpMethod'], 'GET').toUpperCase();
    if (httpMethod != 'GET' && httpMethod != 'POST') {
      return (spec: null, error: _l10n.pluginHomeworkSpecHttpMethodUnsupported);
    }
    final tasksHttpMethod = _strOr(raw['tasksHttpMethod'], 'GET').toUpperCase();
    if (tasksHttpMethod != 'GET' && tasksHttpMethod != 'POST') {
      return (
        spec: null,
        error: _l10n.pluginHomeworkSpecTasksHttpMethodUnsupported,
      );
    }

    final jsScript = _optStr(raw['jsScript']);
    if (driver == HomeworkDriverKind.js && jsScript == null) {
      return (
        spec: null,
        error: _l10n.pluginHomeworkSpecHomeworkProviderJsJsScriptRequired,
      );
    }

    final hosts = <String>{};
    if (raw['trustedHttpHosts'] != null) {
      if (raw['trustedHttpHosts'] is! List) {
        return (
          spec: null,
          error: _l10n.pluginPackageAllowedHostsMustBeStringArray,
        );
      }
      for (final item in raw['trustedHttpHosts'] as List) {
        if (item is! String) {
          return (
            spec: null,
            error: _l10n.pluginPackageAllowedHostsInvalid('$item'),
          );
        }
        final host = item.trim().toLowerCase();
        if (host.isEmpty || !isValidHostName(host)) {
          return (
            spec: null,
            error: _l10n.pluginPackageAllowedHostsInvalid(host),
          );
        }
        hosts.add(host);
      }
    }
    final cookies = <String>[
      if (raw['sessionCookies'] is List)
        for (final item in raw['sessionCookies'] as List)
          if (item is String && item.trim().isNotEmpty) item.trim(),
    ];

    final Object? frozenRequestBody;
    final Object? frozenTasksRequestBody;
    try {
      frozenRequestBody = _freezeBody(raw['requestBody']);
      frozenTasksRequestBody = _freezeBody(raw['tasksRequestBody']);
    } on FormatException catch (e) {
      return (spec: null, error: e.message);
    }

    return (
      spec: HomeworkProviderPluginSpec(
        id: id,
        name: name,
        driver: driver,
        loginUrl: loginUrl,
        coursesEndpoint: coursesEndpoint,
        courseTasksEndpoint: courseTasksEndpoint,
        httpMethod: httpMethod,
        headers: _parseStringMap(raw['headers']),
        requestBody: frozenRequestBody,
        tasksHttpMethod: tasksHttpMethod,
        tasksHeaders: _parseStringMap(raw['tasksHeaders']),
        tasksRequestBody: frozenTasksRequestBody,
        jsScript: jsScript,
        shortName: _optStr(raw['shortName']),
        loginTitle: _optStr(raw['loginTitle']),
        loginHint: _strOr(raw['loginHint'], _l10n.homeworkDefaultLoginHint),
        userAgent: _strOr(raw['userAgent'], homeworkDesktopUa),
        trustedHttpHosts: Set.unmodifiable(hosts),
        sessionCookies: List.unmodifiable(cookies),
        courseListPath: _strOr(raw['courseListPath'], 'data'),
        courseIdField: _strOr(raw['courseIdField'], 'id'),
        courseTitleField: _strOr(raw['courseTitleField'], 'title'),
        courseTeacherField: _strOr(raw['courseTeacherField'], 'teacher'),
        taskListPath: _strOr(raw['taskListPath'], 'tasks'),
        taskIdField: _strOr(raw['taskIdField'], 'id'),
        taskTitleField: _strOr(raw['taskTitleField'], 'title'),
        taskDeadlineField: _strOr(raw['taskDeadlineField'], 'deadline'),
        taskStatusField: _strOr(raw['taskStatusField'], 'status'),
        taskUrlField: _strOr(raw['taskUrlField'], 'url'),
      ),
      error: null,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is HomeworkProviderPluginSpec &&
          other.id == id &&
          other.name == name &&
          other.driver == driver &&
          other.loginUrl == loginUrl &&
          other.coursesEndpoint == coursesEndpoint &&
          other.courseTasksEndpoint == courseTasksEndpoint &&
          other.httpMethod == httpMethod &&
          mapEquals(other.headers, headers) &&
          jsonEncode(other.requestBody) == jsonEncode(requestBody) &&
          other.tasksHttpMethod == tasksHttpMethod &&
          mapEquals(other.tasksHeaders, tasksHeaders) &&
          jsonEncode(other.tasksRequestBody) == jsonEncode(tasksRequestBody) &&
          other.jsScript == jsScript &&
          other.shortName == shortName &&
          other.loginTitle == loginTitle &&
          other.loginHint == loginHint &&
          other.userAgent == userAgent &&
          setEquals(other.trustedHttpHosts, trustedHttpHosts) &&
          listEquals(other.sessionCookies, sessionCookies) &&
          other.courseListPath == courseListPath &&
          other.courseIdField == courseIdField &&
          other.courseTitleField == courseTitleField &&
          other.courseTeacherField == courseTeacherField &&
          other.taskListPath == taskListPath &&
          other.taskIdField == taskIdField &&
          other.taskTitleField == taskTitleField &&
          other.taskDeadlineField == taskDeadlineField &&
          other.taskStatusField == taskStatusField &&
          other.taskUrlField == taskUrlField;

  @override
  int get hashCode => Object.hashAll([
    id,
    name,
    driver,
    loginUrl,
    coursesEndpoint,
    courseTasksEndpoint,
    httpMethod,
    jsonEncode(headers),
    jsonEncode(requestBody),
    tasksHttpMethod,
    jsonEncode(tasksHeaders),
    jsonEncode(tasksRequestBody),
    jsScript,
    shortName,
    loginTitle,
    loginHint,
    userAgent,
    Object.hashAllUnordered(trustedHttpHosts),
    Object.hashAll(sessionCookies),
    courseListPath,
    courseIdField,
    courseTitleField,
    courseTeacherField,
    taskListPath,
    taskIdField,
    taskTitleField,
    taskDeadlineField,
    taskStatusField,
    taskUrlField,
  ]);
}
