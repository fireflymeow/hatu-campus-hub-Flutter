import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hatucampushub/data/academic_progress/academic_progress.dart';
import 'package:hatucampushub/data/academic_progress/academic_progress_controller.dart';
import 'package:hatucampushub/data/academic_progress/academic_progress_provider.dart';
import 'package:hatucampushub/data/app/app_providers.dart';
import 'package:hatucampushub/data/app/feature_query.dart';
import 'package:hatucampushub/l10n/l10n.dart';
import 'package:hatucampushub/ui/icons/icons.dart';
import 'package:hatucampushub/ui/page/page_scaffold.dart';
import 'package:hatucampushub/views/features/feature_common.dart';
import 'package:prism_ui/prism_ui.dart';

class AcademicProgressView extends ConsumerStatefulWidget {
  const AcademicProgressView({super.key});

  @override
  ConsumerState<AcademicProgressView> createState() =>
      _AcademicProgressViewState();
}

class _AcademicProgressViewState extends ConsumerState<AcademicProgressView> {
  final _searchController = TextEditingController();
  var _selectedCategory = '';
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
      final controller = ref.read(academicProgressControllerProvider).value;
      if (controller != null &&
          controller.issue == ReadIssue.authentication &&
          !controller.loading) {
        controller.refresh();
      }
    });

    final overviewAsync = ref.watch(academicProgressControllerProvider);
    final requiresLogin = ref.watch(
      appStateProvider.select((s) => s.value?.requiresLogin ?? false),
    );
    if (overviewAsync.hasError) {
      return PageScaffold(
        title: l10n.featureEntryAcademicProgress,
        body: Builder(
          builder: (context) => Padding(
            padding: EdgeInsets.only(
              top: context.contentTopPadding,
              bottom: context.bottomInset,
            ),
            child: NullStatus(
              label: l10n.featureRestoreFailed,
              illustration: const FeatureIllustration(
                AppGlyphs.target,
                isError: true,
              ),
            ),
          ),
        ),
      );
    }

    final controller = overviewAsync.value;
    if (overviewAsync.isLoading || controller == null) {
      return PageScaffold(
        title: l10n.featureEntryAcademicProgress,
        isLoading: true,
        body: const Center(child: ActivityIndicator()),
      );
    }

    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final busy = controller.loading;
        final sourceTime = controller.timestamp > 0
            ? formatFeatureSourceTime(
                l10n,
                timestamp: controller.timestamp,
                fromCache: controller.fromCache,
              )
            : null;
        return PageScaffold(
          title: l10n.featureEntryAcademicProgress,
          subtitle: sourceTime,
          isLoading: busy,
          iconActions: [
            IconButtonData(
              glyph: AppGlyphs.refresh,
              tooltip: busy ? l10n.coreSyncRunning : l10n.featureRefreshAction,
              isLoading: busy,
              onPressed: controller.refresh,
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
                    slivers: _buildOverviewSlivers(
                      context,
                      controller: controller,
                      requiresLogin: requiresLogin,
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  List<Widget> _buildOverviewSlivers(
    BuildContext context, {
    required AcademicProgressController controller,
    required bool requiresLogin,
  }) {
    final l10n = context.l10n;
    final colorScheme = context.colorScheme;
    final report = controller.result;
    final busy = controller.loading;
    final errorText = controller.errorMessage(l10n);
    final authFailure =
        controller.issue == ReadIssue.authentication || requiresLogin;
    if (report == null && busy) {
      return const [
        SliverFillRemaining(
          hasScrollBody: false,
          child: Center(child: ActivityIndicator()),
        ),
      ];
    }
    if (report == null && (errorText != null || authFailure)) {
      return [
        SliverFillRemaining(
          hasScrollBody: false,
          child: Center(
            child: IntrinsicHeight(
              child: FeatureErrorStatus(
                glyph: AppGlyphs.target,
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
    if (report == null) {
      return [
        SliverFillRemaining(
          hasScrollBody: false,
          child: Center(
            child: IntrinsicHeight(
              child: NullStatus(
                label: l10n.academicProgressEmpty,
                illustration: const FeatureIllustration(AppGlyphs.target),
              ),
            ),
          ),
        ),
      ];
    }

    final validCategory =
        _selectedCategory.isEmpty ||
            report.categories.any((c) => c.name == _selectedCategory)
        ? _selectedCategory
        : '';
    final filtered = [
      for (final course in report.courses)
        if (course.matchesCategory(validCategory) &&
            course.matchesQuery(_keyword))
          course,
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
      SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: FeatureInfoCard(
            title: report.studentName.isEmpty
                ? l10n.academicProgressOverviewTab
                : report.studentName,
            fields: [
              if (report.studentId.isNotEmpty)
                (l10n.studentRollFieldId, report.studentId),
              if (report.className.isNotEmpty)
                (l10n.studentRollFieldClass, report.className),
              (l10n.academicProgressEarnedCredits, report.totalEarnedCredits),
              (
                l10n.academicProgressInProgressCredits,
                report.totalInProgressCredits,
              ),
            ],
          ),
        ),
      ),
      if (report.categories.isNotEmpty)
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                Chip(
                  label: l10n.academicProgressAllCategories,
                  selected: validCategory.isEmpty,
                  onPressed: () => setState(() => _selectedCategory = ''),
                ),
                for (final category in report.categories)
                  Chip(
                    label: category.name,
                    selected: validCategory == category.name,
                    onPressed: () =>
                        setState(() => _selectedCategory = category.name),
                  ),
              ],
            ),
          ),
        ),
      if (report.courses.isNotEmpty)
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
                    report.courses.length,
                  ),
                  style: AppTextStyle.footnote
                      .of(context)
                      .toTabular
                      .copyWith(color: colorScheme.onSurfaceVariant),
                ),
              ],
            ),
          ),
        ),
      if (report.courses.isEmpty)
        SliverFillRemaining(
          hasScrollBody: false,
          child: Center(
            child: IntrinsicHeight(
              child: NullStatus(
                label: l10n.academicProgressEmpty,
                illustration: const FeatureIllustration(AppGlyphs.target),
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
            final badgeColor = switch (item.scoreTone) {
              AcademicScoreTone.failed => colorScheme.error,
              AcademicScoreTone.passed => colorScheme.success,
              AcademicScoreTone.pending => colorScheme.primary,
              AcademicScoreTone.normal => colorScheme.onSurface,
            };
            return FeatureInfoCard(
              key: ValueKey('prog:$index:${item.courseCode}'),
              title: item.courseName,
              badge: item.scoreDisplay,
              badgeColor: badgeColor,
              fields: [
                (l10n.featureFieldCourseCode, item.courseCode),
                (l10n.featureFieldCredit, item.credit),
                (l10n.featureFieldAttribute, item.categoryName),
                if (item.natureName.isNotEmpty)
                  (l10n.gradesFieldNature, item.natureName),
              ],
            );
          },
        ),
    ];
  }
}
