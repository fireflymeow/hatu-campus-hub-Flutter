import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hatucampushub/data/app/app_providers.dart';
import 'package:hatucampushub/data/app/feature_query.dart';
import 'package:hatucampushub/data/textbook/textbook.dart';
import 'package:hatucampushub/data/textbook/textbook_provider.dart';
import 'package:hatucampushub/l10n/l10n.dart';
import 'package:hatucampushub/ui/icons/icons.dart';
import 'package:hatucampushub/ui/page/page_scaffold.dart';
import 'package:hatucampushub/views/features/feature_common.dart';
import 'package:prism_ui/prism_ui.dart';

class TextbookView extends ConsumerStatefulWidget {
  const TextbookView({super.key});

  @override
  ConsumerState<TextbookView> createState() => _TextbookViewState();
}

class _TextbookViewState extends ConsumerState<TextbookView> {
  final _searchController = TextEditingController();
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
      final controller = ref.read(textbookControllerProvider).value;
      if (controller != null &&
          controller.issue == ReadIssue.authentication &&
          !controller.loading) {
        controller.refresh();
      }
    });

    final controllerAsync = ref.watch(textbookControllerProvider);
    final requiresLogin = ref.watch(
      appStateProvider.select((s) => s.value?.requiresLogin ?? false),
    );
    if (controllerAsync.hasError) {
      return PageScaffold(
        title: l10n.featureEntryTextbook,
        body: Builder(
          builder: (context) => Padding(
            padding: EdgeInsets.only(
              top: context.contentTopPadding,
              bottom: context.bottomInset,
            ),
            child: NullStatus(
              label: l10n.featureRestoreFailed,
              illustration: const FeatureIllustration(
                AppGlyphs.resources,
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
        title: l10n.featureEntryTextbook,
        isLoading: true,
        body: const Center(child: ActivityIndicator()),
      );
    }

    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final busy = controller.loading || controller.coursesLoading;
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
        if (controller.query.semester.isNotEmpty &&
            !semesterOptions.containsKey(controller.query.semester)) {
          semesterOptions[controller.query.semester] =
              controller.query.semester;
        }
        final courseOptions = <String, String>{
          '': l10n.textbookAllCourses,
          for (final course in controller.courses) course: course,
        };
        if (controller.query.courseName.isNotEmpty &&
            !courseOptions.containsKey(controller.query.courseName)) {
          courseOptions[controller.query.courseName] =
              controller.query.courseName;
        }

        final all = items ?? const <TextbookItem>[];
        final filtered = [
          for (final item in all)
            if (item.matchesQuery(_keyword)) item,
        ];

        return PageScaffold(
          title: l10n.featureEntryTextbook,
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
                            if (controller.query.semester.isNotEmpty)
                              FeatureChoiceRow<String>(
                                title: l10n.textbookFilterCourse,
                                value: controller.query.courseName,
                                options: courseOptions,
                                enabled: !controller.coursesLoading,
                                onSelect: controller.selectCourse,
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
                                  hintText: l10n.textbookSearchHint,
                                  onChanged: (value) =>
                                      setState(() => _keyword = value),
                                ),
                                Text(
                                  l10n.featureCountTemplate(filtered.length),
                                  style: AppTextStyle.footnote
                                      .of(context)
                                      .toTabular
                                      .copyWith(
                                        color: context
                                            .colorScheme
                                            .onSurfaceVariant,
                                      ),
                                ),
                              ],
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
                                glyph: AppGlyphs.resources,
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
                                label: l10n.textbookEmpty,
                                illustration: const FeatureIllustration(
                                  AppGlyphs.resources,
                                ),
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
                                label: l10n.featureSearchEmpty,
                                illustration: const FeatureIllustration(
                                  AppGlyphs.search,
                                ),
                              ),
                            ),
                          ),
                        )
                      else
                        SliverList.separated(
                          itemCount: filtered.length,
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: 10),
                          itemBuilder: (context, index) {
                            final item = filtered[index];
                            return FeatureInfoCard(
                              key: ValueKey('book:$index:${item.isbn}'),
                              title: item.name,
                              badge: item.unitPrice,
                              fields: [
                                (l10n.textbookFieldAuthor, item.author),
                                (l10n.textbookFieldPublisher, item.publisher),
                                if (item.courseName.isNotEmpty)
                                  (l10n.gradesFieldCourseName, item.courseName),
                              ],
                              onPressed: () => unawaited(
                                showSheet<void>(
                                  context: context,
                                  builder: (_) =>
                                      _TextbookDetailSheet(item: item),
                                ),
                              ),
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

class _TextbookDetailSheet extends StatelessWidget {
  const _TextbookDetailSheet({required this.item});

  final TextbookItem item;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return PageScaffold(
      title: l10n.textbookDetailTitle,
      body: Builder(
        builder: (context) => SingleChildScrollView(
          padding: context.listInsets.page(
            top: context.contentTopPadding,
            bottom: 20 + context.bottomInset,
          ),
          child: generateGroup([
            FeatureDetailRow(
              label: l10n.featureEntryTextbook,
              value: featureValueOrDash(l10n, item.name),
            ),
            FeatureDetailRow(
              label: l10n.textbookFieldIsbn,
              value: featureValueOrDash(l10n, item.isbn),
            ),
            FeatureDetailRow(
              label: l10n.textbookFieldAuthor,
              value: featureValueOrDash(l10n, item.author),
            ),
            FeatureDetailRow(
              label: l10n.textbookFieldPublisher,
              value: featureValueOrDash(l10n, item.publisher),
            ),
            FeatureDetailRow(
              label: l10n.textbookFieldEdition,
              value: featureValueOrDash(l10n, item.edition),
            ),
            FeatureDetailRow(
              label: l10n.textbookFieldUnitPrice,
              value: featureValueOrDash(l10n, item.unitPrice),
            ),
            FeatureDetailRow(
              label: l10n.gradesFieldCourseName,
              value: featureValueOrDash(l10n, item.courseName),
            ),
            FeatureDetailRow(
              label: l10n.gradesFieldNature,
              value: featureValueOrDash(l10n, item.courseNature),
            ),
          ]),
        ),
      ),
    );
  }
}
