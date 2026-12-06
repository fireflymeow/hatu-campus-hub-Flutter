import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hatucampushub/data/app/app_providers.dart';
import 'package:hatucampushub/data/app/feature_query.dart';
import 'package:hatucampushub/data/core/course.dart';
import 'package:hatucampushub/data/notice/notice_controller.dart';
import 'package:hatucampushub/data/notice/notice_provider.dart';
import 'package:hatucampushub/data/notice/notices.dart';
import 'package:hatucampushub/data/schedule/schedule_models.dart';
import 'package:hatucampushub/data/schedule/schedule_provider.dart';
import 'package:hatucampushub/data/schedule/schedule_quick_parser.dart';
import 'package:hatucampushub/data/timetable/timetable_week.dart';
import 'package:hatucampushub/l10n/l10n.dart';
import 'package:hatucampushub/ui/feedback/app_message.dart';
import 'package:hatucampushub/ui/icons/icons.dart';
import 'package:hatucampushub/ui/motion/reducible_animated_size.dart';
import 'package:hatucampushub/ui/page/collapsing_bar_switcher.dart';
import 'package:hatucampushub/ui/page/page_scaffold.dart';
import 'package:hatucampushub/views/features/feature_common.dart';
import 'package:hatucampushub/views/schedule/schedule_quick_add_sheet.dart';
import 'package:prism_ui/prism_ui.dart';

/// 当前时刻提供器，测试可覆盖以固定通知转日程提取基准。
final noticeNowProvider = Provider<DateTime Function()>((ref) => DateTime.now);

const double _maxCollapsedNoticeSwitcherWidth = 188.0;

/// 按类别与通知稳定 ID（唯一非空 `msgId`，否则字段签名 + 序号）生成防串位展开键。
List<String> noticeStableKeys(
  NoticeCategory category,
  List<SchoolNotice> notices,
) {
  final counts = <String, int>{};
  for (final notice in notices) {
    final id = notice.id.trim();
    if (id.isNotEmpty) {
      counts.update(id, (value) => value + 1, ifAbsent: () => 1);
    }
  }
  final occurrences = <String, int>{};
  return [
    for (final notice in notices)
      () {
        final id = notice.id.trim();
        final base = id.isNotEmpty && counts[id] == 1
            ? '${category.value}:id:$id'
            : '${category.value}:row:${notice.title.length}:${notice.title}:'
                  '${notice.time.length}:${notice.time}:'
                  '${notice.bodyHtml.length}:${notice.bodyHtml}';
        final seen = occurrences[base] ?? 0;
        occurrences[base] = seen + 1;
        return '$base:$seen';
      }(),
  ];
}

class NoticeView extends ConsumerStatefulWidget {
  const NoticeView({super.key});

  @override
  ConsumerState<NoticeView> createState() => _NoticeViewState();
}

class _NoticeViewState extends ConsumerState<NoticeView> {
  final _expandedKeys = <String>{};
  final _bodyTextCache = <String, String>{};
  final _unreadScroll = ScrollController();
  final _readScroll = ScrollController();
  final _barCollapse = CollapsingBarController();

  (NoticeCategory, List<SchoolNotice>)? _keySource;
  List<String> _keys = const [];
  List<SchoolNotice>? _lastMarkedUnread;
  bool _markedEmptyUnread = false;
  bool _openingQuickAdd = false;

  @override
  void dispose() {
    _unreadScroll.dispose();
    _readScroll.dispose();
    _barCollapse.dispose();
    super.dispose();
  }

  ScrollController _scrollControllerFor(NoticeCategory category) =>
      switch (category) {
        NoticeCategory.unread => _unreadScroll,
        NoticeCategory.read => _readScroll,
      };

  List<String> _keysFor(NoticeCategory category, List<SchoolNotice> notices) {
    final source = (category, notices);
    if (_keySource != source) {
      _keys = noticeStableKeys(category, notices);
      _keySource = source;
    }
    return _keys;
  }

