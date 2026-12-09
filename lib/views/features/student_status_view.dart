import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hatucampushub/data/app/app_providers.dart';
import 'package:hatucampushub/data/app/feature_query.dart';
import 'package:hatucampushub/data/student_status/student_status.dart';
import 'package:hatucampushub/data/student_status/student_status_controller.dart';
import 'package:hatucampushub/data/student_status/student_status_provider.dart';
import 'package:hatucampushub/l10n/l10n.dart';
import 'package:hatucampushub/ui/icons/icons.dart';
import 'package:hatucampushub/ui/page/page_scaffold.dart';
import 'package:hatucampushub/views/features/feature_common.dart';
import 'package:prism_ui/prism_ui.dart';

class StudentStatusView extends ConsumerStatefulWidget {
  const StudentStatusView({super.key});

  @override
  ConsumerState<StudentStatusView> createState() => _StudentStatusViewState();
}

class _StudentStatusViewState extends ConsumerState<StudentStatusView> {
  var _revealIdNumber = false;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    listenSchoolAuthRecovery(ref, () {
      final controller = ref.read(studentRollControllerProvider).value;
      if (controller != null &&
          controller.issue == ReadIssue.authentication &&
          !controller.loading) {
        controller.refresh();
      }
    });

    final rollAsync = ref.watch(studentRollControllerProvider);
    final requiresLogin = ref.watch(
      appStateProvider.select((s) => s.value?.requiresLogin ?? false),
    );
    if (rollAsync.hasError) {
      return PageScaffold(
        title: l10n.featureEntryStudentStatus,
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

    final controller = rollAsync.value;
    if (rollAsync.isLoading || controller == null) {
      return PageScaffold(
        title: l10n.featureEntryStudentStatus,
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
          title: l10n.featureEntryStudentStatus,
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
                    slivers: _buildRollSlivers(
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

  List<Widget> _buildRollSlivers(
    BuildContext context, {
    required StudentRollController controller,
    required bool requiresLogin,
  }) {
    final l10n = context.l10n;
    final info = controller.result;
    final busy = controller.loading;
    final errorText = controller.errorMessage(l10n);
    final authFailure =
        controller.issue == ReadIssue.authentication || requiresLogin;
    if (info == null && busy) {
      return const [
        SliverFillRemaining(
          hasScrollBody: false,
          child: Center(child: ActivityIndicator()),
        ),
      ];
    }
    if (info == null && (errorText != null || authFailure)) {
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
    if (info == null) {
      return [
        SliverFillRemaining(
          hasScrollBody: false,
          child: Center(
            child: IntrinsicHeight(
              child: NullStatus(
                label: l10n.studentRollEmpty,
                illustration: const FeatureIllustration(
                  HatuGlyphs.graduationCap,
                ),
              ),
            ),
          ),
        ),
      ];
    }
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
        child: generateGroup([
          FeatureDetailRow(
            label: l10n.studentRollFieldId,
            value: featureValueOrDash(l10n, info.studentId),
          ),
          FeatureDetailRow(
            label: l10n.studentRollFieldName,
            value: featureValueOrDash(l10n, info.name),
          ),
          FeatureDetailRow(
            label: l10n.studentRollFieldGender,
            value: featureValueOrDash(l10n, info.gender),
          ),
          FeatureDetailRow(
            label: l10n.studentRollFieldDepartment,
            value: featureValueOrDash(l10n, info.department),
          ),
          FeatureDetailRow(
            label: l10n.studentRollFieldMajor,
            value: featureValueOrDash(l10n, info.major),
          ),
          FeatureDetailRow(
            label: l10n.studentRollFieldClass,
            value: featureValueOrDash(l10n, info.className),
          ),
          FeatureDetailRow(
            label: l10n.studentRollFieldEthnicity,
            value: featureValueOrDash(l10n, info.ethnicity),
          ),
          FeatureDetailRow(
            label: l10n.studentRollFieldBirthday,
            value: featureValueOrDash(l10n, info.birthday),
          ),
          _buildSensitiveIdRow(context, info.idNumber),
        ]),
      ),
    ];
  }

  Widget _buildSensitiveIdRow(BuildContext context, String rawIdNumber) {
    final l10n = context.l10n;
    final colorScheme = context.colorScheme;
    final trimmed = rawIdNumber.trim();
    if (trimmed.isEmpty) {
      return FeatureDetailRow(
        label: l10n.studentRollFieldIdNumber,
        value: l10n.featureFieldDash,
      );
    }
    final display = _revealIdNumber
        ? trimmed
        : maskSensitiveIdentifier(trimmed);
    return Semantics(
      hint: _revealIdNumber
          ? l10n.studentRollHideSensitiveHint
          : l10n.studentRollRevealSensitiveHint,
      child: FeatureDetailRow(
        label: l10n.studentRollFieldIdNumber,
        value: display,
        trailing: GlyphIcon(
          _revealIdNumber ? AppGlyphs.eyeOff : AppGlyphs.eye,
          size: 18,
          color: colorScheme.onSurfaceVariant,
        ),
        onPressed: () => setState(() => _revealIdNumber = !_revealIdNumber),
      ),
    );
  }
}
