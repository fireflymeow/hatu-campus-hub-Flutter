import 'dart:async';

import 'package:android_intent_plus/android_intent.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hatucampushub/data/ai/ai_assistant_controller.dart';
import 'package:hatucampushub/data/app/app_providers.dart';
import 'package:hatucampushub/data/dingtalk/dingtalk_launcher.dart';
import 'package:hatucampushub/data/dingtalk/dingtalk_provider.dart';
import 'package:hatucampushub/data/login/school_origin.dart';
import 'package:hatucampushub/data/plugins/extension_executor.dart';
import 'package:hatucampushub/data/plugins/plugin_manager.dart';
import 'package:hatucampushub/data/plugins/plugin_package.dart';
import 'package:hatucampushub/l10n/l10n.dart';
import 'package:hatucampushub/ui/feedback/app_message.dart';
import 'package:hatucampushub/ui/icons/icons.dart';
import 'package:hatucampushub/ui/page/page_scaffold.dart';
import 'package:hatucampushub/ui/page/web_view_bootstrap.dart';
import 'package:hatucampushub/ui/page/web_view_open_in_browser.dart';
import 'package:hatucampushub/views/features/academic_progress_view.dart';
import 'package:hatucampushub/views/features/announcement_view.dart';
import 'package:hatucampushub/views/features/class_timetable_view.dart';
import 'package:hatucampushub/views/features/classroom_query_view.dart';
import 'package:hatucampushub/views/features/cultivate_plan_view.dart';
import 'package:hatucampushub/views/features/exam_schedule_view.dart';
import 'package:hatucampushub/views/features/execution_plan_view.dart';
import 'package:hatucampushub/views/features/feature_common.dart';
import 'package:hatucampushub/views/features/grade_ranking_view.dart';
import 'package:hatucampushub/views/features/grades_view.dart';
import 'package:hatucampushub/views/features/lab_timetable_view.dart';
import 'package:hatucampushub/views/features/level_exam_view.dart';
import 'package:hatucampushub/views/features/resit_relearn_view.dart';
import 'package:hatucampushub/views/features/status_alerts_view.dart';
import 'package:hatucampushub/views/features/student_status_view.dart';
import 'package:hatucampushub/views/features/syllabus_view.dart';
import 'package:hatucampushub/views/features/textbook_view.dart';
import 'package:hatucampushub/views/library/library_about_view.dart';
import 'package:hatucampushub/views/library/library_databases_view.dart';
import 'package:hatucampushub/views/library/library_seat_view.dart';
import 'package:hatucampushub/views/library/library_web_view.dart';
import 'package:prism_ui/prism_ui.dart';

final _externalTapClock = Stopwatch()..start();
int? _lastExternalTapMs;
var _externalDialogOpen = false;

String? _nonEmptyString(Object? raw) {
  if (raw is! String) return null;
  final trimmed = raw.trim();
  return trimmed.isEmpty ? null : trimmed;
}

Future<void> openHookFeatureNode(
  BuildContext context,
  WidgetRef ref,
  ResolvedFeatureNode resolved,
  AiClassroomPrefill? classroom,
) {
  final acceptsClassroom = resolved.node.driver == 'qiangzhi_classroom_borrow';
  if (classroom != null && acceptsClassroom) {
    ref.read(aiClassroomPrefillProvider.notifier).setPrefill(classroom);
  }
  final opened = openPluginFeatureNode(context, ref, resolved);
  if (classroom != null && !acceptsClassroom) {
    PluginExtensionExecutor.notifyManualInput(context, classroom: classroom);
  }
  return opened;
}

class _PluginPageOwner extends ConsumerWidget {
  const _PluginPageOwner({
    required this.suiteId,
    this.nodeId,
    required this.child,
  });

  final String suiteId;
  final String? nodeId;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final available = ref.watch(
      installedPluginsProvider.select((asyncState) {
        final state = asyncState.value;
        if (state == null) return true;
        final suite = state.findById(suiteId);
        if (suite == null || !state.contributesToHost(suite)) return false;
        if (nodeId == null) return true;
        return !state
                .toggleFor(suiteId)
                .disabledFeatureNodeIds
                .contains(nodeId) &&
            suite.contributes.featureSections.any(
              (section) => section.nodes.any((node) => node.id == nodeId),
            );
      }),
    );
    if (!available) {
      final route = ModalRoute.of(context);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted && route != null && route.isActive) {
          route.navigator?.removeRoute(route);
        }
      });
      return const SizedBox.shrink();
    }
    return child;
  }
}

