import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hatucampushub/data/core/native_bridge.dart';
import 'package:hatucampushub/data/homework/homework_registry.dart';
import 'package:hatucampushub/data/plugins/extension_executor.dart';
import 'package:hatucampushub/data/plugins/plugin_manager.dart';
import 'package:hatucampushub/data/plugins/plugin_package.dart';
import 'package:hatucampushub/data/plugins/plugin_repo_client.dart';
import 'package:hatucampushub/data/plugins/runtime/plugin_self_tester.dart';
import 'package:hatucampushub/l10n/l10n.dart';
import 'package:hatucampushub/ui/feedback/app_message.dart';
import 'package:hatucampushub/ui/icons/icons.dart';
import 'package:hatucampushub/ui/lists/glyph_list_header.dart';
import 'package:hatucampushub/ui/page/page_scaffold.dart';
import 'package:hatucampushub/views/login/ai_schedule_import_web_view.dart';
import 'package:hatucampushub/views/settings/plugin_permission_labels.dart';
import 'package:prism_ui/prism_ui.dart';

Future<bool> confirmPluginChange(
  BuildContext context,
  WidgetRef ref, {
  required PluginChangePlan Function(InstalledPluginsState) makePlan,
  required Widget Function(InstalledPluginsState, PluginChangePlan) description,
  String? title,
  String? action,
  String? syncHomeworkSuiteId,
  bool destructive = false,
}) async {
  final l10n = context.l10n;
  try {
    final state = await ref.read(installedPluginsProvider.future);
    if (!context.mounted) return false;
    final plan = makePlan(state);
    final confirmed = await showFloatingDialog<bool>(
      context: context,
      child: Builder(
        builder: (dialog) => AlertDialog(
          title: title ?? l10n.pluginsPlanTitle,
          destructive: destructive || plan.disabledSuiteIds.isNotEmpty,
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialog, false),
              child: Text(l10n.uiCancel),
            ),
            if (plan.canApply)
              TextButton(
                onPressed: () => Navigator.pop(dialog, true),
                child: Text(action ?? l10n.actionConfirm),
              ),
          ],
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 8,
            children: [
              description(state, plan),
              if (plan.disabledSuiteIds.isNotEmpty) ...[
                Text(l10n.pluginsPlanAffected),
                for (final id in plan.disabledSuiteIds)
                  Text(state.findById(id)?.name ?? id),
              ],
              if (plan.missingTargets.isNotEmpty) ...[
                Text(l10n.pluginsPlanMissing),
                for (final target in plan.missingTargets) Text(target),
              ],
              if (plan.error case final error?) Text(error),
            ],
          ),
        ),
      ),
    );
    if (!context.mounted || confirmed != true) return false;
    final container = ProviderScope.containerOf(context, listen: false);
    await container.read(installedPluginsProvider.notifier).applyPlan(plan);
    if (syncHomeworkSuiteId case final id?) {
      final suite = container
          .read(installedPluginsProvider)
          .requireValue
          .findById(id);
      if (suite != null && suite.hasHomework) {
        await container.read(homeworkEnabledPluginIdsProvider.future);
        for (final hw in suite.contributes.homeworkProviders) {
          final current = container.read(installedPluginsProvider).requireValue;
          await container
              .read(homeworkEnabledPluginIdsProvider.notifier)
              .setEnabled(
                hw.id,
                current.isSuiteEnabled(id) &&
                    !current.toggleFor(id).disabledHomeworkIds.contains(hw.id),
              );
        }
      }
    }
    return true;
  } on Object catch (error) {
    if (context.mounted) {
      showAppToast(
        context,
        l10n.pluginsPlanFailed(error.toString()),
        level: BannerLevel.error,
      );
    }
    return false;
  }
}

Future<bool> confirmPluginToggle(
  BuildContext context,
  WidgetRef ref,
  String name,
  bool enabled,
  PluginChangePlan Function(InstalledPluginsState) makePlan, {
  String? syncHomeworkSuiteId,
}) {
  final l10n = context.l10n;
  return confirmPluginChange(
    context,
    ref,
    makePlan: makePlan,
    description: (_, _) => Text(
      enabled ? l10n.pluginsPlanEnable(name) : l10n.pluginsPlanDisable(name),
    ),
    destructive: !enabled,
    syncHomeworkSuiteId: syncHomeworkSuiteId,
  );
}

class PluginTagChip extends StatelessWidget {
  const PluginTagChip({super.key, required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    return DecoratedBox(
      decoration: ShapeDecoration(
        color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.72),
        shape: AppShape.xs,
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        child: Text(
          label,
          style: AppTextStyle.caption2
              .of(context)
              .copyWith(color: colorScheme.onSurfaceVariant),
        ),
      ),
    );
  }
}

class PluginStatusPill extends StatelessWidget {
  const PluginStatusPill({
    super.key,
    required this.label,
    this.tone = PluginPillTone.neutral,
  });

  final String label;
  final PluginPillTone tone;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final foreground = switch (tone) {
      PluginPillTone.accent => colorScheme.primary,
      PluginPillTone.success => colorScheme.success,
      PluginPillTone.warning => colorScheme.warning,
      PluginPillTone.error => colorScheme.error,
      PluginPillTone.neutral => colorScheme.onSurfaceVariant,
    };
    final background = switch (tone) {
      PluginPillTone.neutral => colorScheme.surfaceContainerHighest.withValues(
        alpha: 0.65,
      ),
      _ => foreground.withValues(alpha: 0.12),
    };
    return DecoratedBox(
      decoration: ShapeDecoration(color: background, shape: AppShape.full),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        child: Text(
          label,
          style: AppTextStyle.caption2
              .of(context, emphasized: true)
              .copyWith(color: foreground),
        ),
      ),
    );
  }
}

enum PluginPillTone { neutral, accent, success, warning, error }

class PluginEmptyIllustration implements Illustration {
  const PluginEmptyIllustration(this.glyph, {this.isError = false});

