import 'dart:ui' show Locale;

import 'package:dio/dio.dart';

import '../../../l10n/l10n.dart';
import '../../app/app_store.dart';
import '../../ityxb/ityxb_controller.dart';
import '../../ityxb/ityxb_repository.dart';
import '../../ityxb/ityxb_web_session.dart';
import '../homework_platform_runner.dart';
import '../homework_plugin.dart';
import '../homework_transport.dart';

const ityxbPluginId = 'ityxb';

AppLocalizations get _l10n => lookupAppLocalizations(const Locale('zh'));

final ityxbPluginManifest = HomeworkPluginManifest(
  id: ityxbPluginId,
  name: _l10n.homeworkItyxbName,
  shortName: _l10n.homeworkItyxbName,
  loginUrl: ItyxbWebSession.loginUri.toString(),
  loginTitle: _l10n.homeworkItyxbLoginTitle,
  loginHint: _l10n.homeworkItyxbLoginHint,
  trustedHttpHosts: ityxbTrustedHttpHostSuffixes,
  capabilities: const {
    HomeworkPluginCapability.courseList,
    HomeworkPluginCapability.courseCover,
    HomeworkPluginCapability.singleCourseRefresh,
    HomeworkPluginCapability.autoRelogin,
    HomeworkPluginCapability.saveCredentials,
    HomeworkPluginCapability.webviewDetail,
    HomeworkPluginCapability.postLoginCredentialPrompt,
  },
  defaultViewMode: HomeworkViewMode.todo,
  accountHint: _l10n.homeworkItyxbAccountHint,
  passwordGuide: _l10n.homeworkItyxbPasswordGuide,
);

/// 传智播客（博学谷）运行时适配器：包装外部持有的 [ItyxbController] 而不接管其释放生命周期。
class ItyxbPlatformSession extends HomeworkPlatformSession {
  ItyxbPlatformSession(this.controller) {
    controller.addListener(_onControllerChanged);
  }

  final ItyxbController controller;

  bool _disposed = false;
  List<ItyxbCourseHomework>? _mappedSource;
  List<UnifiedHomeworkCourse> _mappedCourses = const [];
  List<ItyxbTask>? _mappedTodoSource;
  List<UnifiedHomeworkTask> _mappedTodos = const [];

  static String _formatScore(double? score) {
    if (score == null || !score.isFinite) return '';
    return score == score.roundToDouble()
        ? score.toInt().toString()
        : score.toString();
  }

  static UnifiedHomeworkTask _mapTask(ItyxbTask task) {
    final scoreText = _formatScore(task.score);
    final status = task.done
        ? (scoreText.isNotEmpty
              ? HomeworkTaskStatus.graded
              : HomeworkTaskStatus.submitted)
        : HomeworkTaskStatus.pending;
    return UnifiedHomeworkTask(
      pluginId: ityxbPluginId,
      courseId: task.course.id,
      courseTitle: task.course.name,
      taskId: task.id,
      title: task.title,
      kind: HomeworkTaskKind.assignment,
      status: status,
      statusLabel: task.statusText,
      deadline: task.endAt,
      detailUrl: task.webUrl.toString(),
      scoreText: scoreText,
      allowAttachments: true,
      extra: {
        'rawTask': task,
        'rawStatus': task.status,
        if (task.score != null) 'score': task.score,
        if (task.startAt != null) 'startAt': task.startAt,
      },
    );
  }

  void _onControllerChanged() {
    if (!_disposed) notifyListeners();
  }

  @override
  HomeworkPluginManifest get manifest => ityxbPluginManifest;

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
          pluginId: ityxbPluginId,
          courseId: c.course.id,
          title: c.course.name,
          coverUrl: c.course.coverUrl,
          tasks: List.unmodifiable([
            for (final task in c.tasks) _mapTask(task),
          ]),
          extra: {'rawCourse': c, 'archived': c.course.archived},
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
  HomeworkAccountInfo get accountInfo => HomeworkAccountInfo(
    pluginId: ityxbPluginId,
    loggedIn: controller.isLoggedIn,
    displayName: controller.displayName,
    accountId: controller.username,
    savedUsername: controller.username,
    hasSavedCredentials: controller.hasSavedCredentials,
    courseCount: controller.courses.length,
  );

  @override
  HomeworkCoverProvider get coverProvider => controller.repo.coverFetcher;

  @override
  String? get accountNoticeMessage => switch (controller.accountNotice) {
    AccountNotice.invalidCredentials => _l10n.homeworkItyxbInvalidCredentials,
    AccountNotice.verificationUnavailable =>
      _l10n.homeworkItyxbVerifyUnavailable,
    AccountNotice.saveFailed => _l10n.homeworkItyxbCredentialSaveFailed,
    null => null,
  };

  @override
  void attachMetaStore(AppStore store) => controller.attachMetaStore(store);

  @override
  Future<void> Function(String session) beginLoginCallback() =>
      controller.loginCallback();

  @override
  Future<void> prepareWebLogin(HomeworkWebPort port) =>
      ItyxbWebSession(port).prepareLogin();

  @override
  Future<String?> waitForWebLogin(
    HomeworkWebPort port,
    Uri? Function() address,
    CancelToken token,
  ) => ItyxbWebSession(port).waitForLogin(
    address,
    token,
    validateSession: controller.repo.validateSession,
  );

  @override
  Future<String?> captureWebSession(HomeworkWebPort port) async {
    final raw = await ItyxbWebSession(port).capture();
    return raw != null && controller.validCookie(raw) ? raw : null;
  }

  @override
  bool isValidSession(String rawSession) => controller.validCookie(rawSession);

  @override
  Future<void> refresh({String? replacement}) =>
      controller.refresh(replacement: replacement);

  @override
  Future<void> refreshCourse(UnifiedHomeworkCourse course) async {
    final raw = course.extra['rawCourse'];
    if (raw is ItyxbCourseHomework && controller.courses.contains(raw)) {
      await controller.refreshCourse(raw);
      return;
    }
    for (final item in controller.courses) {
      if (item.course.id == course.courseId) {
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
  ) async {
    final rawTask = task.extra['rawTask'];
    if (rawTask is ItyxbTask) {
      await ItyxbWebSession(port)
          .openTask(rawTask, allowedHttpsHosts: ityxbTrustedHttpHostSuffixes);
      return;
    }
    final uri = Uri.tryParse(task.detailUrl);
    if (uri == null || !uri.hasScheme) return;
    await port.openTask(
      uri,
      manifest.userAgent,
      allowAttachments: task.allowAttachments,
      allowedHttpsHosts: ityxbTrustedHttpHostSuffixes,
    );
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
  void dismissAccountNotice() => controller.dismissAccountNotice();

  @override
  void dispose() {
    _disposed = true;
    controller.removeListener(_onControllerChanged);
    super.dispose();
  }
}
