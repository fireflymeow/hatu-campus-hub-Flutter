import 'dart:ui' as ui;

import 'package:dio/dio.dart';

import '../../l10n/l10n.dart';
import 'homework_time.dart';
import 'homework_transport.dart';

/// 统一作业任务类型。
enum HomeworkTaskKind { assignment, exam, quiz, experiment, discussion }

/// 统一作业任务状态。
enum HomeworkTaskStatus { pending, submitted, graded, expired, unknown }

/// 单平台作业页默认视图模式。
enum HomeworkViewMode { todo, courses }

/// 作业平台插件能力声明：UI 与账号管理层严格依据此集合动态渲染功能。
enum HomeworkPluginCapability {
  courseList,
  courseCover,
  singleCourseRefresh,
  autoRelogin,
  saveCredentials,
  webviewDetail,
  postLoginCredentialPrompt,
}

/// 作业平台插件声明清单（纯数据元数据）。
class HomeworkPluginManifest {
  const HomeworkPluginManifest({
    required this.id,
    required this.name,
    required this.shortName,
    required this.loginUrl,
    required this.loginTitle,
    required this.loginHint,
    this.userAgent = homeworkDesktopUa,
    this.trustedHttpHosts = const {},
    this.capabilities = const {
      HomeworkPluginCapability.courseList,
      HomeworkPluginCapability.webviewDetail,
    },
    this.defaultViewMode = HomeworkViewMode.todo,
    String? accountHint,
    this.passwordGuide,
    this.enabledByDefault = true,
  }) : // 保持对外形参名 accountHint 且字段保持私有，故不复用初始化形参。
       // ignore: prefer_initializing_formals
       _accountHint = accountHint;

  final String id;
  final String name;
  final String shortName;
  final String loginUrl;
  final String loginTitle;
  final String loginHint;
  final String userAgent;
  final Set<String> trustedHttpHosts;
  final Set<HomeworkPluginCapability> capabilities;
  final HomeworkViewMode defaultViewMode;
  final String? _accountHint;

  String get accountHint =>
      _accountHint ??
      lookupAppLocalizations(const ui.Locale('zh')).homeworkDefaultAccountHint;
  final String? passwordGuide;
  final bool enabledByDefault;

  bool supports(HomeworkPluginCapability capability) =>
      capabilities.contains(capability);
}

/// 统一课程封面提供器接口，供 `HomeworkCover` 脱离具体平台仓库直接消费。
abstract interface class HomeworkCoverProvider {
  ui.Image? peekCover(String url, {int? targetWidth});

  Future<ui.Image?> cover(String url, CancelToken token, {int? targetWidth});
}

/// 跨平台统一作业任务领域模型。
class UnifiedHomeworkTask {
  const UnifiedHomeworkTask({
    required this.pluginId,
    required this.courseId,
    required this.courseTitle,
    required this.taskId,
    required this.title,
    required this.kind,
    required this.status,
    this.statusLabel = '',
    this.deadline,
    this.deadlineText = '',
    this.detailUrl = '',
    this.scoreText = '',
    this.allowAttachments = true,
    this.extra = const {},
  });

  final String pluginId;
  final String courseId;
  final String courseTitle;
  final String taskId;
  final String title;
  final HomeworkTaskKind kind;
  final HomeworkTaskStatus status;
  final String statusLabel;
  final DateTime? deadline;
  final String deadlineText;
  final String detailUrl;
  final String scoreText;
  final bool allowAttachments;
  final Map<String, Object?> extra;

  bool get isPending => status == HomeworkTaskStatus.pending;
  bool get isDone =>
      status == HomeworkTaskStatus.submitted ||
      status == HomeworkTaskStatus.graded;

  bool isDueSoon(DateTime now) => isPending && dueWithin48(deadline, now);
}

/// 跨平台统一课程及其任务列表模型。
class UnifiedHomeworkCourse {
  const UnifiedHomeworkCourse({
    required this.pluginId,
    required this.courseId,
    required this.title,
    this.teacher = '',
    this.coverUrl = '',
    this.tasks = const [],
    this.failed = false,
    this.extra = const {},
  });

