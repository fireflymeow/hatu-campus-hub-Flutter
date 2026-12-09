import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hatucampushub/data/app/app_providers.dart';
import 'package:hatucampushub/data/app/feature_query.dart';
import 'package:hatucampushub/data/class_timetable/class_timetable_provider.dart';
import 'package:hatucampushub/l10n/l10n.dart';
import 'package:hatucampushub/ui/icons/icons.dart';
import 'package:hatucampushub/ui/page/page_scaffold.dart';
import 'package:hatucampushub/views/features/feature_common.dart';
import 'package:prism_ui/prism_ui.dart';

String _classWeekdayText(AppLocalizations l10n, int weekday) =>
    switch (weekday) {
      1 => l10n.featureWeekdayMon,
      2 => l10n.featureWeekdayTue,
      3 => l10n.featureWeekdayWed,
      4 => l10n.featureWeekdayThu,
      5 => l10n.featureWeekdayFri,
      6 => l10n.featureWeekdaySat,
      _ => l10n.featureWeekdaySun,
    };

class ClassTimetableView extends ConsumerWidget {
  const ClassTimetableView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    listenSchoolAuthRecovery(ref, () {
      final controller = ref.read(classTimetableControllerProvider).value;
      if (controller != null &&
          controller.issue == ReadIssue.authentication &&
          !controller.busy) {
        unawaited(controller.loadFilters());
      }
    });