  @override
  final Glyph glyph;

  @override
  final bool isError;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PluginEmptyIllustration &&
          glyph == other.glyph &&
          isError == other.isError;

  @override
  int get hashCode => Object.hash(PluginEmptyIllustration, glyph, isError);
}

List<String> buildSuiteContributionLines(
  AppLocalizations l10n,
  HatuPluginSuite suite,
) {
  final lines = <String>[];
  final tt = suite.contributes.timetable;
  if (tt != null) {
    lines.add(l10n.pluginsInstallConfirmTimetableLine(tt.schoolName));
    final notice = tt.noticeBell;
    if (notice != null) {
      lines.add(l10n.pluginsInstallConfirmNoticeLine(notice.title));
    }
  }
  final featureNodes = [
    for (final section in suite.contributes.featureSections) ...section.nodes,
  ];
  if (featureNodes.isNotEmpty) {
    final sampleNames = [for (final node in featureNodes.take(3)) node.title]
        .join(', ');
    lines.add(
      l10n.pluginsInstallConfirmFeaturesLine(featureNodes.length, sampleNames),
    );
  }
  final homeworks = suite.contributes.homeworkProviders;
  if (homeworks.isNotEmpty) {
    final names = [for (final hw in homeworks) hw.name].join(', ');
    lines.add(l10n.pluginsInstallConfirmHomeworkLine(homeworks.length, names));
  }
  final extensions = suite.contributes.extensions;
  if (extensions.isNotEmpty) {
    final labels = [
      for (final ext in extensions)
        '${ext.label} · ${ext.mount.name == 'scheduleMenu' ? l10n.pluginMountScheduleMenu : ext.mount.label}',
    ].join(', ');
    lines.add(
      l10n.pluginsInstallConfirmExtensionsLine(extensions.length, labels),
    );
  }
  return lines;
}

Future<void> showPluginSuiteDetailSheet(
  BuildContext context, {
  required String suiteId,
  required FutureOr<Object?> Function(HatuPluginSuite suite) onConfirmUninstall,
}) {
  return showSheet<void>(
    context: context,
    props: const SheetProps(),
    builder: (_) => PluginSuiteDetailSheet(
      suiteId: suiteId,
      onConfirmUninstall: onConfirmUninstall,
    ),
  );
}

Future<HatuPluginSuite?> showPluginRepoSheet(BuildContext context) {
  return showSheet<HatuPluginSuite>(
    context: context,
    props: const SheetProps(),
    builder: (_) => const PluginRepoSheet(),
  );
}

Future<void> showPluginSelfTestSheet(
  BuildContext context,
  HatuPluginSuite suite, {
  PluginSelfTester? tester,
}) {
  return showSheet<void>(
    context: context,
    props: const SheetProps(),
    builder: (_) => PluginSelfTestSheet(suite: suite, tester: tester),
  );
}

class PluginSuiteDetailSheet extends ConsumerStatefulWidget {
  const PluginSuiteDetailSheet({
    super.key,
    required this.suiteId,
    required this.onConfirmUninstall,
  });

  final String suiteId;
  final FutureOr<Object?> Function(HatuPluginSuite suite) onConfirmUninstall;

  @override
  ConsumerState<PluginSuiteDetailSheet> createState() =>
      _PluginSuiteDetailSheetState();
}

