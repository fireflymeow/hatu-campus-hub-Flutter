import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hatucampushub/data/app/app_providers.dart';
import 'package:hatucampushub/data/app/feature_query.dart';
import 'package:hatucampushub/data/resit/resit_relearn.dart';
import 'package:hatucampushub/data/resit/resit_relearn_controller.dart';
import 'package:hatucampushub/data/resit/resit_relearn_provider.dart';
import 'package:hatucampushub/l10n/l10n.dart';
import 'package:hatucampushub/ui/icons/icons.dart';
import 'package:hatucampushub/ui/page/page_scaffold.dart';
import 'package:hatucampushub/views/features/feature_common.dart';
import 'package:prism_ui/prism_ui.dart';

class ResitRelearnView extends ConsumerStatefulWidget {
  const ResitRelearnView({super.key});

  @override
  ConsumerState<ResitRelearnView> createState() => _ResitRelearnViewState();
}

class _ResitRelearnViewState extends ConsumerState<ResitRelearnView> {
  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    listenSchoolAuthRecovery(ref, () {
      final relearn = ref.read(relearnControllerProvider).value;
      if (relearn != null &&
          relearn.issue == ReadIssue.authentication &&
          !relearn.loading) {
        relearn.refresh();
      }
    });

    final relearnAsync = ref.watch(relearnControllerProvider);
    final requiresLogin = ref.watch(
      appStateProvider.select((s) => s.value?.requiresLogin ?? false),
    );
    if (relearnAsync.hasError) {
      return PageScaffold(
        title: l10n.featureEntryResitRelearn,
        body: Builder(
          builder: (context) => Padding(
            padding: EdgeInsets.only(
              top: context.contentTopPadding,
              bottom: context.bottomInset,
            ),
            child: NullStatus(
              label: l10n.featureRestoreFailed,
              illustration: const FeatureIllustration(
                HatuGlyphs.clipboardCheck,
                isError: true,
              ),
            ),
          ),
        ),
      );
    }

    final controller = relearnAsync.value;
    if (relearnAsync.isLoading || controller == null) {
      return PageScaffold(
        title: l10n.featureEntryResitRelearn,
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
          title: l10n.featureEntryResitRelearn,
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
                    slivers: _buildRelearnSlivers(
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

  List<Widget> _buildRelearnSlivers(
    BuildContext context, {
    required RelearnController controller,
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
                glyph: HatuGlyphs.clipboardCheck,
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
    final courses = items ?? const <RelearnCourse>[];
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
      if (courses.isEmpty)
        SliverFillRemaining(
          hasScrollBody: false,
          child: Center(
            child: IntrinsicHeight(
              child: NullStatus(
                label: l10n.relearnEmpty,
                illustration: const FeatureIllustration(
                  HatuGlyphs.clipboardCheck,
                ),
              ),
            ),
          ),
        )
      else
        SliverList.separated(
          itemCount: courses.length,
          separatorBuilder: (_, _) => const SizedBox(height: 10),
          itemBuilder: (_, index) {
            final c = courses[index];
            return FeatureInfoCard(
              key: ValueKey('relearn:$index:${c.courseName}'),
              title: c.courseName.isEmpty
                  ? l10n.featureCourseUnnamed
                  : c.courseName,
              badge: c.bestScore,
              fields: [
                (l10n.relearnFieldSemester, c.semester),
                (l10n.relearnFieldOpenSemester, c.openSemester),
                (l10n.featureFieldCredit, c.credit),
                (l10n.relearnFieldHours, c.hours),
                (l10n.relearnFieldEnrolled, c.enrolled),
                (l10n.relearnFieldPaid, c.paid),
                (l10n.relearnFieldSelected, c.selectedCourse),
              ],
            );
          },
        ),
    ];
  }
}
