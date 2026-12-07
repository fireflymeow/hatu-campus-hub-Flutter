import 'dart:ui' as ui;

import 'package:dio/dio.dart';

import '../../../l10n/l10n.dart';
import '../../app/app_store.dart';
import '../../chaoxing/chaoxing_controller.dart';
import '../../chaoxing/chaoxing_parser.dart';
import '../../chaoxing/chaoxing_repository.dart';
import '../../chaoxing/chaoxing_web_session.dart';
import '../homework_platform_runner.dart';
import '../homework_plugin.dart';
import '../homework_transport.dart';

const chaoxingPluginId = 'chaoxing';

AppLocalizations get _l10n => lookupAppLocalizations(const ui.Locale('zh'));

final chaoxingPluginManifest = HomeworkPluginManifest(
  id: chaoxingPluginId,
  name: _l10n.homeworkChaoxingName,
  shortName: _l10n.homeworkChaoxingName,
  loginUrl: cxLoginUrl,
  loginTitle: _l10n.homeworkChaoxingLoginTitle,
  loginHint: _l10n.homeworkChaoxingLoginHint,
  trustedHttpHosts: {
    'chaoxing.com',
    'xuexi365.com',
    'chaoxing.net',
    'superlib.net',
    'chaoxing.edu.cn',
  },
  capabilities: {
    HomeworkPluginCapability.courseList,
    HomeworkPluginCapability.courseCover,
    HomeworkPluginCapability.singleCourseRefresh,
    HomeworkPluginCapability.saveCredentials,
    HomeworkPluginCapability.webviewDetail,
  },
  defaultViewMode: HomeworkViewMode.todo,
  accountHint: _l10n.homeworkChaoxingAccountHint,
  passwordGuide: _l10n.homeworkChaoxingPasswordGuide,
);

/// 将 [ChaoxingRepository] 适配为统一课程封面提供器接口。
class ChaoxingCoverAdapter implements HomeworkCoverProvider {
  const ChaoxingCoverAdapter(this.repository);

  final ChaoxingRepository repository;

  @override
  ui.Image? peekCover(String url, {int? targetWidth}) =>
      repository.peekCover(url, targetWidth: targetWidth);

  @override
  Future<ui.Image?> cover(String url, CancelToken token, {int? targetWidth}) =>
      repository.cover(url, token, targetWidth: targetWidth);
}

/// 超星学习通运行时适配器：包装外部持有的 [ChaoxingController] 而不接管其释放生命周期。
class ChaoxingPlatformSession extends HomeworkPlatformSession {
  ChaoxingPlatformSession(this.controller) {
    controller.addListener(_onControllerChanged);
  }

  final ChaoxingController controller;
  late final HomeworkCoverProvider _coverProvider = ChaoxingCoverAdapter(
    controller.repo,
  );

  bool _disposed = false;
  List<HomeworkCourse>? _mappedSource;
  List<UnifiedHomeworkCourse> _mappedCourses = const [];
  List<CxTask>? _mappedTodoSource;
  List<UnifiedHomeworkTask> _mappedTodos = const [];

  static String courseKey(CxCourse course) =>
      '${course.courseId}::${course.classId}';

  static UnifiedHomeworkTask _mapTask(CxTask task) {
    final courseId = courseKey(task.course);
    final isExam = task.kind == CxKind.exam;
    final taskId = task.url.isNotEmpty
        ? '${task.kind.name}::${task.url}'
        : '$courseId::${task.kind.name}::${task.title}';
    return UnifiedHomeworkTask(
      pluginId: chaoxingPluginId,
      courseId: courseId,
      courseTitle: task.course.title,
      taskId: taskId,
      title: task.title,
      kind: isExam ? HomeworkTaskKind.exam : HomeworkTaskKind.assignment,
      status: task.done
          ? HomeworkTaskStatus.submitted
          : HomeworkTaskStatus.pending,
      statusLabel: task.status,
      deadline: task.deadline,
      detailUrl: task.url,
      allowAttachments: !isExam,
      extra: {
        'rawTask': task,
        if (task.startAt != null) 'startAt': task.startAt,
      },
    );
  }

  void _onControllerChanged() {
    if (!_disposed) notifyListeners();
  }

  @override
  HomeworkPluginManifest get manifest => chaoxingPluginManifest;

