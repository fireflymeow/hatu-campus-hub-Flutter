import 'dart:async';
import 'dart:convert';
import 'dart:ui' show Locale;

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:flutter_inappwebview/flutter_inappwebview.dart';

import '../../homework/homework_plugin.dart';
import '../../homework/homework_time.dart';
import '../../homework/homework_transport.dart';
import '../plugin_package.dart';
import '../../../l10n/l10n.dart';

AppLocalizations get _l10n => lookupAppLocalizations(const Locale('zh'));

/// 插件纯 JS 隔离执行沙箱抽象接口（支持在测试中替换轻量内存实现）。
abstract interface class PluginJsSandbox {
  Future<String> evaluate(
    String script, {
    Map<String, Object?> args = const {},
    Duration timeout = const Duration(seconds: 10),
  });

  Future<void> dispose();
}

/// 基于无头 WebView 与严格 CSP 的安全 JS 执行沙箱。
class WebViewPluginJsSandbox implements PluginJsSandbox {
  static const _sandboxHtml = '''
<!DOCTYPE html>
<html>
<head>
  <meta charset="utf-8">
  <meta http-equiv="Content-Security-Policy" content="default-src 'none'; script-src 'unsafe-inline' 'unsafe-eval'; style-src 'none'; img-src 'none'; connect-src 'none'; frame-src 'none'; object-src 'none'; base-uri 'none'; form-action 'none'">
</head>
<body></body>
</html>
''';

  @visibleForTesting
  static String get sandboxHtmlForTest => _sandboxHtml;

  @visibleForTesting
  static InAppWebViewSettings buildSandboxSettings() => InAppWebViewSettings(
    javaScriptEnabled: true,
    javaScriptBridgeEnabled: false,
    domStorageEnabled: false,
    databaseEnabled: false,
    thirdPartyCookiesEnabled: false,
    cacheEnabled: false,
    allowFileAccess: false,
    allowContentAccess: false,
    allowFileAccessFromFileURLs: false,
    allowUniversalAccessFromFileURLs: false,
    blockNetworkImage: true,
    blockNetworkLoads: true,
    supportMultipleWindows: false,
    javaScriptCanOpenWindowsAutomatically: false,
    useShouldOverrideUrlLoading: true,
  );

  static const _bridgeBody = r'''
const __args = JSON.parse(__argsJson || '{}');
const __AsyncFunction = Object.getPrototypeOf(async function () {}).constructor;
const __fn = new __AsyncFunction('args', 'input', __script);
const __result = await __fn(__args, __args);
if (__result === undefined || __result === null) {
  return '';
}
return typeof __result === 'string' ? __result : JSON.stringify(__result);
''';

  HeadlessInAppWebView? _headless;
  InAppWebViewController? _controller;
  Completer<void>? _loadCompleter;
  Future<void> _queue = Future<void>.value();
  var _disposed = false;

  Future<T> _serialize<T>(Future<T> Function() action) {
    final completer = Completer<T>();
    _queue = _queue.catchError((Object _) {}).then((_) async {
      try {
        completer.complete(await action());
      } catch (e, st) {
        completer.completeError(e, st);
      }
    });
    return completer.future;
  }

  Future<InAppWebViewController> _ensureReady(Duration timeout) async {
    if (_disposed) {
      throw StateError('JS 沙箱已释放');
    }
    if (InAppWebViewPlatform.instance == null) {
      throw StateError('当前运行环境未启用无头 WebView 平台，无法运行 JS 插件沙箱');
    }
    if (_controller != null &&
        _loadCompleter != null &&
        _loadCompleter!.isCompleted) {
      return _controller!;
    }
    if (_headless == null) {
      final ready = Completer<void>();
      _loadCompleter = ready;
      final headless = HeadlessInAppWebView(
        initialData: InAppWebViewInitialData(
          data: _sandboxHtml,
          baseUrl: WebUri('about:blank'),
        ),
        initialSettings: buildSandboxSettings(),
        onWebViewCreated: (controller) {
          _controller = controller;
        },
        onLoadStop: (_, _) {
          if (!ready.isCompleted) {
            ready.complete();
          }
        },
        shouldOverrideUrlLoading: (_, action) async {
          final raw = action.request.url?.toString() ?? '';
          if (raw == 'about:blank' || raw.startsWith('data:text/html')) {
            return NavigationActionPolicy.ALLOW;
          }
          return NavigationActionPolicy.CANCEL;
        },
      );
      _headless = headless;
      await headless.run();
    }
    await _loadCompleter!.future.timeout(
      timeout,
      onTimeout: () => throw TimeoutException('JS 沙箱页面初始化超时', timeout),
    );
    final controller = _controller ?? _headless?.webViewController;
    if (controller == null) {
      throw StateError('JS 沙箱控制器初始化失败');
    }
    _controller = controller;
    return controller;
  }

