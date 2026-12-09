import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hatucampushub/data/app/app_providers.dart';
import 'package:hatucampushub/data/app/feature_query.dart';
import 'package:hatucampushub/data/level_exam/level_exam.dart';
import 'package:hatucampushub/data/level_exam/level_exam_controller.dart';
import 'package:hatucampushub/data/level_exam/level_exam_provider.dart';
import 'package:hatucampushub/l10n/l10n.dart';
import 'package:hatucampushub/ui/icons/icons.dart';
import 'package:hatucampushub/ui/page/page_scaffold.dart';
import 'package:hatucampushub/views/features/feature_common.dart';
import 'package:prism_ui/prism_ui.dart';

enum _LevelExamTab { scores, applications }

class LevelExamView extends ConsumerStatefulWidget {
  const LevelExamView({super.key});

  @override
  ConsumerState<LevelExamView> createState() => _LevelExamViewState();
}

class _LevelExamViewState extends ConsumerState<LevelExamView> {
  var _tab = _LevelExamTab.scores;
  var _query = '';

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    listenSchoolAuthRecovery(ref, () {
      final FeatureQuery<Object?, Object?, Object?>? controller =
          switch (_tab) {
            _LevelExamTab.scores =>
              ref.read(levelExamScoresControllerProvider).value,
            _LevelExamTab.applications =>
              ref.read(levelExamApplicationsControllerProvider).value,
          };
      if (controller != null &&
          controller.issue == ReadIssue.authentication &&
          !controller.loading) {
        controller.refresh();
      }
    });

    final AsyncValue<FeatureQuery<Object?, Object?, Object?>?> activeAsync =
        switch (_tab) {
          _LevelExamTab.scores => ref.watch(levelExamScoresControllerProvider),
          _LevelExamTab.applications => ref.watch(
            levelExamApplicationsControllerProvider,
          ),
        };
    final requiresLogin = ref.watch(
      appStateProvider.select((s) => s.value?.requiresLogin ?? false),
    );
    if (activeAsync.hasError) {
      return PageScaffold(
        title: l10n.featureEntryLevelExam,
        body: Builder(
          builder: (context) => Padding(
            padding: EdgeInsets.only(
              top: context.contentTopPadding,
              bottom: context.bottomInset,
            ),
            child: NullStatus(
              label: l10n.featureRestoreFailed,
              illustration: const FeatureIllustration(
                HatuGlyphs.graduationCap,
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
        title: l10n.featureEntryLevelExam,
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
          title: l10n.featureEntryLevelExam,
          subtitle: sourceTime,
          isLoading: busy,
          searchState: _tab == _LevelExamTab.scores
              ? AppBarSearchState(
                  hintText: l10n.levelExamSearchHint,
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
                          child: SegmentedControl<_LevelExamTab>(
                            value: _tab,
                            segments: [
                              (_LevelExamTab.scores, l10n.levelExamScoresTab),
                              (
                                _LevelExamTab.applications,
                                l10n.levelExamAppsTab,
                              ),
                            ],
                            onChanged: (next) => setState(() => _tab = next),
                          ),
                        ),
                      ),
                      if (activeController is LevelExamScoresController)
                        ..._buildScoresSlivers(
                          context,
                          controller: activeController,
                          requiresLogin: requiresLogin,
                        )
                      else if (activeController
                          is LevelExamApplicationsController)
                        ..._buildApplicationsSlivers(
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

  List<Widget> _buildScoresSlivers(
    BuildContext context, {
    required LevelExamScoresController controller,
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
                glyph: HatuGlyphs.graduationCap,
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
    final all = items ?? const <LevelExamScore>[];
    final matches = searchLevelExamScores(all, _query);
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
                label: l10n.levelExamScoresEmpty,
                illustration: const FeatureIllustration(
                  HatuGlyphs.graduationCap,
                ),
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
            final title = item.gradeName.isEmpty
                ? item.courseName
                : '${item.courseName} (${item.gradeName})';
            return FeatureInfoCard(
              key: ValueKey('levelScore:$index:$title'),
              title: title,
              badge: item.overallResult,
              fields: [
                (l10n.levelExamFieldDate, item.date),
                if (item.writtenScore.isNotEmpty)
                  (l10n.levelExamFieldWritten, item.writtenScore),
                if (item.practiceScore.isNotEmpty)
                  (l10n.levelExamFieldPractice, item.practiceScore),
              ],
              onPressed: () => unawaited(_showScoreDetail(context, item)),
            );
          },
        ),
    ];
  }

  List<Widget> _buildApplicationsSlivers(
    BuildContext context, {
    required LevelExamApplicationsController controller,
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
                glyph: HatuGlyphs.graduationCap,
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
    final all = items ?? const <LevelExamApplication>[];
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
                label: l10n.levelExamAppsEmpty,
                illustration: const FeatureIllustration(
                  HatuGlyphs.graduationCap,
                ),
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
            final title = item.examinationGrade.isEmpty
                ? item.examinationType
                : '${item.examinationType} (${item.examinationGrade})';
            return FeatureInfoCard(
              key: ValueKey('levelApp:$index:$title'),
              title: title,
              badge: item.status,
              badgeColor: isLevelExamApplicationApproved(item)
                  ? colorScheme.success
                  : colorScheme.warning,
              fields: [
                (l10n.levelExamFieldDeadline, item.deadline),
                (l10n.levelExamFieldDate, item.examTime),
              ],
            );
          },
        ),
    ];
  }

  Future<void> _showScoreDetail(BuildContext context, LevelExamScore item) {
    final l10n = context.l10n;
    final title = item.gradeName.isEmpty
        ? item.courseName
        : '${item.courseName} (${item.gradeName})';
    return showSheet<void>(
      context: context,
      builder: (_) => PageScaffold(
        title: l10n.levelExamDetailTitle,
        body: Builder(
          builder: (context) => SingleChildScrollView(
            padding: context.listInsets.page(
              top: context.contentTopPadding,
              bottom: 20 + context.bottomInset,
            ),
            child: generateGroup([
              FeatureDetailRow(
                label: l10n.gradesFieldCourseName,
                value: featureValueOrDash(l10n, title),
              ),
              FeatureDetailRow(
                label: l10n.levelExamFieldOverall,
                value: featureValueOrDash(l10n, item.overallResult),
              ),
              FeatureDetailRow(
                label: l10n.levelExamFieldWritten,
                value: featureValueOrDash(l10n, item.writtenScore),
              ),
              FeatureDetailRow(
                label: l10n.levelExamFieldPractice,
                value: featureValueOrDash(l10n, item.practiceScore),
              ),
              FeatureDetailRow(
                label: l10n.levelExamFieldDate,
                value: featureValueOrDash(l10n, item.date),
              ),
              FeatureDetailRow(
                label: l10n.levelExamFieldTicket,
                value: featureValueOrDash(l10n, item.ticketNumber),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}
