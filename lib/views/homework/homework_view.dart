import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hatucampushub/data/homework/homework_aggregator.dart';
import 'package:hatucampushub/data/homework/homework_platform_runner.dart';
import 'package:hatucampushub/data/homework/homework_plugin.dart';
import 'package:hatucampushub/data/homework/homework_registry.dart';
import 'package:hatucampushub/data/homework/homework_time.dart';
import 'package:hatucampushub/data/homework/homework_transport.dart';
import 'package:hatucampushub/data/homework/homework_visibility.dart';
import 'package:hatucampushub/data/homework/plugins/chaoxing_plugin.dart';
import 'package:hatucampushub/data/homework/plugins/ityxb_plugin.dart';
import 'package:hatucampushub/data/plugins/extension_executor.dart';
import 'package:hatucampushub/data/plugins/plugin_manager.dart';
import 'package:hatucampushub/l10n/l10n.dart';
import 'package:hatucampushub/ui/feedback/app_message.dart';
import 'package:hatucampushub/ui/icons/icons.dart';
import 'package:hatucampushub/ui/page/collapsing_bar_switcher.dart';
import 'package:hatucampushub/ui/page/page_scaffold.dart';
import 'package:hatucampushub/views/features/feature_common.dart';
import 'package:hatucampushub/views/settings/plugins_view.dart';
import 'package:intl/intl.dart';
import 'package:prism_ui/prism_ui.dart';

import 'homework_cover.dart';
import 'homework_navigation.dart';
import 'homework_web_port.dart';
import 'homework_web_view.dart';

const double _maxCollapsedHomeworkSwitcherWidth = 224.0;

DateTime _sessionNow(HomeworkPlatformSession session, DateTime fallback) {
  if (session is ChaoxingPlatformSession) {
    return schoolWallTime(session.controller.clock());
  }
  if (session is ItyxbPlatformSession) {
    return schoolWallTime(session.controller.clock());
  }
  if (session is GenericHomeworkPlatformRunner) {
    return schoolWallTime(session.clock());
  }
  return fallback;
}

class HomeworkView extends ConsumerStatefulWidget {
  const HomeworkView({super.key});

  @override
  ConsumerState<HomeworkView> createState() => _HomeworkViewState();
}

class _HomeworkViewState extends ConsumerState<HomeworkView> {
  final _modes = <String, HomeworkViewMode>{};
  final _loggingIn = <String>{};

  final _scrollController = ScrollController();
  final _barCollapse = CollapsingBarController();

  @override
  void dispose() {
    _scrollController.dispose();
    _barCollapse.dispose();
    super.dispose();
  }

  void _selectSource(String nextId) {
    final currentId = ref.read(homeworkSelectedSourceIdProvider);
    if (nextId == currentId) return;
    ref.read(homeworkSelectedSourceIdProvider.notifier).state = nextId;
    _barCollapse.scheduleSyncFromController(() => _scrollController);
  }

  HomeworkWebPort _webPort(
    String title, {
    Set<String> allowedHttpHostSuffixes = const {},
  }) =>
      InAppHomeworkWebPort((uri, userAgent, {required allowAttachments}) async {
        await BaseNavigator.push<String>(
          context,
          HomeworkWebView(
            title: title,
            uri: uri,
            userAgent: userAgent,
            allowAttachments: allowAttachments,
            allowedHttpHostSuffixes: allowedHttpHostSuffixes,
          ),
        );
      });

  Future<void> _loginSession(HomeworkPlatformSession session) async {
    final pluginId = session.manifest.id;
    if (_loggingIn.contains(pluginId)) return;
    setState(() => _loggingIn.add(pluginId));
    try {
      await openHomeworkPluginLogin(
        context,
        session,
        _webPort(
          context.l10n.homeworkTaskDetails,
          allowedHttpHostSuffixes: session.manifest.trustedHttpHosts,
        ),
      );
    } finally {
      if (mounted) setState(() => _loggingIn.remove(pluginId));
    }
  }

