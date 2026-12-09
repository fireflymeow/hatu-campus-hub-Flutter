import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hatucampushub/data/app/app_providers.dart';
import 'package:hatucampushub/data/app/feature_query.dart';
import 'package:hatucampushub/data/status_alerts/status_alerts.dart';
import 'package:hatucampushub/data/status_alerts/status_alerts_controller.dart';
import 'package:hatucampushub/data/status_alerts/status_alerts_provider.dart';
import 'package:hatucampushub/l10n/l10n.dart';
import 'package:hatucampushub/ui/icons/icons.dart';
import 'package:hatucampushub/ui/page/page_scaffold.dart';
import 'package:hatucampushub/views/features/feature_common.dart';
import 'package:prism_ui/prism_ui.dart';

enum _AlertsTab { warnings, alienations }

class StatusAlertsView extends ConsumerStatefulWidget {
  const StatusAlertsView({super.key});

  @override
  ConsumerState<StatusAlertsView> createState() => _StatusAlertsViewState();
}

class _StatusAlertsViewState extends ConsumerState<StatusAlertsView> {
  var _tab = _AlertsTab.warnings;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    listenSchoolAuthRecovery(ref, () {
      final FeatureQuery<Object?, Object?, Object?>? controller =
          switch (_tab) {
            _AlertsTab.warnings =>
              ref.read(statusWarningsControllerProvider).value,
            _AlertsTab.alienations =>
              ref.read(statusAlienationsControllerProvider).value,
          };
      if (controller != null &&
          controller.issue == ReadIssue.authentication &&
          !controller.loading) {
        controller.refresh();
      }
    });

    final AsyncValue<FeatureQuery<Object?, Object?, Object?>?> activeAsync =
        switch (_tab) {
          _AlertsTab.warnings => ref.watch(statusWarningsControllerProvider),
          _AlertsTab.alienations => ref.watch(
            statusAlienationsControllerProvider,
          ),
        };
    final requiresLogin = ref.watch(
      appStateProvider.select((s) => s.value?.requiresLogin ?? false),
    );
    if (activeAsync.hasError) {
      return PageScaffold(
        title: l10n.featureEntryStatusAlerts,
        body: Builder(
          builder: (context) => Padding(
            padding: EdgeInsets.only(
              top: context.contentTopPadding,
              bottom: context.bottomInset,
            ),
            child: NullStatus(
              label: l10n.featureRestoreFailed,
              illustration: const FeatureIllustration(
                AppGlyphs.warning,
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
        title: l10n.featureEntryStatusAlerts,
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
          title: l10n.featureEntryStatusAlerts,
          subtitle: sourceTime,
          isLoading: busy,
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
                          child: SegmentedControl<_AlertsTab>(
                            value: _tab,
                            segments: [
                              (
                                _AlertsTab.warnings,
                                l10n.statusAlertsWarningsTab,
                              ),
                              (
                                _AlertsTab.alienations,
                                l10n.statusAlertsAlienationsTab,
                              ),
                            ],
                            onChanged: (next) => setState(() => _tab = next),
                          ),
                        ),
                      ),
                      if (activeController is StatusWarningsController)
                        ..._buildWarningsSlivers(
                          context,
                          controller: activeController,
                          requiresLogin: requiresLogin,
                        )
                      else if (activeController is StatusAlienationsController)
                        ..._buildAlienationsSlivers(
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

  List<Widget> _buildWarningsSlivers(
    BuildContext context, {
    required StatusWarningsController controller,
    required bool requiresLogin,
  }) {
    final l10n = context.l10n;
    final items = controller.result;
    final busy = controller.loading;
    final errorText = controller.errorMessage(l10n);
    final authFailure =
        controller.issue == ReadIssue.authentication || requiresLogin;
    final all = items ?? const <StatusWarningItem>[];

    return [
      SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              Chip(
                label: l10n.statusWarningsScopeCurrent,
                selected: controller.query == StatusWarningScope.current,
                onPressed: () => controller.select(StatusWarningScope.current),
              ),
              Chip(
                label: l10n.statusWarningsScopeAll,
                selected: controller.query == StatusWarningScope.all,
                onPressed: () => controller.select(StatusWarningScope.all),
              ),
            ],
          ),
        ),
      ),
      if (items != null && (errorText != null || authFailure))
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
      if (items == null && busy)
        const SliverFillRemaining(
          hasScrollBody: false,
          child: Center(child: ActivityIndicator()),
        )
      else if (items == null && (errorText != null || authFailure))
        SliverFillRemaining(
          hasScrollBody: false,
          child: Center(
            child: IntrinsicHeight(
              child: FeatureErrorStatus(
                glyph: AppGlyphs.warning,
                label: errorText ?? l10n.schoolErrorSessionExpired,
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
                label: l10n.statusWarningsEmpty,
                illustration: const FeatureIllustration(AppGlyphs.warning),
              ),
            ),
          ),
        )
      else
        SliverList.separated(
          itemCount: all.length,
          separatorBuilder: (_, _) => const SizedBox(height: 10),
          itemBuilder: (context, index) {
            final item = all[index];
            return FeatureInfoCard(
              key: ValueKey('warn:$index:${item.warningId}'),
              title: item.semester.isEmpty
                  ? l10n.statusAlertsWarningsTab
                  : item.semester,
              fields: [
                (l10n.statusWarningFieldMajor, item.majorName),
                (l10n.statusWarningFieldResult, item.resultName),
                (l10n.statusWarningFieldTime, item.createdTime),
                if (item.targetName.isNotEmpty)
                  (item.targetName, item.actualValue),
              ],
              onPressed: item.warningId.isEmpty
                  ? null
                  : () => unawaited(
                      showSheet<void>(
                        context: context,
                        builder: (_) => _WarningDetailSheet(
                          controller: controller,
                          item: item,
                        ),
                      ),
                    ),
            );
          },
        ),
    ];
  }

  List<Widget> _buildAlienationsSlivers(
    BuildContext context, {
    required StatusAlienationsController controller,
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
                glyph: AppGlyphs.warning,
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
    final all = items ?? const <StatusAlienationItem>[];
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
                label: l10n.statusAlienationsEmpty,
                illustration: const FeatureIllustration(AppGlyphs.warning),
              ),
            ),
          ),
        )
      else
        SliverList.separated(
          itemCount: all.length,
          separatorBuilder: (_, _) => const SizedBox(height: 10),
          itemBuilder: (context, index) {
            final item = all[index];
            return FeatureInfoCard(
              key: ValueKey('alien:$index:${item.alienationId}'),
              title: item.semesterName.isEmpty
                  ? l10n.statusAlertsAlienationsTab
                  : item.semesterName,
              badge: item.auditState,
              badgeColor: isAlienationApproved(item)
                  ? colorScheme.success
                  : colorScheme.warning,
              fields: [(l10n.statusAlienationFieldType, item.alienationType)],
              onPressed: item.alienationId.isEmpty
                  ? null
                  : () => unawaited(
                      showSheet<void>(
                        context: context,
                        builder: (_) => _AlienationDetailSheet(
                          controller: controller,
                          item: item,
                        ),
                      ),
                    ),
            );
          },
        ),
    ];
  }
}

