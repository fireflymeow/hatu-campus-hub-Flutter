import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hatucampushub/data/app/app_providers.dart';
import 'package:hatucampushub/data/app/feature_query.dart';
import 'package:hatucampushub/data/core/school_clock.dart';
import 'package:hatucampushub/data/grade/grades.dart';
import 'package:hatucampushub/data/grade/grades_controller.dart';
import 'package:hatucampushub/data/grade/grades_provider.dart';
import 'package:hatucampushub/data/plugins/extension_executor.dart';
import 'package:hatucampushub/data/plugins/plugin_manager.dart';
import 'package:hatucampushub/l10n/l10n.dart';
import 'package:hatucampushub/ui/icons/icons.dart';
import 'package:hatucampushub/ui/page/page_scaffold.dart';
import 'package:hatucampushub/views/features/feature_common.dart';
import 'package:intl/intl.dart';
import 'package:prism_ui/prism_ui.dart';

final _compactGradeTimeFormat = DateFormat('M/d HH:mm');

String _formatCompactGradeTime(
  AppLocalizations l10n, {
  required int timestamp,
  required bool fromCache,
}) {
  final formatted = _compactGradeTimeFormat.format(
    shanghaiTime(DateTime.fromMillisecondsSinceEpoch(timestamp, isUtc: true)),
  );
  final prefix = fromCache
      ? l10n.coreHeaderSourceCacheShort
      : l10n.coreHeaderSourceSyncShort;
  return l10n.featureSourceTimeTemplate(prefix, formatted);
}

Widget _buildHighlightedNumbersText(
  BuildContext context,
  String text, {
  required TextStyle baseStyle,
  TextStyle? numberStyle,
}) {
  final highlight =
      numberStyle ??
      baseStyle
          .merge(AppTextStyle.emphasis)
          .copyWith(color: context.colorScheme.primary);
  final spans = <InlineSpan>[];
  var cursor = 0;
  for (final match in RegExp(r'\d+(?:\.\d+)?').allMatches(text)) {
    if (match.start > cursor) {
      spans.add(TextSpan(text: text.substring(cursor, match.start)));
    }
    spans.add(TextSpan(text: match.group(0), style: highlight));
    cursor = match.end;
  }
  if (cursor < text.length) {
    spans.add(TextSpan(text: text.substring(cursor)));
  }
  return Text.rich(TextSpan(style: baseStyle, children: spans));
}

class GradesView extends ConsumerStatefulWidget {
  const GradesView({super.key});

  @override
  ConsumerState<GradesView> createState() => _GradesViewState();
}

class _GradesViewState extends ConsumerState<GradesView> {
  var _searchQuery = '';
  (GradeResult, String)? _filterSource;
  List<GradeCourse> _cachedMatches = const [];
  Map<String, List<GradeCourse>> _cachedGroups = const {};

  ({List<GradeCourse> matches, Map<String, List<GradeCourse>> groups})
  _filteredFor(GradeResult current) {
    final source = (current, _searchQuery);
    if (_filterSource != source) {
      final filtered = searchGrades(current, _searchQuery);
      _cachedMatches = filtered.courses;
      _cachedGroups = groupGrades(_cachedMatches);
      _filterSource = source;
    }
    return (matches: _cachedMatches, groups: _cachedGroups);
  }

  void _resetSearch() {
    if (_searchQuery.isEmpty) {
      return;
    }
    setState(() => _searchQuery = '');
  }

  String _modeLabel(AppLocalizations l10n, GradeMode mode) => switch (mode) {
    GradeMode.best => l10n.gradesModeBest,
    GradeMode.all => l10n.gradesModeAll,
    GradeMode.first => l10n.gradesModeFirst,
  };

