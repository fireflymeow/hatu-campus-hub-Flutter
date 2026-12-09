import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hatucampushub/data/app/app_providers.dart';
import 'package:hatucampushub/data/app/feature_query.dart';
import 'package:hatucampushub/data/cultivate/cultivate_controller.dart';
import 'package:hatucampushub/data/cultivate/cultivate_plan.dart';
import 'package:hatucampushub/data/cultivate/cultivate_provider.dart';
import 'package:hatucampushub/l10n/l10n.dart';
import 'package:hatucampushub/ui/icons/icons.dart';
import 'package:hatucampushub/ui/page/page_scaffold.dart';
import 'package:hatucampushub/views/features/feature_common.dart';
import 'package:prism_ui/prism_ui.dart';

enum _CultivateTab { courses, overview }

class CultivatePlanView extends ConsumerStatefulWidget {
  const CultivatePlanView({super.key});

  @override
  ConsumerState<CultivatePlanView> createState() => _CultivatePlanViewState();
}

class _CultivatePlanViewState extends ConsumerState<CultivatePlanView> {
  final _searchController = TextEditingController();
  var _tab = _CultivateTab.courses;
  var _keyword = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    listenSchoolAuthRecovery(ref, () {
      final FeatureQuery<Object?, Object?, Object?>? controller =
          switch (_tab) {
            _CultivateTab.courses =>
              ref.read(cultivateCoursesControllerProvider).value,
            _CultivateTab.overview =>
              ref.read(cultivateOverviewControllerProvider).value,
          };
      if (controller != null &&
          controller.issue == ReadIssue.authentication &&
          !controller.loading) {
        controller.refresh();
      }
    });