class _WarningDetailSheet extends StatefulWidget {
  const _WarningDetailSheet({required this.controller, required this.item});

  final StatusWarningsController controller;
  final StatusWarningItem item;

  @override
  State<_WarningDetailSheet> createState() => _WarningDetailSheetState();
}

class _WarningDetailSheetState extends State<_WarningDetailSheet> {
  late Future<StatusWarningDetail?> _future = widget.controller.loadDetail(
    widget.item,
  );

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return PageScaffold(
      title: l10n.statusWarningDetailTitle,
      body: Builder(
        builder: (context) => FutureBuilder<StatusWarningDetail?>(
          future: _future,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: ActivityIndicator());
            }
            if (snapshot.hasError) {
              return Padding(
                padding: EdgeInsets.only(
                  top: context.contentTopPadding,
                  bottom: context.bottomInset,
                ),
                child: NullStatus(
                  label: l10n.featureDetailLoadFailed,
                  illustration: const FeatureIllustration(
                    AppGlyphs.warning,
                    isError: true,
                  ),
                  action: FilledButton(
                    onPressed: () => setState(
                      () => _future = widget.controller.loadDetail(widget.item),
                    ),
                    child: Text(l10n.featureRetrySync),
                  ),
                ),
              );
            }
            final detail = snapshot.data;
            if (detail == null) {
              return Padding(
                padding: EdgeInsets.only(
                  top: context.contentTopPadding,
                  bottom: context.bottomInset,
                ),
                child: NullStatus(
                  label: l10n.featureDetailEmpty,
                  illustration: const FeatureIllustration(AppGlyphs.warning),
                ),
              );
            }
            return SingleChildScrollView(
              padding: context.listInsets.page(
                top: context.contentTopPadding,
                bottom: 20 + context.bottomInset,
              ),
              child: generateGroup([
                FeatureDetailRow(
                  label: l10n.statusWarningFieldName,
                  value: featureValueOrDash(l10n, detail.warningName),
                ),
                FeatureDetailRow(
                  label: l10n.gradesFieldSemester,
                  value: featureValueOrDash(l10n, detail.semester),
                ),
                FeatureDetailRow(
                  label: l10n.statusWarningFieldMajor,
                  value: featureValueOrDash(l10n, detail.majorName),
                ),
                FeatureDetailRow(
                  label: l10n.statusWarningFieldResult,
                  value: featureValueOrDash(l10n, detail.resultName),
                ),
              ]),
            );
          },
        ),
      ),
    );
  }
}