  Map<String, String> _semesterOptions(
    AppLocalizations l10n,
    GradesController controller,
  ) {
    final options = <String, String>{'': l10n.gradesAllSemesters};
    for (final term in controller.semesters) {
      options[term.id] = term.name.trim().isEmpty ? term.id : term.name;
    }
    final selected = controller.query.semester;
    if (selected.isNotEmpty && !options.containsKey(selected)) {
      options[selected] = selected;
    }
    return options;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    ref.listen<AsyncValue<GradesController?>>(gradesControllerProvider, (
      previous,
      next,
    ) {
      if (!identical(previous?.value, next.value) && next.value != null) {
        _resetSearch();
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
          final controller = ref.read(gradesControllerProvider).value;
          if (controller != null &&
              controller.issue == ReadIssue.authentication &&
              !controller.loading) {
            controller.refresh();
          }
        }
      },
    );

    final controllerAsync = ref.watch(gradesControllerProvider);
    final barExtensions = ref.watch(gradesBarExtensionsProvider);
    final requiresLogin = ref.watch(
      appStateProvider.select((s) => s.value?.requiresLogin ?? false),
    );
    if (controllerAsync.hasError) {
      return PageScaffold(
        title: l10n.featureEntryGrades,
        body: Builder(
          builder: (context) => Padding(
            padding: EdgeInsets.only(
              top: context.contentTopPadding,
              bottom: context.bottomInset,
            ),
            child: NullStatus(
              label: l10n.gradesRestoreFailed,
              illustration: const FeatureIllustration(
                HatuGlyphs.chartColumn,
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
        title: l10n.featureEntryGrades,
        isLoading: true,
        body: const Center(child: ActivityIndicator()),
      );
    }

    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final current = controller.result;
        final busy = controller.loading;
        final errorText = controller.errorMessage(l10n);
        final authFailure =
            controller.issue == ReadIssue.authentication || requiresLogin;
        final sourceTime = current != null && controller.timestamp > 0
            ? formatFeatureSourceTime(
                l10n,
                timestamp: controller.timestamp,
                fromCache: controller.fromCache,
              )
            : null;
        final compactTime = current != null && controller.timestamp > 0
            ? _formatCompactGradeTime(
                l10n,
                timestamp: controller.timestamp,
                fromCache: controller.fromCache,
              )
            : null;
        return PageScaffold(
          key: ValueKey(controller),
          title: l10n.featureEntryGrades,
          subtitle: sourceTime,
          isLoading: busy,
          searchState: AppBarSearchState(
            hintText: l10n.featureSearchCourseHint,
            onSearch: (value) => setState(() => _searchQuery = value),
          ),
          iconActions: [
            for (final ext in barExtensions)
              IconButtonData(
                glyph: PluginExtensionExecutor.glyphFor(ext.spec.iconName),
                tooltip: ext.spec.label,
                onPressed: () => unawaited(
                  PluginExtensionExecutor.execute(context, ref, ext),
                ),
              ),
            IconButtonData(
              glyph: AppGlyphs.refresh,
              tooltip: busy ? l10n.coreSyncRunning : l10n.featureSyncGrades,
              isLoading: busy,
              onPressed: controller.refresh,
            ),
          ],
          body: Builder(
            builder: (context) => _buildBody(
              context,
              controller: controller,
              current: current,
              busy: busy,
              errorText: errorText,
              authFailure: authFailure,
              compactTime: compactTime,
            ),
          ),
        );
      },
    );
  }

  Widget _buildBody(
    BuildContext context, {
    required GradesController controller,
    required GradeResult? current,
    required bool busy,
    required String? errorText,
    required bool authFailure,
    required String? compactTime,
  }) {
    final l10n = context.l10n;
    final colorScheme = context.colorScheme;
    final hasContext =
        controller.semesters.isNotEmpty ||
        controller.semesterError ||
        controller.query.semester.isNotEmpty ||
        controller.query.mode != GradeMode.best;

    if (current == null && busy && !hasContext) {
      return const Center(child: ActivityIndicator());
    }
    if (current == null && !busy && (errorText != null || authFailure)) {
      if (!hasContext) {
        return Padding(
          padding: EdgeInsets.only(
            top: context.contentTopPadding,
            bottom: context.bottomInset,
          ),
          child: NullStatus(
            label: errorText ?? l10n.schoolErrorSessionExpired,
            illustration: const FeatureIllustration(
              HatuGlyphs.chartColumn,
              isError: true,
            ),
            action: _buildEmptyAction(
              context,
              authFailure: authFailure,
              onRetry: controller.refresh,
            ),
          ),
        );
      }
    }

    final semesterOptions = _semesterOptions(l10n, controller);
    final selectedSemesterLabel =
        semesterOptions[controller.query.semester] ?? l10n.gradesAllSemesters;
    final modeOptions = {
      for (final mode in GradeMode.values) mode: _modeLabel(l10n, mode),
    };
    final filtered = current == null ? null : _filteredFor(current);
    final matches = filtered?.matches ?? const <GradeCourse>[];
    final groups = filtered?.groups ?? const <String, List<GradeCourse>>{};
    final hasGpa = current?.averageGpa?.trim().isNotEmpty ?? false;
    final gpaValue = switch (current?.averageGpa) {
      final text? when text.trim().isNotEmpty => text,
      _ =>
        current == null && busy ? l10n.featureFieldDash : l10n.gradesGpaMissing,
    };
    final showCount = current != null && current.courses.isNotEmpty;
    final metaStyle = AppTextStyle.footnote
        .of(context)
        .toTabular
        .copyWith(color: colorScheme.onSurfaceVariant);

    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: context.listInsets.page(
            top: context.contentTopPadding,
            bottom: 20 + context.bottomInset,
          ),
          sliver: SliverMainAxisGroup(
            slivers: [
              SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Card(
                      radius: AppCorner.lg,
                      inert: true,
                      padding: figureCardPadding,
                      child: Row(
                        spacing: 12,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              spacing: 4,
                              children: [
                                Text(
                                  l10n.gradesAverageGpa,
                                  style: AppTextStyle.subheadline
                                      .of(context)
                                      .copyWith(
                                        color: colorScheme.onSurfaceVariant,
                                      ),
                                ),
                                if (compactTime != null || showCount)
                                  Wrap(
                                    spacing: 6,
                                    runSpacing: 2,
                                    crossAxisAlignment:
                                        WrapCrossAlignment.center,
                                    children: [
                                      if (compactTime != null)
                                        Text(compactTime, style: metaStyle),
                                      if (compactTime != null && showCount)
                                        Text('·', style: metaStyle),
                                      if (showCount)
                                        _buildHighlightedNumbersText(
                                          context,
                                          l10n.gradesCountTemplate(
                                            matches.length,
                                            current.courses.length,
                                          ),
                                          baseStyle: metaStyle,
                                        ),
                                    ],
                                  ),
                              ],
                            ),
                          ),
                          Text(
                            gpaValue,
                            style: AppTextStyle.title2
                                .of(context, emphasized: true)
                                .toTabular
                                .copyWith(
                                  color: hasGpa
                                      ? colorScheme.primary
                                      : colorScheme.onSurfaceVariant,
                                ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    generateGroup([
                      FeatureChoiceRow<String>(
                        title: l10n.gradesFilterSemester,
                        glyph: HatuGlyphs.calendar,
                        value: controller.query.semester,
                        options: semesterOptions,
                        onSelect: (semester) => controller.select((
                          semester: semester,
                          mode: controller.query.mode,
                        )),
                      ),
                      FeatureChoiceRow<GradeMode>(
                        title: l10n.gradesFilterMode,
                        glyph: AppGlyphs.filter,
                        value: controller.query.mode,
                        options: modeOptions,
                        onSelect: (mode) => controller.select((
                          semester: controller.query.semester,
                          mode: mode,
                        )),
                      ),
                    ]),
                    if (controller.semesterError &&
                        !authFailure &&
                        errorText == null)
                      ListFooter(
                        text: l10n.featureSemesterLoadFailed,
                        last: true,
                      ),
                    if (current != null &&
                        (errorText != null || authFailure)) ...[
                      const SizedBox(height: 12),
                      FeatureStatusCard(
                        message: errorText ?? l10n.schoolErrorSessionExpired,
                        hint: l10n.featureFailedKeepPrevious,
                        authFailure: authFailure,
                        loading: busy,
                        onRelogin: () => openSchoolWebLogin(ref),
                        onRetry: controller.refresh,
                      ),
                    ],
                    if (current == null && busy)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 48),
                        child: Center(child: ActivityIndicator()),
                      )
                    else if (current == null &&
                        (errorText != null || authFailure))
                      Padding(
                        padding: const EdgeInsets.only(top: 16),
                        child: NullStatus(
                          label: errorText ?? l10n.schoolErrorSessionExpired,
                          illustration: const FeatureIllustration(
                            HatuGlyphs.chartColumn,
                            isError: true,
                          ),
                          action: _buildEmptyAction(
                            context,
                            authFailure: authFailure,
                            onRetry: controller.refresh,
                          ),
                        ),
                      )
                    else if (current != null && current.courses.isEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 16),
                        child: NullStatus(
                          label: l10n.gradesEmpty,
                          illustration: const FeatureIllustration(
                            HatuGlyphs.chartColumn,
                          ),
                        ),
                      )
                    else if (current != null && matches.isEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 16),
                        child: NullStatus(
                          label: l10n.gradesSearchEmpty,
                          illustration: Illustration.search,
                        ),
                      ),
                  ],
                ),
              ),
              if (current != null && matches.isNotEmpty)
                for (final (index, MapEntry(key: semester, value: courses))
                    in groups.entries.indexed) ...[
                  SliverToBoxAdapter(
                    child: ListHeader(
                      title: semester.isEmpty
                          ? l10n.gradesSemesterUnknown
                          : semester,
                      caption:
                          semester.isEmpty &&
                              controller.query.semester.isNotEmpty
                          ? l10n.gradesSemesterMissingInRange(
                              selectedSemesterLabel,
                            )
                          : null,
                      trailing: Text(
                        l10n.gradesCourseCountTemplate(courses.length),
                        style: AppTextStyle.footnote
                            .of(context)
                            .toTabular
                            .copyWith(color: colorScheme.onSurfaceVariant),
                      ),
                      atTop: index == 0,
                    ),
                  ),
                  SliverPrismList(
                    itemCount: courses.length,
                    itemBuilder: (_, i) {
                      final course = courses[i];
                      return ItemPositionProvider(
                        position: ItemPosition.get(i, courses.length),
                        child: _GradeCourseRow(
                          key: ValueKey(course.key),
                          course: course,
                          onTap: () =>
                              unawaited(_showGradeDetailSheet(context, course)),
                        ),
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

  Widget _buildEmptyAction(
    BuildContext context, {
    required bool authFailure,
    required VoidCallback onRetry,
  }) {
    final l10n = context.l10n;
    if (authFailure) {
      return FilledButton(
        onPressed: () => openSchoolWebLogin(ref),
        child: Text(l10n.coreActionRelogin),
      );
    }
    return FilledButton(onPressed: onRetry, child: Text(l10n.featureRetrySync));
  }

  Future<void> _showGradeDetailSheet(BuildContext context, GradeCourse course) {
    return showSheet<void>(
      context: context,
      builder: (_) => _GradeDetailSheet(course: course),
    );
  }
}

class _GradeCourseRow extends StatelessWidget {
  const _GradeCourseRow({super.key, required this.course, required this.onTap});

  final GradeCourse course;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colorScheme = context.colorScheme;
    final name = course.name.trim().isEmpty
        ? l10n.featureCourseUnnamed
        : course.name;
    final hasCredit = course.credit.trim().isNotEmpty;
    final credit = hasCredit ? course.credit : l10n.featureFieldNotProvided;
    final hasScore = course.score.trim().isNotEmpty;
    final score = hasScore ? course.score : l10n.featureFieldNotProvided;
    final creditLabel = l10n.gradesCreditTemplate(credit);
    final subtitleBaseStyle = AppTextStyle.footnote
        .of(context)
        .toTabular
        .copyWith(color: colorScheme.onSurfaceVariant);
    return Semantics(
      button: true,
      label: l10n.gradesRowSemantics(name, score, credit),
      excludeSemantics: true,
      child: DecorationListItem(
        title: Text(name, maxLines: 2, overflow: TextOverflow.ellipsis),
        subtitle: hasCredit
            ? _buildHighlightedNumbersText(
                context,
                creditLabel,
                baseStyle: subtitleBaseStyle,
              )
            : Text(creditLabel, style: subtitleBaseStyle),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 6,
          children: [
            Flexible(
              child: Text(
                score,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyle.headline
                    .of(context, emphasized: true)
                    .toTabular
                    .copyWith(
                      color: hasScore
                          ? colorScheme.primary
                          : colorScheme.onSurfaceVariant,
                    ),
              ),
            ),
            const GlyphIcon(AppGlyphs.chevronForward),
          ],
        ),
        onPressed: onTap,
      ),
    );
  }
}

class _GradeDetailSheet extends StatelessWidget {
  const _GradeDetailSheet({required this.course});

  final GradeCourse course;

  String _orMissing(AppLocalizations l10n, String value) =>
      value.trim().isEmpty ? l10n.featureFieldNotProvided : value;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colorScheme = context.colorScheme;
    final rows = <(String, String, bool)>[
      (l10n.gradesFieldCourseName, _orMissing(l10n, course.name), false),
      (l10n.featureFieldCourseCode, _orMissing(l10n, course.code), false),
      (
        l10n.gradesFieldScore,
        _orMissing(l10n, course.score),
        course.score.trim().isNotEmpty,
      ),
      (
        l10n.featureFieldCredit,
        _orMissing(l10n, course.credit),
        course.credit.trim().isNotEmpty,
      ),
      (l10n.gradesFieldSemester, _orMissing(l10n, course.semester), false),
      (l10n.featureFieldAttribute, _orMissing(l10n, course.attribute), false),
      (l10n.gradesFieldNature, _orMissing(l10n, course.nature), false),
      (
        l10n.gradesFieldExamination,
        _orMissing(l10n, course.examination),
        false,
      ),
    ];
    return PageScaffold(
      title: l10n.gradesDetailTitle,
      body: Builder(
        builder: (context) => SingleChildScrollView(
          padding: context.listInsets.page(
            top: context.contentTopPadding,
            bottom: 20 + context.bottomInset,
          ),
          child: generateGroup([
            for (final (label, value, highlight) in rows)
              if (highlight)
                DecorationListItem(
                  title: Text(
                    label,
                    style: AppTextStyle.footnote
                        .of(context)
                        .copyWith(color: colorScheme.onSurfaceVariant),
                  ),
                  subtitle: Text(
                    value,
                    style: AppTextStyle.body
                        .of(context, emphasized: true)
                        .toTabular
                        .copyWith(color: colorScheme.primary),
                  ),
                )
              else
                FeatureDetailRow(label: label, value: value),
          ]),
        ),
      ),
    );
  }
}
