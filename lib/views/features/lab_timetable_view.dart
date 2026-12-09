import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hatucampushub/data/app/app_providers.dart';
import 'package:hatucampushub/data/app/feature_query.dart';
import 'package:hatucampushub/data/lab_timetable/lab_timetable_provider.dart';
import 'package:hatucampushub/l10n/l10n.dart';
import 'package:hatucampushub/ui/icons/icons.dart';
import 'package:hatucampushub/ui/page/page_scaffold.dart';
import 'package:hatucampushub/views/features/feature_common.dart';
import 'package:prism_ui/prism_ui.dart';

String _weekdayText(AppLocalizations l10n, int weekday) => switch (weekday) {
  1 => l10n.featureWeekdayMon,
  2 => l10n.featureWeekdayTue,
  3 => l10n.featureWeekdayWed,
  4 => l10n.featureWeekdayThu,
  5 => l10n.featureWeekdayFri,
  6 => l10n.featureWeekdaySat,
  _ => l10n.featureWeekdaySun,
};

class LabTimetableView extends ConsumerWidget {
  const LabTimetableView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    listenSchoolAuthRecovery(ref, () {
      final controller = ref.read(labTimetableControllerProvider).value;
      if (controller != null &&
          controller.issue == ReadIssue.authentication &&
          !controller.loading) {
        controller.refresh();
      }
    });

    final controllerAsync = ref.watch(labTimetableControllerProvider);
    final requiresLogin = ref.watch(
      appStateProvider.select((s) => s.value?.requiresLogin ?? false),
    );
    if (controllerAsync.hasError) {
      return PageScaffold(
        title: l10n.featureEntryLabTimetable,
        body: Builder(
          builder: (context) => Padding(
            padding: EdgeInsets.only(
              top: context.contentTopPadding,
              bottom: context.bottomInset,
            ),
            child: NullStatus(
              label: l10n.featureRestoreFailed,
              illustration: const FeatureIllustration(
                AppGlyphs.tools,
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
        title: l10n.featureEntryLabTimetable,
        isLoading: true,
        body: const Center(child: ActivityIndicator()),
      );
    }

    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final busy = controller.loading;
        final weekData = controller.result;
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
        if (controller.query.semester.isNotEmpty &&
            !semesterOptions.containsKey(controller.query.semester)) {
          semesterOptions[controller.query.semester] =
              controller.query.semester;
        }
        final weekOptions = <String, String>{
          '': l10n.featureWeekDefault,
          for (final item in controller.weeks)
            item.week: l10n.featureWeekOptionTemplate(item.week),
        };
        if (controller.query.week.isNotEmpty &&
            !weekOptions.containsKey(controller.query.week)) {
          weekOptions[controller.query.week] = l10n.featureWeekOptionTemplate(
            controller.query.week,
          );
        }
        final timeModeOptions = <String, String>{
          '': l10n.featureTimeModeDefault,
          for (final mode in controller.timeModes) mode.id: mode.name,
        };
        if (controller.query.timeModeId.isNotEmpty &&
            !timeModeOptions.containsKey(controller.query.timeModeId)) {
          timeModeOptions[controller.query.timeModeId] =
              controller.query.timeModeId;
        }

        return PageScaffold(
          title: l10n.featureEntryLabTimetable,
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
                              value: controller.query.semester,
                              options: semesterOptions,
                              onSelect: controller.selectSemester,
                            ),
                            FeatureChoiceRow<String>(
                              title: l10n.featureWeekFilter,
                              value: controller.query.week,
                              options: weekOptions,
                              onSelect: controller.selectWeek,
                            ),
                            if (controller.timeModes.isNotEmpty)
                              FeatureChoiceRow<String>(
                                title: l10n.featureTimeModeFilter,
                                value: controller.query.timeModeId,
                                options: timeModeOptions,
                                onSelect: controller.selectTimeMode,
                              ),
                          ]),
                        ),
                      ),
                      if (weekData != null &&
                          (errorText != null || authFailure))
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
                      if (weekData == null && busy)
                        const SliverFillRemaining(
                          hasScrollBody: false,
                          child: Center(child: ActivityIndicator()),
                        )
                      else if (weekData == null &&
                          (errorText != null || authFailure))
                        SliverFillRemaining(
                          hasScrollBody: false,
                          child: Center(
                            child: IntrinsicHeight(
                              child: FeatureErrorStatus(
                                glyph: AppGlyphs.tools,
                                label:
                                    errorText ?? l10n.schoolErrorSessionExpired,
                                authFailure: authFailure,
                                onRetry: controller.refresh,
                                onRelogin: () => openSchoolWebLogin(ref),
                              ),
                            ),
                          ),
                        )
                      else if (weekData == null || weekData.courses.isEmpty)
                        SliverFillRemaining(
                          hasScrollBody: false,
                          child: Center(
                            child: IntrinsicHeight(
                              child: NullStatus(
                                label: l10n.labTimetableEmpty,
                                illustration: const FeatureIllustration(
                                  AppGlyphs.tools,
                                ),
                              ),
                            ),
                          ),
                        )
                      else ...[
                        if (weekData.remark.isNotEmpty)
                          SliverToBoxAdapter(
                            child: Padding(
                              padding: const EdgeInsets.only(bottom: 12),
                              child: FeatureInfoCard(
                                title: weekData.week.isEmpty
                                    ? l10n.labTimetableRemarkTitle
                                    : l10n.featureWeekOptionTemplate(
                                        weekData.week,
                                      ),
                                fields: [
                                  (
                                    l10n.labTimetableRemarkTitle,
                                    weekData.remark,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        SliverList.separated(
                          itemCount: weekData.courses.length,
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: 10),
                          itemBuilder: (context, index) {
                            final item = weekData.courses[index];
                            return FeatureInfoCard(
                              key: ValueKey(
                                'lab:$index:${item.classTime}:${item.courseName}',
                              ),
                              title: item.courseName,
                              badge: _weekdayText(l10n, item.weekday),
                              fields: [
                                if (item.periods.isNotEmpty)
                                  (l10n.featureFieldPeriods, item.periods),
                                if (item.location.isNotEmpty)
                                  (l10n.timetableDetailLocation, item.location),
                                if (item.teacherName.isNotEmpty)
                                  (
                                    l10n.timetableDetailTeacher,
                                    item.teacherName,
                                  ),
                                if (item.classGroup.isNotEmpty)
                                  (
                                    l10n.featureFieldClassGroup,
                                    item.classGroup,
                                  ),
                              ],
                            );
                          },
                        ),
                      ],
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
