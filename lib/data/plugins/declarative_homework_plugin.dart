import 'dart:convert';
import 'dart:ui' show Locale;

import 'package:dio/dio.dart';

import '../homework/homework_plugin.dart';
import '../homework/homework_time.dart';
import '../homework/homework_transport.dart';
import 'plugin_package.dart';
import '../../l10n/l10n.dart';

AppLocalizations get _l10n => lookupAppLocalizations(const Locale('zh'));

/// 将声明式作业供应商规格（套组 `contributes.homeworkProviders` 条目）转换为可运行的 [HomeworkPlugin]。
class DeclarativeHomeworkPlugin implements HomeworkPlugin {
  DeclarativeHomeworkPlugin(
    this.suite, {
    HomeworkProviderPluginSpec? spec,
    Dio? dio,
  }) : _spec =
           spec ??
           suite.contributes.homeworkProviders.firstOrNull ??
           (throw ArgumentError('插件 ${suite.id} 未包含可用的作业供应商规格')),
       _dio =
           dio ??
           Dio(
             BaseOptions(
               connectTimeout: const Duration(seconds: 15),
               receiveTimeout: const Duration(seconds: 15),
               followRedirects: false,
               maxRedirects: 0,
             ),
           );

  final HatuPluginSuite suite;
  final HomeworkProviderPluginSpec _spec;
  final Dio _dio;

  static final _newlinePattern = RegExp(r'[\r\n]');
  static final _dateOnlyPattern = RegExp(r'^\d{4}-\d{2}-\d{2}$');
  static final _zoneSuffixPattern = RegExp(r'(?:[zZ]|[+-]\d{2}:?\d{2})$');

  String get _effectiveId => _spec.id.isNotEmpty ? _spec.id : suite.id;
  String get _effectiveName => _spec.name.isNotEmpty ? _spec.name : suite.name;

  @override
  late final HomeworkPluginManifest manifest = HomeworkPluginManifest(
    id: _effectiveId,
    name: _effectiveName,
    shortName: (_spec.shortName != null && _spec.shortName!.isNotEmpty)
        ? _spec.shortName!
        : (_effectiveName.length <= 4
              ? _effectiveName
              : _effectiveName.substring(0, 4)),
    loginUrl: _spec.loginUrl,
    loginTitle:
        _spec.loginTitle ?? _l10n.homeworkDeclarativeLoginTitle(_effectiveName),
    loginHint: _spec.loginHint,
    userAgent: _spec.userAgent,
    trustedHttpHosts: _spec.trustedHttpHosts,
    capabilities: const {
      HomeworkPluginCapability.courseList,
      HomeworkPluginCapability.webviewDetail,
    },
    defaultViewMode: HomeworkViewMode.todo,
    enabledByDefault: suite.enabled,
  );

  @override
  bool isValidSession(String rawSession) {
    final trimmed = rawSession.trim();
    if (trimmed.isEmpty || _newlinePattern.hasMatch(trimmed)) return false;
    if (_spec.sessionCookies.isEmpty) return true;
    final names = <String>{
      for (final part in trimmed.split(';'))
        if (part.indexOf('=') case final idx when idx > 0)
          if (part.substring(idx + 1).trim().isNotEmpty)
            part.substring(0, idx).trim(),
    };
    return names.containsAll(_spec.sessionCookies);
  }

  @override
  Future<void> prepareLogin(HomeworkWebPort port) async {}

  @override
  Future<String?> waitForWebLogin(
    HomeworkWebPort port,
    Uri? Function() address,
    CancelToken token,
  ) async => null;

  @override
  Future<String?> captureWebSession(HomeworkWebPort port) async {
    final raw = await port.cookies(Uri.parse(_spec.loginUrl));
    if (raw.isEmpty) return null;
    final header = raw
        .where((c) => c.name.isNotEmpty && c.value.isNotEmpty)
        .map((c) => '${c.name}=${c.value}')
        .join('; ');
    return isValidSession(header) ? header : null;
  }