class _PluginSuiteDetailSheetState
    extends ConsumerState<PluginSuiteDetailSheet> {
  var _popScheduled = false;

  void _schedulePopIfMissing() {
    if (_popScheduled || !mounted) return;
    _popScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        Navigator.of(context).maybePop();
      }
    });
  }

  Map<String, Object?> _resolvePreferences(
    HatuPluginSuite suite,
    SuiteToggleConfig toggle,
  ) {
    final resolved = <String, Object?>{};
    for (final field in suite.preferences) {
      if (toggle.preferences.containsKey(field.key)) {
        resolved[field.key] = toggle.preferences[field.key];
      } else if (field.defaultValue != null) {
        resolved[field.key] = field.defaultValue;
      }
    }
    return resolved;
  }

  Future<void> _toggleMasterSuite(HatuPluginSuite suite, bool next) async {
    if (!await confirmPluginToggle(
          context,
          ref,
          suite.name,
          next,
          (s) => s.planSetSuiteEnabled(suite.id, next),
          syncHomeworkSuiteId: suite.id,
        ) ||
        !mounted) {
      return;
    }
    final l10n = context.l10n;
    showAppToast(
      context,
      next
          ? l10n.pluginsSuiteEnabledToast(suite.name)
          : l10n.pluginsSuiteDisabledToast(suite.name),
      level: BannerLevel.info,
    );
  }

  Future<void> _toggleHomeworkProvider(
    HatuPluginSuite suite,
    SuiteToggleConfig toggle,
    HomeworkProviderPluginSpec hw,
    bool next,
  ) async {
    await ref
        .read(installedPluginsProvider.notifier)
        .setHomeworkEnabled(suite.id, hw.id, next);
    await ref.read(homeworkEnabledPluginIdsProvider.future);
    await ref
        .read(homeworkEnabledPluginIdsProvider.notifier)
        .setEnabled(hw.id, toggle.enabled && next);
    if (!mounted) return;
    showAppToast(
      context,
      context.l10n.pluginsDetailToggleUpdatedToast,
      level: BannerLevel.info,
    );
  }

  Future<void> _copySuiteJson(HatuPluginSuite suite) async {
    final formatted = const JsonEncoder.withIndent('  ')
        .convert(suite.toJson());
    await Clipboard.setData(ClipboardData(text: formatted));
    if (!mounted) return;
    showAppToast(
      context,
      context.l10n.pluginsExportCopiedToast,
      level: BannerLevel.success,
    );
  }

  Future<void> _exportSuiteJson(HatuPluginSuite suite) async {
    final formatted = const JsonEncoder.withIndent('  ')
        .convert(suite.toJson());
    final fileName = '${suite.id}-v${suite.version}.hatuplugin';
    final saved = await NativeBridge.saveTextFile(
      fileName: fileName,
      content: formatted,
    );
    if (!mounted || !saved) return;
    showAppToast(
      context,
      context.l10n.pluginsExportSavedToast(fileName),
      level: BannerLevel.success,
    );
  }

  Future<void> _editTextOrNumberPref(
    HatuPluginSuite suite,
    PluginPreferenceField field,
    Object? currentValue,
  ) async {
    final result = await showFloatingDialog<Object?>(
      context: context,
      child: _PreferenceInputDialog(field: field, initialValue: currentValue),
    );
    if (result == null || !mounted) return;
    await ref
        .read(installedPluginsProvider.notifier)
        .updatePreference(suite.id, field.key, result);
    if (!mounted) return;
    showAppToast(
      context,
      context.l10n.pluginsDetailPreferenceSavedToast(field.label),
      level: BannerLevel.success,
    );
  }

  Widget _buildPreferenceRow(
    BuildContext context, {
    required HatuPluginSuite suite,
    required PluginPreferenceField field,
    required Object? currentValue,
  }) {
    final l10n = context.l10n;
    final notifier = ref.read(installedPluginsProvider.notifier);

    switch (field.type) {
      case PluginPreferenceType.boolean:
        final boolValue = currentValue is bool
            ? currentValue
            : (currentValue?.toString().toLowerCase() == 'true');
        return DecorationListItem(
          title: Text(field.label),
          subtitle: field.description.isEmpty ? null : Text(field.description),
          trailing: Switch(
            value: boolValue,
            semanticLabel: field.label,
            onChanged: (next) async {
              await notifier.updatePreference(suite.id, field.key, next);
              if (!mounted) return;
              showAppToast(
                this.context,
                l10n.pluginsDetailPreferenceSavedToast(field.label),
                level: BannerLevel.info,
              );
            },
          ),
        );
      case PluginPreferenceType.select:
        final currentKey = currentValue?.toString() ?? '';
        final currentOption = field.options
            .where((o) => o.value == currentKey)
            .firstOrNull;
        PopupOpen? openMenu;
        return DecorationListItem(
          title: Text(field.label),
          subtitle: field.description.isEmpty ? null : Text(field.description),
          onPressed: () => openMenu?.call(),
          trailing: PopupAnchor(
            targetBuilder: (open) {
              openMenu = open;
              return TextButton(
                onPressed: open,
                style: ButtonStyle.from(
                  foregroundColor: context.colorScheme.onSurfaceVariant,
                  textStyle: context.listTitleStyle,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: 4,
                  children: [
                    Text(currentOption?.label ?? currentKey),
                    const GlyphIcon(AppGlyphs.picker, size: 16),
                  ],
                ),
              );
            },
            popupBuilder: (_) => PopupMenu(
              items: [
                for (final opt in field.options)
                  PopupMenuItem(
                    label: opt.label,
                    checked: opt.value == currentKey,
                    onPressed: () async {
                      await notifier.updatePreference(
                        suite.id,
                        field.key,
                        opt.value,
                      );
                      if (!mounted) return;
                      showAppToast(
                        this.context,
                        l10n.pluginsDetailPreferenceSavedToast(field.label),
                        level: BannerLevel.success,
                      );
                    },
                  ),
              ],
            ),
          ),
        );
      case PluginPreferenceType.text:
      case PluginPreferenceType.number:
        final display = currentValue?.toString() ?? '';
        return DecorationListItem(
          title: Text(field.label),
          subtitle: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 2,
            children: [
              if (field.description.isNotEmpty) Text(field.description),
              if (display.isNotEmpty)
                Text(
                  display,
                  style: AppTextStyle.caption1
                      .of(context)
                      .copyWith(color: context.colorScheme.primary),
                ),
            ],
          ),
          trailing: const GlyphIcon(AppGlyphs.chevronForward),
          onPressed: () =>
              unawaited(_editTextOrNumberPref(suite, field, currentValue)),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colorScheme = context.colorScheme;
    final installedState =
        ref.watch(installedPluginsProvider).value ??
        const InstalledPluginsState.empty();
    final suite = installedState.findById(widget.suiteId);
    if (suite == null) {
      _schedulePopIfMissing();
      return const SizedBox.shrink();
    }

    final toggle = installedState.toggleFor(suite.id);
    final isSuiteEnabled = toggle.enabled;
    final isTimetableActive = installedState.activeTimetableSuiteId == suite.id;
    final notifier = ref.read(installedPluginsProvider.notifier);
    final sessions = ref.watch(homeworkPluginSessionsProvider);
    final sessionsById = {for (final s in sessions) s.manifest.id: s};
    final resolvedPrefs = _resolvePreferences(suite, toggle);
    final tt = suite.contributes.timetable;

    return PageScaffold(
      title: suite.name,
      floatingBar: false,
      // Sheet 的渐隐头部仍会透出正文，必须在视口外预留工具栏并裁切。
      body: AppBarClearance(
        child: ClipRect(
          child: Builder(
            builder: (context) => ListView(
              key: const ValueKey('plugin-detail-list'),
              padding: context.listInsets.page(
                top: infoSectionContentGap,
                bottom: 24 + context.bottomInset,
              ),
              children: [
                _PluginSuiteHeaderCard(
                  suite: suite,
                  enabled: isSuiteEnabled,
                  onChanged: (next) =>
                      unawaited(_toggleMasterSuite(suite, next)),
                ),
                if (suite.effectiveAllowedHosts.isNotEmpty)
                  _PluginAccessSection(
                    title: l10n.pluginsInstallConfirmHosts,
                    glyph: AppGlyphs.link,
                    entries: suite.effectiveAllowedHosts.toList(),
                  ),
                if (suite.permissions.isNotEmpty)
                  _PluginAccessSection(
                    title: l10n.pluginsInstallConfirmPermissions,
                    glyph: AppGlyphs.lock,
                    entries: [
                      for (final perm in suite.permissions)
                        pluginPermissionLabel(l10n, perm),
                    ],
                  ),
                if (tt != null) ...[
                  ListHeader(title: l10n.pluginsDetailTimetableSection),
                  generateGroup([
                    DecorationListItem(
                      title: Text(l10n.pluginsDetailTimetableToggle),
                      subtitle: Text('${tt.schoolName} · ${tt.driver}'),
                      trailing: Switch(
                        value: toggle.timetableEnabled,
                        semanticLabel: l10n.pluginsDetailTimetableToggle,
                        onChanged: (next) => unawaited(() async {
                          if (!await confirmPluginToggle(
                            context,
                            ref,
                            l10n.pluginsDetailTimetableToggle,
                            next,
                            (s) => s.planSetTimetableEnabled(suite.id, next),
                          )) {
                            return;
                          }
                          if (!mounted) return;
                          showAppToast(
                            this.context,
                            l10n.pluginsDetailToggleUpdatedToast,
                            level: BannerLevel.info,
                          );
                        }()),
                      ),
                    ),
                    if (suite.hasNoticeBell)
                      DecorationListItem(
                        title: Text(l10n.pluginsDetailNoticeBellToggle),
                        subtitle: Text(tt.noticeBell!.title),
                        trailing: Switch(
                          value: toggle.noticeBellEnabled,
                          semanticLabel: l10n.pluginsDetailNoticeBellToggle,
                          onChanged: (next) => unawaited(() async {
                            await notifier.setNoticeBellEnabled(suite.id, next);
                            if (!mounted) return;
                            showAppToast(
                              this.context,
                              l10n.pluginsDetailToggleUpdatedToast,
                              level: BannerLevel.info,
                            );
                          }()),
                        ),
                      ),
                  ]),
                  if (!isTimetableActive || tt.driver == 'aischedule_js') ...[
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        if (!isTimetableActive)
                          TonalButton(
                            key: ValueKey((
                              'activeTimetable',
                              isSuiteEnabled && toggle.timetableEnabled,
                            )),
                            size: TonalButtonSize.compact,
                            label: l10n.pluginsActionSetActiveTimetable,
                            onPressed:
                                (isSuiteEnabled && toggle.timetableEnabled)
                                ? () => unawaited(() async {
                                    if (!await confirmPluginChange(
                                      context,
                                      ref,
                                      makePlan: (s) =>
                                          s.planSelectTimetableSuite(suite.id),
                                      title:
                                          l10n.pluginsActionSetActiveTimetable,
                                      description: (_, _) => Text(suite.name),
                                    )) {
                                      return;
                                    }
                                    if (!mounted) return;
                                    showAppToast(
                                      this.context,
                                      l10n.pluginsTimetableSelectedToast(
                                        suite.name,
                                      ),
                                      level: BannerLevel.success,
                                    );
                                  }())
                                : null,
                          ),
                        if (tt.driver == 'aischedule_js')
                          FilledButton(
                            onPressed: () => unawaited(
                              BaseNavigator.push<bool>(
                                context,
                                AiScheduleImportWebView(suite: suite),
                              ),
                            ),
                            child: Text(l10n.pluginsActionAiScheduleExtract),
                          ),
                      ],
                    ),
                  ],
                ],
                if (suite.hasFeatures) ...[
                  GlyphListHeader(
                    key: const ValueKey('plugin-feature-groups-header'),
                    glyph: HatuGlyphs.grid2x2,
                    title: l10n.pluginsDetailFeaturesSection,
                  ),
                  for (final (index, section)
                      in suite.contributes.featureSections.indexed) ...[
                    Padding(
                      key: ValueKey(
                        'plugin-feature-section-header-${section.id}',
                      ),
                      padding: EdgeInsets.fromLTRB(
                        context.listInsets.leading,
                        index == 0 ? 0 : infoSectionSpacing,
                        context.listInsets.leading,
                        listHeaderGap,
                      ),
                      child: Row(
                        spacing: 6,
                        children: [
                          GlyphIcon(
                            PluginExtensionExecutor.glyphFor(section.id),
                            size: footnoteGlyphSize,
                            color: colorScheme.onSurfaceVariant,
                          ),
                          Expanded(
                            child: Text(
                              section.title,
                              style: AppTextStyle.caption1
                                  .of(context, emphasized: true)
                                  .copyWith(
                                    color: colorScheme.onSurfaceVariant,
                                  ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    generateGroup([
                      for (final node in section.nodes)
                        DecorationListItem(
                          leading: GlyphIcon(
                            PluginExtensionExecutor.glyphFor(node.glyph),
                          ),
                          title: Text(node.title),
                          minHeight: 48,
                          subtitle: Text(
                            node.template.label,
                            style: AppTextStyle.caption1
                                .of(context)
                                .copyWith(color: colorScheme.onSurfaceVariant),
                          ),
                          trailing: Switch(
                            value: !toggle.disabledFeatureNodeIds.contains(
                              node.id,
                            ),
                            semanticLabel: node.title,
                            onChanged: (next) => unawaited(() async {
                              if (!await confirmPluginToggle(
                                context,
                                ref,
                                node.title,
                                next,
                                (s) => s.planSetFeatureNodeEnabled(
                                  suite.id,
                                  node.id,
                                  next,
                                ),
                              )) {
                                return;
                              }
                              if (!mounted) return;
                              showAppToast(
                                this.context,
                                l10n.pluginsDetailToggleUpdatedToast,
                                level: BannerLevel.info,
                              );
                            }()),
                          ),
                        ),
                    ]),
                  ],
                ],
                if (suite.hasHomework) ...[
                  ListHeader(title: l10n.pluginsDetailHomeworkSection),
                  generateGroup([
                    for (final hw in suite.contributes.homeworkProviders)
                      DecorationListItem(
                        title: Text(hw.name),
                        subtitle: Text(
                          l10n.pluginsDetailHomeworkStatusTemplate(
                            (sessionsById[hw.id]?.isLoggedIn ?? false)
                                ? l10n.pluginsHomeworkLoggedIn
                                : l10n.pluginsHomeworkLoggedOut,
                            hw.driver.label,
                          ),
                        ),
                        trailing: Switch(
                          value: !toggle.disabledHomeworkIds.contains(hw.id),
                          semanticLabel: hw.name,
                          onChanged: (next) => unawaited(
                            _toggleHomeworkProvider(suite, toggle, hw, next),
                          ),
                        ),
                      ),
                  ]),
                ],
                if (suite.hasExtensions) ...[
                  ListHeader(title: l10n.pluginsDetailExtensionsSection),
                  generateGroup([
                    for (final ext in suite.contributes.extensions)
                      DecorationListItem(
                        alignment: ListRowAlignment.top,
                        leading: GlyphIcon(
                          PluginExtensionExecutor.glyphFor(ext.iconName),
                        ),
                        title: Text(ext.label),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          spacing: 8,
                          children: [
                            Text('${ext.mount.label} · ${ext.action.label}'),
                            TonalButton(
                              size: TonalButtonSize.compact,
                              glyph: AppGlyphs.bolt,
                              label: l10n.pluginsDetailExtensionRunNow,
                              onPressed: () => unawaited(
                                PluginExtensionExecutor.execute(
                                  context,
                                  ref,
                                  ActiveExtensionItem(
                                    suite: suite,
                                    spec: ext,
                                    suitePreferences: resolvedPrefs,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        trailing: Switch(
                          value: !toggle.disabledExtensionIds.contains(ext.id),
                          semanticLabel: ext.label,
                          onChanged: (next) => unawaited(() async {
                            await notifier.setExtensionEnabled(
                              suite.id,
                              ext.id,
                              next,
                            );
                            if (!mounted) return;
                            showAppToast(
                              this.context,
                              l10n.pluginsDetailToggleUpdatedToast,
                              level: BannerLevel.info,
                            );
                          }()),
                        ),
                      ),
                  ]),
                ],
                if (suite.preferences.isNotEmpty) ...[
                  ListHeader(title: l10n.pluginsDetailPreferencesSection),
                  generateGroup([
                    for (final field in suite.preferences)
                      _buildPreferenceRow(
                        context,
                        suite: suite,
                        field: field,
                        currentValue: resolvedPrefs[field.key],
                      ),
                  ]),
                ],
                const SizedBox(height: 16),
                generateGroup([
                  DecorationListItem(
                    leading: const GlyphIcon(AppGlyphs.verified),
                    title: Text(l10n.pluginsActionSelfTest),
                    trailing: const GlyphIcon(AppGlyphs.chevronForward),
                    onPressed: () =>
                        unawaited(showPluginSelfTestSheet(context, suite)),
                  ),
                  DecorationListItem(
                    leading: const GlyphIcon(AppGlyphs.copy),
                    title: Text(l10n.pluginsActionCopyJson),
                    onPressed: () => unawaited(_copySuiteJson(suite)),
                  ),
                  DecorationListItem(
                    leading: const GlyphIcon(AppGlyphs.export),
                    title: Text(l10n.pluginsActionExportJson),
                    onPressed: () => unawaited(_exportSuiteJson(suite)),
                  ),
                  if (!suite.builtIn)
                    DecorationListItem(
                      leading: GlyphIcon(
                        AppGlyphs.delete,
                        color: colorScheme.error,
                      ),
                      title: Text(
                        l10n.pluginsActionUninstall,
                        style: AppTextStyle.body
                            .of(context)
                            .copyWith(color: colorScheme.error),
                      ),
                      onPressed: () => unawaited(
                        Future<void>.sync(
                          () => widget.onConfirmUninstall(suite),
                        ),
                      ),
                    ),
                ]),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PluginSuiteHeaderCard extends StatelessWidget {
  const _PluginSuiteHeaderCard({
    required this.suite,
    required this.enabled,
    required this.onChanged,
  });

  final HatuPluginSuite suite;
  final bool enabled;
  final ValueChanged<bool> onChanged;

  Glyph get _glyph => switch (suite.type) {
    HatuPluginType.academic => HatuGlyphs.graduationCap,
    HatuPluginType.homework => HatuGlyphs.clipboardCheck,
    HatuPluginType.feature => HatuGlyphs.grid2x2,
  };

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colorScheme = context.colorScheme;
    return Card(
      key: const ValueKey('plugin-suite-summary-card'),
      radius: AppCorner.lg,
      inert: true,
      padding: EdgeInsets.zero,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: figureCardPadding,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 12,
              children: [
                DecoratedBox(
                  decoration: ShapeDecoration(
                    color: colorScheme.surfaceContainerHighest.withValues(
                      alpha: 0.62,
                    ),
                    shape: AppShape.md,
                  ),
                  child: SizedBox(
                    width: 40,
                    height: 40,
                    child: Center(
                      child: GlyphIcon(
                        _glyph,
                        size: 22,
                        color: colorScheme.primary,
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 3,
                    children: [
                      Text(
                        suite.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyle.headline
                            .of(context, emphasized: true)
                            .copyWith(color: colorScheme.onSurface),
                      ),
                      Text(
                        '${l10n.pluginsInstallConfirmId} · ${suite.id}',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyle.caption1
                            .of(context)
                            .copyWith(color: colorScheme.onSurfaceVariant),
                      ),
                      Text(
                        l10n.pluginsMetaTemplate(suite.author, suite.version),
                        style: AppTextStyle.caption1
                            .of(context)
                            .copyWith(color: colorScheme.onSurfaceVariant),
                      ),
                      if (suite.description.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 5),
                          child: Text(
                            suite.description,
                            style: AppTextStyle.footnote
                                .of(context)
                                .copyWith(color: colorScheme.onSurface),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const Padding(
            padding: EdgeInsetsDirectional.only(start: 16),
            child: Divider(height: 1, thickness: 1),
          ),
          Padding(
            key: const ValueKey('plugin-suite-master-row'),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: Row(
              spacing: 16,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 2,
                    children: [
                      Text(
                        l10n.pluginsDetailMasterTitle,
                        style: AppTextStyle.body
                            .of(context, emphasized: true)
                            .copyWith(color: colorScheme.onSurface),
                      ),
                      Text(
                        l10n.pluginsDetailMasterSubtitle,
                        style: AppTextStyle.footnote
                            .of(context)
                            .copyWith(color: colorScheme.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
                Switch(
                  value: enabled,
                  semanticLabel: suite.name,
                  onChanged: onChanged,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PluginAccessSection extends StatelessWidget {
  const _PluginAccessSection({
    required this.title,
    required this.glyph,
    required this.entries,
  });

  final String title;
  final Glyph glyph;
  final List<String> entries;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: infoSectionSpacing),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: infoSectionContentGap,
        children: [
          Padding(
            padding: EdgeInsets.symmetric(
              horizontal: context.listInsets.leading,
            ),
            child: Semantics(
              header: true,
              child: Row(
                spacing: infoSectionContentGap,
                children: [
                  GlyphIcon(glyph, color: context.colorScheme.primary),
                  Expanded(
                    child: Text(
                      title,
                      style: AppTextStyle.headline.of(
                        context,
                        emphasized: true,
                      ),
                    ),
                  ),
                  Text(
                    entries.length.toString(),
                    style: AppTextStyle.caption1
                        .of(context)
                        .copyWith(color: context.colorScheme.onSurfaceVariant),
                  ),
                ],
              ),
            ),
          ),
          Card(
            inert: true,
            radius: AppCorner.lg,
            padding: figureCardPadding,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: infoSectionContentGap,
              children: [
                for (final entry in entries)
                  Text(entry, style: AppTextStyle.footnote.of(context)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class PluginRepoSheet extends ConsumerStatefulWidget {
  const PluginRepoSheet({super.key});

  @override
  ConsumerState<PluginRepoSheet> createState() => _PluginRepoSheetState();
}

class _PluginRepoSheetState extends ConsumerState<PluginRepoSheet> {
  final _urlController = TextEditingController();
  final _indexes = <String, PluginRepoIndex>{};
  String? _selectedRepoUrl;
  String? _errorText;
  String? _downloadingUrl;
  var _adding = false;
  var _loadingIndex = false;
  var _initialFetchAttempted = false;

  @override
  void dispose() {
    _urlController.dispose();
    super.dispose();
  }

  Future<void> _fetchIndex(String url) async {
    if (_loadingIndex) return;
    setState(() {
      _loadingIndex = true;
      _errorText = null;
      _selectedRepoUrl = url;
    });
    try {
      final index = await PluginRepoClient().fetchRepositoryIndex(url);
      if (!mounted) return;
      setState(() => _indexes[url] = index);
      await ref
          .read(installedPluginsProvider.notifier)
          .addRepository(
            PluginRepositorySource(
              url: index.url,
              name: index.name,
              lastCheckedAt: DateTime.now().millisecondsSinceEpoch,
            ),
          );
    } on Object catch (error) {
      if (!mounted) return;
      setState(
        () =>
            _errorText = context.l10n.pluginsRepoFetchFailed(error.toString()),
      );
    } finally {
      if (mounted) {
        setState(() => _loadingIndex = false);
      }
    }
  }

  Future<void> _addRepository() async {
    final l10n = context.l10n;
    final url = _urlController.text.trim();
    if (!isValidHttpsUrl(url)) {
      setState(() => _errorText = l10n.pluginsUrlInvalid);
      return;
    }
    setState(() {
      _adding = true;
      _errorText = null;
    });
    try {
      final index = await PluginRepoClient().fetchRepositoryIndex(url);
      await ref
          .read(installedPluginsProvider.notifier)
          .addRepository(
            PluginRepositorySource(
              url: index.url,
              name: index.name,
              lastCheckedAt: DateTime.now().millisecondsSinceEpoch,
            ),
          );
      if (!mounted) return;
      _urlController.clear();
      setState(() {
        _indexes[index.url] = index;
        _selectedRepoUrl = index.url;
      });
      showAppToast(
        context,
        l10n.pluginsRepoAddedToast(index.name),
        level: BannerLevel.success,
      );
    } on Object catch (error) {
      if (!mounted) return;
      setState(
        () => _errorText = l10n.pluginsRepoFetchFailed(error.toString()),
      );
    } finally {
      if (mounted) {
        setState(() => _adding = false);
      }
    }
  }

  Future<void> _removeRepository(String url) async {
    await ref.read(installedPluginsProvider.notifier).removeRepository(url);
    if (!mounted) return;
    setState(() {
      _indexes.remove(url);
      if (_selectedRepoUrl == url) {
        _selectedRepoUrl = null;
      }
    });
  }

  Future<void> _downloadEntry(PluginRepoIndexEntry entry) async {
    if (_downloadingUrl != null) return;
    setState(() {
      _downloadingUrl = entry.downloadUrl;
      _errorText = null;
    });
    try {
      final suite = await PluginRepoClient().fetchPackageFromUrl(
        entry.downloadUrl,
        expectedSha256: entry.sha256,
      );
      if (!mounted) return;
      Navigator.of(context).pop(suite);
    } on Object catch (error) {
      if (!mounted) return;
      setState(
        () => _errorText = context.l10n.pluginsUrlDownloadFailed(
          error.toString(),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _downloadingUrl = null);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colorScheme = context.colorScheme;
    final repos = ref.watch(pluginRepositoriesProvider);
    final installedState =
        ref.watch(installedPluginsProvider).value ??
        const InstalledPluginsState.empty();

    if (!_initialFetchAttempted && repos.isNotEmpty) {
      _initialFetchAttempted = true;
      final firstUrl = _selectedRepoUrl ?? repos.first.url;
      _selectedRepoUrl ??= firstUrl;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !_indexes.containsKey(firstUrl)) {
          unawaited(_fetchIndex(firstUrl));
        }
      });
    }

    final activeRepo =
        repos.where((r) => r.url == _selectedRepoUrl).firstOrNull ??
        repos.firstOrNull;
    final activeIndex = activeRepo == null ? null : _indexes[activeRepo.url];
    final canAdd = !_adding && _urlController.text.trim().isNotEmpty;

    return PageScaffold(
      title: l10n.pluginsRepoSheetTitle,
      body: Builder(
        builder: (context) => ListView(
          padding: context.listInsets.page(
            top: context.contentTopPadding,
            bottom: 24 + context.bottomInset,
          ),
          children: [
            Text(
              l10n.pluginsRepoAddHint,
              style: AppTextStyle.footnote
                  .of(context)
                  .copyWith(color: colorScheme.onSurfaceVariant),
            ),
            const SizedBox(height: 10),
            Row(
              spacing: 8,
              children: [
                Expanded(
                  child: TextField(
                    controller: _urlController,
                    autocorrect: false,
                    enableSuggestions: false,
                    keyboardType: TextInputType.url,
                    decoration: InputDecoration(
                      hintText: l10n.pluginsRepoUrlHint,
                    ),
                    onChanged: (_) => setState(() {}),
                    onSubmitted: (_) {
                      if (canAdd) unawaited(_addRepository());
                    },
                  ),
                ),
                FilledButton(
                  key: ValueKey(canAdd),
                  onPressed: canAdd ? () => unawaited(_addRepository()) : null,
                  child: Text(l10n.pluginsRepoAddAction),
                ),
              ],
            ),
            if (_errorText != null) ...[
              const SizedBox(height: 8),
              Text(
                _errorText!,
                style: AppTextStyle.footnote
                    .of(context)
                    .copyWith(color: colorScheme.error),
              ),
            ],
            const SizedBox(height: 16),
            if (repos.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 24),
                child: NullStatus(
                  illustration: const PluginEmptyIllustration(
                    AppGlyphs.cloudDownload,
                  ),
                  label: l10n.pluginsRepoEmptyTitle,
                  description: l10n.pluginsRepoEmptyDesc,
                ),
              )
            else ...[
              generateGroup([
                for (final repo in repos)
                  DecorationListItem(
                    title: Text(repo.name),
                    subtitle: Text(repo.url),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      spacing: 4,
                      children: [
                        if (activeRepo?.url == repo.url)
                          IconButton(
                            key: ValueKey(('refresh', !_loadingIndex)),
                            tooltip: l10n.pluginsRepoRefreshAction,
                            onPressed: _loadingIndex
                                ? null
                                : () => unawaited(_fetchIndex(repo.url)),
                            icon: const GlyphIcon(AppGlyphs.refresh),
                          ),
                        TextButton(
                          onPressed: () =>
                              unawaited(_removeRepository(repo.url)),
                          style: ButtonStyle.from(
                            foregroundColor: colorScheme.error,
                          ),
                          child: Text(l10n.pluginsRepoRemoveAction),
                        ),
                      ],
                    ),
                    onPressed: () => unawaited(_fetchIndex(repo.url)),
                  ),
              ]),
              const SizedBox(height: 16),
              if (_loadingIndex && activeIndex == null)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 24),
                  child: Center(child: ActivityIndicator()),
                )
              else if (activeIndex != null) ...[
                ListHeader(
                  title: l10n.pluginsRepoCountSummary(
                    activeIndex.plugins.length,
                  ),
                ),
                if (activeIndex.plugins.isEmpty)
                  Text(
                    l10n.pluginsRepoEmptyEntries,
                    style: AppTextStyle.footnote
                        .of(context)
                        .copyWith(color: colorScheme.onSurfaceVariant),
                  )
                else
                  for (final (idx, entry) in activeIndex.plugins.indexed) ...[
                    if (idx > 0) const SizedBox(height: 10),
                    _RepoEntryCard(
                      entry: entry,
                      installed: installedState.findById(entry.id),
                      busy: _downloadingUrl == entry.downloadUrl,
                      disabled: _downloadingUrl != null,
                      onInstall: () => unawaited(_downloadEntry(entry)),
                    ),
                  ],
              ],
            ],
          ],
        ),
      ),
    );
  }
}

class _RepoEntryCard extends StatelessWidget {
  const _RepoEntryCard({
    required this.entry,
    required this.installed,
    required this.busy,
    required this.disabled,
    required this.onInstall,
  });

  final PluginRepoIndexEntry entry;
  final HatuPluginSuite? installed;
  final bool busy;
  final bool disabled;
  final VoidCallback onInstall;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colorScheme = context.colorScheme;
    final hasUpdate =
        installed != null &&
        PluginRepoClient.hasNewerVersion(installed!.version, entry.version);
    final isUpToDate = installed != null && !hasUpdate;
    final canTapAction = !disabled && !busy && !isUpToDate;

    return Card(
      radius: AppCorner.lg,
      padding: figureCardPadding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 8,
        children: [
          Row(
            spacing: 8,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 2,
                  children: [
                    Text(
                      entry.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyle.headline
                          .of(context)
                          .copyWith(color: colorScheme.onSurface),
                    ),
                    Text(
                      l10n.pluginsMetaTemplate(entry.author, entry.version),
                      style: AppTextStyle.caption1
                          .of(context)
                          .copyWith(color: colorScheme.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
              if (hasUpdate)
                PluginStatusPill(
                  label: l10n.pluginsRepoUpdateAvailable(entry.version),
                  tone: PluginPillTone.accent,
                )
              else if (isUpToDate)
                PluginStatusPill(
                  label:
                      '${l10n.pluginsRepoInstalledTag} · ${l10n.pluginsRepoUpToDate(installed!.version)}',
                  tone: PluginPillTone.success,
                ),
            ],
          ),
          if (entry.summary != null && entry.summary!.isNotEmpty ||
              entry.description.isNotEmpty)
            Text(
              entry.summary ?? entry.description,
              style: AppTextStyle.footnote
                  .of(context)
                  .copyWith(color: colorScheme.onSurfaceVariant),
            ),
          if (entry.contributesSummary.isNotEmpty)
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final tag in entry.contributesSummary)
                  PluginTagChip(label: tag),
              ],
            ),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              if (busy)
                const ActivityIndicator()
              else
                FilledButton(
                  key: ValueKey((entry.id, canTapAction)),
                  onPressed: canTapAction ? onInstall : null,
                  child: Text(
                    hasUpdate
                        ? l10n.pluginsRepoUpgradeAction
                        : isUpToDate
                        ? l10n.pluginsRepoInstalledTag
                        : l10n.pluginsRepoInstallAction,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class PluginSelfTestSheet extends StatefulWidget {
  const PluginSelfTestSheet({super.key, required this.suite, this.tester});

  final HatuPluginSuite suite;
  final PluginSelfTester? tester;

  @override
  State<PluginSelfTestSheet> createState() => _PluginSelfTestSheetState();
}

class _PluginSelfTestSheetState extends State<PluginSelfTestSheet> {
  PluginSelfTestReport? _report;
  var _running = true;

  @override
  void initState() {
    super.initState();
    unawaited(_runTests(notifyOnPass: false));
  }

  Future<void> _runTests({required bool notifyOnPass}) async {
    setState(() => _running = true);
    final tester = widget.tester ?? PluginSelfTester();
    final report = await tester.run(widget.suite);
    if (!mounted) return;
    setState(() {
      _report = report;
      _running = false;
    });
    if (notifyOnPass && report.allPassed && !report.hasWarnings) {
      showAppToast(
        context,
        context.l10n.pluginsSelfTestAllPassedToast,
        level: BannerLevel.success,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colorScheme = context.colorScheme;
    final report = _report;

    return PageScaffold(
      title: l10n.pluginsSelfTestTitle(widget.suite.name),
      actions: [
        IconButton(
          key: ValueKey(!_running),
          tooltip: l10n.pluginsSelfTestRerun,
          onPressed: _running
              ? null
              : () => unawaited(_runTests(notifyOnPass: true)),
          icon: const BarItemGlyph(child: GlyphIcon(AppGlyphs.refresh)),
        ),
      ],
      body: Builder(
        builder: (context) => ListView(
          padding: context.listInsets.page(
            top: context.contentTopPadding,
            bottom: 24 + context.bottomInset,
          ),
          children: [
            if (_running)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 32),
                child: Column(
                  spacing: 12,
                  children: [
                    const ActivityIndicator(),
                    Text(
                      l10n.pluginsSelfTestRunning,
                      style: AppTextStyle.footnote
                          .of(context)
                          .copyWith(color: colorScheme.onSurfaceVariant),
                    ),
                  ],
                ),
              )
            else if (report != null) ...[
              generateGroup([
                for (final item in report.items)
                  DecorationListItem(
                    alignment: ListRowAlignment.top,
                    title: Row(
                      spacing: 8,
                      children: [
                        Expanded(child: Text(item.label)),
                        PluginStatusPill(
                          label: item.warningOnly
                              ? l10n.pluginsSelfTestWarnPill
                              : item.passed
                              ? l10n.pluginsSelfTestPassPill
                              : l10n.pluginsSelfTestFailPill,
                          tone: item.warningOnly
                              ? PluginPillTone.warning
                              : item.passed
                              ? PluginPillTone.success
                              : PluginPillTone.error,
                        ),
                      ],
                    ),
                    subtitle: Text(item.detail),
                  ),
              ]),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  FilledButton(
                    key: ValueKey(('rerun', !_running)),
                    onPressed: _running
                        ? null
                        : () => unawaited(_runTests(notifyOnPass: true)),
                    child: Text(l10n.pluginsSelfTestRerun),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _PreferenceInputDialog extends StatefulWidget {
  const _PreferenceInputDialog({
    required this.field,
    required this.initialValue,
  });

  final PluginPreferenceField field;
  final Object? initialValue;

  @override
  State<_PreferenceInputDialog> createState() => _PreferenceInputDialogState();
}

class _PreferenceInputDialogState extends State<_PreferenceInputDialog> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.initialValue?.toString() ?? '',
  );
  String? _errorText;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final l10n = context.l10n;
    final raw = _controller.text.trim();
    if (widget.field.type == PluginPreferenceType.number) {
      final parsed = num.tryParse(raw);
      if (parsed == null) {
        setState(() => _errorText = l10n.pluginsDetailPreferenceNumberError);
        return;
      }
      final Object numValue = parsed == parsed.toInt()
          ? parsed.toInt()
          : parsed.toDouble();
      Navigator.of(context).pop(numValue);
      return;
    }
    Navigator.of(context).pop(raw);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return AlertDialog(
      title: widget.field.label,
      hasFields: true,
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.uiCancel),
        ),
        TextButton(
          onPressed: _submit,
          child: Text(l10n.pluginsDetailPreferenceSave),
        ),
      ],
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 8,
        children: [
          if (widget.field.description.isNotEmpty)
            Text(
              widget.field.description,
              style: AppTextStyle.footnote
                  .of(context)
                  .copyWith(color: context.colorScheme.onSurfaceVariant),
            ),
          TextField(
            controller: _controller,
            autofocus: true,
            keyboardType: widget.field.type == PluginPreferenceType.number
                ? const TextInputType.numberWithOptions(
                    decimal: true,
                    signed: true,
                  )
                : TextInputType.text,
            onSubmitted: (_) => _submit(),
          ),
          if (_errorText != null)
            Text(
              _errorText!,
              style: AppTextStyle.caption1
                  .of(context)
                  .copyWith(color: context.colorScheme.error),
            ),
        ],
      ),
    );
  }
}