  String _bodyTextFor(String bodyHtml) =>
      _bodyTextCache.putIfAbsent(bodyHtml, () => noticeBodyText(bodyHtml));

  void _toggleExpanded(String key) {
    setState(() {
      if (!_expandedKeys.remove(key)) {
        _expandedKeys.add(key);
      }
    });
  }

  List<Course> _currentCourses() {
    final weekCourses = ref.read(timetableWeekProvider)?.snapshot.courses;
    if (weekCourses != null && weekCourses.isNotEmpty) {
      return weekCourses;
    }
    final appState = ref.read(appStateProvider).value;
    if (appState == null) {
      return const [];
    }
    final selected = appState.timetables[appState.selectedWeek];
    if (selected != null && selected.courses.isNotEmpty) {
      return selected.courses;
    }
    for (final table in appState.timetables.values) {
      if (table.courses.isNotEmpty) {
        return table.courses;
      }
    }
    return const [];
  }

  Future<void> _addNoticeToSchedule(
    SchoolNotice notice,
    String plainBody,
  ) async {
    if (_openingQuickAdd) {
      return;
    }
    setState(() => _openingQuickAdd = true);
    final l10n = context.l10n;
    try {
      final controller =
          ref.read(scheduleControllerProvider).value ??
          await ref.read(scheduleControllerProvider.future);
      if (!mounted || controller == null) {
        return;
      }
      if (!controller.loaded) {
        await controller.load();
        if (!mounted) {
          return;
        }
      }
      final nowFn = ref.read(noticeNowProvider);
      final currentNow = nowFn();
      final today = scheduleDay(currentNow);
      final draft = extractNoticeScheduleDraft(
        title: notice.title,
        plainBody: plainBody,
        now: currentNow,
      );
      final defaultDate = switch (draft.when) {
        ScheduleOnDay(:final date) => date,
        _ => today,
      };
      await showScheduleQuickAddSheet(
        context,
        controller: controller,
        defaultDate: defaultDate,
        today: today,
        now: nowFn,
        categories: controller.data.categories,
        courses: _currentCourses(),
        initialTitle: draft.title.trim().isEmpty ? null : draft.title.trim(),
        initialWhen: draft.when,
        initialCategory: draft.category,
        initialCourseName: draft.courseName,
        initialNote: draft.note.trim().isEmpty ? null : draft.note.trim(),
      );
    } on Object {
      if (mounted) {
        showAppToast(
          context,
          l10n.noticeRestoreFailed,
          level: BannerLevel.error,
        );
      }
    } finally {
      if (mounted) {
        setState(() => _openingQuickAdd = false);
      }
    }
  }

  void _selectCategory(NoticeController controller, NoticeCategory category) {
    if (category == controller.query) {
      return;
    }
    _expandedKeys.clear();
    _bodyTextCache.clear();
    controller.select(category);
    _barCollapse.scheduleSyncFromController(
      () => _scrollControllerFor(controller.query),
    );
  }

