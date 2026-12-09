import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hatucampushub/data/app/app_providers.dart';
import 'package:hatucampushub/data/app/feature_query.dart';
import 'package:hatucampushub/data/syllabus/syllabus.dart';
import 'package:hatucampushub/data/syllabus/syllabus_provider.dart';
import 'package:hatucampushub/l10n/l10n.dart';
import 'package:hatucampushub/ui/icons/icons.dart';
import 'package:hatucampushub/ui/page/page_scaffold.dart';
import 'package:hatucampushub/views/features/feature_common.dart';
import 'package:prism_ui/prism_ui.dart';

class SyllabusView extends ConsumerWidget {
  const SyllabusView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    listenSchoolAuthRecovery(ref, () {
      final controller = ref.read(syllabusControllerProvider).value;
      if (controller != null &&
          controller.issue == ReadIssue.authentication &&
          !controller.loading) {
        controller.refresh();
      }
    });

    final controllerAsync = ref.watch(syllabusControllerProvider);
    final requiresLogin = ref.watch(
      appStateProvider.select((s) => s.value?.requiresLogin ?? false),
    );
    if (controllerAsync.hasError) {
      return PageScaffold(
        title: l10n.featureEntrySyllabus,
        body: Builder(
          builder: (context) => Padding(
            padding: EdgeInsets.only(
              top: context.contentTopPadding,
              bottom: context.bottomInset,
            ),
            child: NullStatus(
              label: l10n.featureRestoreFailed,
              illustration: const FeatureIllustration(
                AppGlyphs.requests,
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
        title: l10n.featureEntrySyllabus,
        isLoading: true,
        body: const Center(child: ActivityIndicator()),
      );
    }

    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final busy = controller.loading;
        final items = controller.result;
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
        final semesterOptions = <String, String>{
          '': l10n.gradesAllSemesters,
          for (final item in controller.semesters) item.id: item.name,
        };
        if (controller.query.isNotEmpty &&
            !semesterOptions.containsKey(controller.query)) {
          semesterOptions[controller.query] = controller.query;
        }
        final all = items ?? const <SyllabusWeekItem>[];

        return PageScaffold(
          title: l10n.featureEntrySyllabus,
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
                    slivers: [
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: generateGroup([
                            FeatureChoiceRow<String>(
                              title: l10n.gradesFilterSemester,
                              value: controller.query,
                              options: semesterOptions,
                              onSelect: controller.select,
                            ),
                          ]),
                        ),
                      ),
                      if (controller.semesterError)
                        SliverToBoxAdapter(
                          child: Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: FeatureStatusCard(
                              message: l10n.featureSemesterLoadFailed,
                              loading: busy,
                              onRetry: controller.refresh,
                            ),
                          ),
                        ),
                      if (items != null && (errorText != null || authFailure))
                        SliverToBoxAdapter(
                          child: Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: FeatureStatusCard(
                              message:
                                  errorText ?? l10n.schoolErrorSessionExpired,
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
                      else if (items == null &&
                          (errorText != null || authFailure))
                        SliverFillRemaining(
                          hasScrollBody: false,
                          child: Center(
                            child: IntrinsicHeight(
                              child: FeatureErrorStatus(
                                glyph: AppGlyphs.requests,
                                label:
                                    errorText ?? l10n.schoolErrorSessionExpired,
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
                                label: l10n.syllabusEmpty,
                                illustration: const FeatureIllustration(
                                  AppGlyphs.requests,
                                ),
                              ),
                            ),
                          ),
                        )
                      else
                        SliverList.separated(
                          itemCount: all.length,
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: 10),
                          itemBuilder: (context, index) {
                            final item = all[index];
                            return FeatureInfoCard(
                              key: ValueKey('syl:${item.weekNumber}'),
                              title: l10n.syllabusWeekTitleTemplate(
                                item.weekNumber,
                              ),
                              fields: [
                                (l10n.featureEntrySyllabus, item.progressName),
                              ],
                            );
                          },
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
}
