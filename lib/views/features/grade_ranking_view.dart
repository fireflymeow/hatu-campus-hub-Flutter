import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hatucampushub/data/app/app_providers.dart';
import 'package:hatucampushub/data/app/feature_query.dart';
import 'package:hatucampushub/data/grade_ranking/grade_ranking.dart';
import 'package:hatucampushub/data/grade_ranking/grade_ranking_controller.dart';
import 'package:hatucampushub/data/grade_ranking/grade_ranking_provider.dart';
import 'package:hatucampushub/l10n/l10n.dart';
import 'package:hatucampushub/ui/icons/icons.dart';
import 'package:hatucampushub/ui/page/page_scaffold.dart';
import 'package:hatucampushub/views/features/feature_common.dart';
import 'package:prism_ui/prism_ui.dart';

enum _RankingTab { details, points }

class GradeRankingView extends ConsumerStatefulWidget {
  const GradeRankingView({super.key});

  @override
  ConsumerState<GradeRankingView> createState() => _GradeRankingViewState();
}

class _GradeRankingViewState extends ConsumerState<GradeRankingView> {
  var _tab = _RankingTab.details;
  var _query = '';

  Map<String, String> _semesterOptions(
    AppLocalizations l10n,
    GradeRankingController controller,
  ) {
    final options = <String, String>{'': l10n.gradesAllSemesters};
    for (final term in controller.semesters) {
      options[term.id] = term.name.trim().isEmpty ? term.id : term.name;
    }
    final selected = controller.query;
    if (selected.isNotEmpty && !options.containsKey(selected)) {
      options[selected] = selected;
    }
    return options;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    listenSchoolAuthRecovery(ref, () {
      final FeatureQuery<Object?, Object?, Object?>? controller =
          switch (_tab) {
            _RankingTab.details =>
              ref.read(gradeRankingControllerProvider).value,
            _RankingTab.points =>
              ref.read(additionalPointsControllerProvider).value,
          };
      if (controller != null &&
          controller.issue == ReadIssue.authentication &&
          !controller.loading) {
        controller.refresh();
      }
    });

    final AsyncValue<FeatureQuery<Object?, Object?, Object?>?> activeAsync =
        switch (_tab) {
          _RankingTab.details => ref.watch(gradeRankingControllerProvider),
          _RankingTab.points => ref.watch(additionalPointsControllerProvider),
        };
    final requiresLogin = ref.watch(
      appStateProvider.select((s) => s.value?.requiresLogin ?? false),
    );
    if (activeAsync.hasError) {
      return PageScaffold(
        title: l10n.featureEntryGradeRanking,
        body: Builder(
          builder: (context) => Padding(
            padding: EdgeInsets.only(
              top: context.contentTopPadding,
              bottom: context.bottomInset,
            ),
            child: NullStatus(
              label: l10n.featureRestoreFailed,
              illustration: const FeatureIllustration(
                HatuGlyphs.chartColumn,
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
        title: l10n.featureEntryGradeRanking,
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
          title: l10n.featureEntryGradeRanking,
          subtitle: sourceTime,
          isLoading: busy,
          searchState: _tab == _RankingTab.details
              ? AppBarSearchState(
                  hintText: l10n.gradeRankingSearchHint,
                  onSearch: (value) => setState(() => _query = value),
                )
              : null,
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
                          child: SegmentedControl<_RankingTab>(
                            value: _tab,
                            segments: [
                              (_RankingTab.details, l10n.gradeRankingDetailTab),
                              (_RankingTab.points, l10n.gradeRankingPointsTab),
                            ],
                            onChanged: (next) => setState(() => _tab = next),
                          ),
                        ),
                      ),
                      if (activeController is GradeRankingController)
                        ..._buildRankingSlivers(
                          context,
                          controller: activeController,
                          requiresLogin: requiresLogin,
                        )
                      else if (activeController is AdditionalPointsController)
                        ..._buildPointsSlivers(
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

  List<Widget> _buildRankingSlivers(
    BuildContext context, {
    required GradeRankingController controller,
    required bool requiresLogin,
  }) {
    final l10n = context.l10n;
    final colorScheme = context.colorScheme;
    final items = controller.result;
    final busy = controller.loading;
    final errorText = controller.errorMessage(l10n);
    final authFailure =
        controller.issue == ReadIssue.authentication || requiresLogin;
    final options = _semesterOptions(l10n, controller);
    final all = items ?? const <GradeRankingItem>[];
    final matches = searchGradeRankings(all, _query);

    return [
      SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: generateGroup([
            FeatureChoiceRow<String>(
              title: l10n.gradesFilterSemester,
              glyph: HatuGlyphs.calendar,
              value: controller.query,
              options: options,
              enabled: controller.semesters.isNotEmpty || !busy,
              onSelect: controller.select,
            ),
          ]),
        ),
      ),
      if (items != null && (errorText != null || authFailure))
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
      if (items == null && busy)
        const SliverFillRemaining(
          hasScrollBody: false,
          child: Center(child: ActivityIndicator()),
        )
      else if (items == null && (errorText != null || authFailure))
        SliverFillRemaining(
          hasScrollBody: false,
          child: Center(
            child: IntrinsicHeight(
              child: FeatureErrorStatus(
                glyph: HatuGlyphs.chartColumn,
                label: errorText ?? l10n.schoolErrorSessionExpired,
                authFailure: authFailure,
                onRetry: controller.refresh,
                onRelogin: () => openSchoolWebLogin(ref),
              ),
            ),
          ),
        )
      else if (all.isEmpty)
        SliverFillRemaining(
          hasScrollBody: false,
          child: Center(
            child: IntrinsicHeight(
              child: NullStatus(
                label: l10n.gradeRankingEmpty,
                illustration: const FeatureIllustration(HatuGlyphs.chartColumn),
              ),
            ),
          ),
        )
      else if (matches.isEmpty)
        SliverFillRemaining(
          hasScrollBody: false,
          child: Center(
            child: IntrinsicHeight(
              child: NullStatus(
                label: l10n.featureSearchEmpty,
                illustration: Illustration.search,
              ),
            ),
          ),
        )
      else
        SliverList.separated(
          itemCount: matches.length,
          separatorBuilder: (_, _) => const SizedBox(height: 10),
          itemBuilder: (context, index) {
            final item = matches[index];
            return FeatureInfoCard(
              key: ValueKey(
                'rank:$index:${item.courseCode}:${item.courseName}',
              ),
              title: item.courseName.isEmpty
                  ? l10n.featureCourseUnnamed
                  : item.courseName,
              badge: item.participates,
              badgeColor: isRankingParticipant(item)
                  ? colorScheme.success
                  : colorScheme.warning,
              fields: [
                (l10n.gradeRankingFieldFirstScore, item.firstScore),
                (l10n.featureFieldCredit, item.credit),
                (l10n.gradeRankingFieldEffectiveScore, item.effectiveScore),
              ],
              onPressed: () => unawaited(_showDetailSheet(context, item)),
            );
          },
        ),
    ];
  }

  List<Widget> _buildPointsSlivers(
    BuildContext context, {
    required AdditionalPointsController controller,
    required bool requiresLogin,
  }) {
    final l10n = context.l10n;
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
                glyph: HatuGlyphs.chartColumn,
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
    final all = items ?? const <AdditionalPointItem>[];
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
                label: l10n.gradeRankingPointsEmpty,
                illustration: const FeatureIllustration(HatuGlyphs.chartColumn),
              ),
            ),
          ),
        )
      else
        SliverList.separated(
          itemCount: all.length,
          separatorBuilder: (_, _) => const SizedBox(height: 10),
          itemBuilder: (_, index) {
            final item = all[index];
            return FeatureInfoCard(
              key: ValueKey('addPoint:$index:${item.semester}'),
              title: item.semester,
              badge: item.points,
              fields: [
                (l10n.gradeRankingFieldPoints, item.points),
                if (item.remark.isNotEmpty)
                  (l10n.gradeRankingFieldRemark, item.remark),
              ],
            );
          },
        ),
    ];
  }

  Future<void> _showDetailSheet(BuildContext context, GradeRankingItem item) {
    final l10n = context.l10n;
    return showSheet<void>(
      context: context,
      builder: (_) => PageScaffold(
        title: l10n.gradeRankingDetailTitle,
        body: Builder(
          builder: (context) => SingleChildScrollView(
            padding: context.listInsets.page(
              top: context.contentTopPadding,
              bottom: 20 + context.bottomInset,
            ),
            child: generateGroup([
              FeatureDetailRow(
                label: l10n.gradesFieldCourseName,
                value: featureValueOrDash(l10n, item.courseName),
              ),
              FeatureDetailRow(
                label: l10n.featureFieldCourseCode,
                value: featureValueOrDash(l10n, item.courseCode),
              ),
              FeatureDetailRow(
                label: l10n.featureFieldAttribute,
                value: featureValueOrDash(l10n, item.nature),
              ),
              FeatureDetailRow(
                label: l10n.featureFieldCredit,
                value: featureValueOrDash(l10n, item.credit),
              ),
              FeatureDetailRow(
                label: l10n.gradeRankingFieldFirstScore,
                value: featureValueOrDash(l10n, item.firstScore),
              ),
              FeatureDetailRow(
                label: l10n.gradeRankingFieldParticipates,
                value: featureValueOrDash(l10n, item.participates),
              ),
              FeatureDetailRow(
                label: l10n.gradeRankingFieldEffectiveScore,
                value: featureValueOrDash(l10n, item.effectiveScore),
              ),
              FeatureDetailRow(
                label: l10n.gradeRankingFieldExempt,
                value: featureValueOrDash(l10n, item.exempt),
              ),
              FeatureDetailRow(
                label: l10n.gradeRankingFieldGroup,
                value: featureValueOrDash(l10n, item.groupName),
              ),
              FeatureDetailRow(
                label: l10n.gradeRankingFieldRemark,
                value: featureValueOrDash(l10n, item.remark),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}