    final AsyncValue<FeatureQuery<Object?, Object?, Object?>?>
    activeAsync = switch (_tab) {
      _CultivateTab.courses => ref.watch(cultivateCoursesControllerProvider),
      _CultivateTab.overview => ref.watch(cultivateOverviewControllerProvider),
    };
    final requiresLogin = ref.watch(
      appStateProvider.select((s) => s.value?.requiresLogin ?? false),
    );
    if (activeAsync.hasError) {
      return PageScaffold(
        title: l10n.featureEntryCultivatePlan,
        body: Builder(
          builder: (context) => Padding(
            padding: EdgeInsets.only(
              top: context.contentTopPadding,
              bottom: context.bottomInset,
            ),
            child: NullStatus(
              label: l10n.featureRestoreFailed,
              illustration: const FeatureIllustration(
                AppGlyphs.profiles,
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
        title: l10n.featureEntryCultivatePlan,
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
          title: l10n.featureEntryCultivatePlan,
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
                          child: SegmentedControl<_CultivateTab>(
                            value: _tab,
                            segments: [
                              (_CultivateTab.courses, l10n.cultivateCoursesTab),
                              (
                                _CultivateTab.overview,
                                l10n.cultivateOverviewTab,
                              ),
                            ],
                            onChanged: (next) => setState(() => _tab = next),
                          ),
                        ),
                      ),
                      if (activeController is CultivateCoursesController)
                        ..._buildCoursesSlivers(
                          context,
                          controller: activeController,
                          requiresLogin: requiresLogin,
                        )
                      else if (activeController is CultivateOverviewController)
                        ..._buildOverviewSlivers(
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

  List<Widget> _buildCoursesSlivers(
    BuildContext context, {
    required CultivateCoursesController controller,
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
                glyph: AppGlyphs.profiles,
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

    final all = items ?? const <CultivateCourseItem>[];
    final filtered = [
      for (final item in all)
        if (item.matchesQuery(_keyword)) item,
    ];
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
      if (all.isNotEmpty)
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 8,
              children: [
                SearchField(
                  controller: _searchController,
                  hintText: l10n.featureSearchCourseHint,
                  onChanged: (value) => setState(() => _keyword = value),
                ),
                Text(
                  l10n.executionCourseCountTemplate(
                    filtered.length,
                    all.length,
                  ),
                  style: AppTextStyle.footnote
                      .of(context)
                      .toTabular
                      .copyWith(color: context.colorScheme.onSurfaceVariant),
                ),
              ],
            ),
          ),
        ),
      if (all.isEmpty)
        SliverFillRemaining(
          hasScrollBody: false,
          child: Center(
            child: IntrinsicHeight(
              child: NullStatus(
                label: l10n.cultivateCoursesEmpty,
                illustration: const FeatureIllustration(AppGlyphs.profiles),
              ),
            ),
          ),
        )
      else if (filtered.isEmpty)
        SliverFillRemaining(
          hasScrollBody: false,
          child: Center(
            child: IntrinsicHeight(
              child: NullStatus(
                label: l10n.executionSearchEmpty,
                illustration: const FeatureIllustration(AppGlyphs.search),
              ),
            ),
          ),
        )
      else
        SliverList.separated(
          itemCount: filtered.length,
          separatorBuilder: (_, _) => const SizedBox(height: 10),
          itemBuilder: (context, index) {
            final item = filtered[index];
            return FeatureInfoCard(
              key: ValueKey('cultivate:$index:${item.courseCode}'),
              title: item.courseName,
              badge: item.credit.isEmpty
                  ? null
                  : l10n.gradesCreditTemplate(item.credit),
              fields: [
                (l10n.featureFieldCourseCode, item.courseCode),
                (l10n.featureFieldAttribute, item.courseAttribute),
                (l10n.cultivateFieldTotalHours, item.totalHours),
                (l10n.cultivateFieldOpenSemester, item.openSemester),
                (l10n.executionFieldEvaluation, item.evaluationMode),
                (l10n.executionFieldDepartment, item.courseUnits),
              ],
              onPressed: () => unawaited(
                showSheet<void>(
                  context: context,
                  builder: (_) => _CultivateCourseDetailSheet(item: item),
                ),
              ),
            );
          },
        ),
    ];
  }

  List<Widget> _buildOverviewSlivers(
    BuildContext context, {
    required CultivateOverviewController controller,
    required bool requiresLogin,
  }) {
    final l10n = context.l10n;
    final overview = controller.result;
    final busy = controller.loading;
    final errorText = controller.errorMessage(l10n);
    final authFailure =
        controller.issue == ReadIssue.authentication || requiresLogin;
    if (overview == null && busy) {
      return const [
        SliverFillRemaining(
          hasScrollBody: false,
          child: Center(child: ActivityIndicator()),
        ),
      ];
    }
    if (overview == null && (errorText != null || authFailure)) {
      return [
        SliverFillRemaining(
          hasScrollBody: false,
          child: Center(
            child: IntrinsicHeight(
              child: FeatureErrorStatus(
                glyph: AppGlyphs.profiles,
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
    final hasTarget = overview != null && overview.targetText.isNotEmpty;
    final hasExplain = overview != null && overview.explainText.isNotEmpty;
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
      if (!hasTarget && !hasExplain)
        SliverFillRemaining(
          hasScrollBody: false,
          child: Center(
            child: IntrinsicHeight(
              child: NullStatus(
                label: l10n.cultivateOverviewEmpty,
                illustration: const FeatureIllustration(AppGlyphs.profiles),
              ),
            ),
          ),
        )
      else
        SliverToBoxAdapter(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 12,
            children: [
              if (hasTarget)
                _TextSectionCard(
                  title: l10n.cultivateTargetTitle,
                  body: overview.targetText,
                ),
              if (hasExplain)
                _TextSectionCard(
                  title: l10n.cultivateExplainTitle,
                  body: overview.explainText,
                ),
            ],
          ),
        ),
    ];
  }
}

class _TextSectionCard extends StatelessWidget {
  const _TextSectionCard({required this.title, required this.body});

  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    return Card(
      radius: AppCorner.lg,
      inert: true,
      padding: figureCardPadding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 8,
        children: [
          Text(
            title,
            style: AppTextStyle.headline
                .of(context)
                .copyWith(color: colorScheme.onSurface),
          ),
          Text(
            body,
            style: AppTextStyle.body
                .of(context)
                .copyWith(color: colorScheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}

class _CultivateCourseDetailSheet extends StatelessWidget {
  const _CultivateCourseDetailSheet({required this.item});

  final CultivateCourseItem item;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return PageScaffold(
      title: l10n.cultivateCourseDetailTitle,
      body: Builder(
        builder: (context) => SingleChildScrollView(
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
                  label: l10n.gradesFieldCourseName,
                  value: featureValueOrDash(l10n, item.courseName),
                ),
                FeatureDetailRow(
                  label: l10n.featureFieldCourseCode,
                  value: featureValueOrDash(l10n, item.courseCode),
                ),
                FeatureDetailRow(
                  label: l10n.featureFieldAttribute,
                  value: featureValueOrDash(l10n, item.courseAttribute),
                ),
                FeatureDetailRow(
                  label: l10n.featureFieldCredit,
                  value: featureValueOrDash(l10n, item.credit),
                ),
                FeatureDetailRow(
                  label: l10n.cultivateFieldTotalHours,
                  value: featureValueOrDash(l10n, item.totalHours),
                ),
                FeatureDetailRow(
                  label: l10n.cultivateFieldOpenSemester,
                  value: featureValueOrDash(l10n, item.openSemester),
                ),
                FeatureDetailRow(
                  label: l10n.executionFieldEvaluation,
                  value: featureValueOrDash(l10n, item.evaluationMode),
                ),
                FeatureDetailRow(
                  label: l10n.executionFieldExamination,
                  value: featureValueOrDash(l10n, item.whetherTest),
                ),
                FeatureDetailRow(
                  label: l10n.executionFieldDepartment,
                  value: featureValueOrDash(l10n, item.courseUnits),
                ),
              ]),
              if (item.hourBreakdown.isNotEmpty) ...[
                Text(
                  l10n.cultivateHoursBreakdownTitle,
                  style: AppTextStyle.subheadline
                      .of(context, emphasized: true)
                      .copyWith(color: context.colorScheme.onSurfaceVariant),
                ),
                generateGroup([
                  for (final entry in item.hourBreakdown)
                    FeatureDetailRow(
                      label: featureValueOrDash(l10n, entry.name),
                      value: featureValueOrDash(l10n, entry.classHour),
                    ),
                ]),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