  final String pluginId;
  final String courseId;
  final String title;
  final String teacher;
  final String coverUrl;
  final List<UnifiedHomeworkTask> tasks;
  final bool failed;
  final Map<String, Object?> extra;

  int get pendingCount => tasks.where((task) => task.isPending).length;
}

/// 平台账号展示信息，供账号管理与个人资料页统一渲染。
class HomeworkAccountInfo {
  const HomeworkAccountInfo({
    required this.pluginId,
    required this.loggedIn,
    this.displayName,
    this.accountId,
    this.savedUsername,
    this.hasSavedCredentials = false,
    this.courseCount = 0,
  });

  final String pluginId;
  final bool loggedIn;
  final String? displayName;
  final String? accountId;
  final String? savedUsername;
  final bool hasSavedCredentials;
  final int courseCount;

  List<String> summaryParts() => [
    if (displayName != null && displayName!.trim().isNotEmpty)
      displayName!.trim(),
    if (accountId != null && accountId!.trim().isNotEmpty) accountId!.trim(),
    if (loggedIn)
      lookupAppLocalizations(const ui.Locale('zh'))
          .homeworkCourseCountLabel(courseCount),
  ];
}

/// 单次全量同步返回的快照与提取到的账号元信息。
class HomeworkPlatformSnapshot {
  const HomeworkPlatformSnapshot({
    required this.courses,
    this.displayName,
    this.accountId,
  });

  final List<UnifiedHomeworkCourse> courses;
  final String? displayName;
  final String? accountId;
}

/// 账密自动重登结果。
class HomeworkReloginResult {
  const HomeworkReloginResult({
    required this.session,
    this.displayName,
    this.accountId,
  });

  final String session;
  final String? displayName;
  final String? accountId;
}

/// 作业平台插件标准接口：新增平台（雨课堂、智慧树、MOOC 等）只需实现本接口即可热插拔接入。
abstract interface class HomeworkPlugin {
  HomeworkPluginManifest get manifest;

  /// 校验提取到的 Cookie / Token 会话是否合法。
  bool isValidSession(String rawSession);

  /// 可选：打开登录页前准备环境（例如清理旧 Cookie）。
  Future<void> prepareLogin(HomeworkWebPort port) async {}

  /// 登录页轮询等待自动登录完成（如超星自动检测）；返回 null 表示走手动点击「登录完成」模式。
  Future<String?> waitForWebLogin(
    HomeworkWebPort port,
    Uri? Function() address,
    CancelToken token,
  ) async => null;

  /// 手动点击「登录完成」时抓取当前会话 Cookie / Token。
  Future<String?> captureWebSession(HomeworkWebPort port) async => null;

  /// 拉取该平台全部课程与作业快照。
  Future<HomeworkPlatformSnapshot> fetchSnapshot(
    String rawSession, {
    required DateTime now,
    required CancelToken cancelToken,
  });

  /// 可选：关闭任务详情页后增量刷新单门课程。
  Future<UnifiedHomeworkCourse?> refreshSingleCourse(
    String rawSession,
    UnifiedHomeworkCourse previous, {
    required DateTime now,
    required CancelToken cancelToken,
  }) async => null;

  /// 可选：使用已保存账密自动续期会话。
  Future<HomeworkReloginResult?> reloginWithCredentials(
    String username,
    String password, {
    required CancelToken cancelToken,
  }) async => null;

  /// 可选：打开某一条具体任务详情（默认直接通过 [HomeworkWebPort.openTask] 打开 `task.detailUrl`）。
  Future<void> openTaskDetail(
    HomeworkWebPort port,
    UnifiedHomeworkCourse course,
    UnifiedHomeworkTask task, {
    required String? session,
  }) async {
    final uri = Uri.tryParse(task.detailUrl);
    if (uri == null || !uri.hasScheme) return;
    await port.openTask(
      uri,
      manifest.userAgent,
      allowAttachments: task.allowAttachments,
    );
  }

  /// 可选：提供课程封面按目标宽度解码加载能力。
  HomeworkCoverProvider? get coverProvider => null;
}