  Future<void> _openUnifiedTask(
    HomeworkPlatformSession session,
    UnifiedHomeworkCourse course,
    UnifiedHomeworkTask task,
  ) async {
    final l10n = context.l10n;
    final port = _webPort(
      l10n.homeworkTaskDetails,
      allowedHttpHostSuffixes: task.allowAttachments
          ? const {}
          : session.manifest.trustedHttpHosts,
    );
    try {
      await session.openTaskDetail(port, course, task);
    } on FormatException {
      if (!mounted) return;
      await showFloatingDialog<void>(
        context: context,
        child: Builder(
          builder: (context) => AlertDialog(
            title: l10n.homeworkTaskDetails,
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: Text(l10n.uiClose),
              ),
            ],
            child: Text(l10n.homeworkTaskUrlUnavailable),
          ),
        ),
      );
      return;
    }
    if (!mounted) return;
    // 回到页面时列表可能已经整表替换，按 courseId 在最新课程里找回同一门课再刷新。
    final latestCourse = session.courses
        .cast<UnifiedHomeworkCourse?>()
        .firstWhere(
          (item) => item?.courseId == course.courseId,
          orElse: () => null,
        );
    if (latestCourse != null) {
      await runHomeworkRequest(() => session.refreshCourse(latestCourse));
    }
  }

  Future<void> _hideTask(
    HomeworkPlatformSession session,
    UnifiedHomeworkCourse? course,
    UnifiedHomeworkTask task,
  ) async {
    final l10n = context.l10n;
    try {
      await ref
          .read(homeworkVisibilityProvider.notifier)
          .hideTask(
            task,
            platformName: session.manifest.shortName,
            courseTitle: _courseName(l10n, course?.title ?? task.courseTitle),
          );
    } on Object {
      if (!mounted) return;
      showAppToast(
        context,
        context.l10n.commonErrorRetry,
        level: BannerLevel.error,
      );
      return;
    }
    if (!mounted) return;
    showAppToast(
      context,
      context.l10n.homeworkHiddenTaskToast,
      level: BannerLevel.success,
    );
  }

  Future<void> _hideCourse(
    HomeworkPlatformSession session,
    UnifiedHomeworkCourse course,
  ) async {
    final l10n = context.l10n;
    try {
      await ref
          .read(homeworkVisibilityProvider.notifier)
          .hideCourse(
            course,
            platformName: session.manifest.shortName,
            courseTitle: _courseName(l10n, course.title),
          );
    } on Object {
      if (!mounted) return;
      showAppToast(
        context,
        context.l10n.commonErrorRetry,
        level: BannerLevel.error,
      );
      return;
    }
    if (!mounted) return;
    showAppToast(
      context,
      context.l10n.homeworkHiddenCourseToast,
      level: BannerLevel.success,
    );
  }

  List<PopupMenuItem> _taskMenuItems(
    HomeworkPlatformSession session,
    UnifiedHomeworkCourse? course,
    UnifiedHomeworkTask task,
  ) {
    final l10n = context.l10n;
    return [
      PopupMenuItem(
        label: l10n.homeworkHideTaskAction,
        glyph: AppGlyphs.eyeOff,
        onPressed: () => unawaited(_hideTask(session, course, task)),
      ),
      PopupMenuItem(
        label: l10n.homeworkHideCourseAction,
        glyph: AppGlyphs.eyeOff,
        onPressed: course == null
            ? null
            : () => unawaited(_hideCourse(session, course)),
      ),
    ];
  }

  Future<void> _showHiddenManager() => showSheet<void>(
    context: context,
    builder: (_) => const _HiddenHomeworkSheet(),
  );

  /// 「全部」视图并发刷新所有已启用且已登录的平台，需登录的平台跳过。
  Future<void> _refreshAll(List<HomeworkPlatformSession> sessions) =>
      Future.wait([
        for (final session in sessions)
          if (!session.needLogin) runHomeworkRequest(session.refresh),
      ]);

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final enabledSessions = ref.watch(homeworkEnabledSessionsProvider);
    final aggregatedTodos = ref.watch(homeworkAggregatedTodosProvider);
    final fallbackNow = schoolWallTime(ref.watch(homeworkClockProvider)());
    final rawSelectedId = ref.watch(homeworkSelectedSourceIdProvider);
    final visibility =
        ref.watch(homeworkVisibilityProvider).value ??
        HomeworkVisibilityState.empty;

    return ListenableBuilder(
      listenable: Listenable.merge(enabledSessions),
      builder: (context, _) {
        if (enabledSessions.isEmpty) {
          return PageScaffold(
            title: l10n.coreHomeworkTitle,
            body: Builder(
              builder: (context) => Center(
                child: Padding(
                  padding: EdgeInsets.fromLTRB(
                    24,
                    context.contentTopPadding,
                    24,
                    context.bottomInset,
                  ),
                  child: IntrinsicHeight(
                    child: NullStatus(
                      label: l10n.homeworkEmptyNoPluginLabel,
                      illustration: const FeatureIllustration(
                        HatuGlyphs.clipboardCheck,
                      ),
                      action: Column(
                        mainAxisSize: MainAxisSize.min,
                        spacing: 12,
                        children: [
                          Text(
                            l10n.homeworkEmptyNoPluginDesc,
                            style: AppTextStyle.footnote
                                .of(context)
                                .copyWith(
                                  color: context.colorScheme.onSurfaceVariant,
                                ),
                            textAlign: TextAlign.center,
                          ),
                          FilledButton(
                            onPressed: () => unawaited(
                              BaseNavigator.push<void>(
                                context,
                                const PluginsView(),
                              ),
                            ),
                            child: Text(l10n.pluginsGoManageAction),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
        }

        final activeSession = rawSelectedId == homeworkAllSourceId
            ? null
            : enabledSessions.cast<HomeworkPlatformSession?>().firstWhere(
                (s) => s?.manifest.id == rawSelectedId,
                orElse: () => null,
              );
        final effectiveSourceId = activeSession == null
            ? homeworkAllSourceId
            : activeSession.manifest.id;
        final isAll = activeSession == null;

        final supportsCourses =
            activeSession != null &&
            activeSession.manifest.supports(
              HomeworkPluginCapability.courseList,
            );
        final mode = activeSession == null
            ? null
            : supportsCourses
            ? (_modes[effectiveSourceId] ??
                  activeSession.manifest.defaultViewMode)
            : HomeworkViewMode.todo;

        final loggingIn = _loggingIn.isNotEmpty;
        final loading = isAll
            ? enabledSessions.any((s) => s.loading)
            : activeSession.loading;

        final showReloginAction =
            activeSession != null &&
            activeSession.manifest.supports(
              HomeworkPluginCapability.autoRelogin,
            ) &&
            activeSession.accountInfo.hasSavedCredentials &&
            !activeSession.needLogin;

        final tabs = <(String, String)>[
          (homeworkAllSourceId, l10n.coreHomeworkSourceAll),
          for (final session in enabledSessions)
            (session.manifest.id, session.manifest.shortName),
        ];

        final barExtensions = ref.watch(homeworkBarExtensionsProvider);
        final iconActions = <IconButtonData>[
          for (final ext in barExtensions)
            IconButtonData(
              glyph: PluginExtensionExecutor.glyphFor(ext.spec.iconName),
              tooltip: ext.spec.label,
              onPressed: () =>
                  unawaited(PluginExtensionExecutor.execute(context, ref, ext)),
            ),
          if (showReloginAction)
            IconButtonData(
              glyph: AppGlyphs.account,
              tooltip: l10n.coreActionRelogin,
              onPressed: loggingIn ? null : () => _loginSession(activeSession),
            ),
          IconButtonData(
            glyph: AppGlyphs.refresh,
            tooltip: l10n.settingsSyncAction,
            onPressed: loading || loggingIn
                ? null
                : () => isAll
                      ? _refreshAll(enabledSessions)
                      : runHomeworkRequest(activeSession.refresh),
          ),
        ];
        final menuItems = <PopupMenuItem>[
          PopupMenuItem(
            label: l10n.homeworkHiddenManageAction,
            glyph: AppGlyphs.eye,
            onPressed: () => unawaited(_showHiddenManager()),
          ),
        ];
        final barSlots = countCollapsingBarActionSlots(
          iconActions: iconActions,
          menuItems: menuItems,
        );
        final messages = _messages(context, enabledSessions, activeSession);

        return CollapsingBarOverlay(
          controller: _barCollapse,
          trailingReservedWidth: collapsingBarTrailingWidth(
            context,
            buttonCount: barSlots.buttonCount,
            groupCount: barSlots.groupCount,
          ),
          maxCollapsedWidth: _maxCollapsedHomeworkSwitcherWidth,
          switcherBuilder: (context, metrics) => tabs.length <= 3
              ? LiquidGlassSegmentedControl<String>(
                  segments: tabs,
                  value: effectiveSourceId,
                  compact: metrics.isCompact,
                  onChanged: _selectSource,
                )
              : _ScrollableLiquidGlassSwitcher(
                  segments: tabs,
                  value: effectiveSourceId,
                  compact: metrics.isCompact,
                  onChanged: _selectSource,
                ),
          child: PageScaffold(
            titleWidget: CollapsingBarTitle(
              progress: _barCollapse,
              title: l10n.coreHomeworkTitle,
            ),
            isLoading: loading,
            iconActions: iconActions,
            menuItems: menuItems,
            body: Builder(
              builder: (context) => CollapsingBarScrollObserver(
                controller: _barCollapse,
                child: CustomScrollView(
                  controller: _scrollController,
                  slivers: [
                    SliverPadding(
                      padding: context.listInsets.page(
                        top:
                            context.contentTopPadding +
                            collapsingBarExtraTopPadding,
                      ),
                      sliver: SliverToBoxAdapter(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (mode != null && supportsCourses)
                              SizedBox(
                                height: 36,
                                child:
                                    LiquidGlassSegmentedControl<
                                      HomeworkViewMode
                                    >(
                                      segments: [
                                        (
                                          HomeworkViewMode.todo,
                                          l10n.coreHomeworkViewTodo,
                                        ),
                                        (
                                          HomeworkViewMode.courses,
                                          l10n.coreHomeworkViewCourse,
                                        ),
                                      ],
                                      value: mode,
                                      compact: true,
                                      onChanged: (value) => setState(
                                        () => _modes[effectiveSourceId] = value,
                                      ),
                                    ),
                              ),
                            ...messages,
                          ],
                        ),
                      ),
                    ),
                    if (isAll)
                      ..._allSlivers(
                        context,
                        enabledSessions,
                        aggregatedTodos,
                        fallbackNow,
                      )
                    else
                      ..._pluginSlivers(
                        context,
                        activeSession,
                        mode!,
                        fallbackNow,
                        visibility,
                      ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  List<Widget> _messages(
    BuildContext context,
    List<HomeworkPlatformSession> enabledSessions,
    HomeworkPlatformSession? activeSession,
  ) {
    final l10n = context.l10n;
    if (activeSession == null) {
      final hasLoggedIn = enabledSessions.any((s) => !s.needLogin);
      return [
        if (hasLoggedIn)
          for (final session in enabledSessions)
            if (session.needLogin)
              _HomeworkMessage(
                message: l10n.homeworkAllPlatformMissing(
                  session.manifest.shortName,
                ),
                action: TextButton(
                  onPressed: () => _loginSession(session),
                  child: Text(l10n.homeworkAllLoginNow),
                ),
              ),
        for (final session in enabledSessions) ...[
          if (!session.needLogin && session.accountNoticeMessage != null)
            _HomeworkMessage(
              message: session.accountNoticeMessage!,
              tone: context.colorScheme.warning,
              action: TextButton(
                onPressed: session.dismissAccountNotice,
                child: Text(l10n.coreActionGotIt),
              ),
            ),
          if (!session.needLogin && session.failedCourseCount > 0)
            _HomeworkMessage(
              message: l10n.homeworkCxPartialFailure(session.failedCourseCount),
              tone: context.colorScheme.warning,
            ),
          if (!session.needLogin && session.error != null)
            _HomeworkMessage(
              message: session.loaded
                  ? l10n.homeworkPlatformSyncFailedWithData(
                      session.manifest.shortName,
                    )
                  : l10n.homeworkPlatformSyncFailed(session.manifest.shortName),
              tone: context.colorScheme.warning,
              action: TextButton(
                onPressed: () => runHomeworkRequest(session.refresh),
                child: Text(l10n.featureRetrySync),
              ),
            ),
        ],
      ];
    }

    final notice = activeSession.accountNoticeMessage;
    final canAutoRelogin =
        activeSession.manifest.supports(HomeworkPluginCapability.autoRelogin) &&
        activeSession.accountInfo.hasSavedCredentials;
    return [
      if (notice != null)
        _HomeworkMessage(
          message: notice,
          tone: context.colorScheme.warning,
          action: TextButton(
            onPressed: activeSession.dismissAccountNotice,
            child: Text(l10n.coreActionGotIt),
          ),
        ),
      if (canAutoRelogin)
        _HomeworkMessage(message: l10n.homeworkItyxbCanRelogin),
      if (activeSession.failedCourseCount > 0)
        _HomeworkMessage(
          message: l10n.homeworkCxPartialFailure(
            activeSession.failedCourseCount,
          ),
          tone: context.colorScheme.warning,
        ),
      if (activeSession.loaded && activeSession.error != null)
        _HomeworkMessage(
          message: l10n.homeworkSyncFailedWithData,
          tone: context.colorScheme.warning,
        ),
    ];
  }

  List<Widget> _allSlivers(
    BuildContext context,
    List<HomeworkPlatformSession> enabledSessions,
    List<AggregatedHomeworkTodo> items,
    DateTime fallbackNow,
  ) {
    final l10n = context.l10n;
    if (enabledSessions.every((s) => s.needLogin)) {
      return [
        _statusSliver(
          context,
          _empty(
            l10n.homeworkAllNeedLogin,
            action: Wrap(
              alignment: WrapAlignment.center,
              spacing: infoSectionContentGap,
              runSpacing: infoSectionContentGap,
              children: [
                for (final session in enabledSessions)
                  FilledButton(
                    key: ValueKey((
                      session.manifest.id,
                      _loggingIn.contains(session.manifest.id),
                    )),
                    onPressed: _loggingIn.contains(session.manifest.id)
                        ? null
                        : () => _loginSession(session),
                    child: Text(session.manifest.loginTitle),
                  ),
              ],
            ),
          ),
          shrinkToContent: true,
        ),
      ];
    }
    // 只有所有已登录平台都在首载时才遮挡整页，否则先展示已加载侧。
    final loggedInSessions = [
      for (final session in enabledSessions)
        if (!session.needLogin) session,
    ];
    final firstLoad =
        loggedInSessions.isNotEmpty &&
        loggedInSessions.every((s) => s.loading && !s.loaded);
    if (firstLoad) {
      return [
        _statusSliver(
          context,
          Center(
            child: ActivityIndicator(semanticLabel: l10n.settingsSyncRunning),
          ),
        ),
      ];
    }
    if (items.isEmpty) {
      final failed = loggedInSessions.any((s) => s.error != null);
      return [
        _statusSliver(
          context,
          _empty(
            failed ? l10n.coreHomeworkSyncFailed : l10n.coreHomeworkNoTodo,
            isError: failed,
            action: failed
                ? FilledButton(
                    onPressed: () => _refreshAll(enabledSessions),
                    child: Text(l10n.featureRetrySync),
                  )
                : null,
          ),
          shrinkToContent: true,
        ),
      ];
    }
    return [
      SliverPadding(
        padding: context.listInsets.page(
          top: infoSectionContentGap,
          bottom: context.bottomInset + infoSectionContentGap,
        ),
        sliver: SliverList.separated(
          itemCount: items.length,
          itemBuilder: (context, index) {
            final todo = items[index];
            final now = _sessionNow(todo.session, fallbackNow);
            return _unifiedTaskRow(
              context,
              todo.task,
              now,
              () => _openUnifiedTask(todo.session, todo.course, todo.task),
              platform: todo.session.manifest.shortName,
              leading: _courseCover(
                todo.session.coverProvider,
                todo.course.coverUrl,
              ),
              menuItems: _taskMenuItems(todo.session, todo.course, todo.task),
            );
          },
          separatorBuilder: (_, _) =>
              const SizedBox(height: infoSectionContentGap),
        ),
      ),
    ];
  }

  List<Widget> _pluginSlivers(
    BuildContext context,
    HomeworkPlatformSession session,
    HomeworkViewMode mode,
    DateTime fallbackNow,
    HomeworkVisibilityState visibility,
  ) {
    final l10n = context.l10n;
    final manifest = session.manifest;
    if (session.loading && !session.loaded) {
      return [
        _statusSliver(
          context,
          Center(
            child: ActivityIndicator(semanticLabel: l10n.settingsSyncRunning),
          ),
        ),
      ];
    }
    if (session.needLogin) {
      final loggingIn = _loggingIn.contains(manifest.id);
      return [
        _statusSliver(
          context,
          _empty(
            l10n.accountPluginSyncHint(manifest.name),
            action: FilledButton(
              key: ValueKey(loggingIn),
              onPressed: loggingIn ? null : () => _loginSession(session),
              child: Text(manifest.loginTitle),
            ),
          ),
          shrinkToContent: true,
        ),
      ];
    }
    if (!session.loaded && session.error != null) {
      return [
        _statusSliver(
          context,
          _empty(
            l10n.coreHomeworkSyncFailed,
            isError: true,
            action: FilledButton(
              onPressed: () => runHomeworkRequest(session.refresh),
              child: Text(l10n.featureRetrySync),
            ),
          ),
          shrinkToContent: true,
        ),
      ];
    }

    final now = _sessionNow(session, fallbackNow);
    final courses = session.courses;
    if (mode == HomeworkViewMode.courses) {
      final visibleCourses = [
        for (final course in courses)
          if (!visibility.hidesCourse(course)) course,
      ];
      return _listSlivers(
        context,
        count: visibleCourses.length,
        emptyLabel: l10n.homeworkNoCourses,
        itemBuilder: (context, index) {
          final course = visibleCourses[index];
          final name = _courseName(l10n, course.title);
          final teacher = course.teacher.trim();
          final detail = teacher.isNotEmpty
              ? teacher
              : (course.extra['archived'] == true ? l10n.homeworkEnded : '');
          return _HomeworkRow(
            title: name,
            detail: detail,
            status: course.failed
                ? l10n.coreHomeworkSyncFailed
                : l10n.coreHomeworkTodoCountTemplate(
                    visibility.visiblePendingCount(course),
                  ),
            leading: _courseCover(session.coverProvider, course.coverUrl),
            onPressed: () => _showPluginCourseTasks(session, course, now),
            menuItems: [
              PopupMenuItem(
                label: l10n.homeworkHideCourseAction,
                glyph: AppGlyphs.eyeOff,
                onPressed: () => unawaited(_hideCourse(session, course)),
              ),
            ],
          );
        },
      );
    }

    final byCourseId = {for (final course in courses) course.courseId: course};
    final tasks = [
      for (final task in session.todos)
        if (!visibility.hidesTask(task)) task,
    ];
    return _listSlivers(
      context,
      count: tasks.length,
      emptyLabel: l10n.coreHomeworkNoTodo,
      itemBuilder: (context, index) {
        final task = tasks[index];
        final course = byCourseId[task.courseId];
        return _unifiedTaskRow(
          context,
          task,
          now,
          course == null ? null : () => _openUnifiedTask(session, course, task),
          leading: _courseCover(session.coverProvider, course?.coverUrl ?? ''),
          menuItems: _taskMenuItems(session, course, task),
        );
      },
    );
  }

  /// 空态/错态先按内容高度收紧再居中，抵消 `NullStatus` 内层固定偏移；
  /// 内容超高时由外层滚动。转圈本身已经是居中块，不必再量一次。
  Widget _statusSliver(
    BuildContext context,
    Widget child, {
    bool shrinkToContent = false,
  }) => SliverFillRemaining(
    hasScrollBody: false,
    child: Padding(
      padding: EdgeInsets.only(
        top: infoSectionContentGap,
        bottom: context.bottomInset,
      ),
      child: shrinkToContent
          ? Center(child: IntrinsicHeight(child: child))
          : child,
    ),
  );

  List<Widget> _listSlivers(
    BuildContext context, {
    required int count,
    required String emptyLabel,
    required IndexedWidgetBuilder itemBuilder,
    Widget? emptyAction,
    bool isError = false,
  }) {
    if (count == 0) {
      return [
        _statusSliver(
          context,
          _empty(emptyLabel, action: emptyAction, isError: isError),
        ),
      ];
    }
    return [
      SliverPadding(
        padding: context.listInsets.page(
          top: infoSectionContentGap,
          bottom: context.bottomInset + infoSectionContentGap,
        ),
        sliver: SliverList.separated(
          itemCount: count,
          itemBuilder: itemBuilder,
          separatorBuilder: (_, _) =>
              const SizedBox(height: infoSectionContentGap),
        ),
      ),
    ];
  }

  Future<void> _showPluginCourseTasks(
    HomeworkPlatformSession session,
    UnifiedHomeworkCourse course,
    DateTime now,
  ) async {
    final l10n = context.l10n;
    final name = _courseName(l10n, course.title);
    final picked = await showSheet<UnifiedHomeworkTask>(
      context: context,
      builder: (context) => _PluginCourseTasksSheet(
        courseName: name,
        course: course,
        coverProvider: session.coverProvider,
        now: now,
        unavailable: course.failed,
        onHideTask: (task) => unawaited(_hideTask(session, course, task)),
        onHideCourse: () => unawaited(_hideCourse(session, course)),
      ),
    );
    if (mounted && picked != null) {
      await _openUnifiedTask(session, course, picked);
    }
  }
}

Widget _courseCover(HomeworkCoverProvider? provider, String coverUrl) {
  final normalized = coverUrl.trim();
  if (provider != null && normalized.isNotEmpty) {
    return HomeworkCover(provider: provider, url: normalized);
  }
  return const HomeworkCoverPlaceholder();
}

String _courseName(AppLocalizations l10n, String name) =>
    name.trim().isEmpty ? l10n.featureCourseUnnamed : name.trim();

String _taskName(AppLocalizations l10n, String name) =>
    name.trim().isEmpty ? l10n.homeworkTaskUnnamed : name.trim();

String _formatTaskTitle(AppLocalizations l10n, UnifiedHomeworkTask task) {
  final title = _taskName(l10n, task.title);
  return switch (task.kind) {
    HomeworkTaskKind.exam => l10n.homeworkExam(title),
    HomeworkTaskKind.quiz => l10n.homeworkQuiz(title),
    HomeworkTaskKind.experiment => l10n.homeworkExperiment(title),
    HomeworkTaskKind.discussion => l10n.homeworkDiscussion(title),
    HomeworkTaskKind.assignment => title,
  };
}

({String text, bool urgent}) _resolveTaskStatus(
  AppLocalizations l10n,
  UnifiedHomeworkTask task,
  DateTime now,
) {
  final deadline = task.deadline;
  final rawStatus = task.extra['rawStatus'];
  final hasRawStatus = rawStatus is int;
  final isExpired =
      task.status == HomeworkTaskStatus.expired ||
      (!task.isDone &&
          ((deadline != null && deadline.isBefore(now)) || rawStatus == 5));
  final urgent = task.isPending && !isExpired && dueWithin48(deadline, now);

  if (task.status == HomeworkTaskStatus.graded &&
      task.scoreText.trim().isNotEmpty) {
    final badge = l10n.homeworkScored(task.scoreText.trim());
    return (
      text: deadline == null
          ? badge
          : l10n.homeworkDeadlineWithStatus(_date(l10n, deadline), badge),
      urgent: false,
    );
  }
  if (task.isDone) {
    final label = task.statusLabel.trim();
    if (!hasRawStatus && label.isNotEmpty) {
      return (text: label, urgent: false);
    }
    final badge = label.isNotEmpty ? label : l10n.homeworkSubmitted;
    return (
      text: deadline == null
          ? badge
          : l10n.homeworkDeadlineWithStatus(
              _deadline(l10n, deadline, now, false),
              badge,
            ),
      urgent: false,
    );
  }
  if (hasRawStatus) {
    final stateLabel = isExpired
        ? l10n.homeworkExpiredUnsubmitted
        : rawStatus == 0
        ? l10n.homeworkNotStarted
        : l10n.homeworkInProgress;
    final text = deadline == null
        ? stateLabel
        : l10n.homeworkDeadlineWithStatus(
            isExpired
                ? _date(l10n, deadline)
                : _deadline(l10n, deadline, now, urgent),
            stateLabel,
          );
    return (text: text, urgent: urgent);
  }
  if (deadline != null) {
    final deadlineStr = isExpired
        ? l10n.homeworkExpiredAt(_date(l10n, deadline))
        : _deadline(l10n, deadline, now, urgent);
    final label = task.statusLabel.trim();
    return (
      text: label.isEmpty
          ? deadlineStr
          : l10n.homeworkDeadlineWithStatus(deadlineStr, label),
      urgent: urgent,
    );
  }
  if (task.deadlineText.trim().isNotEmpty) {
    return (text: task.deadlineText.trim(), urgent: false);
  }
  if (task.extra['startAt'] != null && task.isPending) {
    return (text: l10n.homeworkNotStarted, urgent: false);
  }
  if (isExpired) {
    return (text: l10n.homeworkExpiredUnsubmitted, urgent: false);
  }
  return (text: task.statusLabel.trim(), urgent: false);
}

Widget _unifiedTaskRow(
  BuildContext context,
  UnifiedHomeworkTask task,
  DateTime now,
  VoidCallback? onPressed, {
  bool showCourse = true,
  String? platform,
  Widget? leading,
  List<PopupMenuItem>? menuItems,
}) {
  final l10n = context.l10n;
  final course = _courseName(l10n, task.courseTitle);
  final resolved = _resolveTaskStatus(l10n, task, now);
  return _HomeworkRow(
    title: _formatTaskTitle(l10n, task),
    detail: showCourse
        ? platform == null
              ? course
              : l10n.homeworkPlatformCourseTemplate(platform, course)
        : '',
    status: resolved.text,
    urgent: resolved.urgent,
    leading: leading,
    onPressed: onPressed,
    menuItems: menuItems,
  );
}

final _homeworkDateFormats = <String, DateFormat>{};

String _date(AppLocalizations l10n, DateTime deadline) => _homeworkDateFormats
    .putIfAbsent(
      l10n.homeworkDeadlinePattern,
      () => DateFormat(l10n.homeworkDeadlinePattern),
    )
    .format(deadline);

String _deadline(
  AppLocalizations l10n,
  DateTime deadline,
  DateTime now,
  bool urgent,
) => urgent
    ? l10n.homeworkDueWithinHours(
        _date(l10n, deadline),
        deadline.difference(now).inHours.clamp(1, 47),
      )
    : l10n.homeworkDueAt(_date(l10n, deadline));

Widget _empty(String label, {Widget? action, bool isError = false}) =>
    NullStatus(
      label: label,
      action: action,
      illustration: FeatureIllustration(
        HatuGlyphs.clipboardCheck,
        isError: isError,
      ),
    );

class _ScrollableLiquidGlassSwitcher extends StatelessWidget {
  const _ScrollableLiquidGlassSwitcher({
    required this.segments,
    required this.value,
    required this.onChanged,
    this.compact = false,
  });

  final List<(String, String)> segments;
  final String value;
  final ValueChanged<String> onChanged;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final labelStyle = compact
        ? AppTextStyle.footnote
        : AppTextStyle.subheadline;
    final horizontalPadding = compact ? 10.0 : 14.0;

    return LiquidGlassCapsule(
      child: Padding(
        padding: const EdgeInsets.all(3),
        child: ClipPath.shape(
          shape: AppShape.full,
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (option, label) in segments)
                  PressSurface(
                    fill: option == value
                        ? colorScheme.primary
                        : Colors.transparent,
                    shape: AppShape.full,
                    look: option == value ? PressLook.none : PressLook.ink,
                    ringStandsOff: option == value,
                    selected: option == value,
                    onPressed: option == value
                        ? () {}
                        : () => onChanged(option),
                    child: Center(
                      child: Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: horizontalPadding,
                        ),
                        child: Text(
                          label,
                          maxLines: 1,
                          softWrap: false,
                          style: labelStyle
                              .of(context, emphasized: option == value)
                              .toTabular
                              .copyWith(
                                color: option == value
                                    ? colorScheme.onPrimary
                                    : colorScheme.onSurfaceVariant,
                              ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PluginCourseTasksSheet extends ConsumerWidget {
  const _PluginCourseTasksSheet({
    required this.courseName,
    required this.course,
    required this.coverProvider,
    required this.now,
    required this.onHideTask,
    required this.onHideCourse,
    this.unavailable = false,
  });

  final String courseName;
  final UnifiedHomeworkCourse course;
  final HomeworkCoverProvider? coverProvider;
  final DateTime now;
  final bool unavailable;
  final ValueChanged<UnifiedHomeworkTask> onHideTask;
  final VoidCallback onHideCourse;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final visibility =
        ref.watch(homeworkVisibilityProvider).value ??
        HomeworkVisibilityState.empty;
    final tasks = visibility.visibleTasks(course);
    return PageScaffold(
      title: l10n.homeworkCourseTasks,
      subtitle: courseName,
      body: Builder(
        builder: (context) => _HomeworkList(
          count: tasks.length,
          emptyLabel: unavailable
              ? l10n.coreHomeworkSyncFailed
              : l10n.homeworkNoTasks,
          itemBuilder: (context, index) {
            final task = tasks[index];
            return _unifiedTaskRow(
              context,
              task,
              now,
              () => Navigator.of(context).pop(task),
              showCourse: false,
              leading: _courseCover(coverProvider, course.coverUrl),
              menuItems: [
                PopupMenuItem(
                  label: l10n.homeworkHideTaskAction,
                  glyph: AppGlyphs.eyeOff,
                  onPressed: () => onHideTask(task),
                ),
                PopupMenuItem(
                  label: l10n.homeworkHideCourseAction,
                  glyph: AppGlyphs.eyeOff,
                  onPressed: onHideCourse,
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _HiddenHomeworkSheet extends ConsumerWidget {
  const _HiddenHomeworkSheet();

  Future<void> _restore(
    BuildContext context,
    WidgetRef ref,
    HiddenHomeworkEntry entry,
  ) async {
    final l10n = context.l10n;
    try {
      await ref.read(homeworkVisibilityProvider.notifier).restore(entry);
      if (!context.mounted) return;
      showAppToast(
        context,
        l10n.homeworkHiddenRestoredToast,
        level: BannerLevel.success,
      );
    } catch (_) {
      if (!context.mounted) return;
      showAppToast(
        context,
        l10n.homeworkHiddenActionFailed,
        level: BannerLevel.error,
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final visibility =
        ref.watch(homeworkVisibilityProvider).value ??
        HomeworkVisibilityState.empty;
    final hidden = visibility.entries;
    return PageScaffold(
      title: l10n.homeworkHiddenManageTitle,
      body: Builder(
        builder: (context) => _HomeworkList(
          count: hidden.length,
          emptyLabel: l10n.homeworkHiddenEmpty,
          itemBuilder: (context, index) {
            final entry = hidden[index];
            final detail = entry.isCourse
                ? l10n.homeworkHiddenCourseMetaTemplate(
                    entry.platformName,
                    entry.courseTitle,
                  )
                : l10n.homeworkHiddenTaskMetaTemplate(
                    entry.platformName,
                    entry.courseTitle,
                  );
            return Card(
              child: ListRow(
                leading: const GlyphIcon(AppGlyphs.eyeOff),
                title: Text(entry.title),
                subtitle: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(detail),
                    Text(
                      l10n.homeworkHiddenBadge,
                      style: AppTextStyle.footnote
                          .of(context)
                          .copyWith(color: context.colorScheme.warning),
                    ),
                  ],
                ),
                trailing: TextButton(
                  onPressed: () => unawaited(_restore(context, ref, entry)),
                  child: Text(l10n.homeworkHiddenRestoreAction),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _HomeworkList extends StatelessWidget {
  const _HomeworkList({
    required this.count,
    required this.emptyLabel,
    required this.itemBuilder,
  });

  final int count;
  final String emptyLabel;
  final IndexedWidgetBuilder itemBuilder;

  @override
  Widget build(BuildContext context) {
    if (count == 0) {
      return Padding(
        padding: EdgeInsets.only(
          top: context.contentTopPadding,
          bottom: context.bottomInset,
        ),
        child: _empty(emptyLabel),
      );
    }
    return ListView.separated(
      itemCount: count,
      padding: context.listInsets.page(
        top: context.contentTopPadding + infoSectionContentGap,
        bottom: context.bottomInset + infoSectionContentGap,
      ),
      itemBuilder: itemBuilder,
      separatorBuilder: (_, _) => const SizedBox(height: infoSectionContentGap),
    );
  }
}

class _HomeworkRow extends StatelessWidget {
  const _HomeworkRow({
    required this.title,
    required this.onPressed,
    this.detail = '',
    this.status = '',
    this.urgent = false,
    this.leading,
    this.menuItems,
  });

  final String title, detail, status;
  final bool urgent;
  final Widget? leading;
  final List<PopupMenuItem>? menuItems;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final items = menuItems;
    return ContextMenuRegion(
      menuItems: items,
      child: Card(
        onPressed: onPressed,
        child: ListRow(
          leading: leading,
          title: Text(title),
          subtitle: detail.isEmpty && status.isEmpty
              ? null
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (detail.isNotEmpty) Text(detail),
                    if (status.isNotEmpty)
                      Text(
                        status,
                        style: AppTextStyle.footnote
                            .of(context)
                            .copyWith(
                              color: urgent
                                  ? context.colorScheme.warning
                                  : context.colorScheme.onSurfaceVariant,
                            ),
                      ),
                  ],
                ),
          trailing: onPressed == null
              ? null
              : const GlyphIcon(Glyphs.chevronForward),
        ),
      ),
    );
  }
}

class _HomeworkMessage extends StatelessWidget {
  const _HomeworkMessage({required this.message, this.tone, this.action});

  final String message;
  final Color? tone;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: infoSectionContentGap),
    child: Semantics(
      liveRegion: true,
      child: Row(
        spacing: infoSectionContentGap,
        children: [
          Expanded(
            child: Text(
              message,
              style: AppTextStyle.footnote
                  .of(context)
                  .copyWith(
                    color: tone ?? context.colorScheme.onSurfaceVariant,
                  ),
            ),
          ),
          ?action,
        ],
      ),
    ),
  );
}