/// 根据已解析的功能节点分派到内置高性能驱动或通用 `prism_ui` 受控模板。
Future<void> openPluginFeatureNode(
  BuildContext context,
  WidgetRef ref,
  ResolvedFeatureNode resolvedNode,
) {
  Future<void> push(Widget page) => BaseNavigator.push<void>(
    context,
    _PluginPageOwner(
      suiteId: resolvedNode.suiteId,
      nodeId: resolvedNode.node.id,
      child: page,
    ),
  );
  final node = resolvedNode.node;
  final driver = node.driver?.trim();
  switch (driver) {
    case 'qiangzhi_grades':
      return push(const GradesView());
    case 'qiangzhi_grade_ranking':
      return push(const GradeRankingView());
    case 'qiangzhi_exam_schedule':
      return push(const ExamScheduleView());
    case 'qiangzhi_level_exam':
      return push(const LevelExamView());
    case 'qiangzhi_resit_relearn':
      return push(const ResitRelearnView());
    case 'qiangzhi_execution_plan':
      return push(const ExecutionPlanView());
    case 'qiangzhi_cultivate_plan':
      return push(const CultivatePlanView());
    case 'qiangzhi_academic_progress':
      return push(const AcademicProgressView());
    case 'qiangzhi_syllabus':
      return push(const SyllabusView());
    case 'qiangzhi_textbook':
      return push(const TextbookView());
    case 'qiangzhi_student_status':
      return push(const StudentStatusView());
    case 'qiangzhi_status_alerts':
      return push(const StatusAlertsView());
    case 'qiangzhi_lab_timetable':
      return push(const LabTimetableView());
    case 'qiangzhi_class_timetable':
      return push(const ClassTimetableView());
    case 'qiangzhi_announcement':
      return push(const AnnouncementView());
    case 'qiangzhi_classroom_borrow':
      return push(const ClassroomQueryView());
    case 'hatu_library_web':
      return push(const LibraryWebView());
    case 'hatu_library_seats':
      return push(const LibrarySeatView());
    case 'hatu_library_about':
      return push(const LibraryAboutView());
    case 'hatu_library_databases':
      return push(const LibraryDatabasesView());
    case 'dingtalk_night_check_in':
      return _openDingTalkService(
        context,
        ref,
        DingTalkService.nightCheckIn,
        fallbackUrl: _nonEmptyString(node.config['fallbackUrl']),
      );
    case 'dingtalk_student_affairs':
      return _openDingTalkService(
        context,
        ref,
        DingTalkService.studentAffairs,
        fallbackUrl: _nonEmptyString(node.config['fallbackUrl']),
      );
  }

  switch (node.template) {
    case FeatureTemplateKind.queryList:
      return push(PluginQueryListPage(resolvedNode: resolvedNode));
    case FeatureTemplateKind.filterAction:
      return push(PluginFilterFormPage(resolvedNode: resolvedNode));
    case FeatureTemplateKind.webview:
      final rawUrl =
          _nonEmptyString(node.config['url']) ??
          _nonEmptyString(node.config['loginUrl']);
      final title = _nonEmptyString(node.config['title']) ?? node.title;
      final hint = _nonEmptyString(node.config['hint']);
      final parsedUri = rawUrl == null ? null : httpsWebLoginUrl(rawUrl);
      if (parsedUri == null) {
        showAppToast(
          context,
          context.l10n.pluginNodeWebBlocked,
          level: BannerLevel.warning,
        );
        return Future.value();
      }
      final hosts = resolvedNode.allowedHosts.isNotEmpty
          ? resolvedNode.allowedHosts
          : [parsedUri.host.toLowerCase()];
      return push(
        PluginControlledWebViewPage(
          title: title,
          uri: parsedUri,
          allowedHosts: hosts,
          hint: hint,
        ),
      );
    case FeatureTemplateKind.guidePage:
      return push(PluginGuidePage(resolvedNode: resolvedNode));
    case FeatureTemplateKind.externalLink:
      return _openGenericExternalLink(context, node);
  }
}

/// 打开受控内置网页（匹配 [PluginWebPageOpener] 签名）。
Future<void> openPluginControlledWebPage(
  BuildContext context, {
  required String title,
  required Uri uri,
  required List<String> allowedHosts,
  String? suiteId,
}) {
  final page = PluginControlledWebViewPage(
    title: title,
    uri: uri,
    allowedHosts: allowedHosts,
  );
  return BaseNavigator.push<void>(
    context,
    suiteId == null ? page : _PluginPageOwner(suiteId: suiteId, child: page),
  );
}

Future<void> _openDingTalkService(
  BuildContext context,
  WidgetRef ref,
  DingTalkService service, {
  String? fallbackUrl,
}) async {
  final result = await ref.read(dingTalkLauncherProvider).open(service);
  if (!context.mounted) return;
  switch (result) {
    case DingTalkOpenResult.suppressed:
      return;
    case DingTalkOpenResult.requested:
      showAppToast(
        context,
        context.l10n.dingtalkOpenRequested,
        level: BannerLevel.success,
      );
    case DingTalkOpenResult.failed:
      await _showDingTalkFailedDialog(
        context,
        fallbackUrl: fallbackUrl ?? service.url,
      );
  }
}