  void _syncSeenUnread(
    NoticeController controller,
    List<SchoolNotice>? notices,
    bool busy,
    String? errorText,
    bool authFailure,
  ) {
    if (controller.query != NoticeCategory.unread || notices == null) {
      return;
    }
    if (notices.isEmpty) {
      if (busy || errorText != null || authFailure || _markedEmptyUnread) {
        return;
      }
      _markedEmptyUnread = true;
      _lastMarkedUnread = notices;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        unawaited(
          ref.read(noticeUnreadBadgeProvider.notifier).markUnreadSeen(const []),
        );
      });
      return;
    }
    if (identical(_lastMarkedUnread, notices)) {
      return;
    }
    _markedEmptyUnread = false;
    _lastMarkedUnread = notices;
    final snapshot = notices;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(
        ref.read(noticeUnreadBadgeProvider.notifier).markUnreadSeen(snapshot),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    ref.listen<AsyncValue<NoticeController?>>(noticeControllerProvider, (
      previous,
      next,
    ) {
      if (!identical(previous?.value, next.value) && next.value != null) {
        _bodyTextCache.clear();
        _lastMarkedUnread = null;
        _markedEmptyUnread = false;
        if (_expandedKeys.isNotEmpty) {
          setState(_expandedKeys.clear);
        }
      }
    });
    ref.listen<(bool, String)?>(
      appStateProvider.select((s) {
        final a = s.value;
        return a == null ? null : (a.authenticated, a.account);
      }),
      (previous, next) {
        if (previous != null &&
            next != null &&
            !previous.$1 &&
            next.$1 &&
            previous.$2 == next.$2 &&
            next.$2.isNotEmpty) {
          final controller = ref.read(noticeControllerProvider).value;
          if (controller != null &&
              controller.issue == ReadIssue.authentication &&
              !controller.loading) {
            controller.refresh();
          }
        }
      },
    );

    final controllerAsync = ref.watch(noticeControllerProvider);
    final requiresLogin = ref.watch(
      appStateProvider.select((s) => s.value?.requiresLogin ?? false),
    );
    if (controllerAsync.hasError) {
      if (_barCollapse.value != 0) {
        _barCollapse.reset();
      }
      return PageScaffold(
        title: l10n.featureEntryNotices,
        body: Builder(
          builder: (context) => Padding(
            padding: EdgeInsets.only(
              top: context.contentTopPadding,
              bottom: context.bottomInset,
            ),
            child: NullStatus(
              label: l10n.noticeRestoreFailed,
              illustration: const FeatureIllustration(
                HatuGlyphs.bell,
                isError: true,
              ),
            ),
          ),
        ),
      );
    }

    final controller = controllerAsync.value;
    if (controllerAsync.isLoading || controller == null) {
      if (_barCollapse.value != 0) {
        _barCollapse.reset();
      }
      return PageScaffold(
        title: l10n.featureEntryNotices,
        isLoading: true,
        body: const Center(child: ActivityIndicator()),
      );
    }

    final hasLeadingBack =
        ModalRoute.of(context)?.impliesAppBarDismissal == true;
    final leadingReserve = hasLeadingBack
        ? TonalButtonSize.bar.button + barButtonGap
        : 0.0;

    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final notices = controller.result;
        final busy = controller.loading;
        final errorText = controller.errorMessage(l10n);
        final authFailure =
            controller.issue == ReadIssue.authentication || requiresLogin;
        final cacheTime = controller.timestamp > 0
            ? formatFeatureSourceTime(
                l10n,
                timestamp: controller.timestamp,
                fromCache: controller.fromCache,
              )
            : null;
        _syncSeenUnread(controller, notices, busy, errorText, authFailure);

        return CollapsingBarOverlay(
          controller: _barCollapse,
          trailingReservedWidth: collapsingBarTrailingWidth(
            context,
            buttonCount: 1,
            groupCount: 1,
          ),
          maxCollapsedWidth: _maxCollapsedNoticeSwitcherWidth + leadingReserve,
          switcherBuilder: (context, metrics) {
            final switcher = LiquidGlassSegmentedControl<NoticeCategory>(
              segments: [
                (NoticeCategory.unread, l10n.noticeTabUnread),
                (NoticeCategory.read, l10n.noticeTabRead),
              ],
              value: controller.query,
              compact: (metrics.width - leadingReserve) < 168,
              onChanged: (category) => _selectCategory(controller, category),
            );
            if (leadingReserve <= 0) {
              return switcher;
            }
            return AnimatedBuilder(
              animation: _barCollapse,
              builder: (context, child) {
                final rise = Curves.easeInOutCubic.transform(
                  ((_barCollapse.value - 0.10) / 0.90).clamp(0.0, 1.0),
                );
                return Padding(
                  padding: EdgeInsetsDirectional.only(
                    start: ui.lerpDouble(0, leadingReserve, rise)!,
                  ),
                  child: child,
                );
              },
              child: switcher,
            );
          },
          child: PageScaffold(
            titleWidget: CollapsingBarTitle(
              progress: _barCollapse,
              title: l10n.featureEntryNotices,
              subtitle: cacheTime,
            ),
            isLoading: busy,
            iconActions: [
              IconButtonData(
                glyph: AppGlyphs.refresh,
                tooltip: busy ? l10n.coreSyncRunning : l10n.featureSyncNotices,
                isLoading: busy,
                onPressed: controller.refresh,
              ),
            ],
            body: Builder(
              builder: (context) => CollapsingBarScrollObserver(
                controller: _barCollapse,
                child: _buildBody(
                  context,
                  controller: controller,
                  notices: notices,
                  busy: busy,
                  errorText: errorText,
                  authFailure: authFailure,
                  cacheTime: cacheTime,
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildBody(
    BuildContext context, {
    required NoticeController controller,
    required List<SchoolNotice>? notices,
    required bool busy,
    required String? errorText,
    required bool authFailure,
    required String? cacheTime,
  }) {
    final l10n = context.l10n;
    final colorScheme = context.colorScheme;

    final Widget? status;
    if (notices == null && busy) {
      status = const Center(child: ActivityIndicator());
    } else if ((notices == null || notices.isEmpty) &&
        !busy &&
        (errorText != null || authFailure)) {
      status = _centeredStatus(
        NullStatus(
          label: errorText ?? l10n.schoolErrorSessionExpired,
          illustration: const FeatureIllustration(
            HatuGlyphs.bell,
            isError: true,
          ),
          action: authFailure
              ? FilledButton(
                  onPressed: () => openSchoolWebLogin(ref),
                  child: Text(l10n.coreActionRelogin),
                )
              : FilledButton(
                  onPressed: controller.refresh,
                  child: Text(l10n.featureRetrySync),
                ),
        ),
      );
    } else if (notices != null && notices.isEmpty && !busy) {
      status = _centeredStatus(
        NullStatus(
          label: controller.query == NoticeCategory.unread
              ? l10n.noticeEmptyUnread
              : l10n.noticeEmptyRead,
          illustration: const FeatureIllustration(HatuGlyphs.bell),
        ),
      );
    } else {
      status = null;
    }

    final list = notices ?? const <SchoolNotice>[];
    final keys = _keysFor(controller.query, list);
    final statusText = busy
        ? l10n.coreSyncRunning
        : cacheTime ?? (errorText == null ? l10n.noticeSyncedLatest : null);
    final topPadding = context.contentTopPadding + collapsingBarExtraTopPadding;

    return CustomScrollView(
      key: PageStorageKey<NoticeCategory>(controller.query),
      controller: _scrollControllerFor(controller.query),
      slivers: [
        if (status != null)
          SliverFillRemaining(
            hasScrollBody: false,
            child: Padding(
              padding: EdgeInsets.only(
                top: topPadding,
                bottom: context.bottomInset,
              ),
              child: status,
            ),
          )
        else
          SliverPadding(
            padding: context.listInsets.page(
              top: topPadding,
              bottom: 20 + context.bottomInset,
            ),
            sliver: SliverMainAxisGroup(
              slivers: [
                if (statusText != null)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
                      child: Row(
                        spacing: 8,
                        children: [
                          if (busy) const ActivityIndicator(size: 14),
                          Expanded(
                            child: Text(
                              statusText,
                              style: AppTextStyle.footnote
                                  .of(context)
                                  .toTabular
                                  .copyWith(
                                    color: colorScheme.onSurfaceVariant,
                                  ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                if (errorText != null || authFailure)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: FeatureStatusCard(
                        message: errorText ?? l10n.schoolErrorSessionExpired,
                        hint: l10n.noticeFailedKeepPrevious,
                        authFailure: authFailure,
                        loading: busy,
                        onRelogin: () => openSchoolWebLogin(ref),
                        onRetry: controller.refresh,
                      ),
                    ),
                  ),
                if (list.isNotEmpty)
                  SliverPrismList(
                    itemCount: list.length,
                    itemBuilder: (_, i) {
                      final notice = list[i];
                      final key = keys[i];
                      final expanded = _expandedKeys.contains(key);
                      final plainBody = expanded
                          ? _bodyTextFor(notice.bodyHtml)
                          : null;
                      return ItemPositionProvider(
                        position: ItemPosition.get(i, list.length),
                        child: _NoticeRow(
                          key: ValueKey(key),
                          notice: notice,
                          expanded: expanded,
                          plainBody: plainBody,
                          onToggle: () => _toggleExpanded(key),
                          onAddToSchedule:
                              expanded && plainBody != null && !_openingQuickAdd
                              ? () => unawaited(
                                  _addNoticeToSchedule(notice, plainBody),
                                )
                              : null,
                        ),
                      );
                    },
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

/// 空态/错态先按内容高度收紧，抵消 `NullStatus` 内层的固定上移，再真正居中。
Widget _centeredStatus(Widget child) =>
    Center(child: IntrinsicHeight(child: child));

class _NoticeRow extends StatelessWidget {
  const _NoticeRow({
    super.key,
    required this.notice,
    required this.expanded,
    required this.plainBody,
    required this.onToggle,
    required this.onAddToSchedule,
  });

  final SchoolNotice notice;
  final bool expanded;
  final String? plainBody;
  final VoidCallback onToggle;
  final VoidCallback? onAddToSchedule;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colorScheme = context.colorScheme;
    final time = notice.time.trim();
    final body = plainBody;

    return Semantics(
      button: true,
      expanded: expanded,
      label: expanded
          ? l10n.noticeExpandedSemantics(notice.title)
          : l10n.noticeCollapsedSemantics(notice.title),
      child: DecorationListItem(
        alignment: ListRowAlignment.top,
        title: Text(
          notice.title,
          style: AppTextStyle.headline
              .of(context)
              .copyWith(color: colorScheme.onSurface),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 6,
          children: [
            if (time.isNotEmpty)
              Text(
                time,
                style: AppTextStyle.footnote
                    .of(context)
                    .toTabular
                    .copyWith(color: colorScheme.onSurfaceVariant),
              ),
            ReducibleAnimatedSize(
              duration: midDuration,
              child: !expanded
                  ? const SizedBox.shrink()
                  : Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: 10,
                        children: [
                          body!.isEmpty
                              ? Row(
                                  spacing: 6,
                                  children: [
                                    GlyphIcon(
                                      HatuGlyphs.fileText,
                                      size: 16,
                                      color: colorScheme.onSurfaceVariant,
                                    ),
                                    Expanded(
                                      child: Text(
                                        l10n.noticeEmptyBody,
                                        style: AppTextStyle.subheadline
                                            .of(context)
                                            .copyWith(
                                              color:
                                                  colorScheme.onSurfaceVariant,
                                            ),
                                      ),
                                    ),
                                  ],
                                )
                              : Text(
                                  body,
                                  style: AppTextStyle.subheadline
                                      .of(context)
                                      .copyWith(color: colorScheme.onSurface),
                                ),
                          Align(
                            alignment: AlignmentDirectional.centerStart,
                            child: TonalButton(
                              key: ValueKey(onAddToSchedule != null),
                              size: TonalButtonSize.compact,
                              glyph: HatuGlyphs.calendarCheck,
                              label: l10n.noticeAddToScheduleAction,
                              onPressed: onAddToSchedule,
                            ),
                          ),
                        ],
                      ),
                    ),
            ),
          ],
        ),
        trailing: GlyphIcon(
          expanded ? AppGlyphs.chevronUp : AppGlyphs.chevronDown,
          size: 18,
        ),
        onPressed: onToggle,
      ),
    );
  }
}