class _AlienationDetailSheet extends StatefulWidget {
  const _AlienationDetailSheet({required this.controller, required this.item});

  final StatusAlienationsController controller;
  final StatusAlienationItem item;

  @override
  State<_AlienationDetailSheet> createState() => _AlienationDetailSheetState();
}

class _AlienationDetailSheetState extends State<_AlienationDetailSheet> {
  late Future<StatusAlienationDetail?> _future = widget.controller.loadDetail(
    widget.item,
  );

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return PageScaffold(
      title: l10n.statusAlienationDetailTitle,
      body: Builder(
        builder: (context) => FutureBuilder<StatusAlienationDetail?>(
          future: _future,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: ActivityIndicator());
            }
            if (snapshot.hasError) {
              return Padding(
                padding: EdgeInsets.only(
                  top: context.contentTopPadding,
                  bottom: context.bottomInset,
                ),
                child: NullStatus(
                  label: l10n.featureDetailLoadFailed,
                  illustration: const FeatureIllustration(
                    AppGlyphs.warning,
                    isError: true,
                  ),
                  action: FilledButton(
                    onPressed: () => setState(
                      () => _future = widget.controller.loadDetail(widget.item),
                    ),
                    child: Text(l10n.featureRetrySync),
                  ),
                ),
              );
            }
            final detail = snapshot.data;
            if (detail == null) {
              return Padding(
                padding: EdgeInsets.only(
                  top: context.contentTopPadding,
                  bottom: context.bottomInset,
                ),
                child: NullStatus(
                  label: l10n.featureDetailEmpty,
                  illustration: const FeatureIllustration(AppGlyphs.warning),
                ),
              );
            }
            return SingleChildScrollView(
              padding: context.listInsets.page(
                top: context.contentTopPadding,
                bottom: 20 + context.bottomInset,
              ),
              child: generateGroup([
                FeatureDetailRow(
                  label: l10n.statusAlienationFieldState,
                  value: featureValueOrDash(l10n, widget.item.auditState),
                ),
                FeatureDetailRow(
                  label: l10n.gradesFieldSemester,
                  value: featureValueOrDash(l10n, detail.semesterName),
                ),
                FeatureDetailRow(
                  label: l10n.statusAlienationFieldType,
                  value: featureValueOrDash(l10n, detail.alienationType),
                ),
                FeatureDetailRow(
                  label: l10n.statusAlienationFieldReason,
                  value: featureValueOrDash(l10n, detail.reason),
                ),
                FeatureDetailRow(
                  label: l10n.statusAlienationFieldNewAcademy,
                  value: featureValueOrDash(l10n, detail.newAcademy),
                ),
                FeatureDetailRow(
                  label: l10n.statusAlienationFieldNewMajor,
                  value: featureValueOrDash(l10n, detail.newMajor),
                ),
                FeatureDetailRow(
                  label: l10n.statusAlienationFieldNewClass,
                  value: featureValueOrDash(l10n, detail.newClass),
                ),
                FeatureDetailRow(
                  label: l10n.statusAlienationFieldNewStatus,
                  value: featureValueOrDash(l10n, detail.newStudentStatus),
                ),
                FeatureDetailRow(
                  label: l10n.statusAlienationFieldNewInSchool,
                  value: featureValueOrDash(l10n, detail.newInSchoolStatus),
                ),
                FeatureDetailRow(
                  label: l10n.statusAlienationFieldOldAcademy,
                  value: featureValueOrDash(l10n, detail.oldAcademy),
                ),
                FeatureDetailRow(
                  label: l10n.statusAlienationFieldOldMajor,
                  value: featureValueOrDash(l10n, detail.oldMajor),
                ),
                FeatureDetailRow(
                  label: l10n.statusAlienationFieldOldClass,
                  value: featureValueOrDash(l10n, detail.oldClass),
                ),
                FeatureDetailRow(
                  label: l10n.statusAlienationFieldOldStatus,
                  value: featureValueOrDash(l10n, detail.oldStudentStatus),
                ),
                FeatureDetailRow(
                  label: l10n.statusAlienationFieldOldInSchool,
                  value: featureValueOrDash(l10n, detail.oldInSchoolStatus),
                ),
              ]),
            );
          },
        ),
      ),
    );
  }
}