  Future<void> _resetHeadless() async {
    final old = _headless;
    _headless = null;
    _controller = null;
    _loadCompleter = null;
    if (old != null) {
      await old.dispose();
    }
  }

  @override
  Future<String> evaluate(
    String script, {
    Map<String, Object?> args = const {},
    Duration timeout = const Duration(seconds: 10),
  }) {
    if (script.trim().isEmpty) {
      return Future.error(const FormatException('JS 沙箱脚本内容为空'));
    }
    return _serialize(() async {
      final controller = await _ensureReady(timeout);
      try {
        final result = await controller
            .callAsyncJavaScript(
              functionBody: _bridgeBody,
              arguments: {'__argsJson': jsonEncode(args), '__script': script},
            )
            .timeout(timeout);
        if (result == null) return '';
        final error = result.error?.trim();
        if (error != null && error.isNotEmpty) {
          throw FormatException('JS 沙箱执行失败：$error');
        }
        final value = result.value;
        if (value == null) return '';
        return value is String ? value : jsonEncode(value);
      } on TimeoutException {
        await _resetHeadless();
        throw TimeoutException('JS 沙箱执行超时（${timeout.inSeconds}s）', timeout);
      }
    });
  }

  @override
  Future<void> dispose() async {
    _disposed = true;
    await _resetHeadless();
  }
}

/// 基于 [PluginJsSandbox] 运行 `driver: "js"` 的作业供应商插件。
class JsHomeworkPlugin implements HomeworkPlugin {
  JsHomeworkPlugin(
    this.suite, {
    HomeworkProviderPluginSpec? spec,
    PluginJsSandbox? sandbox,
    Dio? dio,
  }) : _spec =
           spec ??
           suite.contributes.homeworkProviders.firstOrNull ??
           (throw ArgumentError('插件 ${suite.id} 未包含可用的 JS 作业源规格')),
       _sandbox = sandbox ?? WebViewPluginJsSandbox(),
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
  final PluginJsSandbox _sandbox;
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
    loginTitle: _spec.loginTitle ?? _l10n.homeworkJsLoginTitle(_effectiveName),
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

  Future<void> dispose() => _sandbox.dispose();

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

