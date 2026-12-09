import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hatucampushub/data/app/app_providers.dart';
import 'package:hatucampushub/data/app/feature_query.dart';
import 'package:hatucampushub/data/exam/exam_controller.dart';
import 'package:hatucampushub/data/exam/exam_provider.dart';
import 'package:hatucampushub/data/exam/exam_schedule.dart';
import 'package:hatucampushub/l10n/l10n.dart';
import 'package:hatucampushub/ui/icons/icons.dart';
import 'package:hatucampushub/ui/page/page_scaffold.dart';
import 'package:hatucampushub/views/features/feature_common.dart';
import 'package:prism_ui/prism_ui.dart';

class ExamScheduleView extends ConsumerStatefulWidget {
  const ExamScheduleView({super.key});

  @override
  ConsumerState<ExamScheduleView> createState() => _ExamScheduleViewState();
}

class _ExamScheduleViewState extends ConsumerState<ExamScheduleView> {
  var _query = '';

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    listenSchoolAuthRecovery(ref, () {
      final controller = ref.read(examControllerProvider).value;
      if (controller != null &&
          controller.issue == ReadIssue.authentication &&
          !controller.loading) {
        controller.refresh();
      }
    });

    final controllerAsync = ref.watch(examControllerProvider);
    final requiresLogin = ref.watch(
      appStateProvider.select((s) => s.value?.requiresLogin ?? false),
    );
    if (controllerAsync.hasError) {
      return PageScaffold(
        title: l10n.featureEntryExam,
        body: Builder(
          builder: (context) => Padding(
            padding: EdgeInsets.only(
              top: context.contentTopPadding,
              bottom: context.bottomInset,
            ),
            child: NullStatus(
              label: l10n.featureRestoreFailed,
              illustration: const FeatureIllustration(
                HatuGlyphs.calendarDays,
                isError: true,
              ),
            ),
          ),
        ),
      );
    }

    final controller = controllerAsync.value;
    if (controllerAsync.isLoading || controller == null) {
      return PageScaffold(
        title: l10n.featureEntryExam,
        isLoading: true,
        body: const Center(child: ActivityIndicator()),
      );
    }

    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final items = controller.result;
        final busy = controller.loading;
        final errorText = controller.errorMessage(l10n);
        final authFailure =
            controller.issue == ReadIssue.authentication || requiresLogin;
        final sourceTime = controller.timestamp > 0
            ? formatFeatureSourceTime(
                l10n,
                timestamp: controller.timestamp,
                fromCache: controller.fromCache,
              )
            : null;
        return PageScaffold(
          key: ValueKey(controller),
          title: l10n.featureEntryExam,
          subtitle: sourceTime,
          isLoading: busy,
          searchState: AppBarSearchState(
            hintText: l10n.examScheduleSearchHint,
            onSearch: (value) => setState(() => _query = value),
          ),
          iconActions: [
            IconButtonData(
              glyph: AppGlyphs.refresh,
              tooltip: busy ? l10n.coreSyncRunning : l10n.featureRefreshAction,
              isLoading: busy,
              onPressed: controller.refresh,
            ),
          ],
          body: Builder(
            builder: (context) => _buildBody(
              context,
              controller: controller,
              items: items,
              busy: busy,
              errorText: errorText,
              authFailure: authFailure,
            ),
          ),
        );
      },
    );
  }

  Widget _buildBody(
    BuildContext context, {
    required ExamController controller,
    required List<ExamArrangement>? items,
    required bool busy,
    required String? errorText,
    required bool authFailure,
  }) {
    final l10n = context.l10n;
    final colorScheme = context.colorScheme;
    if (items == null && busy) {
      return const Center(child: ActivityIndicator());
    }
    if (items == null && (errorText != null || authFailure)) {
      return Padding(
        padding: EdgeInsets.only(
          top: context.contentTopPadding,
          bottom: context.bottomInset,
        ),
        child: FeatureErrorStatus(
          glyph: HatuGlyphs.calendarDays,
          label: errorText ?? l10n.schoolErrorSessionExpired,
          authFailure: authFailure,
          onRetry: controller.refresh,
          onRelogin: () => openSchoolWebLogin(ref),
        ),
      );
    }

    final all = items ?? const <ExamArrangement>[];
    final matches = searchExamArrangements(all, _query);
    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: context.listInsets.page(
            top: context.contentTopPadding,
            bottom: 20 + context.bottomInset,
          ),
          sliver: SliverMainAxisGroup(
            slivers: [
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
                        label: l10n.examScheduleEmpty,
                        illustration: const FeatureIllustration(
                          HatuGlyphs.calendarDays,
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
              else ...[
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
                    child: Text(
                      l10n.featureCountTemplate(matches.length),
                      style: AppTextStyle.footnote
                          .of(context)
                          .toTabular
                          .copyWith(color: colorScheme.onSurfaceVariant),
                    ),
                  ),
                ),
                SliverList.separated(
                  itemCount: matches.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (_, index) {
                    final exam = matches[index];
                    return FeatureInfoCard(
                      key: ValueKey('exam:$index:${exam.courseName}'),
                      title: exam.courseName.isEmpty
                          ? l10n.featureCourseUnnamed
                          : exam.courseName,
                      fields: [
                        (l10n.examFieldTime, exam.time),
                        (l10n.examFieldPlace, exam.place),
                        if (exam.teacher.isNotEmpty)
                          (l10n.examFieldTeacher, exam.teacher),
                      ],
                    );
                  },
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
