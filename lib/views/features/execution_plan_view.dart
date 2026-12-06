import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hatucampushub/data/app/app_providers.dart';
import 'package:hatucampushub/data/app/feature_query.dart';
import 'package:hatucampushub/data/execution/execution_controller.dart';
import 'package:hatucampushub/data/execution/execution_plan.dart';
import 'package:hatucampushub/data/execution/execution_provider.dart';
import 'package:hatucampushub/l10n/l10n.dart';
import 'package:hatucampushub/ui/icons/icons.dart';
import 'package:hatucampushub/ui/page/page_scaffold.dart';
import 'package:hatucampushub/views/features/feature_common.dart';
import 'package:prism_ui/prism_ui.dart';

class ExecutionPlanView extends ConsumerStatefulWidget {
  const ExecutionPlanView({super.key});

  @override
  ConsumerState<ExecutionPlanView> createState() => _ExecutionPlanViewState();
}

class _ExecutionPlanViewState extends ConsumerState<ExecutionPlanView> {
  var _searchQuery = '';
  (List<ExecutionCourse>, String)? _filterSource;
  List<ExecutionCourse> _cachedMatches = const [];

  List<ExecutionCourse> _matchesFor(List<ExecutionCourse> courses) {
    final source = (courses, _searchQuery);
    if (_filterSource != source) {
      _cachedMatches = searchExecution(courses, _searchQuery);
      _filterSource = source;
    }
    return _cachedMatches;
  }

  void _resetSearch() {
    if (_searchQuery.isEmpty) {
      return;
    }
    setState(() => _searchQuery = '');
  }