  Future<Object?> _requestJson({
    required String url,
    required String method,
    required Map<String, String> customHeaders,
    required Object? body,
    required String rawSession,
    required CancelToken cancelToken,
  }) async {
    if (!isAllowedHttpsUrlForHosts(url, suite.effectiveAllowedHosts)) {
      throw const FormatException('目标地址必须为合法 https:// 且命中插件允许域名白名单');
    }
    final headers = <String, String>{
      'User-Agent': sanitizePluginHeaderValue(_spec.userAgent),
      'Accept': 'application/json',
      ...sanitizePluginRequestHeaders(customHeaders),
      'Cookie': sanitizePluginHeaderValue(rawSession),
    };
    final normalizedMethod = method.toUpperCase();
    final Response<Object?> response;
    if (normalizedMethod == 'GET' && body == null) {
      response = await _dio.get<Object?>(
        url,
        cancelToken: cancelToken,
        options: Options(
          headers: headers,
          followRedirects: false,
          maxRedirects: 0,
          validateStatus: (code) => code != null && code < 500,
        ),
      );
    } else {
      response = await _dio.request<Object?>(
        url,
        data: body,
        cancelToken: cancelToken,
        options: Options(
          method: normalizedMethod,
          headers: headers,
          followRedirects: false,
          maxRedirects: 0,
          validateStatus: (code) => code != null && code < 500,
        ),
      );
    }
    final code = response.statusCode ?? 0;
    if (code == 401 || code == 403) {
      throw const HomeworkAuthentication();
    }
    if (code < 200 || code >= 300) {
      throw FormatException('HTTP $code');
    }
    return response.data is String
        ? jsonDecode(response.data as String)
        : response.data;
  }

  @override
  Future<HomeworkPlatformSnapshot> fetchSnapshot(
    String rawSession, {
    required DateTime now,
    required CancelToken cancelToken,
  }) async {
    final payload = await _requestJson(
      url: _spec.coursesEndpoint,
      method: _spec.httpMethod,
      customHeaders: _spec.headers,
      body: _spec.requestBody,
      rawSession: rawSession,
      cancelToken: cancelToken,
    );
    final rawCourses = _walkPath(payload, _spec.courseListPath);
    if (rawCourses is! List) {
      return const HomeworkPlatformSnapshot(courses: []);
    }

    final courseMaps = <({int index, Map<dynamic, dynamic> data, String id})>[];
    for (var i = 0; i < rawCourses.length; i++) {
      final item = rawCourses[i];
      if (item is! Map) continue;
      final courseId = _readString(item, _spec.courseIdField) ?? 'course_$i';
      courseMaps.add((index: i, data: item, id: courseId));
    }

    final tasksEndpointTemplate = _spec.courseTasksEndpoint?.trim() ?? '';
    if (tasksEndpointTemplate.isEmpty) {
      final courses = <UnifiedHomeworkCourse>[
        for (final entry in courseMaps)
          _buildCourse(
            entry.data,
            courseId: entry.id,
            rawTasks: _walkPath(entry.data, _spec.taskListPath),
          ),
      ];
      return HomeworkPlatformSnapshot(courses: List.unmodifiable(courses));
    }

    // 两步提取模式：根据 courseId 并发抓取每门课的作业任务列表。
    final courses = await loadCourses(courseMaps, (entry, token) async {
      final taskPayload = await _fetchCourseTasksPayload(
        template: tasksEndpointTemplate,
        courseId: entry.id,
        rawSession: rawSession,
        cancelToken: token,
      );
      final rawTasks = taskPayload is List
          ? taskPayload
          : _walkPath(taskPayload, _spec.taskListPath);
      return _buildCourse(entry.data, courseId: entry.id, rawTasks: rawTasks);
    }, cancelToken);
    return HomeworkPlatformSnapshot(courses: List.unmodifiable(courses));
  }