  @override
  Future<HomeworkPlatformSnapshot> fetchSnapshot(
    String rawSession, {
    required DateTime now,
    required CancelToken cancelToken,
  }) async {
    final script = _spec.jsScript?.trim() ?? '';
    if (script.isEmpty) {
      throw const FormatException('JS 作业插件缺少 jsScript 脚本');
    }

    var responseText = '';
    Object? responseJson;
    final endpoint = _spec.coursesEndpoint.trim();
    if (endpoint.isNotEmpty) {
      if (!isAllowedHttpsUrlForHosts(endpoint, suite.effectiveAllowedHosts)) {
        throw const FormatException('目标地址必须为合法 https:// 且命中插件允许域名白名单');
      }
      final response = await _dio.request<String>(
        endpoint,
        data: _spec.requestBody,
        cancelToken: cancelToken,
        options: Options(
          method: _spec.httpMethod.toUpperCase(),
          responseType: ResponseType.plain,
          followRedirects: false,
          maxRedirects: 0,
          headers: {
            'User-Agent': sanitizePluginHeaderValue(_spec.userAgent),
            'Accept': 'application/json, text/html, */*',
            ...sanitizePluginRequestHeaders(_spec.headers),
            'Cookie': sanitizePluginHeaderValue(rawSession),
          },
          validateStatus: (code) => code != null && code < 500,
        ),
      );
      final code = response.statusCode ?? 0;
      if (code == 401 || code == 403) {
        throw const HomeworkAuthentication();
      }
      if (code < 200 || code >= 300) {
        throw FormatException('HTTP $code');
      }
      responseText = response.data ?? '';
      try {
        responseJson = jsonDecode(responseText);
      } on FormatException {
        responseJson = null;
      }
    }

    checkActive(cancelToken);
    final rawOutput = await _sandbox.evaluate(
      script,
      args: {
        'hasSession': rawSession.trim().isNotEmpty,
        'endpoint': _spec.coursesEndpoint,
        'responseText': responseText,
        'responseJson': responseJson,
        'nowIso': schoolWallTime(now).toIso8601String(),
      },
    );
    checkActive(cancelToken);
    if (rawOutput.trim().isEmpty) {
      return const HomeworkPlatformSnapshot(courses: []);
    }

    final decoded = jsonDecode(rawOutput);
    if (decoded is Map &&
        (decoded['authError'] == true || decoded['unauthorized'] == true)) {
      throw const HomeworkAuthentication();
    }

    final rawCourses = switch (decoded) {
      List() => decoded,
      Map() when decoded['courses'] is List => decoded['courses'] as List,
      Map() => _walkList(decoded, _spec.courseListPath),
      _ => null,
    };
    if (rawCourses == null) {
      return const HomeworkPlatformSnapshot(courses: []);
    }

    final courses = <UnifiedHomeworkCourse>[];
    for (var i = 0; i < rawCourses.length; i++) {
      final item = rawCourses[i];
      if (item is! Map) continue;
      final courseId =
          _pickString(item, [_spec.courseIdField, 'courseId', 'id']) ??
          'course_$i';
      final courseTitle =
          _pickString(item, [_spec.courseTitleField, 'title', 'name']) ??
          _l10n.homeworkUnnamedCourse;
      final teacher =
          _pickString(item, [_spec.courseTeacherField, 'teacher']) ?? '';
      final rawTasks = switch (item['tasks']) {
        List list => list,
        _ => _walkList(item, _spec.taskListPath) ?? const [],
      };
      final tasks = <UnifiedHomeworkTask>[];
      for (var j = 0; j < rawTasks.length; j++) {
        final rawTask = rawTasks[j];
        if (rawTask is! Map) continue;
        final taskId =
            _pickString(rawTask, [_spec.taskIdField, 'taskId', 'id']) ??
            '${courseId}_task_$j';
        final taskTitle =
            _pickString(rawTask, [_spec.taskTitleField, 'title', 'name']) ??
            _l10n.homeworkUnnamedTask;
        final rawDeadline =
            _walkPath(rawTask, _spec.taskDeadlineField) ?? rawTask['deadline'];
        final deadlineText = rawDeadline?.toString().trim() ?? '';
        final statusText =
            _pickString(rawTask, [
              _spec.taskStatusField,
              'statusLabel',
              'status',
            ]) ??
            '';
        final done =
            rawTask['done'] == true ||
            rawTask['completed'] == true ||
            _isDoneStatus(statusText);
        final rawDetailUrl =
            _pickString(rawTask, [_spec.taskUrlField, 'detailUrl', 'url']) ??
            '';
        final detailUrl =
            isAllowedHttpsUrlForHosts(rawDetailUrl, suite.effectiveAllowedHosts)
            ? rawDetailUrl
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
            deadline: _parseDeadline(rawDeadline),
            deadlineText: deadlineText,
            detailUrl: detailUrl,
          ),
        );
      }
      courses.add(
        UnifiedHomeworkCourse(
          pluginId: _effectiveId,
          courseId: courseId,
          title: courseTitle,
          teacher: teacher,
          tasks: List.unmodifiable(tasks),
        ),
      );
    }
    return HomeworkPlatformSnapshot(courses: List.unmodifiable(courses));
  }

  @override
  Future<UnifiedHomeworkCourse?> refreshSingleCourse(
    String rawSession,
    UnifiedHomeworkCourse previous, {
    required DateTime now,
    required CancelToken cancelToken,
  }) async => null;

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

  List<dynamic>? _walkList(Object? root, String path) {
    final found = _walkPath(root, path);
    return found is List ? found : null;
  }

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

  String? _pickString(Map<dynamic, dynamic> map, List<String> candidates) {
    for (final path in candidates) {
      final value = _walkPath(map, path);
      if (value == null) continue;
      final text = value.toString().trim();
      if (text.isNotEmpty) return text;
    }
    return null;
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