  Map<String, String> _planOptions(
    AppLocalizations l10n,
    ExecutionController controller,
  ) {
    final options = <String, String>{'': l10n.executionDefaultPlan};
    for (final semester in controller.semesters) {
      options[semester] = semester;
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
    ref.listen<AsyncValue<ExecutionController?>>(executionControllerProvider, (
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
          final controller = ref.read(executionControllerProvider).value;
          if (controller != null &&
              controller.issue == ReadIssue.authentication &&
              !controller.loading) {
            controller.refresh();
          }
        }
      },
    );

    final controllerAsync = ref.watch(executionControllerProvider);
    final requiresLogin = ref.watch(
      appStateProvider.select((s) => s.value?.requiresLogin ?? false),
    );
    if (controllerAsync.hasError) {
      return PageScaffold(
        title: l10n.featureEntryPlan,
        body: Builder(
          builder: (context) => Padding(
            padding: EdgeInsets.only(
              top: context.contentTopPadding,
              bottom: context.bottomInset,
            ),
            child: NullStatus(
              label: l10n.executionPlanRestoreFailed,
              illustration: const FeatureIllustration(
                HatuGlyphs.bookOpen,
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
        title: l10n.featureEntryPlan,
        isLoading: true,
        body: const Center(child: ActivityIndicator()),
      );
    }

    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final courses = controller.result;
        final busy = controller.loading;
        final errorText = controller.errorMessage(l10n);
        final authFailure =
            controller.issue == ReadIssue.authentication || requiresLogin;
        final cacheTime = controller.timestamp > 0
            ? formatFeatureSourceTime(
                l10n,
                timestamp: controller.timestamp,
                fromCache: controller.fromCache,
              )
            : null;
        return PageScaffold(
          key: ValueKey(controller),
          title: l10n.featureEntryPlan,
          subtitle: cacheTime,
          isLoading: busy,
          searchState: AppBarSearchState(
            hintText: l10n.featureSearchCourseHint,
            onSearch: (value) => setState(() => _searchQuery = value),
          ),
          iconActions: [
            IconButtonData(
              glyph: AppGlyphs.refresh,
              tooltip: busy ? l10n.coreSyncRunning : l10n.featureSyncPlan,
              isLoading: busy,
              onPressed: controller.refresh,
            ),
          ],
          body: Builder(
            builder: (context) => _buildBody(
              context,
              controller: controller,
              courses: courses,
              busy: busy,
              errorText: errorText,
              authFailure: authFailure,
              cacheTime: cacheTime,
            ),
          ),
        );
      },
    );
  }

  Widget _buildBody(
    BuildContext context, {
    required ExecutionController controller,
    required List<ExecutionCourse>? courses,
    required bool busy,
    required String? errorText,
    required bool authFailure,
    required String? cacheTime,
  }) {
    final l10n = context.l10n;
    final colorScheme = context.colorScheme;
    final hasContext =
        controller.semesters.isNotEmpty ||
        controller.semesterError ||
        controller.query.isNotEmpty;

    if (courses == null && busy && !hasContext) {
      return const Center(child: ActivityIndicator());
    }
    if (courses == null &&
        !busy &&
        !hasContext &&
        (errorText != null || authFailure)) {
      return Padding(
        padding: EdgeInsets.only(
          top: context.contentTopPadding,
          bottom: context.bottomInset,
        ),
        child: NullStatus(
          label: errorText ?? l10n.schoolErrorSessionExpired,
          illustration: const FeatureIllustration(
            HatuGlyphs.bookOpen,
            isError: true,
          ),
          action: authFailure
              ? FilledButton(
                  onPressed: () => openSchoolWebLogin(ref),
                  child: Text(l10n.coreActionRelogin),
                )
              : FilledButton(
                  onPressed: controller.refresh,
                  child: Text(l10n.featureRetrySync),
                ),
        ),
      );
    }

    final options = _planOptions(l10n, controller);
    final matches = courses == null
        ? const <ExecutionCourse>[]
        : _matchesFor(courses);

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
                    generateGroup([
                      FeatureChoiceRow<String>(
                        title: l10n.executionPlanSelector,
                        glyph: HatuGlyphs.calendar,
                        value: controller.query,
                        options: options,
                        enabled: controller.semesters.isNotEmpty || !busy,
                        onSelect: controller.select,
                      ),
                    ]),
                    if (controller.semesterError &&
                        !authFailure &&
                        errorText == null) ...[
                      const SizedBox(height: 8),
                      Semantics(
                        liveRegion: true,
                        child: Card(
                          radius: AppCorner.md,
                          inert: true,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 10,
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            spacing: 8,
                            children: [
                              Padding(
                                padding: const EdgeInsets.only(top: 1),
                                child: GlyphIcon(
                                  AppGlyphs.warning,
                                  size: 16,
                                  color: colorScheme.warning,
                                ),
                              ),
                              Expanded(
                                child: Text(
                                  l10n.executionPlanListFailed,
                                  style: AppTextStyle.footnote
                                      .of(context, emphasized: true)
                                      .copyWith(color: colorScheme.warning),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                    if (busy && courses != null)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(4, 10, 4, 0),
                        child: Row(
                          spacing: 8,
                          children: [
                            const ActivityIndicator(size: 14),
                            Expanded(
                              child: Text(
                                l10n.executionContentLoading,
                                style: AppTextStyle.footnote
                                    .of(context)
                                    .copyWith(
                                      color: colorScheme.onSurfaceVariant,
                                    ),
                              ),
                            ),
                          ],
                        ),
                      )
                    else if (cacheTime != null)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(4, 10, 4, 0),
                        child: Text(
                          cacheTime,
                          style: AppTextStyle.footnote
                              .of(context)
                              .toTabular
                              .copyWith(color: colorScheme.onSurfaceVariant),
                        ),
                      ),
                    if (courses != null &&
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
                    if (courses == null && busy)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 48),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          spacing: 12,
                          children: [
                            const ActivityIndicator(),
                            Text(
                              l10n.executionContentLoading,
                              style: AppTextStyle.footnote
                                  .of(context)
                                  .copyWith(
                                    color: colorScheme.onSurfaceVariant,
                                  ),
                            ),
                          ],
                        ),
                      )
                    else if (courses == null &&
                        (errorText != null || authFailure))
                      Padding(
                        padding: const EdgeInsets.only(top: 16),
                        child: NullStatus(
                          label: errorText ?? l10n.schoolErrorSessionExpired,
                          illustration: const FeatureIllustration(
                            HatuGlyphs.bookOpen,
                            isError: true,
                          ),
                          action: authFailure
                              ? FilledButton(
                                  onPressed: () => openSchoolWebLogin(ref),
                                  child: Text(l10n.coreActionRelogin),
                                )
                              : FilledButton(
                                  onPressed: controller.refresh,
                                  child: Text(l10n.featureRetrySync),
                                ),
                        ),
                      )
                    else if (courses != null && courses.isEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 16),
                        child: NullStatus(
                          label: l10n.executionEmpty,
                          illustration: const FeatureIllustration(
                            HatuGlyphs.bookOpen,
                          ),
                        ),
                      )
                    else if (courses != null && matches.isEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 16),
                        child: NullStatus(
                          label: l10n.executionSearchEmpty,
                          illustration: Illustration.search,
                        ),
                      )
                    else if (courses != null)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(4, 12, 4, 8),
                        child: Text(
                          l10n.executionCourseCountTemplate(
                            matches.length,
                            courses.length,
                          ),
                          style: AppTextStyle.footnote
                              .of(context)
                              .toTabular
                              .copyWith(color: colorScheme.onSurfaceVariant),
                        ),
                      ),
                  ],
                ),
              ),
              if (courses != null && matches.isNotEmpty)
                SliverList.separated(
                  itemCount: matches.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (_, i) => _ExecutionCourseCard(
                    key: ValueKey(
                      'plan:${matches[i].code}:${matches[i].name}:$i',
                    ),
                    course: matches[i],
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ExecutionCourseCard extends StatelessWidget {
  const _ExecutionCourseCard({super.key, required this.course});

  final ExecutionCourse course;

  String _orDash(AppLocalizations l10n, String value) =>
      value.trim().isEmpty ? l10n.featureFieldDash : value;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colorScheme = context.colorScheme;
    final name = course.name.trim().isEmpty
        ? l10n.featureCourseUnnamed
        : course.name;
    final fields = <(String, String)>[
      (l10n.featureFieldCourseCode, _orDash(l10n, course.code)),
      (l10n.featureFieldCredit, _orDash(l10n, course.credit)),
      (l10n.executionFieldHours, _orDash(l10n, course.hours)),
      (l10n.featureFieldAttribute, _orDash(l10n, course.attribute)),
      (l10n.executionFieldEvaluation, _orDash(l10n, course.evaluation)),
      (l10n.executionFieldExamination, _orDash(l10n, course.examination)),
      (l10n.executionFieldDepartment, _orDash(l10n, course.department)),
    ];

    return Card(
      radius: AppCorner.lg,
      inert: true,
      padding: figureCardPadding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 6,
        children: [
          Text(
            name,
            style: AppTextStyle.headline
                .of(context)
                .copyWith(color: colorScheme.onSurface),
          ),
          for (final (label, value) in fields)
            Text(
              l10n.executionFieldPairTemplate(label, value),
              style: AppTextStyle.footnote
                  .of(context)
                  .toTabular
                  .copyWith(color: colorScheme.onSurfaceVariant),
            ),
        ],
      ),
    );
  }
}