  Future<Object?> _fetchCourseTasksPayload({
    required String template,
    required String courseId,
    required String rawSession,
    required CancelToken cancelToken,
  }) async {
    final encodedId = Uri.encodeComponent(courseId);
    final url = template.replaceAll('{courseId}', encodedId);
    if (!isAllowedHttpsUrlForHosts(url, suite.effectiveAllowedHosts)) {
      throw const FormatException('课程作业地址必须为合法 https:// 且命中插件允许域名白名单');
    }
    final safeHeaderCourseId = sanitizePluginHeaderValue(courseId);
    final headers = <String, String>{
      for (final entry in _spec.tasksHeaders.entries)
        entry.key: entry.value.replaceAll('{courseId}', safeHeaderCourseId),
    };
    final body = _substituteBody(_spec.tasksRequestBody, courseId);
    return _requestJson(
      url: url,
      method: _spec.tasksHttpMethod,
      customHeaders: headers,
      body: body,
      rawSession: rawSession,
      cancelToken: cancelToken,
    );
  }

  Object? _substituteBody(Object? body, String courseId) => switch (body) {
    String s => s.replaceAll('{courseId}', courseId),
    Map m => {
      for (final entry in m.entries)
        entry.key: _substituteBody(entry.value, courseId),
    },
    List list => [for (final item in list) _substituteBody(item, courseId)],
    _ => body,
  };

  UnifiedHomeworkCourse _buildCourse(
    Map<dynamic, dynamic> courseMap, {
    required String courseId,
    required Object? rawTasks,
  }) {
    final courseTitle =
        _readString(courseMap, _spec.courseTitleField) ??
        _l10n.homeworkUnnamedCourse;
    final teacher = _readString(courseMap, _spec.courseTeacherField) ?? '';
    final tasks = <UnifiedHomeworkTask>[];
    if (rawTasks is List) {
      for (var j = 0; j < rawTasks.length; j++) {
        final rawTask = rawTasks[j];
        if (rawTask is! Map) continue;
        final taskId =
            _readString(rawTask, _spec.taskIdField) ?? '${courseId}_task_$j';
        final taskTitle =
            _readString(rawTask, _spec.taskTitleField) ??
            _l10n.homeworkUnnamedTask;
        final deadlineRawValue = _walkPath(rawTask, _spec.taskDeadlineField);
        final deadlineRaw = deadlineRawValue?.toString().trim();
        final deadline = _parseDeadline(deadlineRawValue);
        final statusText = _readString(rawTask, _spec.taskStatusField) ?? '';
        final done = _isDoneStatus(statusText);
        final rawUrl = _readString(rawTask, _spec.taskUrlField) ?? '';
        final url =
            isAllowedHttpsUrlForHosts(rawUrl, suite.effectiveAllowedHosts)
            ? rawUrl
            : '';
        tasks.add(
          UnifiedHomeworkTask(
            pluginId: _effectiveId,
            courseId: courseId,
            courseTitle: courseTitle,
            taskId: taskId,
            title: taskTitle,
            kind: HomeworkTaskKind.assignment,
            status: done
                ? HomeworkTaskStatus.submitted
                : HomeworkTaskStatus.pending,
            statusLabel: statusText,
            deadline: deadline,
            deadlineText: deadlineRaw == null || deadlineRaw.isEmpty
                ? ''
                : deadlineRaw,
            detailUrl: url,
          ),
        );
      }
    }
    return UnifiedHomeworkCourse(
      pluginId: _effectiveId,
      courseId: courseId,
      title: courseTitle,
      teacher: teacher,
      tasks: List.unmodifiable(tasks),
    );
  }

