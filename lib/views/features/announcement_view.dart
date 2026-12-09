import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hatucampushub/data/announcement/announcement.dart';
import 'package:hatucampushub/data/announcement/announcement_controller.dart';
import 'package:hatucampushub/data/announcement/announcement_provider.dart';
import 'package:hatucampushub/data/app/app_providers.dart';
import 'package:hatucampushub/data/app/feature_query.dart';
import 'package:hatucampushub/l10n/l10n.dart';
import 'package:hatucampushub/ui/icons/icons.dart';
import 'package:hatucampushub/ui/page/page_scaffold.dart';
import 'package:hatucampushub/views/features/feature_common.dart';
import 'package:prism_ui/prism_ui.dart';

enum _AnnouncementTab { announcements, summary }

class AnnouncementView extends ConsumerStatefulWidget {
  const AnnouncementView({super.key});

  @override
  ConsumerState<AnnouncementView> createState() => _AnnouncementViewState();
}

class _AnnouncementViewState extends ConsumerState<AnnouncementView> {
  var _tab = _AnnouncementTab.announcements;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    listenSchoolAuthRecovery(ref, () {
      final FeatureQuery<Object?, Object?, Object?>? controller =
          switch (_tab) {
            _AnnouncementTab.announcements =>
              ref.read(announcementsControllerProvider).value,
            _AnnouncementTab.summary =>
              ref.read(messageSummaryControllerProvider).value,
          };
      if (controller != null &&
          controller.issue == ReadIssue.authentication &&
          !controller.loading) {
        controller.refresh();
      }
    });

    final AsyncValue<FeatureQuery<Object?, Object?, Object?>?> activeAsync =
        switch (_tab) {
          _AnnouncementTab.announcements => ref.watch(
            announcementsControllerProvider,
          ),
          _AnnouncementTab.summary => ref.watch(
            messageSummaryControllerProvider,
          ),
        };
    final requiresLogin = ref.watch(
      appStateProvider.select((s) => s.value?.requiresLogin ?? false),
    );
    if (activeAsync.hasError) {
      return PageScaffold(
        title: l10n.featureEntryAnnouncement,
        body: Builder(
          builder: (context) => Padding(
            padding: EdgeInsets.only(
              top: context.contentTopPadding,
              bottom: context.bottomInset,
            ),
            child: NullStatus(
              label: l10n.featureRestoreFailed,
              illustration: const FeatureIllustration(
                AppGlyphs.info,
                isError: true,
              ),
            ),
          ),
        ),
      );
    }

    final activeController = activeAsync.value;
    if (activeAsync.isLoading || activeController == null) {
      return PageScaffold(
        title: l10n.featureEntryAnnouncement,
        isLoading: true,
        body: const Center(child: ActivityIndicator()),
      );
    }