  @override
  bool get loading => controller.loading;

  @override
  bool get loaded => controller.loaded;

  @override
  bool get needLogin => controller.needLogin;

  @override
  bool get isLoggedIn => controller.isLoggedIn;

  @override
  bool get hasActiveSession =>
      controller.cookie != null && controller.cookie!.isNotEmpty;

  @override
  int get syncedAt => controller.syncedAt;

  @override
  Object? get error => controller.error;

  @override
  List<UnifiedHomeworkCourse> get courses {
    final source = controller.courses;
    if (identical(source, _mappedSource)) return _mappedCourses;
    _mappedSource = source;
    return _mappedCourses = List.unmodifiable([
      for (final c in source)
        UnifiedHomeworkCourse(
          pluginId: chaoxingPluginId,
          courseId: courseKey(c.course),
          title: c.course.title,
          teacher: c.course.teacher,
          coverUrl: c.course.coverUrl,
          failed: c.failed,
          tasks: List.unmodifiable([
            for (final work in c.works) _mapTask(work),
            for (final exam in c.exams) _mapTask(exam),
          ]),
          extra: {'rawCourse': c},
        ),
    ]);
  }

  @override
  List<UnifiedHomeworkTask> get todos {
    final source = controller.todo;
    if (identical(source, _mappedTodoSource)) return _mappedTodos;
    _mappedTodoSource = source;
    return _mappedTodos = List.unmodifiable([
      for (final task in source) _mapTask(task),
    ]);
  }

  @override
  bool get dueSoon => controller.dueSoon;

  @override
  DateTime wallClock() => controller.clock();

  @override
  int get failedCourseCount => controller.failedCount;

  @override
  HomeworkAccountInfo get accountInfo => HomeworkAccountInfo(
    pluginId: chaoxingPluginId,
    loggedIn: controller.isLoggedIn,
    displayName: controller.displayName,
    accountId: controller.uid != null ? 'UID ${controller.uid}' : null,
    savedUsername: controller.savedUsername,
    hasSavedCredentials: controller.hasSavedCredentials,
    courseCount: controller.courses.length,
  );

  @override
  HomeworkCoverProvider get coverProvider => _coverProvider;

  @override
  void attachMetaStore(AppStore store) => controller.attachMetaStore(store);

  @override
  Future<void> Function(String session) beginLoginCallback() =>
      controller.loginCallback();

  @override
  Future<void> prepareWebLogin(HomeworkWebPort port) =>
      ChaoxingWebSession(port).prepareLogin();

  @override
  Future<String?> waitForWebLogin(
    HomeworkWebPort port,
    Uri? Function() address,
    CancelToken token,
  ) => ChaoxingWebSession(port).waitForLogin(address, token);

  @override
  bool isValidSession(String rawSession) => controller.validCookie(rawSession);

  @override
  Future<void> refresh({String? replacement}) =>
      controller.refresh(replacement: replacement);

  @override
  Future<void> refreshCourse(UnifiedHomeworkCourse course) async {
    final raw = course.extra['rawCourse'];
    if (raw is HomeworkCourse && controller.courses.contains(raw)) {
      await controller.refreshCourse(raw);
      return;
    }
    for (final item in controller.courses) {
      if (courseKey(item.course) == course.courseId) {
        await controller.refreshCourse(item);
        return;
      }
    }
  }

  @override
  Future<void> openTaskDetail(
    HomeworkWebPort port,
    UnifiedHomeworkCourse course,
    UnifiedHomeworkTask task,
  ) {
    final rawTask = task.extra['rawTask'];
    final rawUrl = rawTask is CxTask ? rawTask.url : task.detailUrl;
    final uri = Uri.tryParse(rawUrl);
    if (uri == null) {
      throw const FormatException('Invalid task URL');
    }
    return ChaoxingWebSession(port).openTask(uri);
  }

  @override
  Future<bool> saveCredentials(String username, String password) => _disposed
      ? Future.value(false)
      : controller.saveCredentials(username, password);

  @override
  Future<void> clearSavedCredentials() =>
      _disposed ? Future.value() : controller.clearSavedCredentials();

  @override
  Future<void> logout() => _disposed ? Future.value() : controller.logout();

  @override
  void dispose() {
    _disposed = true;
    controller.removeListener(_onControllerChanged);
    super.dispose();
  }
}