  @override
  Future<UnifiedHomeworkCourse?> refreshSingleCourse(
    String rawSession,
    UnifiedHomeworkCourse previous, {
    required DateTime now,
    required CancelToken cancelToken,
  }) async {
    final template = _spec.courseTasksEndpoint?.trim() ?? '';
    if (template.isEmpty) return null;
    final taskPayload = await _fetchCourseTasksPayload(
      template: template,
      courseId: previous.courseId,
      rawSession: rawSession,
      cancelToken: cancelToken,
    );
    final rawTasks = taskPayload is List
        ? taskPayload
        : _walkPath(taskPayload, _spec.taskListPath);
    return _buildCourse(
      {
        _spec.courseIdField: previous.courseId,
        _spec.courseTitleField: previous.title,
        _spec.courseTeacherField: previous.teacher,
      },
      courseId: previous.courseId,
      rawTasks: rawTasks,
    );
  }

  @override
  Future<HomeworkReloginResult?> reloginWithCredentials(
    String username,
    String password, {
    required CancelToken cancelToken,
  }) async => null;

  @override
  Future<void> openTaskDetail(
    HomeworkWebPort port,
    UnifiedHomeworkCourse course,
    UnifiedHomeworkTask task, {
    required String? session,
  }) async {
    final rawUrl = task.detailUrl.trim();
    final allowedHosts = suite.effectiveAllowedHosts;
    if (!isAllowedHttpsUrlForHosts(rawUrl, allowedHosts)) {
      return;
    }
    final uri = Uri.tryParse(rawUrl);
    if (uri == null) return;
    await port.openTask(
      uri,
      _spec.userAgent,
      allowAttachments: task.allowAttachments,
      allowedHttpsHosts: Set.unmodifiable(allowedHosts),
    );
  }

  @override
  HomeworkCoverProvider? get coverProvider => null;

  Object? _walkPath(Object? root, String path) {
    if (path.isEmpty) return root;
    Object? current = root;
    for (final segment in path.split('.')) {
      if (segment.isEmpty) continue;
      if (current is Map && current.containsKey(segment)) {
        current = current[segment];
      } else if (current is List) {
        final index = int.tryParse(segment);
        if (index == null || index < 0 || index >= current.length) {
          return null;
        }
        current = current[index];
      } else {
        return null;
      }
    }
    return current;
  }

  String? _readString(Map<dynamic, dynamic> map, String field) {
    final value = _walkPath(map, field);
    if (value == null) return null;
    final text = value.toString().trim();
    return text.isEmpty ? null : text;
  }

  DateTime? _parseDeadline(Object? raw) {
    if (raw == null) return null;
    if (raw is int && raw > 1000000000) {
      final millis = raw < 100000000000 ? raw * 1000 : raw;
      return schoolWallTime(
        DateTime.fromMillisecondsSinceEpoch(millis, isUtc: true),
      );
    }
    final trimmed = raw.toString().trim();
    if (trimmed.isEmpty) return null;
    final asInt = int.tryParse(trimmed);
    if (asInt != null && asInt > 1000000000) {
      final millis = asInt < 100000000000 ? asInt * 1000 : asInt;
      return schoolWallTime(
        DateTime.fromMillisecondsSinceEpoch(millis, isUtc: true),
      );
    }
    // 无显式时区后缀的日期时间默认按校历东八区墙钟解释，避免受设备本地时区影响。
    var normalized = trimmed.replaceFirst(' ', 'T');
    if (_dateOnlyPattern.hasMatch(normalized)) {
      normalized = '${normalized}T00:00:00+08:00';
    } else if (!_zoneSuffixPattern.hasMatch(normalized)) {
      normalized = '$normalized+08:00';
    }
    final parsed = DateTime.tryParse(normalized);
    if (parsed == null) return null;
    return schoolWallTime(parsed);
  }

  bool _isDoneStatus(String status) {
    final lower = status.toLowerCase();
    return lower == 'done' ||
        lower == 'submitted' ||
        lower == 'completed' ||
        lower == 'graded' ||
        lower == 'true' ||
        status.contains('已提交') ||
        status.contains('已完成') ||
        status.contains('已批阅');
  }
}