    return ListenableBuilder(
      listenable: activeController,
      builder: (context, _) {
        final busy = activeController.loading;
        final sourceTime = activeController.timestamp > 0
            ? formatFeatureSourceTime(
                l10n,
                timestamp: activeController.timestamp,
                fromCache: activeController.fromCache,
              )
            : null;
        return PageScaffold(
          title: l10n.featureEntryAnnouncement,
          subtitle: sourceTime,
          isLoading: busy,
          iconActions: [
            IconButtonData(
              glyph: AppGlyphs.refresh,
              tooltip: busy ? l10n.coreSyncRunning : l10n.featureRefreshAction,
              isLoading: busy,
              onPressed: activeController.refresh,
            ),
          ],
          body: Builder(
            builder: (context) => CustomScrollView(
              slivers: [
                SliverPadding(
                  padding: context.listInsets.page(
                    top: context.contentTopPadding,
                    bottom: 20 + context.bottomInset,
                  ),
                  sliver: SliverMainAxisGroup(
                    slivers: [
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: SegmentedControl<_AnnouncementTab>(
                            value: _tab,
                            segments: [
                              (
                                _AnnouncementTab.announcements,
                                l10n.announcementTabList,
                              ),
                              (
                                _AnnouncementTab.summary,
                                l10n.announcementTabSummary,
                              ),
                            ],
                            onChanged: (next) => setState(() => _tab = next),
                          ),
                        ),
                      ),
                      if (activeController is AnnouncementsController)
                        ..._buildAnnouncementsSlivers(
                          context,
                          controller: activeController,
                          requiresLogin: requiresLogin,
                        )
                      else if (activeController is MessageSummaryController)
                        ..._buildSummarySlivers(
                          context,
                          controller: activeController,
                          requiresLogin: requiresLogin,
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  List<Widget> _buildAnnouncementsSlivers(
    BuildContext context, {
    required AnnouncementsController controller,
    required bool requiresLogin,
  }) {
    final l10n = context.l10n;
    final colorScheme = context.colorScheme;
    final items = controller.result;
    final busy = controller.loading;
    final errorText = controller.errorMessage(l10n);
    final authFailure =
        controller.issue == ReadIssue.authentication || requiresLogin;
    if (items == null && busy) {
      return const [
        SliverFillRemaining(
          hasScrollBody: false,
          child: Center(child: ActivityIndicator()),
        ),
      ];
    }
    if (items == null && (errorText != null || authFailure)) {
      return [
        SliverFillRemaining(
          hasScrollBody: false,
          child: Center(
            child: IntrinsicHeight(
              child: FeatureErrorStatus(
                glyph: AppGlyphs.info,
                label: errorText ?? l10n.schoolErrorSessionExpired,
                authFailure: authFailure,
                onRetry: controller.refresh,
                onRelogin: () => openSchoolWebLogin(ref),
              ),
            ),
          ),
        ),
      ];
    }
    final all = items ?? const <AnnouncementItem>[];
    return [
      if (errorText != null || authFailure)
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: FeatureStatusCard(
              message: errorText ?? l10n.schoolErrorSessionExpired,
              hint: l10n.featureFailedKeepPrevious,
              authFailure: authFailure,
              loading: busy,
              onRelogin: () => openSchoolWebLogin(ref),
              onRetry: controller.refresh,
            ),
          ),
        ),
      if (all.isEmpty)
        SliverFillRemaining(
          hasScrollBody: false,
          child: Center(
            child: IntrinsicHeight(
              child: NullStatus(
                label: l10n.announcementsEmpty,
                illustration: const FeatureIllustration(AppGlyphs.info),
              ),
            ),
          ),
        )
      else
        SliverList.separated(
          itemCount: all.length,
          separatorBuilder: (_, _) => const SizedBox(height: 10),
          itemBuilder: (context, index) {
            final item = all[index];
            final badge = item.pinned
                ? l10n.announcementBadgePinned
                : (item.unread ? l10n.announcementBadgeUnread : null);
            return FeatureInfoCard(
              key: ValueKey('ann:$index:${item.id}'),
              title: item.title,
              badge: badge,
              badgeColor: item.pinned
                  ? colorScheme.warning
                  : colorScheme.primary,
              fields: [
                if (item.category.isNotEmpty)
                  (l10n.announcementFieldCategory, item.category),
                if (item.publisher.isNotEmpty)
                  (l10n.announcementFieldPublisher, item.publisher),
                if (item.publishedAt.isNotEmpty)
                  (l10n.announcementFieldPublishedAt, item.publishedAt),
              ],
              onPressed: item.id.isEmpty
                  ? null
                  : () => unawaited(
                      showSheet<void>(
                        context: context,
                        builder: (_) => _AnnouncementDetailSheet(
                          controller: controller,
                          item: item,
                        ),
                      ),
                    ),
            );
          },
        ),
    ];
  }

  List<Widget> _buildSummarySlivers(
    BuildContext context, {
    required MessageSummaryController controller,
    required bool requiresLogin,
  }) {
    final l10n = context.l10n;
    final summary = controller.result;
    final busy = controller.loading;
    final errorText = controller.errorMessage(l10n);
    final authFailure =
        controller.issue == ReadIssue.authentication || requiresLogin;
    if (summary == null && busy) {
      return const [
        SliverFillRemaining(
          hasScrollBody: false,
          child: Center(child: ActivityIndicator()),
        ),
      ];
    }
    if (summary == null && (errorText != null || authFailure)) {
      return [
        SliverFillRemaining(
          hasScrollBody: false,
          child: Center(
            child: IntrinsicHeight(
              child: FeatureErrorStatus(
                glyph: AppGlyphs.info,
                label: errorText ?? l10n.schoolErrorSessionExpired,
                authFailure: authFailure,
                onRetry: controller.refresh,
                onRelogin: () => openSchoolWebLogin(ref),
              ),
            ),
          ),
        ),
      ];
    }
    if (summary == null) {
      return [
        SliverFillRemaining(
          hasScrollBody: false,
          child: Center(
            child: IntrinsicHeight(
              child: NullStatus(
                label: l10n.messageSummaryEmpty,
                illustration: const FeatureIllustration(AppGlyphs.info),
              ),
            ),
          ),
        ),
      ];
    }
    return [
      if (errorText != null || authFailure)
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: FeatureStatusCard(
              message: errorText ?? l10n.schoolErrorSessionExpired,
              hint: l10n.featureFailedKeepPrevious,
              authFailure: authFailure,
              loading: busy,
              onRelogin: () => openSchoolWebLogin(ref),
              onRetry: controller.refresh,
            ),
          ),
        ),
      SliverToBoxAdapter(
        child: generateGroup([
          FeatureDetailRow(
            label: l10n.messageSummaryUnreadNotices,
            value: featureValueOrDash(l10n, summary.unreadNoticeCount),
          ),
          FeatureDetailRow(
            label: l10n.messageSummaryUnreadAnnouncements,
            value: featureValueOrDash(l10n, summary.unreadAnnouncementCount),
          ),
          FeatureDetailRow(
            label: l10n.messageSummaryWarnings,
            value: featureValueOrDash(l10n, summary.warningCount),
          ),
          FeatureDetailRow(
            label: l10n.messageSummaryPending,
            value: featureValueOrDash(l10n, summary.pendingCount),
          ),
          FeatureDetailRow(
            label: l10n.messageSummaryUnread,
            value: featureValueOrDash(l10n, summary.unreadCount),
          ),
          FeatureDetailRow(
            label: l10n.messageSummaryRead,
            value: featureValueOrDash(l10n, summary.readCount),
          ),
        ]),
      ),
    ];
  }
}

class _AnnouncementDetailSheet extends StatefulWidget {
  const _AnnouncementDetailSheet({
    required this.controller,
    required this.item,
  });

  final AnnouncementsController controller;
  final AnnouncementItem item;

  @override
  State<_AnnouncementDetailSheet> createState() =>
      _AnnouncementDetailSheetState();
}

class _AnnouncementDetailSheetState extends State<_AnnouncementDetailSheet> {
  late Future<AnnouncementDetail?> _future = widget.controller.loadDetail(
    widget.item,
  );

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colorScheme = context.colorScheme;
    return PageScaffold(
      title: l10n.announcementDetailTitle,
      body: Builder(
        builder: (context) => FutureBuilder<AnnouncementDetail?>(
          future: _future,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: ActivityIndicator());
            }
            if (snapshot.hasError) {
              return Padding(
                padding: EdgeInsets.only(
                  top: context.contentTopPadding,
                  bottom: context.bottomInset,
                ),
                child: NullStatus(
                  label: l10n.featureDetailLoadFailed,
                  illustration: const FeatureIllustration(
                    AppGlyphs.info,
                    isError: true,
                  ),
                  action: FilledButton(
                    onPressed: () => setState(
                      () => _future = widget.controller.loadDetail(widget.item),
                    ),
                    child: Text(l10n.featureRetrySync),
                  ),
                ),
              );
            }
            final detail = snapshot.data;
            if (detail == null) {
              return Padding(
                padding: EdgeInsets.only(
                  top: context.contentTopPadding,
                  bottom: context.bottomInset,
                ),
                child: NullStatus(
                  label: l10n.featureDetailEmpty,
                  illustration: const FeatureIllustration(AppGlyphs.info),
                ),
              );
            }
            final validity =
                detail.validFrom.isNotEmpty || detail.validUntil.isNotEmpty
                ? '${detail.validFrom} ~ ${detail.validUntil}'
                : '';
            return SingleChildScrollView(
              padding: context.listInsets.page(
                top: context.contentTopPadding,
                bottom: 20 + context.bottomInset,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 12,
                children: [
                  generateGroup([
                    FeatureDetailRow(
                      label: l10n.announcementTabList,
                      value: featureValueOrDash(l10n, detail.title),
                    ),
                    FeatureDetailRow(
                      label: l10n.announcementFieldCategory,
                      value: featureValueOrDash(l10n, detail.category),
                    ),
                    FeatureDetailRow(
                      label: l10n.announcementFieldPublisher,
                      value: featureValueOrDash(l10n, detail.publisher),
                    ),
                    FeatureDetailRow(
                      label: l10n.announcementFieldPublishedAt,
                      value: featureValueOrDash(l10n, detail.publishedAt),
                    ),
                    if (validity.isNotEmpty)
                      FeatureDetailRow(
                        label: l10n.announcementFieldValidity,
                        value: validity,
                      ),
                    if (detail.attachmentName.isNotEmpty)
                      FeatureDetailRow(
                        label: l10n.announcementFieldAttachment,
                        value: detail.attachmentName,
                      ),
                  ]),
                  if (detail.bodyText.isNotEmpty)
                    Card(
                      radius: AppCorner.lg,
                      inert: true,
                      padding: figureCardPadding,
                      child: Text(
                        detail.bodyText,
                        style: AppTextStyle.body
                            .of(context)
                            .copyWith(color: colorScheme.onSurface),
                      ),
                    ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