Future<void> _showDingTalkFailedDialog(
  BuildContext context, {
  required String fallbackUrl,
}) async {
  if (_externalDialogOpen || !context.mounted) return;
  _externalDialogOpen = true;
  bool? shouldCopy;
  try {
    shouldCopy = await showFloatingDialog<bool>(
      context: context,
      child: Builder(
        builder: (dialogContext) {
          final l10n = dialogContext.l10n;
          final colorScheme = dialogContext.colorScheme;
          return AlertDialog(
            title: l10n.dingtalkOpenFailedTitle,
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(false),
                child: Text(l10n.uiClose),
              ),
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(true),
                child: Text(l10n.dingtalkCopyUrl),
              ),
            ],
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 10,
              children: [
                Text(
                  l10n.dingtalkOpenFailed,
                  style: AppTextStyle.subheadline
                      .of(dialogContext)
                      .copyWith(color: colorScheme.onSurface),
                ),
                Text(
                  l10n.dingtalkOpenFailedHint,
                  style: AppTextStyle.footnote
                      .of(dialogContext)
                      .copyWith(color: colorScheme.onSurfaceVariant),
                ),
                Card(
                  radius: AppCorner.md,
                  inert: true,
                  padding: figureCardPadding,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 4,
                    children: [
                      Text(
                        l10n.dingtalkOriginalUrlLabel,
                        style: AppTextStyle.caption1
                            .of(dialogContext, emphasized: true)
                            .copyWith(color: colorScheme.onSurfaceVariant),
                      ),
                      Text(
                        fallbackUrl,
                        style: AppTextStyle.footnote
                            .of(dialogContext)
                            .copyWith(color: colorScheme.onSurface),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  } finally {
    _externalDialogOpen = false;
  }
  if (shouldCopy != true || !context.mounted) return;
  await _copyTextWithToast(
    context,
    fallbackUrl,
    toastMessage: context.l10n.dingtalkUrlCopied,
  );
}

Future<void> _openGenericExternalLink(
  BuildContext context,
  FeatureNodeSpec node,
) async {
  final now = _externalTapClock.elapsedMilliseconds;
  final last = _lastExternalTapMs;
  if (last != null && now - last < 800) {
    return;
  }
  _lastExternalTapMs = now;

  final deepLinkUrl = _nonEmptyString(node.config['deepLinkUrl']);
  final fallbackUrl =
      _nonEmptyString(node.config['fallbackUrl']) ??
      _nonEmptyString(node.config['url']);

  if (deepLinkUrl != null && isValidDeepLinkUrl(deepLinkUrl)) {
    try {
      await AndroidIntent(action: 'action_view', data: deepLinkUrl).launch();
      if (!context.mounted) return;
      showAppToast(
        context,
        context.l10n.pluginNodeExternalOpenRequested,
        level: BannerLevel.success,
      );
      return;
    } on Object {
      _lastExternalTapMs = null;
    }
  }

  if (!context.mounted || _externalDialogOpen) return;
  _externalDialogOpen = true;
  bool? shouldCopy;
  try {
    shouldCopy = await showFloatingDialog<bool>(
      context: context,
      child: Builder(
        builder: (dialogContext) {
          final l10n = dialogContext.l10n;
          final colorScheme = dialogContext.colorScheme;
          return AlertDialog(
            title: l10n.pluginNodeExternalOpenFailedTitle,
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(false),
                child: Text(l10n.uiClose),
              ),
              if (fallbackUrl != null)
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(true),
                  child: Text(l10n.pluginNodeExternalCopyFallback),
                ),
            ],
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 10,
              children: [
                Text(
                  l10n.pluginNodeExternalOpenFailedBody,
                  style: AppTextStyle.subheadline
                      .of(dialogContext)
                      .copyWith(color: colorScheme.onSurface),
                ),
                if (fallbackUrl != null)
                  Card(
                    radius: AppCorner.md,
                    inert: true,
                    padding: figureCardPadding,
                    child: Text(
                      fallbackUrl,
                      style: AppTextStyle.footnote
                          .of(dialogContext)
                          .copyWith(color: colorScheme.onSurface),
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  } finally {
    _externalDialogOpen = false;
  }
  if (shouldCopy != true || fallbackUrl == null || !context.mounted) return;
  await _copyTextWithToast(context, fallbackUrl);
}

Future<void> _copyTextWithToast(
  BuildContext context,
  String value, {
  String? toastMessage,
}) async {
  try {
    await Clipboard.setData(ClipboardData(text: value));
    if (!context.mounted) return;
    showAppToast(
      context,
      toastMessage ?? context.l10n.pluginNodeCopiedToast(value),
      level: BannerLevel.success,
    );
  } on Object {
    if (!context.mounted) return;
    showAppToast(
      context,
      context.l10n.pluginCopyFailed,
      level: BannerLevel.error,
    );
  }
}

class _TemplateListItem {
  const _TemplateListItem({
    required this.title,
    required this.subtitle,
    required this.value,
    required this.category,
  });

  final String title;
  final String subtitle;
  final String value;
  final String category;
}

List<_TemplateListItem> _parseTemplateItems(Object? raw) {
  if (raw is! List) return const [];
  final items = <_TemplateListItem>[];
  for (final entry in raw) {
    if (entry is String) {
      final text = entry.trim();
      if (text.isNotEmpty) {
        items.add(
          _TemplateListItem(
            title: text,
            subtitle: '',
            value: text,
            category: '',
          ),
        );
      }
      continue;
    }
    if (entry is Map) {
      final title =
          _nonEmptyString(entry['title']) ??
          _nonEmptyString(entry['label']) ??
          _nonEmptyString(entry['name']) ??
          '';
      final subtitle =
          _nonEmptyString(entry['subtitle']) ??
          _nonEmptyString(entry['description']) ??
          '';
      final value =
          _nonEmptyString(entry['value']) ??
          _nonEmptyString(entry['text']) ??
          '';
      final category =
          _nonEmptyString(entry['category']) ??
          _nonEmptyString(entry['filter']) ??
          _nonEmptyString(entry['tag']) ??
          '';
      if (title.isNotEmpty || value.isNotEmpty) {
        items.add(
          _TemplateListItem(
            title: title.isNotEmpty ? title : value,
            subtitle: subtitle,
            value: value,
            category: category,
          ),
        );
      }
    }
  }
  return List.unmodifiable(items);
}

List<String> _parseFilterCategories(
  Map<String, dynamic> config,
  List<_TemplateListItem> items,
) {
  final seen = <String>{};
  final rawFilters = config['filters'];
  if (rawFilters is List) {
    for (final entry in rawFilters) {
      final label = entry is Map
          ? (_nonEmptyString(entry['label']) ?? _nonEmptyString(entry['value']))
          : _nonEmptyString(entry?.toString());
      if (label != null) {
        seen.add(label);
      }
    }
  }
  for (final item in items) {
    if (item.category.isNotEmpty) {
      seen.add(item.category);
    }
  }
  return List.unmodifiable(seen);
}

bool _matchesQuery(_TemplateListItem item, String query) {
  final q = query.trim().toLowerCase();
  if (q.isEmpty) return true;
  return item.title.toLowerCase().contains(q) ||
      item.subtitle.toLowerCase().contains(q) ||
      item.value.toLowerCase().contains(q) ||
      item.category.toLowerCase().contains(q);
}

/// 模板 1：`queryList` 只读结构化列表与关键词搜索页。
class PluginQueryListPage extends ConsumerStatefulWidget {
  const PluginQueryListPage({super.key, required this.resolvedNode});

  final ResolvedFeatureNode resolvedNode;

  @override
  ConsumerState<PluginQueryListPage> createState() =>
      _PluginQueryListPageState();
}

class _PluginQueryListPageState extends ConsumerState<PluginQueryListPage> {
  var _query = '';

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colorScheme = context.colorScheme;
    final node = widget.resolvedNode.node;
    final items = _parseTemplateItems(node.config['items']);
    final searchable = node.config['searchable'] is bool
        ? node.config['searchable'] as bool
        : items.isNotEmpty;
    final filtered = [
      for (final item in items)
        if (_matchesQuery(item, _query)) item,
    ];
    final authenticated = ref.watch(
      appStateProvider.select((s) => s.value?.authenticated ?? false),
    );
    final activeSuite = ref.watch(activeTimetableSuiteProvider);
    final schoolName =
        activeSuite?.contributes.timetable?.schoolName ??
        widget.resolvedNode.suiteName;
    final glyph = PluginExtensionExecutor.glyphFor(node.glyph);

    return PageScaffold(
      title: node.title,
      searchState: searchable
          ? AppBarSearchState(
              hintText: l10n.pluginNodeSearchHint,
              onSearch: (value) => setState(() => _query = value),
            )
          : null,
      body: Builder(
        builder: (context) {
          if (items.isEmpty) {
            final emptyLabel = node.requiresAuth && !authenticated
                ? l10n.pluginNodeRequiresAuthLabel(schoolName)
                : (_nonEmptyString(node.config['emptyText']) ??
                      l10n.pluginNodeEmptyItems);
            return Padding(
              padding: EdgeInsets.only(
                top: context.contentTopPadding,
                bottom: context.bottomInset,
              ),
              child: Center(
                child: IntrinsicHeight(
                  child: NullStatus(
                    label: emptyLabel,
                    illustration: FeatureIllustration(glyph),
                  ),
                ),
              ),
            );
          }
          if (filtered.isEmpty) {
            return Padding(
              padding: EdgeInsets.only(
                top: context.contentTopPadding,
                bottom: context.bottomInset,
              ),
              child: Center(
                child: IntrinsicHeight(
                  child: NullStatus(
                    label: l10n.uiNoSearchResults,
                    illustration: Illustration.search,
                  ),
                ),
              ),
            );
          }
          return ListView(
            padding: context.listInsets.page(
              top: context.contentTopPadding,
              bottom: 20 + context.bottomInset,
            ),
            children: [
              generateGroup([
                for (final item in filtered)
                  DecorationListItem(
                    title: Text(item.title),
                    subtitle: item.subtitle.isEmpty
                        ? null
                        : Text(item.subtitle),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      spacing: 6,
                      children: [
                        if (item.value.isNotEmpty)
                          ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 148),
                            child: Text(
                              item.value,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTextStyle.footnote
                                  .of(context)
                                  .toTabular
                                  .copyWith(
                                    color: colorScheme.onSurfaceVariant,
                                  ),
                            ),
                          ),
                        GlyphIcon(
                          AppGlyphs.copy,
                          size: 16,
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ],
                    ),
                    onPressed: () {
                      final copyTarget = item.value.isNotEmpty
                          ? item.value
                          : item.title;
                      unawaited(_copyTextWithToast(context, copyTarget));
                    },
                  ),
              ]),
            ],
          );
        },
      ),
    );
  }
}

/// 模板 2：`filterAction` 条件筛选与列表动作页。
class PluginFilterFormPage extends ConsumerStatefulWidget {
  const PluginFilterFormPage({super.key, required this.resolvedNode});

  final ResolvedFeatureNode resolvedNode;

  @override
  ConsumerState<PluginFilterFormPage> createState() =>
      _PluginFilterFormPageState();
}

class _PluginFilterFormPageState extends ConsumerState<PluginFilterFormPage> {
  String? _selectedCategory;
  var _query = '';

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colorScheme = context.colorScheme;
    final node = widget.resolvedNode.node;
    final items = _parseTemplateItems(node.config['items']);
    final categories = _parseFilterCategories(node.config, items);
    final selected = categories.contains(_selectedCategory)
        ? _selectedCategory
        : null;
    final searchable = node.config['searchable'] is bool
        ? node.config['searchable'] as bool
        : items.isNotEmpty;
    final filtered = [
      for (final item in items)
        if ((selected == null || item.category == selected) &&
            _matchesQuery(item, _query))
          item,
    ];
    final authenticated = ref.watch(
      appStateProvider.select((s) => s.value?.authenticated ?? false),
    );
    final activeSuite = ref.watch(activeTimetableSuiteProvider);
    final schoolName =
        activeSuite?.contributes.timetable?.schoolName ??
        widget.resolvedNode.suiteName;
    final glyph = PluginExtensionExecutor.glyphFor(node.glyph);

    return PageScaffold(
      title: node.title,
      searchState: searchable
          ? AppBarSearchState(
              hintText: l10n.pluginNodeSearchHint,
              onSearch: (value) => setState(() => _query = value),
            )
          : null,
      body: Builder(
        builder: (context) {
          if (items.isEmpty && categories.isEmpty) {
            final emptyLabel = node.requiresAuth && !authenticated
                ? l10n.pluginNodeRequiresAuthLabel(schoolName)
                : (_nonEmptyString(node.config['emptyText']) ??
                      l10n.pluginNodeFilterEmpty);
            return Padding(
              padding: EdgeInsets.only(
                top: context.contentTopPadding,
                bottom: context.bottomInset,
              ),
              child: Center(
                child: IntrinsicHeight(
                  child: NullStatus(
                    label: emptyLabel,
                    illustration: FeatureIllustration(glyph),
                  ),
                ),
              ),
            );
          }

          return CustomScrollView(
            slivers: [
              if (categories.isNotEmpty)
                SliverPadding(
                  padding: context.listInsets.page(
                    top: context.contentTopPadding,
                    bottom: infoSectionContentGap,
                  ),
                  sliver: SliverToBoxAdapter(
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        Chip(
                          label: l10n.classroomAllChoice,
                          selected: selected == null,
                          onPressed: () =>
                              setState(() => _selectedCategory = null),
                        ),
                        for (final cat in categories)
                          Chip(
                            label: cat,
                            selected: selected == cat,
                            onPressed: () =>
                                setState(() => _selectedCategory = cat),
                          ),
                      ],
                    ),
                  ),
                ),
              if (filtered.isEmpty)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: Padding(
                    padding: EdgeInsets.only(
                      top: categories.isEmpty ? context.contentTopPadding : 12,
                      bottom: context.bottomInset,
                    ),
                    child: Center(
                      child: IntrinsicHeight(
                        child: NullStatus(
                          label: node.requiresAuth && !authenticated
                              ? l10n.pluginNodeRequiresAuthLabel(schoolName)
                              : (_nonEmptyString(node.config['emptyText']) ??
                                    l10n.pluginNodeFilterEmpty),
                          illustration: FeatureIllustration(glyph),
                        ),
                      ),
                    ),
                  ),
                )
              else
                SliverPadding(
                  padding: context.listInsets.page(
                    top: categories.isEmpty ? context.contentTopPadding : 0,
                    bottom: 20 + context.bottomInset,
                  ),
                  sliver: SliverToBoxAdapter(
                    child: generateGroup([
                      for (final item in filtered)
                        DecorationListItem(
                          title: Text(item.title),
                          subtitle: item.subtitle.isEmpty
                              ? null
                              : Text(item.subtitle),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            spacing: 6,
                            children: [
                              if (item.value.isNotEmpty)
                                ConstrainedBox(
                                  constraints: const BoxConstraints(
                                    maxWidth: 148,
                                  ),
                                  child: Text(
                                    item.value,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppTextStyle.footnote
                                        .of(context)
                                        .toTabular
                                        .copyWith(
                                          color: colorScheme.onSurfaceVariant,
                                        ),
                                  ),
                                ),
                              GlyphIcon(
                                AppGlyphs.copy,
                                size: 16,
                                color: colorScheme.onSurfaceVariant,
                              ),
                            ],
                          ),
                          onPressed: () {
                            final copyTarget = item.value.isNotEmpty
                                ? item.value
                                : item.title;
                            unawaited(_copyTextWithToast(context, copyTarget));
                          },
                        ),
                    ]),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

enum _ControlledWebError { blocked, loadFailed, certificate }

/// 模板 3：`webview` 受控内置网页（强制禁用浮动顶栏并锁死允许域名白名单）。
class PluginControlledWebViewPage extends StatefulWidget {
  const PluginControlledWebViewPage({
    super.key,
    required this.title,
    required this.uri,
    required this.allowedHosts,
    this.hint,
  });

  final String title;
  final Uri uri;
  final List<String> allowedHosts;
  final String? hint;

  @visibleForTesting
  static InAppWebViewSettings buildControlledSettings() => InAppWebViewSettings(
    incognito: true,
    javaScriptEnabled: true,
    javaScriptBridgeEnabled: false,
    domStorageEnabled: true,
    thirdPartyCookiesEnabled: false,
    javaScriptCanOpenWindowsAutomatically: false,
    supportMultipleWindows: false,
    allowFileAccess: false,
    allowContentAccess: false,
    allowFileAccessFromFileURLs: false,
    allowUniversalAccessFromFileURLs: false,
    mixedContentMode: MixedContentMode.MIXED_CONTENT_NEVER_ALLOW,
    useShouldOverrideUrlLoading: true,
    useShouldInterceptRequest: false,
    regexToCancelSubFramesLoading: r'(?i)^(http|file|content):',
    transparentBackground: false,
    disableDefaultErrorPage: false,
    hardwareAcceleration: true,
  );

  @override
  State<PluginControlledWebViewPage> createState() =>
      _PluginControlledWebViewPageState();
}

class _PluginControlledWebViewPageState
    extends State<PluginControlledWebViewPage> {
  InAppWebViewController? _webView;
  final _openInBrowserUrl = ValueNotifier<String?>(null);
  late final Widget _browser = _buildWebView();
  var _ready = false;
  var _bootstrapStarted = false;
  var _browserAvailable = false;
  var _loading = true;
  var _closed = false;
  _ControlledWebError? _error;

  List<String> get _effectiveHosts {
    if (widget.allowedHosts.isNotEmpty) {
      return widget.allowedHosts;
    }
    final host = widget.uri.host.trim().toLowerCase();
    return host.isNotEmpty ? [host] : const <String>[];
  }

  bool get _initialUrlAllowed => isAllowedSchoolUrl(
    widget.uri.toString(),
    allowedHosts: _effectiveHosts,
    isMainFrame: true,
  );

  @override
  void initState() {
    super.initState();
    PlatformInAppWebViewController.debugLoggingSettings.enabled = false;
    _openInBrowserUrl.value = _initialUrlAllowed ? widget.uri.toString() : null;
    if (!_initialUrlAllowed) {
      _loading = false;
      _error = _ControlledWebError.blocked;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_bootstrapStarted) {
      _bootstrapStarted = true;
      unawaited(_prepareBrowser());
    }
  }

  Future<void> _prepareBrowser() async {
    try {
      await prepareWebView(context);
      if (_closed || !mounted) return;
      setState(() {
        _browserAvailable = _initialUrlAllowed;
        _ready = true;
      });
    } on Object {
      if (_closed || !mounted) return;
      setState(() {
        _browserAvailable = false;
        _ready = true;
        _loading = false;
        _error ??= _ControlledWebError.loadFailed;
      });
    }
  }

  @override
  void dispose() {
    _closed = true;
    final controller = _webView;
    _webView = null;
    if (controller != null) {
      unawaited(_stopQuietly(controller));
    }
    _openInBrowserUrl.dispose();
    super.dispose();
  }

  Future<void> _stopQuietly(InAppWebViewController controller) async {
    try {
      await controller.stopLoading();
    } on Object {
      // 平台视图可能已销毁。
    }
  }

  Future<void> _handleBack() async {
    final controller = _webView;
    if (controller != null) {
      var canGoBack = false;
      try {
        canGoBack = await controller.canGoBack();
      } on Object {
        canGoBack = false;
      }
      if (canGoBack) {
        try {
          await controller.goBack();
          return;
        } on Object {
          // 网页后退失败时直接退出页面。
        }
      }
    }
    _closePage();
  }

  void _closePage() {
    if (!mounted) return;
    Navigator.of(context).pop();
  }

  Future<void> _reload() async {
    if (!_initialUrlAllowed) {
      if (mounted) {
        setState(() => _error = _ControlledWebError.blocked);
      }
      return;
    }
    final controller = _webView;
    if (controller == null) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await controller.loadUrl(
        urlRequest: URLRequest(
          url: WebUri(widget.uri.toString()),
          method: 'GET',
        ),
      );
    } on Object {
      if (!_closed && mounted) {
        setState(() {
          _loading = false;
          _error = _ControlledWebError.loadFailed;
        });
      }
    }
  }

  InAppWebViewSettings _settings() =>
      PluginControlledWebViewPage.buildControlledSettings();

  Widget _buildWebView() => InAppWebView(
    initialUrlRequest: URLRequest(
      url: WebUri(_initialUrlAllowed ? widget.uri.toString() : 'about:blank'),
      method: 'GET',
    ),
    initialSettings: _settings(),
    onWebViewCreated: (controller) {
      _webView = controller;
      if (_closed) {
        unawaited(_stopQuietly(controller));
      } else if (mounted) {
        setState(() {});
      }
    },
    shouldOverrideUrlLoading: (_, action) async {
      if (_closed) return NavigationActionPolicy.CANCEL;
      final target = action.request.url?.toString() ?? '';
      if (isAllowedSchoolUrl(
        target,
        allowedHosts: _effectiveHosts,
        isMainFrame: action.isForMainFrame,
      )) {
        if (mounted) {
          setState(() => _error = null);
        }
        return NavigationActionPolicy.ALLOW;
      }
      if (action.isForMainFrame && mounted) {
        setState(() => _error = _ControlledWebError.blocked);
      }
      return NavigationActionPolicy.CANCEL;
    },
    onLoadStart: (controller, url) async {
      if (_closed) return;
      final target = url?.toString() ?? '';
      if (target.isEmpty || target == 'about:blank') return;
      if (!isAllowedSchoolUrl(
        target,
        allowedHosts: _effectiveHosts,
        isMainFrame: true,
      )) {
        if (mounted) {
          setState(() {
            _loading = false;
            _error = _ControlledWebError.blocked;
          });
        }
        await _stopQuietly(controller);
        return;
      }
      if (mounted) {
        setState(() {
          _loading = true;
          _error = null;
          _openInBrowserUrl.value = target;
        });
      }
    },
    onLoadStop: (_, url) {
      if (_closed) return;
      final target = url?.toString();
      if (mounted) {
        setState(() {
          _loading = false;
          if (isAllowedSchoolUrl(
            target,
            allowedHosts: _effectiveHosts,
            isMainFrame: true,
          )) {
            _openInBrowserUrl.value = target;
          }
        });
      }
    },
    onUpdateVisitedHistory: (_, url, _) {
      if (_closed || !mounted) return;
      final target = url?.toString();
      if (!isAllowedSchoolUrl(
        target,
        allowedHosts: _effectiveHosts,
        isMainFrame: true,
      )) {
        return;
      }
      _openInBrowserUrl.value = target;
    },
    onReceivedError: (_, request, _) {
      if (_closed || request.isForMainFrame != true) return;
      if (mounted) {
        setState(() {
          _loading = false;
          _error = _ControlledWebError.loadFailed;
        });
      }
    },
    onReceivedHttpError: (_, request, _) {
      if (_closed || request.isForMainFrame != true) return;
      if (mounted) {
        setState(() {
          _loading = false;
          _error = _ControlledWebError.loadFailed;
        });
      }
    },
    onReceivedServerTrustAuthRequest: (controller, _) async {
      if (!_closed && mounted) {
        setState(() {
          _loading = false;
          _error = _ControlledWebError.certificate;
        });
      }
      await _stopQuietly(controller);
      return ServerTrustAuthResponse(
        action: ServerTrustAuthResponseAction.CANCEL,
      );
    },
  );

  String _errorMessage(AppLocalizations l10n, _ControlledWebError error) =>
      switch (error) {
        _ControlledWebError.blocked => l10n.pluginNodeWebBlocked,
        _ControlledWebError.loadFailed => l10n.pluginNodeWebLoadFailed,
        _ControlledWebError.certificate => l10n.loginErrorCertificate,
      };

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colorScheme = context.colorScheme;
    final hint = widget.hint?.trim();

    return PopScope<void>(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          unawaited(_handleBack());
        }
      },
      child: PageScaffold(
        title: widget.title,
        floatingBar: false,
        isLoading: _loading && _ready && _browserAvailable,
        backAction: () => unawaited(_handleBack()),
        iconActions: [
          IconButtonData(
            glyph: AppGlyphs.refresh,
            tooltip: l10n.loginReload,
            onPressed: _webView == null ? null : () => unawaited(_reload()),
          ),
          IconButtonData(
            glyph: Glyphs.close,
            tooltip: l10n.pluginNodeWebClose,
            onPressed: _closePage,
          ),
        ],
        actions: [
          WebViewOpenInBrowserButton(
            currentUrl: _openInBrowserUrl,
            readUrl: () async => (await _webView?.getUrl())?.toString(),
          ),
        ],
        body: Builder(
          builder: (context) => Padding(
            padding: EdgeInsets.only(top: context.contentTopPadding),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: !_ready
                      ? const Center(child: ActivityIndicator())
                      : _browserAvailable
                      ? _browser
                      : Center(
                          child: IntrinsicHeight(
                            child: NullStatus(
                              label: _error != null
                                  ? _errorMessage(l10n, _error!)
                                  : l10n.pluginNodeWebLoadFailed,
                              illustration: const FeatureIllustration(
                                AppGlyphs.proxies,
                                isError: true,
                              ),
                            ),
                          ),
                        ),
                ),
                if (_error != null && _browserAvailable)
                  Padding(
                    padding: context.listInsets.page(
                      top: 10,
                      bottom: 12 + context.bottomInset,
                    ),
                    child: Semantics(
                      liveRegion: true,
                      child: Card(
                        radius: AppCorner.lg,
                        inert: true,
                        padding: figureCardPadding,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          spacing: 10,
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              spacing: 10,
                              children: [
                                Padding(
                                  padding: const EdgeInsets.only(top: 1),
                                  child: GlyphIcon(
                                    AppGlyphs.error,
                                    size: 18,
                                    color: colorScheme.error,
                                  ),
                                ),
                                Expanded(
                                  child: Text(
                                    _errorMessage(l10n, _error!),
                                    style: AppTextStyle.subheadline
                                        .of(context)
                                        .copyWith(color: colorScheme.error),
                                  ),
                                ),
                              ],
                            ),
                            if (_webView != null && _initialUrlAllowed)
                              Align(
                                alignment: AlignmentDirectional.centerStart,
                                child: FilledButton(
                                  onPressed: () => unawaited(_reload()),
                                  child: Text(l10n.loginReload),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  )
                else if (hint != null && hint.isNotEmpty)
                  Padding(
                    padding: context.listInsets.page(
                      top: 10,
                      bottom: 12 + context.bottomInset,
                    ),
                    child: Card(
                      radius: AppCorner.lg,
                      inert: true,
                      padding: figureCardPadding,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: 10,
                        children: [
                          Padding(
                            padding: const EdgeInsets.only(top: 1),
                            child: GlyphIcon(
                              AppGlyphs.info,
                              size: 18,
                              color: colorScheme.onSurfaceVariant,
                            ),
                          ),
                          Expanded(
                            child: Text(
                              hint,
                              style: AppTextStyle.footnote
                                  .of(context)
                                  .copyWith(
                                    color: colorScheme.onSurfaceVariant,
                                  ),
                            ),
                          ),
                        ],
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

class _GuideBlock {
  const _GuideBlock({required this.title, required this.items});

  final String title;
  final List<_TemplateListItem> items;
}

List<_GuideBlock> _parseGuideBlocks(Object? raw) {
  if (raw is! List) return const [];
  final blocks = <_GuideBlock>[];
  for (final entry in raw) {
    if (entry is! Map) continue;
    final title = _nonEmptyString(entry['title']) ?? '';
    final items = _parseTemplateItems(entry['items']);
    if (title.isNotEmpty || items.isNotEmpty) {
      blocks.add(_GuideBlock(title: title, items: items));
    }
  }
  return List.unmodifiable(blocks);
}

/// 模板 4：`guidePage` 校历、作息与静态指南展示页。
class PluginGuidePage extends StatelessWidget {
  const PluginGuidePage({super.key, required this.resolvedNode});

  final ResolvedFeatureNode resolvedNode;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colorScheme = context.colorScheme;
    final node = resolvedNode.node;
    final summary = _nonEmptyString(node.config['summary']);
    final blocks = _parseGuideBlocks(node.config['blocks']);
    final glyph = PluginExtensionExecutor.glyphFor(node.glyph);

    if (summary == null && blocks.isEmpty) {
      return PageScaffold(
        title: node.title,
        body: Builder(
          builder: (context) => Padding(
            padding: EdgeInsets.only(
              top: context.contentTopPadding,
              bottom: context.bottomInset,
            ),
            child: Center(
              child: IntrinsicHeight(
                child: NullStatus(
                  label: l10n.pluginNodeEmptyItems,
                  illustration: FeatureIllustration(glyph),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return PageScaffold(
      title: node.title,
      body: Builder(
        builder: (context) => ListView(
          padding: context.listInsets.page(
            top: context.contentTopPadding,
            bottom: 24 + context.bottomInset,
          ),
          children: [
            if (summary != null) ...[
              Card(
                radius: AppCorner.lg,
                inert: true,
                padding: figureCardPadding,
                child: Text(
                  summary,
                  style: AppTextStyle.subheadline
                      .of(context)
                      .copyWith(color: colorScheme.onSurface),
                ),
              ),
              if (blocks.isNotEmpty) const SizedBox(height: 12),
            ],
            for (var i = 0; i < blocks.length; i++) ...[
              if (blocks[i].title.isNotEmpty)
                ListHeader(
                  title: blocks[i].title,
                  atTop: summary == null && i == 0,
                ),
              if (blocks[i].items.isNotEmpty)
                generateGroup([
                  for (final item in blocks[i].items)
                    DecorationListItem(
                      title: Text(item.title),
                      subtitle: item.subtitle.isEmpty
                          ? null
                          : Text(item.subtitle),
                    ),
                ]),
            ],
          ],
        ),
      ),
    );
  }
}