    final controllerAsync = ref.watch(classTimetableControllerProvider);
    final requiresLogin = ref.watch(
      appStateProvider.select((s) => s.value?.requiresLogin ?? false),
    );
    if (controllerAsync.hasError) {
      return PageScaffold(
        title: l10n.featureEntryClassTimetable,
        body: Builder(
          builder: (context) => Padding(
            padding: EdgeInsets.only(
              top: context.contentTopPadding,
              bottom: context.bottomInset,
            ),
            child: NullStatus(
              label: l10n.featureRestoreFailed,
              illustration: const FeatureIllustration(
                AppGlyphs.dashboard,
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
        title: l10n.featureEntryClassTimetable,
        isLoading: true,
        body: const Center(child: ActivityIndicator()),
      );
    }

    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final busy = controller.busy;
        final filters = controller.filters;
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
          '': l10n.classTimetableSelectHint,
          if (filters != null)
            for (final item in filters.semesters) item.id: item.name,
        };
        final timeModeOptions = <String, String>{
          '': l10n.featureTimeModeDefault,
          if (filters != null)
            for (final item in filters.timeModes) item.id: item.name,
        };
        final academyOptions = <String, String>{
          '': l10n.classTimetableSelectHint,
          if (filters != null)
            for (final item in filters.academies) item.id: item.name,
        };
        final gradeOptions = <String, String>{
          '': l10n.classTimetableSelectHint,
          if (filters != null)
            for (final item in filters.grades) item.id: item.name,
        };
        final majorOptions = <String, String>{
          '': l10n.classTimetableSelectHint,
          for (final item in controller.majors) item.id: item.name,
        };
        final classOptions = <String, String>{
          '': l10n.classTimetableSelectHint,
          for (final item in controller.classes) item.id: item.name,
        };
        final weekOptions = <String, String>{
          '': l10n.featureWeekDefault,
          for (final item in controller.weeks)
            item.week: l10n.featureWeekOptionTemplate(item.week),
        };
        if (controller.week.isNotEmpty &&
            !weekOptions.containsKey(controller.week)) {
          weekOptions[controller.week] = l10n.featureWeekOptionTemplate(
            controller.week,
          );
        }

        return PageScaffold(
          title: l10n.featureEntryClassTimetable,
          subtitle: sourceTime,
          isLoading: busy,
          iconActions: [
            IconButtonData(
              glyph: AppGlyphs.refresh,
              tooltip: busy ? l10n.coreSyncRunning : l10n.featureRefreshAction,
              isLoading: busy,
              onPressed: () {
                if (filters == null) {
                  unawaited(controller.loadFilters());
                } else if (controller.canQuery) {
                  unawaited(controller.queryTimetable());
                } else {
                  unawaited(controller.loadFilters());
                }
              },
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
                      if (filters == null && controller.filtersLoading)
                        const SliverFillRemaining(
                          hasScrollBody: false,
                          child: Center(child: ActivityIndicator()),
                        )
                      else if (filters == null &&
                          (errorText != null || authFailure))
                        SliverFillRemaining(
                          hasScrollBody: false,
                          child: Center(
                            child: IntrinsicHeight(
                              child: FeatureErrorStatus(
                                glyph: AppGlyphs.dashboard,
                                label:
                                    errorText ?? l10n.schoolErrorSessionExpired,
                                authFailure: authFailure,
                                onRetry: () =>
                                    unawaited(controller.loadFilters()),
                                onRelogin: () => openSchoolWebLogin(ref),
                              ),
                            ),
                          ),
                        )
                      else ...[
                        SliverToBoxAdapter(
                          child: Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              spacing: 12,
                              children: [
                                generateGroup([
                                  FeatureChoiceRow<String>(
                                    title: l10n.gradesFilterSemester,
                                    value: controller.semesterId,
                                    options: semesterOptions,
                                    onSelect: controller.selectSemester,
                                  ),
                                  FeatureChoiceRow<String>(
                                    title: l10n.featureTimeModeFilter,
                                    value: controller.timeModeId,
                                    options: timeModeOptions,
                                    onSelect: controller.selectTimeMode,
                                  ),
                                  FeatureChoiceRow<String>(
                                    title: l10n.classTimetableFilterAcademy,
                                    value: controller.academyId,
                                    options: academyOptions,
                                    onSelect: controller.selectAcademy,
                                  ),
                                  FeatureChoiceRow<String>(
                                    title: l10n.classTimetableFilterGrade,
                                    value: controller.gradeId,
                                    options: gradeOptions,
                                    onSelect: controller.selectGrade,
                                  ),
                                  FeatureChoiceRow<String>(
                                    title: l10n.classTimetableFilterMajor,
                                    value: controller.majorId,
                                    options: majorOptions,
                                    enabled:
                                        !controller.majorsLoading &&
                                        controller.majors.isNotEmpty,
                                    onSelect: controller.selectMajor,
                                  ),
                                  FeatureChoiceRow<String>(
                                    title: l10n.classTimetableFilterClass,
                                    value: controller.classId,
                                    options: classOptions,
                                    enabled:
                                        !controller.classesLoading &&
                                        controller.classes.isNotEmpty,
                                    onSelect: controller.selectClass,
                                  ),
                                  FeatureChoiceRow<String>(
                                    title: l10n.featureWeekFilter,
                                    value: controller.week,
                                    options: weekOptions,
                                    onSelect: controller.selectWeek,
                                  ),
                                ]),
                                FilledButton(
                                  key: ValueKey(controller.canQuery),
                                  onPressed: controller.canQuery
                                      ? () => unawaited(
                                          controller.queryTimetable(),
                                        )
                                      : null,
                                  child: Text(
                                    controller.queryLoading
                                        ? l10n.classroomQueryRunning
                                        : l10n.classroomQueryAction,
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
                                message:
                                    errorText ?? l10n.schoolErrorSessionExpired,
                                authFailure: authFailure,
                                loading: busy,
                                onRelogin: () => openSchoolWebLogin(ref),
                                onRetry: controller.canQuery
                                    ? () =>
                                          unawaited(controller.queryTimetable())
                                    : () => unawaited(controller.loadFilters()),
                              ),
                            ),
                          ),
                        if (weekData == null && !controller.queryLoading)
                          SliverFillRemaining(
                            hasScrollBody: false,
                            child: Center(
                              child: IntrinsicHeight(
                                child: NullStatus(
                                  label: l10n.classTimetablePromptBeforeQuery,
                                  illustration: const FeatureIllustration(
                                    AppGlyphs.dashboard,
                                  ),
                                ),
                              ),
                            ),
                          )
                        else if (weekData == null && controller.queryLoading)
                          const SliverFillRemaining(
                            hasScrollBody: false,
                            child: Center(child: ActivityIndicator()),
                          )
                        else if (weekData!.courses.isEmpty)
                          SliverFillRemaining(
                            hasScrollBody: false,
                            child: Center(
                              child: IntrinsicHeight(
                                child: NullStatus(
                                  label: l10n.classTimetableEmpty,
                                  illustration: const FeatureIllustration(
                                    AppGlyphs.dashboard,
                                  ),
                                ),
                              ),
                            ),
                          )
                        else
                          SliverList.separated(
                            itemCount: weekData.courses.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 10),
                            itemBuilder: (context, index) {
                              final item = weekData.courses[index];
                              final timeSpan =
                                  item.startTime.isNotEmpty ||
                                      item.endTime.isNotEmpty
                                  ? '${item.startTime}–${item.endTime}'
                                  : '';
                              return FeatureInfoCard(
                                key: ValueKey(
                                  'cls:$index:${item.weekday}:${item.courseName}',
                                ),
                                title: item.courseName,
                                badge: _classWeekdayText(l10n, item.weekday),
                                fields: [
                                  if (item.periods.isNotEmpty)
                                    (l10n.featureFieldPeriods, item.periods),
                                  if (timeSpan.isNotEmpty)
                                    (l10n.featureFieldTimeSpan, timeSpan),
                                  if (item.classroomName.isNotEmpty)
                                    (
                                      l10n.timetableDetailLocation,
                                      item.classroomName,
                                    ),
                                  if (item.teacherName.isNotEmpty)
                                    (
                                      l10n.timetableDetailTeacher,
                                      item.teacherName,
                                    ),
                                  if (item.classWeek.isNotEmpty)
                                    (l10n.timetableDetailWeeks, item.classWeek),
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
