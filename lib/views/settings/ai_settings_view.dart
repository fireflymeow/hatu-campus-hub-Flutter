import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hatucampushub/data/ai/ai_client.dart';
import 'package:hatucampushub/data/ai/ai_harness_approval.dart';
import 'package:hatucampushub/data/ai/ai_models.dart';
import 'package:hatucampushub/data/ai/ai_provider_presets.dart';
import 'package:hatucampushub/data/ai/ai_providers.dart';
import 'package:hatucampushub/data/library/library_browser_store.dart';
import 'package:hatucampushub/data/schedule/schedule_provider.dart';
import 'package:hatucampushub/l10n/l10n.dart';
import 'package:hatucampushub/ui/feedback/app_message.dart';
import 'package:hatucampushub/ui/icons/icons.dart';
import 'package:hatucampushub/ui/page/page_scaffold.dart';
import 'package:hatucampushub/views/settings/settings_list.dart';
import 'package:prism_ui/prism_ui.dart';

final _whitespacePattern = RegExp(r'\s');
final _digitsOnlyPattern = RegExp(r'[^0-9]');

/// 向导步骤切换的通用内容切换时长，与 app 层其他 `AnimatedSwitcher` 保持一致。
const _stepSwitchDuration = Duration(milliseconds: 220);

/// AI 接口配置主页：展示当前使用模型、按供应商分组的模型列表、测速与两步 SOP 添加流程。
class AiSettingsView extends ConsumerStatefulWidget {
  const AiSettingsView({super.key});

  @override
  ConsumerState<AiSettingsView> createState() => _AiSettingsViewState();
}

class _AiSettingsViewState extends ConsumerState<AiSettingsView> {
  final _testingKeys = <String>{};

  String _modelKey(String providerId, String modelId) =>
      '$providerId::$modelId';

  void _invalidateScheduleImport() {
    ref.invalidate(scheduleAiConfiguredProvider);
  }

  Future<void> _openPresetPicker() async {
    final selection = await showFormSheet<_PresetSelection>(
      context: context,
      props: const SheetProps(detents: [0.68, 0.9]),
      builder: (_) => const _AiProviderPresetSheet(),
    );
    if (!mounted || selection == null) return;
    await _openWizard(preset: selection.preset);
  }

  Future<void> _openWizard({
    AiProviderPreset? preset,
    AiProviderConfig? existing,
  }) async {
    String? existingKey;
    if (existing != null) {
      existingKey = await ref
          .read(aiSettingsProvider.notifier)
          .readApiKey(existing);
      if (!mounted) return;
    }
    final saved = await BaseNavigator.push<bool>(
      context,
      _AiProviderWizardPage(
        preset: preset,
        existingProvider: existing,
        existingApiKey: existingKey,
      ),
    );
    if (saved == true && mounted) {
      _invalidateScheduleImport();
    }
  }

  Future<void> _selectActiveModel(
    AiProviderConfig provider,
    AiModelConfig model,
  ) async {
    await ref
        .read(aiSettingsProvider.notifier)
        .selectActiveModel(provider.id, model.id);
    if (!mounted) return;
    _invalidateScheduleImport();
    showAppToast(
      context,
      context.l10n.aiSettingsSwitched(model.effectiveDisplayName),
      level: BannerLevel.success,
    );
  }

  Future<void> _testModel(
    AiProviderConfig provider,
    AiModelConfig model,
  ) async {
    final key = _modelKey(provider.id, model.id);
    if (_testingKeys.contains(key)) return;
    setState(() => _testingKeys.add(key));
    try {
      final notifier = ref.read(aiSettingsProvider.notifier);
      final apiKey = await notifier.readApiKey(provider);
      if (!mounted) return;
      if (apiKey == null || apiKey.trim().isEmpty) {
        showAppToast(
          context,
          context.l10n.aiSettingsMissingKey,
          level: BannerLevel.warning,
        );
        return;
      }
      final result = await ref
          .read(aiClientProvider)
          .testModel(provider: provider, model: model, apiKey: apiKey);
      if (!mounted) return;
      final applied = await notifier.updateModelTestResult(
        provider,
        model,
        testedApiKey: apiKey,
        ok: result.ok,
        latencyMs: result.latencyMs,
      );
      if (!mounted || !applied) return;
      showAppToast(
        context,
        result.ok
            ? context.l10n.aiSettingsTestOk(
                model.effectiveDisplayName,
                result.latencyMs,
              )
            : context.l10n.aiSettingsTestFailed(
                model.effectiveDisplayName,
                result.message,
              ),
        level: result.ok ? BannerLevel.success : BannerLevel.error,
      );
    } finally {
      if (mounted) {
        setState(() => _testingKeys.remove(key));
      }
    }
  }

  Future<void> _editModel(
    AiProviderConfig provider, {
    AiModelConfig? existing,
  }) async {
    final outcome = await showFormSheet<_ModelEditOutcome>(
      context: context,
      props: const SheetProps(detents: [0.82, 0.94]),
      builder: (_) => _AiModelEditorSheet(
        provider: provider,
        capabilities: aiProviderCapabilitiesOf(provider),
        existing: existing,
        allowDelete: existing != null,
      ),
    );
    if (!mounted || outcome == null) return;
    final notifier = ref.read(aiSettingsProvider.notifier);
    if (outcome.deleted && existing != null) {
      await notifier.removeModel(provider.id, existing.id);
      _invalidateScheduleImport();
      if (!mounted) return;
      showAppToast(
        context,
        context.l10n.aiSettingsRemovedModel(existing.effectiveDisplayName),
        level: BannerLevel.info,
      );
      return;
    }
    if (outcome.model != null) {
      try {
        await notifier.upsertModel(
          provider.id,
          outcome.model!,
          previousModelId: existing?.id,
          requireNew: existing == null,
        );
      } on AiModelIdConflict {
        if (!mounted) return;
        showAppToast(
          context,
          context.l10n.aiSettingsDuplicateModelId,
          level: BannerLevel.warning,
        );
        return;
      }
      _invalidateScheduleImport();
      if (!mounted) return;
      showAppToast(
        context,
        existing == null
            ? context.l10n.aiSettingsAddedModel(
                outcome.model!.effectiveDisplayName,
              )
            : context.l10n.aiSettingsUpdatedModel(
                outcome.model!.effectiveDisplayName,
              ),
        level: BannerLevel.success,
      );
    }
  }

  Future<void> _confirmDeleteProvider(AiProviderConfig provider) async {
    final confirmed = await showFloatingDialog<bool>(
      context: context,
      child: Builder(
        builder: (dialogContext) => AlertDialog(
          title: context.l10n.aiSettingsDeleteProvider,
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: Text(context.l10n.aiSettingsCancel),
            ),
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              style: ButtonStyle.from(
                foregroundColor: dialogContext.colorScheme.error,
              ),
              child: Text(context.l10n.aiSettingsDelete),
            ),
          ],
          child: Text(
            context.l10n.aiSettingsConfirmDeleteProvider(provider.name),
          ),
        ),
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await ref.read(aiSettingsProvider.notifier).deleteProvider(provider.id);
    } on Object {
      if (!mounted) return;
      showAppToast(
        context,
        context.l10n.aiSettingsDeleteProviderFailed,
        level: BannerLevel.error,
      );
      return;
    }
    _invalidateScheduleImport();
    if (!mounted) return;
    showAppToast(
      context,
      context.l10n.aiSettingsRemovedProvider(provider.name),
      level: BannerLevel.info,
    );
  }

  @override
  Widget build(BuildContext context) {
    final settingsAsync = ref.watch(aiSettingsProvider);
    final l10n = context.l10n;
    final colorScheme = context.colorScheme;

    return PageScaffold(
      title: l10n.settingsEntryAi,
      iconActions: [
        if (settingsAsync.value?.providers.isNotEmpty == true)
          IconButtonData(
            glyph: AppGlyphs.add,
            tooltip: l10n.aiSettingsAdd,
            onPressed: () => unawaited(_openPresetPicker()),
          ),
      ],
      body: settingsAsync.when(
        loading: () => const Center(child: ActivityIndicator()),
        error: (error, _) => Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            spacing: 8,
            children: [
              Text(l10n.aiSettingsLoadFailed),
              TextButton(
                onPressed: () => ref.invalidate(aiSettingsProvider),
                child: Text(l10n.aiSettingsRetry),
              ),
            ],
          ),
        ),
        data: (settings) {
          final activeProvider = settings.activeProvider;
          final activeModel = settings.activeModel;
          final hasAnyModels = settings.providers.any(
            (provider) => provider.models.isNotEmpty,
          );
          return SettingsList(
            children: [
              if (settings.providers.isEmpty)
                _AiEmptyHeroCard(
                  onAddProvider: () => unawaited(_openPresetPicker()),
                )
              else if (activeProvider != null && activeModel != null)
                _ActiveModelSummaryCard(
                  provider: activeProvider,
                  model: activeModel,
                  testing: _testingKeys.contains(
                    _modelKey(activeProvider.id, activeModel.id),
                  ),
                  onTest: () =>
                      unawaited(_testModel(activeProvider, activeModel)),
                ),
              const ListSectionGap(),
              _AiSceneBentoRow(
                butlerModelName:
                    activeModel?.effectiveDisplayName ??
                    l10n.aiSettingsChooseModel,
                scheduleModelName:
                    settings.scheduleModel?.effectiveDisplayName ??
                    l10n.aiSettingsChooseModel,
                onOpenButler: () => unawaited(
                  BaseNavigator.push<void>(
                    context,
                    _AssistantSettingsPage(
                      schedule: false,
                      onAddModel: _openPresetPicker,
                    ),
                  ),
                ),
                onOpenSchedule: () => unawaited(
                  BaseNavigator.push<void>(
                    context,
                    _AssistantSettingsPage(
                      schedule: true,
                      onAddModel: _openPresetPicker,
                    ),
                  ),
                ),
              ),
              if (hasAnyModels) ...[
                const SizedBox(height: 12),
                generateGroup([
                  DecorationListItem(
                    leading: GlyphIcon(
                      AppGlyphs.swap,
                      size: 18,
                      color: colorScheme.primary,
                    ),
                    title: Text(l10n.aiSettingsShare),
                    trailing: Switch(
                      key: const ValueKey('ai-share-model'),
                      value: settings.shareScheduleModel,
                      onChanged: (share) => unawaited(
                        ref
                            .read(aiSettingsProvider.notifier)
                            .setShareScheduleModel(share),
                      ),
                    ),
                  ),
                ]),
                ListFooter(text: l10n.aiSettingsShareHint, last: true),
              ],
              if (settings.providers.isNotEmpty) ...[
                ListHeader(
                  title: l10n.aiSettingsProviderList,
                  actions: [
                    IconButtonData(
                      glyph: AppGlyphs.add,
                      tooltip: l10n.aiSettingsAdd,
                      onPressed: () => unawaited(_openPresetPicker()),
                    ),
                  ],
                ),
                for (var i = 0; i < settings.providers.length; i++) ...[
                  if (i > 0) const SizedBox(height: 12),
                  _ProviderSectionCard(
                    provider: settings.providers[i],
                    activeProviderId: settings.activeProviderId,
                    activeModelId: settings.activeModelId,
                    isTesting: (modelId) => _testingKeys.contains(
                      _modelKey(settings.providers[i].id, modelId),
                    ),
                    onAddModel: () =>
                        unawaited(_editModel(settings.providers[i])),
                    onEditProvider: () =>
                        unawaited(_openWizard(existing: settings.providers[i])),
                    onDeleteProvider: () => unawaited(
                      _confirmDeleteProvider(settings.providers[i]),
                    ),
                    onSelectModel: (model) => unawaited(
                      _selectActiveModel(settings.providers[i], model),
                    ),
                    onTestModel: (model) =>
                        unawaited(_testModel(settings.providers[i], model)),
                    onEditModel: (model) => unawaited(
                      _editModel(settings.providers[i], existing: model),
                    ),
                  ),
                ],
              ],
              const ListSectionGap(),
              _AiSecurityFooter(text: context.l10n.aiSettingsKeyStorage),
            ],
          );
        },
      ),
    );
  }
}

class _AssistantSettingsPage extends ConsumerStatefulWidget {
  const _AssistantSettingsPage({
    required this.schedule,
    required this.onAddModel,
  });

  final bool schedule;
  final Future<void> Function() onAddModel;

  @override
  ConsumerState<_AssistantSettingsPage> createState() =>
      _AssistantSettingsPageState();
}

class _AssistantSettingsPageState
    extends ConsumerState<_AssistantSettingsPage> {
  bool _changingPermission = false;

  Future<void> _setPermission(AiHarnessPermission permission) async {
    if (_changingPermission) return;
    setState(() => _changingPermission = true);
    final l10n = context.l10n;
    try {
      if (permission == AiHarnessPermission.fullAccess) {
        final confirmed = await showFloatingDialog<bool>(
          context: context,
          child: Builder(
            builder: (context) => AlertDialog(
              title: l10n.aiHarnessFullAccess,
              destructive: true,
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(false),
                  child: Text(l10n.uiCancel),
                ),
                TextButton(
                  onPressed: () => Navigator.of(context).pop(true),
                  child: Text(l10n.aiHarnessFullAccessConfirm),
                ),
              ],
              child: Text(l10n.aiHarnessFullAccessWarning),
            ),
          ),
        );
        if (!mounted || confirmed != true) return;
      }
      await ref
          .read(aiHarnessPermissionProvider.notifier)
          .setPermission(permission);
    } finally {
      if (mounted) setState(() => _changingPermission = false);
    }
  }

  String _permissionLabel(AppLocalizations l10n, AiHarnessPermission option) =>
      switch (option) {
        AiHarnessPermission.requireApproval => l10n.aiHarnessRequireApproval,
        AiHarnessPermission.autoReview => l10n.aiHarnessAutoReview,
        AiHarnessPermission.fullAccess => l10n.aiHarnessFullAccess,
      };

  String _permissionHint(AppLocalizations l10n, AiHarnessPermission option) =>
      switch (option) {
        AiHarnessPermission.requireApproval =>
          l10n.aiHarnessRequireApprovalHint,
        AiHarnessPermission.autoReview => l10n.aiHarnessAutoReviewHint,
        AiHarnessPermission.fullAccess => l10n.aiHarnessFullAccessHint,
      };

  Glyph _permissionGlyph(AiHarnessPermission option) => switch (option) {
    AiHarnessPermission.requireApproval => AppGlyphs.lock,
    AiHarnessPermission.autoReview => AppGlyphs.bolt,
    AiHarnessPermission.fullAccess => AppGlyphs.warning,
  };

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colorScheme = context.colorScheme;
    final dividerColor = colorScheme.outlineVariant.withValues(alpha: 0.32);
    final settings = ref.watch(aiSettingsProvider);
    final schedule = widget.schedule;
    final permission = schedule
        ? null
        : ref.watch(aiHarnessPermissionProvider.select((value) => value.value));
    final title = schedule ? l10n.aiSettingsSchedule : l10n.aiSettingsButler;
    return PageScaffold(
      title: title,
      body: settings.when(
        loading: () => const Center(child: ActivityIndicator()),
        error: (_, _) => Center(child: Text(l10n.aiSettingsLoadFailed)),
        data: (settings) {
          final selectedProvider = schedule
              ? settings.scheduleProvider
              : settings.activeProvider;
          final selectedModel = schedule
              ? settings.scheduleModel
              : settings.activeModel;
          final providersWithModels = [
            for (final provider in settings.providers)
              if (provider.models.isNotEmpty) provider,
          ];
          final hasAnyModels = providersWithModels.isNotEmpty;
          return SettingsList(
            children: [
              _AssistantHeroCard(
                glyph: schedule ? HatuGlyphs.calendarDays : HatuGlyphs.bot,
                title: title,
                selectedProvider: selectedProvider,
                selectedModel: selectedModel,
                permissionBadge: permission == null
                    ? null
                    : (
                        glyph: _permissionGlyph(permission),
                        label:
                            '${l10n.aiHarnessPermissionTitle} · ${_permissionLabel(l10n, permission)}',
                        isWarning: permission == AiHarnessPermission.fullAccess,
                      ),
              ),
              if (permission != null) ...[
                ListHeader(title: l10n.aiHarnessPermissionTitle),
                Card(
                  radius: AppCorner.listGroup,
                  inert: true,
                  padding: EdgeInsets.zero,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (
                        var i = 0;
                        i < AiHarnessPermission.values.length;
                        i++
                      ) ...[
                        if (i > 0)
                          Padding(
                            padding: const EdgeInsetsDirectional.only(
                              start: 62,
                            ),
                            child: ColoredBox(
                              color: dividerColor,
                              child: const SizedBox(height: 1),
                            ),
                          ),
                        Builder(
                          builder: (context) {
                            final option = AiHarnessPermission.values[i];
                            final selected = option == permission;
                            final isFullAccess =
                                option == AiHarnessPermission.fullAccess;
                            final accentColor = isFullAccess
                                ? colorScheme.warning
                                : (selected
                                      ? colorScheme.primary
                                      : colorScheme.onSurfaceVariant);
                            final badgeColor = isFullAccess
                                ? colorScheme.warning.withValues(alpha: 0.14)
                                : (selected
                                      ? colorScheme.primary.withValues(
                                          alpha: 0.14,
                                        )
                                      : colorScheme.onSurface.withValues(
                                          alpha: 0.06,
                                        ));
                            return DecorationListItem(
                              isSelected: selected,
                              alignment: ListRowAlignment.top,
                              leading: SizedBox.square(
                                dimension: 34,
                                child: DecoratedBox(
                                  decoration: ShapeDecoration(
                                    color: badgeColor,
                                    shape: AppShape.all(AppCorner.md),
                                  ),
                                  child: Center(
                                    child: GlyphIcon(
                                      _permissionGlyph(option),
                                      size: 18,
                                      color: accentColor,
                                    ),
                                  ),
                                ),
                              ),
                              trailing: selected
                                  ? GlyphIcon(
                                      AppGlyphs.checkCircle,
                                      size: 20,
                                      color: colorScheme.primary,
                                    )
                                  : null,
                              title: Text(_permissionLabel(l10n, option)),
                              subtitle: Text(_permissionHint(l10n, option)),
                              onPressed: selected || _changingPermission
                                  ? null
                                  : () => unawaited(_setPermission(option)),
                            );
                          },
                        ),
                      ],
                    ],
                  ),
                ),
                const ListSectionGap(),
              ] else
                const ListSectionGap(),
              if (schedule && settings.shareScheduleModel && hasAnyModels)
                Card(
                  radius: AppCorner.listGroup,
                  inert: true,
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 12,
                    children: [
                      SizedBox.square(
                        dimension: 36,
                        child: DecoratedBox(
                          decoration: ShapeDecoration(
                            color: colorScheme.primary.withValues(alpha: 0.12),
                            shape: AppShape.all(AppCorner.md),
                          ),
                          child: Center(
                            child: GlyphIcon(
                              AppGlyphs.swap,
                              size: 18,
                              color: colorScheme.primary,
                            ),
                          ),
                        ),
                      ),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          spacing: 4,
                          children: [
                            Text(
                              selectedModel?.effectiveDisplayName ??
                                  l10n.aiSettingsChooseModel,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTextStyle.body.of(
                                context,
                                emphasized: true,
                              ),
                            ),
                            Text(
                              l10n.aiSettingsScheduleShared,
                              style: AppTextStyle.footnote
                                  .of(context)
                                  .copyWith(
                                    color: colorScheme.onSurfaceVariant,
                                  ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                )
              else if (!hasAnyModels)
                Card(
                  radius: AppCorner.listGroup,
                  inert: true,
                  padding: EdgeInsets.zero,
                  child: DecoratedBox(
                    decoration: ShapeDecoration(
                      shape: AppShape.all(AppCorner.listGroup),
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          colorScheme.primary.withValues(alpha: 0.10),
                          colorScheme.primary.withValues(alpha: 0.0),
                        ],
                        stops: const [0.0, 0.65],
                      ),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        spacing: 14,
                        children: [
                          Center(
                            child: SizedBox.square(
                              dimension: 52,
                              child: DecoratedBox(
                                decoration: ShapeDecoration(
                                  color: colorScheme.primary.withValues(
                                    alpha: 0.14,
                                  ),
                                  shape: AppShape.all(16),
                                ),
                                child: Center(
                                  child: GlyphIcon(
                                    AppGlyphs.sparkle,
                                    size: 24,
                                    color: colorScheme.primary,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          Text(
                            l10n.aiSettingsNoModels,
                            textAlign: TextAlign.center,
                            style: AppTextStyle.footnote
                                .of(context)
                                .copyWith(color: colorScheme.onSurfaceVariant),
                          ),
                          FilledButton(
                            onPressed: () {
                              Navigator.of(context).pop();
                              unawaited(widget.onAddModel());
                            },
                            child: Text(l10n.aiSettingsAddModel),
                          ),
                        ],
                      ),
                    ),
                  ),
                )
              else ...[
                for (var i = 0; i < providersWithModels.length; i++) ...[
                  if (i > 0) const SizedBox(height: 12),
                  _AssistantProviderModelCard(
                    provider: providersWithModels[i],
                    selectedProviderId: selectedProvider?.id,
                    selectedModelId: selectedModel?.id,
                    onSelectModel: (model) {
                      final notifier = ref.read(aiSettingsProvider.notifier);
                      unawaited(
                        schedule
                            ? notifier.selectScheduleModel(
                                providersWithModels[i].id,
                                model.id,
                              )
                            : notifier.selectActiveModel(
                                providersWithModels[i].id,
                                model.id,
                              ),
                      );
                    },
                  ),
                ],
              ],
              if (!schedule) ...[
                const ListSectionGap(),
                ListHeader(title: l10n.aiSettingsEmbeddingTitle),
                const _EmbeddingSettingsCard(),
                const ListSectionGap(),
                ListHeader(title: l10n.aiSettingsCurationTitle),
                Card(
                  radius: AppCorner.listGroup,
                  inert: true,
                  padding: EdgeInsets.zero,
                  child: DecorationListItem(
                    alignment: ListRowAlignment.top,
                    leading: SizedBox.square(
                      dimension: 34,
                      child: DecoratedBox(
                        decoration: ShapeDecoration(
                          color: colorScheme.primary.withValues(alpha: 0.12),
                          shape: AppShape.all(AppCorner.md),
                        ),
                        child: Center(
                          child: GlyphIcon(
                            AppGlyphs.refresh,
                            size: 18,
                            color: colorScheme.primary,
                          ),
                        ),
                      ),
                    ),
                    title: Text(l10n.aiSettingsCurationTitle),
                    subtitle: Text(l10n.aiSettingsCurationSubtitle),
                  ),
                ),
                const ListSectionGap(),
              ],
            ],
          );
        },
      ),
    );
  }
}

class _AssistantHeroCard extends StatelessWidget {
  const _AssistantHeroCard({
    required this.glyph,
    required this.title,
    required this.selectedProvider,
    required this.selectedModel,
    this.permissionBadge,
  });

  final Glyph glyph;
  final String title;
  final AiProviderConfig? selectedProvider;
  final AiModelConfig? selectedModel;
  final ({Glyph glyph, String label, bool isWarning})? permissionBadge;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colorScheme = context.colorScheme;
    final modelSummary = selectedProvider != null && selectedModel != null
        ? '${selectedModel!.effectiveDisplayName} · ${selectedProvider!.name}'
        : l10n.aiSettingsChooseModel;
    final badge = permissionBadge;

    return Card(
      radius: AppCorner.listGroup,
      inert: true,
      padding: EdgeInsets.zero,
      child: DecoratedBox(
        decoration: ShapeDecoration(
          shape: AppShape.all(AppCorner.listGroup),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              colorScheme.primary.withValues(alpha: 0.10),
              colorScheme.primary.withValues(alpha: 0.0),
            ],
            stops: const [0.0, 0.65],
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 12,
            children: [
              Row(
                spacing: 12,
                children: [
                  SizedBox.square(
                    dimension: 42,
                    child: DecoratedBox(
                      decoration: ShapeDecoration(
                        color: colorScheme.primary.withValues(alpha: 0.14),
                        shape: AppShape.all(AppCorner.md),
                      ),
                      child: Center(
                        child: GlyphIcon(
                          glyph,
                          size: 21,
                          color: colorScheme.primary,
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 2,
                      children: [
                        Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTextStyle.title3.of(
                            context,
                            emphasized: true,
                          ),
                        ),
                        Text(
                          modelSummary,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTextStyle.footnote
                              .of(context)
                              .copyWith(color: colorScheme.onSurfaceVariant),
                        ),
                      ],
                    ),
                  ),
                  if (selectedProvider != null && selectedModel != null)
                    MetaChip(label: selectedProvider!.protocol.shortLabel),
                ],
              ),
              if (badge != null)
                DecoratedBox(
                  decoration: ShapeDecoration(
                    color:
                        (badge.isWarning
                                ? colorScheme.warning
                                : colorScheme.primary)
                            .withValues(alpha: 0.12),
                    shape: AppShape.full,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      spacing: 6,
                      children: [
                        GlyphIcon(
                          badge.glyph,
                          size: 13,
                          color: badge.isWarning
                              ? colorScheme.warning
                              : colorScheme.primary,
                        ),
                        Flexible(
                          child: Text(
                            badge.label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTextStyle.caption1
                                .of(context, emphasized: true)
                                .copyWith(
                                  color: badge.isWarning
                                      ? colorScheme.warning
                                      : colorScheme.primary,
                                ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AssistantProviderModelCard extends StatelessWidget {
  const _AssistantProviderModelCard({
    required this.provider,
    required this.selectedProviderId,
    required this.selectedModelId,
    required this.onSelectModel,
  });

  final AiProviderConfig provider;
  final String? selectedProviderId;
  final String? selectedModelId;
  final ValueChanged<AiModelConfig> onSelectModel;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colorScheme = context.colorScheme;
    final dividerColor = colorScheme.outlineVariant.withValues(alpha: 0.32);

    return Card(
      radius: AppCorner.listGroup,
      inert: true,
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
            child: Row(
              spacing: 12,
              children: [
                _ProviderBrandBadge(providerId: provider.id),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 2,
                    children: [
                      Text(
                        provider.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyle.body.of(context, emphasized: true),
                      ),
                      Text(
                        l10n.aiSettingsProviderInfo(
                          provider.protocol.shortLabel,
                          provider.models.length,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyle.caption1
                            .of(context)
                            .copyWith(color: colorScheme.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          ColoredBox(color: dividerColor, child: const SizedBox(height: 1)),
          for (var i = 0; i < provider.models.length; i++) ...[
            if (i > 0)
              Padding(
                padding: const EdgeInsetsDirectional.only(start: 52),
                child: ColoredBox(
                  color: dividerColor,
                  child: const SizedBox(height: 1),
                ),
              ),
            Builder(
              builder: (context) {
                final model = provider.models[i];
                final isSelected =
                    selectedProviderId == provider.id &&
                    selectedModelId == model.id;
                return DecorationListItem(
                  isSelected: isSelected,
                  alignment: ListRowAlignment.top,
                  onPressed: () => onSelectModel(model),
                  leading: Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: GlyphIcon(
                      isSelected ? AppGlyphs.checkCircle : AppGlyphs.sparkle,
                      size: 20,
                      color: isSelected
                          ? colorScheme.primary
                          : colorScheme.onSurfaceVariant,
                    ),
                  ),
                  title: Text(
                    model.effectiveDisplayName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  subtitle: Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 6,
                      children: [
                        if (model.effectiveDisplayName != model.id)
                          Text(
                            model.id,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTextStyle.caption1
                                .of(context)
                                .copyWith(color: colorScheme.onSurfaceVariant),
                          ),
                        _ModelCapabilityWrap(model: model),
                      ],
                    ),
                  ),
                  trailing: isSelected
                      ? GlyphIcon(
                          AppGlyphs.checkCircle,
                          size: 18,
                          color: colorScheme.primary,
                        )
                      : null,
                );
              },
            ),
          ],
        ],
      ),
    );
  }
}

Glyph _providerGlyphFor(String providerId) => switch (providerId) {
  'xiaomi_mimo' => AiProviderGlyphs.xiaomiMiMo,
  'deepseek' => AiProviderGlyphs.deepSeek,
  'kimi' => AiProviderGlyphs.kimi,
  'volcengine' => AiProviderGlyphs.volcengine,
  'zhipu_glm' => AiProviderGlyphs.zhipu,
  _ => AppGlyphs.sparkle,
};

class _ProviderBrandBadge extends StatelessWidget {
  const _ProviderBrandBadge({
    required this.providerId,
    this.size = 36,
    this.iconSize = 19,
  });

  final String providerId;
  final double size;
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    return SizedBox.square(
      dimension: size,
      child: DecoratedBox(
        decoration: ShapeDecoration(
          color: colorScheme.primary.withValues(alpha: 0.12),
          shape: AppShape.all(AppCorner.md),
        ),
        child: Center(
          child: GlyphIcon(
            _providerGlyphFor(providerId),
            size: iconSize,
            color: colorScheme.primary,
          ),
        ),
      ),
    );
  }
}

class _AiEmptyHeroCard extends StatelessWidget {
  const _AiEmptyHeroCard({required this.onAddProvider});

  final VoidCallback onAddProvider;

  static const _previewIds = <String>[
    'deepseek',
    'xiaomi_mimo',
    'kimi',
    'volcengine',
    'zhipu_glm',
  ];

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colorScheme = context.colorScheme;
    return Card(
      radius: AppCorner.listGroup,
      inert: true,
      padding: EdgeInsets.zero,
      child: DecoratedBox(
        decoration: ShapeDecoration(
          shape: AppShape.all(AppCorner.listGroup),
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              colorScheme.primary.withValues(alpha: 0.10),
              colorScheme.primary.withValues(alpha: 0.0),
            ],
            stops: const [0.0, 0.65],
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 14,
            children: [
              Center(
                child: SizedBox.square(
                  dimension: 56,
                  child: DecoratedBox(
                    decoration: ShapeDecoration(
                      color: colorScheme.primary.withValues(alpha: 0.14),
                      shape: AppShape.all(18),
                    ),
                    child: Center(
                      child: GlyphIcon(
                        AppGlyphs.sparkle,
                        size: 26,
                        color: colorScheme.primary,
                      ),
                    ),
                  ),
                ),
              ),
              Column(
                spacing: 6,
                children: [
                  Text(
                    l10n.aiSettingsIntroTitle,
                    textAlign: TextAlign.center,
                    style: AppTextStyle.title3.of(context, emphasized: true),
                  ),
                  Text(
                    l10n.aiSettingsIntroBody,
                    textAlign: TextAlign.center,
                    style: AppTextStyle.footnote
                        .of(context)
                        .copyWith(color: colorScheme.onSurfaceVariant),
                  ),
                ],
              ),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final id in _previewIds)
                    _ProviderBrandBadge(providerId: id, size: 32, iconSize: 16),
                ],
              ),
              FilledButton(
                onPressed: onAddProvider,
                child: Text(l10n.aiSettingsAdd),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AiSceneBentoRow extends StatelessWidget {
  const _AiSceneBentoRow({
    required this.butlerModelName,
    required this.scheduleModelName,
    required this.onOpenButler,
    required this.onOpenSchedule,
  });

  final String butlerModelName;
  final String scheduleModelName;
  final VoidCallback onOpenButler;
  final VoidCallback onOpenSchedule;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return LayoutBuilder(
      builder: (context, constraints) {
        final butlerCard = _AiSceneBentoTile(
          key: const ValueKey('ai-scene-butler'),
          glyph: HatuGlyphs.bot,
          title: l10n.aiSettingsButler,
          modelName: butlerModelName,
          onPressed: onOpenButler,
        );
        final scheduleCard = _AiSceneBentoTile(
          key: const ValueKey('ai-scene-schedule'),
          glyph: HatuGlyphs.calendarDays,
          title: l10n.aiSettingsSchedule,
          modelName: scheduleModelName,
          onPressed: onOpenSchedule,
        );
        if (constraints.maxWidth < 300) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 12,
            children: [butlerCard, scheduleCard],
          );
        }
        return IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 12,
            children: [
              Expanded(child: butlerCard),
              Expanded(child: scheduleCard),
            ],
          ),
        );
      },
    );
  }
}

class _AiSceneBentoTile extends StatelessWidget {
  const _AiSceneBentoTile({
    super.key,
    required this.glyph,
    required this.title,
    required this.modelName,
    required this.onPressed,
  });

  final Glyph glyph;
  final String title;
  final String modelName;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    return Card(
      radius: AppCorner.listGroup,
      padding: const EdgeInsets.all(16),
      onPressed: onPressed,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        spacing: 12,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              DecoratedBox(
                decoration: ShapeDecoration(
                  color: colorScheme.primary.withValues(alpha: 0.12),
                  shape: AppShape.all(AppCorner.md),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(8),
                  child: GlyphIcon(glyph, size: 18, color: colorScheme.primary),
                ),
              ),
              GlyphIcon(
                AppGlyphs.chevronForward,
                size: 16,
                color: colorScheme.outline,
              ),
            ],
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 3,
            children: [
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyle.body.of(context, emphasized: true),
              ),
              Text(
                modelName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyle.footnote
                    .of(context)
                    .copyWith(color: colorScheme.onSurfaceVariant),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ProviderSectionCard extends StatelessWidget {
  const _ProviderSectionCard({
    required this.provider,
    required this.activeProviderId,
    required this.activeModelId,
    required this.isTesting,
    required this.onAddModel,
    required this.onEditProvider,
    required this.onDeleteProvider,
    required this.onSelectModel,
    required this.onTestModel,
    required this.onEditModel,
  });

  final AiProviderConfig provider;
  final String? activeProviderId;
  final String? activeModelId;
  final bool Function(String modelId) isTesting;
  final VoidCallback onAddModel;
  final VoidCallback onEditProvider;
  final VoidCallback onDeleteProvider;
  final ValueChanged<AiModelConfig> onSelectModel;
  final ValueChanged<AiModelConfig> onTestModel;
  final ValueChanged<AiModelConfig> onEditModel;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colorScheme = context.colorScheme;
    final dividerColor = colorScheme.outlineVariant.withValues(alpha: 0.32);
    return Card(
      radius: AppCorner.listGroup,
      inert: true,
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 8, 12),
            child: Row(
              spacing: 12,
              children: [
                _ProviderBrandBadge(providerId: provider.id),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 2,
                    children: [
                      Text(
                        provider.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyle.body.of(context, emphasized: true),
                      ),
                      Text(
                        l10n.aiSettingsProviderInfo(
                          provider.protocol.shortLabel,
                          provider.models.length,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyle.caption1
                            .of(context)
                            .copyWith(color: colorScheme.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      tooltip: l10n.aiSettingsAddCustomModel,
                      onPressed: onAddModel,
                      icon: const GlyphIcon(AppGlyphs.add, size: 18),
                    ),
                    IconButton(
                      tooltip: l10n.aiSettingsEditProvider,
                      onPressed: onEditProvider,
                      icon: const GlyphIcon(AppGlyphs.edit, size: 18),
                    ),
                    IconButton(
                      tooltip: l10n.aiSettingsDeleteProvider,
                      onPressed: onDeleteProvider,
                      icon: GlyphIcon(
                        AppGlyphs.delete,
                        size: 18,
                        color: colorScheme.error,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          ColoredBox(color: dividerColor, child: const SizedBox(height: 1)),
          if (provider.models.isEmpty)
            Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                spacing: 12,
                children: [
                  Expanded(
                    child: Text(
                      l10n.aiSettingsEmptyProvider,
                      style: AppTextStyle.footnote
                          .of(context)
                          .copyWith(color: colorScheme.onSurfaceVariant),
                    ),
                  ),
                  TonalButton(
                    size: TonalButtonSize.compact,
                    label: l10n.aiSettingsAddModel,
                    onPressed: onAddModel,
                  ),
                ],
              ),
            )
          else
            for (var i = 0; i < provider.models.length; i++) ...[
              if (i > 0)
                Padding(
                  padding: const EdgeInsetsDirectional.only(start: 52),
                  child: ColoredBox(
                    color: dividerColor,
                    child: const SizedBox(height: 1),
                  ),
                ),
              _ProviderModelRow(
                model: provider.models[i],
                isActive:
                    activeProviderId == provider.id &&
                    activeModelId == provider.models[i].id,
                testing: isTesting(provider.models[i].id),
                onSelect: () => onSelectModel(provider.models[i]),
                onTest: () => onTestModel(provider.models[i]),
                onEdit: () => onEditModel(provider.models[i]),
              ),
            ],
        ],
      ),
    );
  }
}

class _AiSecurityFooter extends StatelessWidget {
  const _AiSecurityFooter({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 8,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: GlyphIcon(
              AppGlyphs.lock,
              size: 14,
              color: colorScheme.onSurfaceVariant,
            ),
          ),
          Expanded(
            child: Text(
              text,
              style: AppTextStyle.footnote
                  .of(context)
                  .copyWith(color: colorScheme.onSurfaceVariant),
            ),
          ),
        ],
      ),
    );
  }
}

class _ActiveModelSummaryCard extends StatelessWidget {
  const _ActiveModelSummaryCard({
    required this.provider,
    required this.model,
    required this.testing,
    required this.onTest,
  });

  final AiProviderConfig provider;
  final AiModelConfig model;
  final bool testing;
  final VoidCallback onTest;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    return Card(
      radius: AppCorner.listGroup,
      inert: true,
      padding: EdgeInsets.zero,
      child: DecoratedBox(
        decoration: ShapeDecoration(
          shape: AppShape.all(AppCorner.listGroup),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              colorScheme.primary.withValues(alpha: 0.10),
              colorScheme.primary.withValues(alpha: 0.0),
            ],
            stops: const [0.0, 0.65],
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 12,
            children: [
              Row(
                spacing: 8,
                children: [
                  _ProviderBrandBadge(
                    providerId: provider.id,
                    size: 32,
                    iconSize: 17,
                  ),
                  Expanded(
                    child: Text(
                      context.l10n.aiSettingsCurrentModel,
                      style: AppTextStyle.footnote
                          .of(context, emphasized: true)
                          .copyWith(color: colorScheme.primary),
                    ),
                  ),
                  MetaChip(label: provider.protocol.shortLabel),
                ],
              ),
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                spacing: 10,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 3,
                      children: [
                        Text(
                          model.effectiveDisplayName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTextStyle.title2
                              .of(context, emphasized: true)
                              .copyWith(color: colorScheme.onSurface),
                        ),
                        Text(
                          model.effectiveDisplayName == model.id
                              ? provider.name
                              : '${provider.name} · ${model.id}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTextStyle.footnote
                              .of(context)
                              .copyWith(color: colorScheme.onSurfaceVariant),
                        ),
                      ],
                    ),
                  ),
                  if (testing)
                    const Padding(
                      padding: EdgeInsets.all(8),
                      child: ActivityIndicator(size: 18),
                    )
                  else
                    TonalButton(
                      size: TonalButtonSize.compact,
                      label: context.l10n.aiSettingsSpeed,
                      onPressed: onTest,
                    ),
                ],
              ),
              _ModelCapabilityWrap(model: model),
            ],
          ),
        ),
      ),
    );
  }
}

class _ProviderModelRow extends StatelessWidget {
  const _ProviderModelRow({
    required this.model,
    required this.isActive,
    required this.testing,
    required this.onSelect,
    required this.onTest,
    required this.onEdit,
  });

  final AiModelConfig model;
  final bool isActive;
  final bool testing;
  final VoidCallback onSelect;
  final VoidCallback onTest;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    return DecorationListItem(
      isSelected: isActive,
      alignment: ListRowAlignment.top,
      onPressed: onSelect,
      leading: Padding(
        padding: const EdgeInsets.only(top: 2),
        child: GlyphIcon(
          isActive ? AppGlyphs.checkCircle : AppGlyphs.sparkle,
          size: 20,
          color: isActive ? colorScheme.primary : colorScheme.onSurfaceVariant,
        ),
      ),
      title: Text(
        model.effectiveDisplayName,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: Padding(
        padding: const EdgeInsets.only(top: 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 6,
          children: [
            if (model.effectiveDisplayName != model.id)
              Text(
                model.id,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyle.caption1
                    .of(context)
                    .copyWith(color: colorScheme.onSurfaceVariant),
              ),
            _ModelCapabilityWrap(model: model),
          ],
        ),
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (testing)
            const Padding(
              padding: EdgeInsets.all(10),
              child: ActivityIndicator(size: 16),
            )
          else
            IconButton(
              tooltip: context.l10n.aiSettingsTestSpeed,
              onPressed: onTest,
              icon: const GlyphIcon(AppGlyphs.speed, size: 18),
            ),
          IconButton(
            tooltip: context.l10n.aiSettingsEditParameters,
            onPressed: onEdit,
            icon: const GlyphIcon(AppGlyphs.sliders, size: 18),
          ),
        ],
      ),
    );
  }
}

class _ModelCapabilityWrap extends StatelessWidget {
  const _ModelCapabilityWrap({required this.model});

  final AiModelConfig model;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    return Wrap(
      spacing: 6,
      runSpacing: 4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        if (model.supportsVision)
          TonalChip(
            label: context.l10n.aiSettingsVision,
            color: colorScheme.secondaryContainer,
            foregroundColor: colorScheme.onSecondaryContainer,
          ),
        if (model.reasoningEffort != AiReasoningEffort.none &&
            aiProviderCapabilitiesOfPreset(model.providerId)
                .supportsReasoningEffort)
          TonalChip(
            label: context.l10n.aiSettingsReasoning(
              model.reasoningEffort.label,
            ),
            color: colorScheme.tertiaryContainer,
            foregroundColor: colorScheme.onTertiaryContainer,
          ),
        MetaChip(
          label: context.l10n.aiSettingsContextSize(
            formatContextLength(model.inputContextLength),
            formatContextLength(model.outputContextLength),
          ),
        ),
        if (model.lastTestOk == true && model.lastLatencyMs != null)
          TonalChip(
            label: '✓ ${model.lastLatencyMs} ms',
            color: colorScheme.successContainer,
            foregroundColor: colorScheme.onSuccessContainer,
          )
        else if (model.lastTestOk == false)
          TonalChip(
            label: context.l10n.aiSettingsFailedBadge,
            color: colorScheme.errorContainer,
            foregroundColor: colorScheme.onErrorContainer,
          ),
      ],
    );
  }
}

String _presetName(BuildContext context, AiProviderPreset preset) =>
    switch (preset.id) {
      'volcengine' => context.l10n.aiSettingsPresetVolcName,
      'zhipu_glm' => context.l10n.aiSettingsPresetGlmName,
      'teleai' => context.l10n.aiSettingsPresetTeleAiName,
      _ => preset.name,
    };

String _presetSubtitle(BuildContext context, AiProviderPreset preset) =>
    switch (preset.id) {
      'xiaomi_mimo' => context.l10n.aiSettingsPresetMiMo,
      'deepseek' => context.l10n.aiSettingsPresetDeepSeek,
      'kimi' => context.l10n.aiSettingsPresetKimi,
      'volcengine' => context.l10n.aiSettingsPresetVolc,
      'zhipu_glm' => context.l10n.aiSettingsPresetGlm,
      'teleai' => context.l10n.aiSettingsPresetTeleAi,
      _ => preset.subtitle,
    };

class _PresetSelection {
  const _PresetSelection(this.preset);
  final AiProviderPreset? preset;
}

class _AiProviderPresetSheet extends StatelessWidget {
  const _AiProviderPresetSheet();

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final dividerColor = colorScheme.outlineVariant.withValues(alpha: 0.32);
    return PageScaffold(
      title: context.l10n.aiSettingsPresetTitle,
      body: Builder(
        builder: (context) => ListView(
          padding: context.listInsets.page(
            top: context.contentTopPadding,
            bottom: 24 + context.bottomInset,
          ),
          children: [
            Card(
              radius: AppCorner.listGroup,
              inert: true,
              padding: EdgeInsets.zero,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var i = 0; i < aiProviderPresets.length; i++) ...[
                    if (i > 0)
                      Padding(
                        padding: const EdgeInsetsDirectional.only(start: 66),
                        child: ColoredBox(
                          color: dividerColor,
                          child: const SizedBox(height: 1),
                        ),
                      ),
                    DecorationListItem(
                      alignment: ListRowAlignment.top,
                      leading: _ProviderBrandBadge(
                        providerId: aiProviderPresets[i].id,
                        size: 38,
                        iconSize: 20,
                      ),
                      title: Text(_presetName(context, aiProviderPresets[i])),
                      subtitle: Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          spacing: 2,
                          children: [
                            Text(
                              _presetSubtitle(context, aiProviderPresets[i]),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTextStyle.footnote
                                  .of(context)
                                  .copyWith(
                                    color: colorScheme.onSurfaceVariant,
                                  ),
                            ),
                            Text(
                              aiProviderPresets[i].baseUrl,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTextStyle.caption1
                                  .of(context)
                                  .copyWith(color: colorScheme.outline),
                            ),
                          ],
                        ),
                      ),
                      trailing: GlyphIcon(
                        AppGlyphs.chevronForward,
                        size: 16,
                        color: colorScheme.outline,
                      ),
                      onPressed: () =>
                          Navigator.of(context)
                              .pop(_PresetSelection(aiProviderPresets[i])),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 12),
            Card(
              radius: AppCorner.listGroup,
              inert: true,
              padding: EdgeInsets.zero,
              child: DecorationListItem(
                leading: SizedBox.square(
                  dimension: 38,
                  child: DecoratedBox(
                    decoration: ShapeDecoration(
                      color: colorScheme.onSurface.withValues(alpha: 0.06),
                      shape: AppShape.all(AppCorner.md),
                    ),
                    child: Center(
                      child: GlyphIcon(
                        AppGlyphs.sliders,
                        size: 19,
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ),
                title: Text(context.l10n.aiSettingsPresetCustom),
                subtitle: Text(context.l10n.aiSettingsPresetCustomHint),
                trailing: GlyphIcon(
                  AppGlyphs.chevronForward,
                  size: 16,
                  color: colorScheme.outline,
                ),
                onPressed: () =>
                    Navigator.of(context).pop(const _PresetSelection(null)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 两步 SOP 供应商向导：
/// - Step 1：配置协议（Chat Completions / Responses）、供应商名称/ID、Base URL、API Key -> 点击「下一步」
/// - Step 2：隐藏凭据表单，自动拉取模型列表，支持搜索、勾选、测速、调参、自定义模型 -> 点击「完成设置」
class _AiProviderWizardPage extends ConsumerStatefulWidget {
  const _AiProviderWizardPage({
    this.preset,
    this.existingProvider,
    this.existingApiKey,
  });

  final AiProviderPreset? preset;
  final AiProviderConfig? existingProvider;
  final String? existingApiKey;

  @override
  ConsumerState<_AiProviderWizardPage> createState() =>
      _AiProviderWizardPageState();
}

class _AiProviderWizardPageState extends ConsumerState<_AiProviderWizardPage> {
  late final TextEditingController _nameController;
  late final TextEditingController _idController;
  late final TextEditingController _baseUrlController;
  late final TextEditingController _apiKeyController;
  final _searchController = TextEditingController();

  late AiProtocol _protocol;
  var _step = 1;
  var _obscureKey = true;
  String? _typedApiKeyOrigin;
  final _verifiedModels = <String>{};
  int _credentialRevision = 0;
  String? _step1Error;

  // Step 2 状态
  var _fetchingModels = false;
  String? _fetchError;
  var _saving = false;
  var _searchQuery = '';
  final _models = <AiModelConfig>[];
  final _savedModelIds = <String, String>{};
  final _selectedIds = <String>{};
  final _testingModelIds = <String>{};
  CancelToken? _fetchCancelToken;

  String? get _draftOrigin {
    try {
      return validateAiEndpointUri(_baseUrlController.text).origin;
    } on AiClientException {
      return null;
    }
  }

  bool get _canReuseExistingKey {
    final existingUrl = widget.existingProvider?.baseUrl;
    if (existingUrl == null ||
        widget.existingApiKey?.trim().isNotEmpty != true) {
      return false;
    }
    try {
      return validateAiEndpointUri(existingUrl).origin == _draftOrigin;
    } on AiClientException {
      return false;
    }
  }

  String get _typedApiKey {
    final origin = _draftOrigin;
    return origin != null && origin == _typedApiKeyOrigin
        ? _apiKeyController.text.trim()
        : '';
  }

  String get _effectiveApiKey {
    if (_apiKeyController.text.trim().isNotEmpty) return _typedApiKey;
    return _canReuseExistingKey ? widget.existingApiKey!.trim() : '';
  }

  @override
  void initState() {
    super.initState();
    final existing = widget.existingProvider;
    final preset = widget.preset;
    _protocol =
        existing?.protocol ??
        preset?.defaultProtocol ??
        AiProtocol.chatCompletions;
    _nameController = TextEditingController(
      text: existing?.name ?? preset?.name ?? '',
    );
    _idController = TextEditingController(
      text:
          existing?.id ??
          preset?.id ??
          'custom-${DateTime.now().millisecondsSinceEpoch % 100000}',
    );
    _baseUrlController = TextEditingController(
      text: existing?.baseUrl ?? preset?.baseUrl ?? '',
    );
    _apiKeyController = TextEditingController();

    if (existing != null && existing.models.isNotEmpty) {
      _models.addAll(existing.models);
      _selectedIds.addAll(existing.models.map((m) => m.id));
      for (final model in existing.models) {
        _savedModelIds[model.id] = model.id;
      }
    }
  }

  @override
  void dispose() {
    _fetchCancelToken?.cancel();
    _nameController.dispose();
    _idController.dispose();
    _baseUrlController.dispose();
    _apiKeyController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  AiProviderConfig _draftProvider({List<AiModelConfig>? models}) {
    final baseUrl = _baseUrlController.text.trim().replaceFirst(
      RegExp(r'/+$'),
      '',
    );
    return AiProviderConfig(
      id: _idController.text.trim(),
      name: _nameController.text.trim(),
      presetId: _presetId,
      baseUrl: baseUrl,
      protocol: _protocol,
      models: List.unmodifiable(models ?? const []),
    );
  }

  Future<void> _goToStep2() async {
    FocusManager.instance.primaryFocus?.unfocus();
    final name = _nameController.text.trim();
    final providerId = _idController.text.trim();
    final baseUrl = _baseUrlController.text.trim();
    final apiKey = _effectiveApiKey;

    String? error;
    if (name.isEmpty) {
      error = context.l10n.aiSettingsNeedProviderName;
    } else if (providerId.isEmpty) {
      error = context.l10n.aiSettingsNeedProviderId;
    } else if (widget.existingProvider == null &&
        ref.read(aiSettingsProvider).value?.providerById(providerId) != null) {
      error = context.l10n.aiSettingsDuplicateProviderId;
    } else {
      try {
        validateAiEndpointUri(baseUrl);
      } on AiClientException catch (e) {
        error = e.toDisplayMessage();
      }
    }
    if (error == null && apiKey.isEmpty) {
      error = context.l10n.aiSettingsNeedKey;
    }

    if (error != null) {
      setState(() => _step1Error = error);
      return;
    }

    setState(() {
      _step1Error = null;
      _verifiedModels.clear();
      _credentialRevision++;
      _step = 2;
    });
    await _fetchModels();
  }

  Future<void> _fetchModels() async {
    _fetchCancelToken?.cancel();
    final cancelToken = CancelToken();
    _fetchCancelToken = cancelToken;
    setState(() {
      _fetchingModels = true;
      _fetchError = null;
    });

    final providerId = _idController.text.trim();
    try {
      final fetched = await ref
          .read(aiClientProvider)
          .fetchModels(
            baseUrl: _baseUrlController.text.trim(),
            apiKey: _effectiveApiKey,
            providerId: providerId,
            presetId: _presetId,
            cancelToken: cancelToken,
          );
      if (!mounted) return;

      final merged = <AiModelConfig>[];
      final seen = <String>{};
      // 保留已配置/自定义的参数
      for (final existing in _models) {
        if (seen.add(existing.id)) {
          merged.add(existing.copyWith(providerId: providerId));
        }
      }
      for (final remote in fetched) {
        if (seen.add(remote.id)) {
          merged.add(remote);
        }
      }

      if (merged.isEmpty) {
        final fallback = _fallbackModelsForCurrent(providerId);
        merged.addAll(fallback);
      }

      setState(() {
        _models
          ..clear()
          ..addAll(merged);
        if (_selectedIds.isEmpty && _models.isNotEmpty) {
          _selectedIds.add(_models.first.id);
        }
        _fetchingModels = false;
        if (fetched.isEmpty) {
          _fetchError = context.l10n.aiSettingsEmptyFetch;
        }
      });
    } on DioException catch (e) {
      if (CancelToken.isCancel(e) || !mounted) return;
      _handleFetchError(context.l10n.aiSettingsNetworkFailure);
    } on AiClientException catch (e) {
      if (!mounted) return;
      _handleFetchError(e.toDisplayMessage());
    } on Object {
      if (!mounted) return;
      _handleFetchError(context.l10n.aiSettingsFetchFailed);
    }
  }

  void _handleFetchError(String message) {
    final providerId = _idController.text.trim();
    setState(() {
      _fetchingModels = false;
      _fetchError = message;
      if (_models.isEmpty) {
        final fallback = _fallbackModelsForCurrent(providerId);
        _models.addAll(fallback);
      }
    });
  }

  String get _presetId =>
      widget.existingProvider?.presetId ?? widget.preset?.id ?? '';

  List<AiModelConfig> _fallbackModelsForCurrent(String providerId) {
    final preset =
        widget.preset ??
        findAiProviderPreset(widget.existingProvider?.presetId);
    if (preset == null || preset.fallbackModelIds.isEmpty) {
      return const [];
    }
    return [
      for (final id in preset.fallbackModelIds)
        inferAiModelCapabilities(id, providerId, presetId: preset.id),
    ];
  }

  Future<void> _testModelInStep2(AiModelConfig model) async {
    if (_testingModelIds.contains(model.id)) return;
    setState(() => _testingModelIds.add(model.id));
    final revision = _credentialRevision;
    try {
      final result = await ref
          .read(aiClientProvider)
          .testModel(
            provider: _draftProvider(),
            model: model,
            apiKey: _effectiveApiKey,
          );
      if (!mounted || _step != 2 || revision != _credentialRevision) return;
      final index = _models.indexOf(model);
      if (index < 0) return;
      setState(() {
        _verifiedModels.remove(model.id);
        if (result.ok) _verifiedModels.add(model.id);
        _models[index] = model.copyWith(
          lastTestOk: result.ok,
          lastLatencyMs: result.latencyMs,
        );
      });
      showAppToast(
        context,
        result.ok
            ? context.l10n.aiSettingsTestOk(
                model.effectiveDisplayName,
                result.latencyMs,
              )
            : context.l10n.aiSettingsTestFailed(
                model.effectiveDisplayName,
                result.message,
              ),
        level: result.ok ? BannerLevel.success : BannerLevel.error,
      );
    } finally {
      if (mounted) {
        setState(() => _testingModelIds.remove(model.id));
      }
    }
  }

  Future<void> _openModelEditor({AiModelConfig? existing}) async {
    final provider = _draftProvider(models: _models);
    final outcome = await showFormSheet<_ModelEditOutcome>(
      context: context,
      props: const SheetProps(detents: [0.82, 0.94]),
      builder: (_) => _AiModelEditorSheet(
        provider: provider,
        capabilities: aiProviderCapabilitiesOf(provider),
        existing: existing,
        allowDelete: false,
      ),
    );
    if (!mounted || outcome == null || outcome.model == null) return;
    final edited = outcome.model!;
    if (edited.id != existing?.id &&
        _models.any((model) => model.id == edited.id)) {
      showAppToast(
        context,
        context.l10n.aiSettingsDuplicateModelId,
        level: BannerLevel.warning,
      );
      return;
    }
    setState(() {
      final idx = _models.indexWhere((m) => m.id == existing?.id);
      if (idx >= 0) {
        final targetId = _models[idx].id;
        _verifiedModels.remove(targetId);
        _models[idx] = edited;
        final savedId = _savedModelIds.remove(targetId);
        if (savedId != null) _savedModelIds[edited.id] = savedId;
        if (_selectedIds.remove(targetId)) {
          _selectedIds.add(edited.id);
        }
      } else {
        _models.insert(0, edited);
        _selectedIds.add(edited.id);
      }
    });
  }

  Future<void> _completeSetup() async {
    if (_saving) return;
    final selectedModels = [
      for (final model in _models)
        if (_selectedIds.contains(model.id)) model,
    ];
    if (selectedModels.isEmpty) {
      showAppToast(
        context,
        context.l10n.aiSettingsNeedModels,
        level: BannerLevel.warning,
      );
      return;
    }

    if (widget.existingProvider == null) {
      final tested = selectedModels.indexWhere(
        (model) => _verifiedModels.contains(model.id),
      );
      if (tested < 0) {
        showAppToast(
          context,
          context.l10n.aiSettingsTestRequired,
          level: BannerLevel.warning,
        );
        return;
      }
      selectedModels.insert(0, selectedModels.removeAt(tested));
    }

    final provider = _draftProvider(models: selectedModels);
    try {
      for (final model in provider.models) {
        resolveCompletionEndpoint(
          baseUrl: provider.baseUrl,
          customEndpoint: model.normalizedCustomEndpoint,
          protocol: provider.protocol,
        );
      }
    } on AiClientException catch (e) {
      showAppToast(context, e.toDisplayMessage(), level: BannerLevel.warning);
      return;
    }

    setState(() => _saving = true);
    final renamedModelIds = <String, String>{};
    for (final model in selectedModels) {
      final originalId = _savedModelIds[model.id];
      if (originalId != null && originalId != model.id) {
        renamedModelIds[originalId] = model.id;
      }
    }
    try {
      await ref
          .read(aiSettingsProvider.notifier)
          .saveProviderWithModels(
            provider,
            _typedApiKey,
            existingProvider: widget.existingProvider,
            renamedModelIds: renamedModelIds,
          );
      if (!mounted) return;
      showAppToast(
        context,
        context.l10n.aiSettingsProviderSaved(
          provider.name,
          selectedModels.length,
        ),
        level: BannerLevel.success,
      );
      Navigator.of(context).pop(true);
    } on AiModelIdConflict {
      if (!mounted) return;
      setState(() => _saving = false);
      showAppToast(
        context,
        context.l10n.aiSettingsDuplicateModelId,
        level: BannerLevel.warning,
      );
    } on AiProviderSaveConflict catch (conflict) {
      if (!mounted) return;
      setState(() => _saving = false);
      showAppToast(context, switch (conflict) {
        AiProviderSaveConflict.duplicateId =>
          context.l10n.aiSettingsDuplicateProviderId,
        AiProviderSaveConflict.staleEdit =>
          context.l10n.aiSettingsProviderChanged,
      }, level: BannerLevel.warning);
    } on Object {
      if (!mounted) return;
      setState(() => _saving = false);
      showAppToast(
        context,
        context.l10n.aiSettingsSaveFailed,
        level: BannerLevel.error,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEditing = widget.existingProvider != null;
    final title = _step == 1
        ? (isEditing
              ? context.l10n.aiSettingsEditProvider
              : context.l10n.aiSettingsKeyStep)
        : context.l10n.aiSettingsModelStep;
    final stepBody = _step == 1 ? _buildStep1(context) : _buildStep2(context);

    return PageScaffold(
      title: title,
      resizeToAvoidBottomInset: true,
      isLoading: _fetchingModels || _saving,
      backAction: _step == 2
          ? () {
              _fetchCancelToken?.cancel();
              setState(() {
                _fetchingModels = false;
                _step = 1;
              });
            }
          : null,
      // 减少动画时跳过 AnimatedSwitcher，直接呈现目标步骤。
      body: context.disableAnimations
          ? stepBody
          : AnimatedSwitcher(
              duration: _stepSwitchDuration,
              switchInCurve: Curves.easeOutCubic,
              switchOutCurve: Curves.easeInCubic,
              child: stepBody,
            ),
    );
  }

  String get _badgeProviderId =>
      _presetId.isNotEmpty ? _presetId : _idController.text.trim();

  Widget _buildStep1(BuildContext context) {
    final l10n = context.l10n;
    final colorScheme = context.colorScheme;
    final keyUrl =
        (widget.preset ??
                findAiProviderPreset(widget.existingProvider?.presetId))
            ?.keyApplicationUrl;
    return SettingsList(
      key: const ValueKey('ai-wizard-step-1'),
      children: [
        _StepBadge(
          step: 1,
          providerId: _badgeProviderId,
          title: l10n.aiSettingsKeyBadge,
        ),
        const SizedBox(height: 12),
        FilledInputTheme(
          borderRadius: AppRadius.md,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 12,
            children: [
              Card(
                radius: AppCorner.listGroup,
                inert: true,
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 12,
                  children: [
                    SegmentedControl<AiProtocol>(
                      segments: const [
                        (AiProtocol.chatCompletions, 'Chat Completions'),
                        (AiProtocol.responses, 'Responses'),
                      ],
                      value: _protocol,
                      onChanged: (next) => setState(() => _protocol = next),
                    ),
                    DecoratedBox(
                      decoration: ShapeDecoration(
                        color: colorScheme.primary.withValues(alpha: 0.08),
                        shape: AppShape.all(AppCorner.md),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(10),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          spacing: 8,
                          children: [
                            Padding(
                              padding: const EdgeInsets.only(top: 1),
                              child: GlyphIcon(
                                AppGlyphs.info,
                                size: 16,
                                color: colorScheme.primary,
                              ),
                            ),
                            Expanded(
                              child: Text(
                                l10n.aiSettingsProtocolHint,
                                style: AppTextStyle.footnote
                                    .of(context)
                                    .copyWith(
                                      color: colorScheme.onSurfaceVariant,
                                    ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    _FieldGroup(
                      label: l10n.aiSettingsProviderName,
                      child: TextField(
                        key: const ValueKey('ai-provider-name-field'),
                        controller: _nameController,
                        autocorrect: false,
                        decoration: InputDecoration(
                          hintText: l10n.aiSettingsProviderNameExample,
                        ),
                      ),
                    ),
                    _FieldGroup(
                      label: 'Provider ID',
                      child: TextField(
                        key: const ValueKey('ai-provider-id-field'),
                        controller: _idController,
                        autocorrect: false,
                        enabled: widget.existingProvider == null,
                        inputFormatters: [
                          FilteringTextInputFormatter.deny(_whitespacePattern),
                        ],
                        decoration: InputDecoration(
                          hintText: l10n.aiSettingsProviderIdExample,
                        ),
                      ),
                    ),
                    _FieldGroup(
                      label: l10n.aiSettingsBaseUrl,
                      child: TextField(
                        key: const ValueKey('ai-base-url-field'),
                        controller: _baseUrlController,
                        keyboardType: TextInputType.url,
                        autocorrect: false,
                        onChanged: (_) => setState(() {}),
                        decoration: const InputDecoration(
                          hintText: 'https://api.deepseek.com/v1',
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Card(
                radius: AppCorner.listGroup,
                inert: true,
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 12,
                  children: [
                    Row(
                      spacing: 10,
                      children: [
                        SizedBox.square(
                          dimension: 32,
                          child: DecoratedBox(
                            decoration: ShapeDecoration(
                              color: colorScheme.primary.withValues(
                                alpha: 0.12,
                              ),
                              shape: AppShape.all(AppCorner.md),
                            ),
                            child: Center(
                              child: GlyphIcon(
                                AppGlyphs.key,
                                size: 17,
                                color: colorScheme.primary,
                              ),
                            ),
                          ),
                        ),
                        Expanded(
                          child: Text(
                            _canReuseExistingKey
                                ? l10n.aiSettingsExistingKey
                                : 'API Key',
                            style: AppTextStyle.subheadline.of(
                              context,
                              emphasized: true,
                            ),
                          ),
                        ),
                      ],
                    ),
                    TextField(
                      key: const ValueKey('ai-api-key-field'),
                      controller: _apiKeyController,
                      obscureText: _obscureKey,
                      autocorrect: false,
                      enableSuggestions: false,
                      onChanged: (_) => _typedApiKeyOrigin = _draftOrigin,
                      inputFormatters: [
                        FilteringTextInputFormatter.deny(_whitespacePattern),
                      ],
                      decoration: InputDecoration(
                        hintText: _canReuseExistingKey
                            ? l10n.aiSettingsExistingKeyHint
                            : 'sk-...',
                        suffixIcon: IconButton(
                          tooltip: _obscureKey
                              ? l10n.aiSettingsShowKey
                              : l10n.aiSettingsHideKey,
                          onPressed: () =>
                              setState(() => _obscureKey = !_obscureKey),
                          icon: GlyphIcon(
                            _obscureKey ? AppGlyphs.eye : AppGlyphs.eyeOff,
                            size: 18,
                          ),
                        ),
                      ),
                    ),
                    if (keyUrl != null)
                      Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: TextButton(
                          onPressed: () async {
                            final opened = await openExternalLibraryUrl(keyUrl);
                            if (!context.mounted || opened) return;
                            showAppToast(
                              context,
                              l10n.aiSettingsOpenKeyFailed,
                              level: BannerLevel.error,
                            );
                          },
                          child: Text(l10n.aiSettingsGetKey),
                        ),
                      ),
                    if (_step1Error != null)
                      Semantics(
                        liveRegion: true,
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          spacing: 6,
                          children: [
                            Padding(
                              padding: const EdgeInsets.only(top: 1),
                              child: GlyphIcon(
                                AppGlyphs.warning,
                                size: 15,
                                color: colorScheme.error,
                              ),
                            ),
                            Expanded(
                              child: Text(
                                _step1Error!,
                                style: AppTextStyle.footnote
                                    .of(context)
                                    .copyWith(color: colorScheme.error),
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        FilledButton(
          key: const ValueKey('ai-wizard-next-button'),
          onPressed: () => unawaited(_goToStep2()),
          child: Text(l10n.aiSettingsNext),
        ),
      ],
    );
  }

  Widget _buildStep2(BuildContext context) {
    final l10n = context.l10n;
    final colorScheme = context.colorScheme;
    final dividerColor = colorScheme.outlineVariant.withValues(alpha: 0.32);
    final query = _searchQuery.trim().toLowerCase();
    final filtered = [
      for (final model in _models)
        if (query.isEmpty ||
            model.id.toLowerCase().contains(query) ||
            model.effectiveDisplayName.toLowerCase().contains(query))
          model,
    ];

    return SettingsList(
      key: const ValueKey('ai-wizard-step-2'),
      children: [
        _StepBadge(
          step: 2,
          providerId: _badgeProviderId,
          title: l10n.aiSettingsModelBadge(_protocol.shortLabel),
        ),
        const SizedBox(height: 12),
        if (_fetchingModels)
          Card(
            radius: AppCorner.listGroup,
            inert: true,
            padding: EdgeInsets.zero,
            child: DecoratedBox(
              decoration: ShapeDecoration(
                shape: AppShape.all(AppCorner.listGroup),
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    colorScheme.primary.withValues(alpha: 0.10),
                    colorScheme.primary.withValues(alpha: 0.0),
                  ],
                  stops: const [0.0, 0.7],
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  vertical: 28,
                  horizontal: 20,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  spacing: 12,
                  children: [
                    _ProviderBrandBadge(
                      providerId: _badgeProviderId,
                      size: 48,
                      iconSize: 24,
                    ),
                    const ActivityIndicator(size: 22),
                    Text(
                      l10n.aiSettingsFetching,
                      textAlign: TextAlign.center,
                      style: AppTextStyle.subheadline
                          .of(context, emphasized: true)
                          .copyWith(color: colorScheme.onSurface),
                    ),
                    Text(
                      _baseUrlController.text.trim(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: AppTextStyle.footnote
                          .of(context)
                          .copyWith(color: colorScheme.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
            ),
          )
        else ...[
          if (_fetchError != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Card(
                radius: AppCorner.listGroup,
                inert: true,
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 12,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 10,
                      children: [
                        SizedBox.square(
                          dimension: 32,
                          child: DecoratedBox(
                            decoration: ShapeDecoration(
                              color: colorScheme.warning.withValues(
                                alpha: 0.14,
                              ),
                              shape: AppShape.all(AppCorner.md),
                            ),
                            child: Center(
                              child: GlyphIcon(
                                AppGlyphs.warning,
                                size: 17,
                                color: colorScheme.warning,
                              ),
                            ),
                          ),
                        ),
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Text(
                              _fetchError!,
                              style: AppTextStyle.footnote
                                  .of(context)
                                  .copyWith(color: colorScheme.onSurface),
                            ),
                          ),
                        ),
                      ],
                    ),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        TonalButton(
                          size: TonalButtonSize.compact,
                          label: l10n.aiSettingsRefetch,
                          onPressed: () => unawaited(_fetchModels()),
                        ),
                        TonalButton(
                          size: TonalButtonSize.compact,
                          label: l10n.aiSettingsAddManually,
                          onPressed: () => unawaited(_openModelEditor()),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          Row(
            spacing: 8,
            children: [
              Expanded(
                child: SearchField(
                  controller: _searchController,
                  hintText: l10n.aiSettingsSearchModel,
                  fill: colorScheme.surfaceContainerHigh,
                  onChanged: (value) => setState(() => _searchQuery = value),
                ),
              ),
              TonalButton(
                size: TonalButtonSize.section,
                label: l10n.aiSettingsCustomModel,
                onPressed: () => unawaited(_openModelEditor()),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    l10n.aiSettingsSelectedCount(
                      _selectedIds.length,
                      _models.length,
                    ),
                    style: AppTextStyle.footnote
                        .of(context, emphasized: true)
                        .copyWith(color: colorScheme.onSurfaceVariant),
                  ),
                ),
                TextButton(
                  onPressed: () => unawaited(_fetchModels()),
                  child: Text(l10n.aiSettingsRefresh),
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          if (filtered.isEmpty)
            Card(
              radius: AppCorner.listGroup,
              inert: true,
              padding: const EdgeInsets.all(20),
              child: Column(
                spacing: 12,
                children: [
                  GlyphIcon(
                    AppGlyphs.sparkle,
                    size: 24,
                    color: colorScheme.primary,
                  ),
                  Text(
                    _models.isEmpty
                        ? l10n.aiSettingsEmptyModels
                        : l10n.aiSettingsNoMatch,
                    textAlign: TextAlign.center,
                    style: AppTextStyle.footnote
                        .of(context)
                        .copyWith(color: colorScheme.onSurfaceVariant),
                  ),
                  TonalButton(
                    size: TonalButtonSize.section,
                    label: l10n.aiSettingsCustomModel,
                    onPressed: () => unawaited(_openModelEditor()),
                  ),
                ],
              ),
            )
          else
            Card(
              radius: AppCorner.listGroup,
              inert: true,
              padding: EdgeInsets.zero,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var i = 0; i < filtered.length; i++) ...[
                    if (i > 0)
                      Padding(
                        padding: const EdgeInsetsDirectional.only(start: 56),
                        child: ColoredBox(
                          color: dividerColor,
                          child: const SizedBox(height: 1),
                        ),
                      ),
                    _WizardModelItem(
                      model: filtered[i],
                      selected: _selectedIds.contains(filtered[i].id),
                      testing: _testingModelIds.contains(filtered[i].id),
                      onToggle: (checked) {
                        setState(() {
                          if (checked) {
                            _selectedIds.add(filtered[i].id);
                          } else {
                            _selectedIds.remove(filtered[i].id);
                          }
                        });
                      },
                      onTest: () => unawaited(_testModelInStep2(filtered[i])),
                      onEdit: () =>
                          unawaited(_openModelEditor(existing: filtered[i])),
                    ),
                  ],
                ],
              ),
            ),
          const SizedBox(height: 18),
          KeyedSubtree(
            key: const ValueKey('ai-wizard-complete-button'),
            child: FilledButton(
              key: ValueKey(_saving || _selectedIds.isEmpty),
              onPressed: _saving || _selectedIds.isEmpty
                  ? null
                  : () => unawaited(_completeSetup()),
              child: Text(
                _selectedIds.isEmpty
                    ? l10n.aiSettingsNeedSelection
                    : l10n.aiSettingsFinish(_selectedIds.length),
              ),
            ),
          ),
          const SizedBox(height: 8),
          TextButton(
            key: ValueKey(!_saving),
            onPressed: _saving
                ? null
                : () => setState(() {
                    _step = 1;
                  }),
            child: Text(l10n.aiSettingsBackToKey),
          ),
        ],
      ],
    );
  }
}

class _StepBadge extends StatelessWidget {
  const _StepBadge({
    required this.step,
    required this.providerId,
    required this.title,
  });

  final int step;
  final String providerId;
  final String title;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final inactiveTrack = colorScheme.outlineVariant.withValues(alpha: 0.35);
    return Card(
      radius: AppCorner.listGroup,
      inert: true,
      padding: EdgeInsets.zero,
      child: DecoratedBox(
        decoration: ShapeDecoration(
          shape: AppShape.all(AppCorner.listGroup),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              colorScheme.primary.withValues(alpha: 0.08),
              colorScheme.primary.withValues(alpha: 0.0),
            ],
            stops: const [0.0, 0.65],
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 12,
            children: [
              Row(
                spacing: 10,
                children: [
                  _ProviderBrandBadge(
                    providerId: providerId,
                    size: 36,
                    iconSize: 19,
                  ),
                  Expanded(
                    child: Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyle.subheadline.of(
                        context,
                        emphasized: true,
                      ),
                    ),
                  ),
                  MetaChip(label: '$step / 2'),
                ],
              ),
              Row(
                spacing: 6,
                children: [
                  Expanded(
                    child: SizedBox(
                      height: 4,
                      child: DecoratedBox(
                        decoration: ShapeDecoration(
                          color: colorScheme.primary,
                          shape: AppShape.full,
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    child: SizedBox(
                      height: 4,
                      child: DecoratedBox(
                        decoration: ShapeDecoration(
                          color: step >= 2
                              ? colorScheme.primary
                              : inactiveTrack,
                          shape: AppShape.full,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _WizardModelItem extends StatelessWidget {
  const _WizardModelItem({
    required this.model,
    required this.selected,
    required this.testing,
    required this.onToggle,
    required this.onTest,
    required this.onEdit,
  });

  final AiModelConfig model;
  final bool selected;
  final bool testing;
  final ValueChanged<bool> onToggle;
  final VoidCallback onTest;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    return DecorationListItem(
      isSelected: selected,
      alignment: ListRowAlignment.top,
      onPressed: () => onToggle(!selected),
      leading: Checkbox(
        value: selected,
        onChanged: (next) => onToggle(next == true),
      ),
      title: Text(
        model.effectiveDisplayName,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: Padding(
        padding: const EdgeInsets.only(top: 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 6,
          children: [
            if (model.effectiveDisplayName != model.id)
              Text(
                model.id,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyle.caption1
                    .of(context)
                    .copyWith(color: colorScheme.onSurfaceVariant),
              ),
            _ModelCapabilityWrap(model: model),
          ],
        ),
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (testing)
            const Padding(
              padding: EdgeInsets.all(10),
              child: ActivityIndicator(size: 16),
            )
          else
            IconButton(
              tooltip: context.l10n.aiSettingsTestAction,
              onPressed: onTest,
              icon: const GlyphIcon(AppGlyphs.speed, size: 18),
            ),
          IconButton(
            tooltip: context.l10n.aiSettingsTuneParameters,
            onPressed: onEdit,
            icon: const GlyphIcon(AppGlyphs.sliders, size: 18),
          ),
        ],
      ),
    );
  }
}

class _ModelEditOutcome {
  const _ModelEditOutcome({this.model, this.deleted = false});

  final AiModelConfig? model;
  final bool deleted;
}

/// 自定义添加 / 编辑单个模型全部参数的表单弹窗。
class _AiModelEditorSheet extends StatefulWidget {
  const _AiModelEditorSheet({
    required this.provider,
    required this.capabilities,
    this.existing,
    this.allowDelete = false,
  });

  final AiProviderConfig provider;
  final AiProviderCapabilities capabilities;
  final AiModelConfig? existing;
  final bool allowDelete;

  @override
  State<_AiModelEditorSheet> createState() => _AiModelEditorSheetState();
}

class _AiModelEditorSheetState extends State<_AiModelEditorSheet> {
  late final TextEditingController _displayNameController;
  late final TextEditingController _modelIdController;
  late final TextEditingController _endpointController;
  late final TextEditingController _inputContextController;
  late final TextEditingController _outputContextController;
  late AiReasoningEffort _reasoningEffort;
  late bool _supportsVision;
  late bool _disableThinking;
  String? _error;

  static const _inputPresets = [32000, 64000, 128000, 200000, 1000000];
  static const _outputPresets = [4096, 8192, 16384, 32768, 65536];

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    _displayNameController = TextEditingController(
      text: existing?.displayName ?? '',
    );
    _modelIdController = TextEditingController(text: existing?.id ?? '');
    _endpointController = TextEditingController(
      text: existing?.normalizedCustomEndpoint ?? '',
    );
    _inputContextController = TextEditingController(
      text: '${existing?.inputContextLength ?? 128000}',
    );
    _outputContextController = TextEditingController(
      text: '${existing?.outputContextLength ?? 8192}',
    );
    _reasoningEffort = widget.capabilities.supportsReasoningEffort
        ? (existing?.reasoningEffort ?? AiReasoningEffort.none)
        : AiReasoningEffort.none;
    _supportsVision = existing?.supportsVision ?? false;
    _disableThinking = existing?.disableThinking ?? false;
  }

  @override
  void dispose() {
    _displayNameController.dispose();
    _modelIdController.dispose();
    _endpointController.dispose();
    _inputContextController.dispose();
    _outputContextController.dispose();
    super.dispose();
  }

  void _save() {
    final modelId = _modelIdController.text.trim();
    if (modelId.isEmpty) {
      setState(() => _error = context.l10n.aiSettingsMissingModelId);
      return;
    }
    if (modelId != widget.existing?.id &&
        widget.provider.models.any((model) => model.id == modelId)) {
      setState(() => _error = context.l10n.aiSettingsDuplicateModelId);
      return;
    }
    final displayName = _displayNameController.text.trim();
    final endpoint = _endpointController.text.trim();
    if (endpoint.isNotEmpty) {
      try {
        resolveCompletionEndpoint(
          baseUrl: widget.provider.baseUrl,
          customEndpoint: endpoint,
          protocol: widget.provider.protocol,
        );
      } on AiClientException catch (e) {
        setState(() => _error = e.toDisplayMessage());
        return;
      }
    }
    final inputContext = int.tryParse(_inputContextController.text.trim());
    final outputContext = int.tryParse(_outputContextController.text.trim());
    if (inputContext == null || inputContext <= 0) {
      setState(() => _error = context.l10n.aiSettingsBadInputContext);
      return;
    }
    if (outputContext == null || outputContext <= 0) {
      setState(() => _error = context.l10n.aiSettingsBadOutputContext);
      return;
    }

    final result = AiModelConfig(
      id: modelId,
      displayName: displayName.isEmpty ? modelId : displayName,
      providerId: widget.provider.id,
      customEndpoint: endpoint.isEmpty ? null : endpoint,
      inputContextLength: inputContext,
      outputContextLength: outputContext,
      supportsVision: _supportsVision,
      disableThinking: _disableThinking,
      reasoningEffort: _reasoningEffort,
    );
    final existing = widget.existing;
    Navigator.of(context).pop(
      _ModelEditOutcome(
        model: existing != null && result.hasSameTestSettings(existing)
            ? result.copyWith(
                lastLatencyMs: existing.lastLatencyMs,
                lastTestOk: existing.lastTestOk,
              )
            : result,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final isEdit = widget.existing != null;

    return PageScaffold(
      title: isEdit
          ? context.l10n.aiSettingsTuneModel
          : context.l10n.aiSettingsCustomModelTitle,
      resizeToAvoidBottomInset: true,
      body: Builder(
        builder: (context) => SingleChildScrollView(
          padding: context.listInsets.page(
            top: context.contentTopPadding,
            bottom: 24 + context.bottomInset,
          ),
          child: FilledInputTheme(
            borderRadius: AppRadius.md,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 12,
              children: [
                _FieldGroup(
                  label: context.l10n.aiSettingsModelName,
                  child: TextField(
                    key: const ValueKey('ai-model-display-name-field'),
                    controller: _displayNameController,
                    autocorrect: false,
                    decoration: InputDecoration(
                      hintText: context.l10n.aiSettingsModelNameHint,
                    ),
                  ),
                ),
                _FieldGroup(
                  label: context.l10n.aiSettingsModelId,
                  child: TextField(
                    key: const ValueKey('ai-model-id-field'),
                    controller: _modelIdController,
                    autocorrect: false,
                    inputFormatters: [
                      FilteringTextInputFormatter.deny(_whitespacePattern),
                    ],
                    decoration: InputDecoration(
                      hintText: context.l10n.aiSettingsModelIdHint,
                    ),
                  ),
                ),
                _FieldGroup(
                  label: context.l10n.aiSettingsModelEndpoint,
                  child: TextField(
                    key: const ValueKey('ai-model-endpoint-field'),
                    controller: _endpointController,
                    keyboardType: TextInputType.url,
                    autocorrect: false,
                    decoration: InputDecoration(
                      hintText: context.l10n.aiSettingsEndpointHint,
                    ),
                  ),
                ),
                _FieldGroup(
                  label: context.l10n.aiSettingsInputContext,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: 8,
                    children: [
                      TextField(
                        key: const ValueKey('ai-model-input-context-field'),
                        controller: _inputContextController,
                        keyboardType: TextInputType.number,
                        inputFormatters: [
                          FilteringTextInputFormatter.deny(_digitsOnlyPattern),
                        ],
                      ),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          for (final preset in _inputPresets)
                            Chip(
                              label: formatContextLength(preset),
                              selected:
                                  _inputContextController.text.trim() ==
                                  '$preset',
                              onPressed: () => setState(() {
                                _inputContextController.text = '$preset';
                              }),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
                _FieldGroup(
                  label: context.l10n.aiSettingsOutputContext,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: 8,
                    children: [
                      TextField(
                        key: const ValueKey('ai-model-output-context-field'),
                        controller: _outputContextController,
                        keyboardType: TextInputType.number,
                        inputFormatters: [
                          FilteringTextInputFormatter.deny(_digitsOnlyPattern),
                        ],
                      ),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          for (final preset in _outputPresets)
                            Chip(
                              label: formatContextLength(preset),
                              selected:
                                  _outputContextController.text.trim() ==
                                  '$preset',
                              onPressed: () => setState(() {
                                _outputContextController.text = '$preset';
                              }),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
                if (widget.capabilities.supportsReasoningEffort)
                  _FieldGroup(
                    label: context.l10n.aiSettingsReasoningEffort,
                    child: SegmentedControl<AiReasoningEffort>(
                      segments: [
                        (
                          AiReasoningEffort.none,
                          context.l10n.aiSettingsReasoningNone,
                        ),
                        (
                          AiReasoningEffort.low,
                          context.l10n.aiSettingsReasoningLow,
                        ),
                        (
                          AiReasoningEffort.medium,
                          context.l10n.aiSettingsReasoningMedium,
                        ),
                        (
                          AiReasoningEffort.high,
                          context.l10n.aiSettingsReasoningHigh,
                        ),
                      ],
                      value: _reasoningEffort,
                      onChanged: (next) =>
                          setState(() => _reasoningEffort = next),
                    ),
                  ),
                _EditorToggleCard(
                  title: context.l10n.aiSettingsVisionTitle,
                  hint: context.l10n.aiSettingsVisionHint,
                  semanticLabel: context.l10n.aiSettingsVisionLabel,
                  value: _supportsVision,
                  onChanged: (next) => setState(() => _supportsVision = next),
                ),
                if (widget.capabilities.supportsThinkingToggle)
                  _EditorToggleCard(
                    title: context.l10n.aiSettingsDisableThinkingTitle,
                    hint: context.l10n.aiSettingsDisableThinkingHint,
                    semanticLabel: context.l10n.aiSettingsDisableThinkingLabel,
                    value: _disableThinking,
                    onChanged: (next) =>
                        setState(() => _disableThinking = next),
                  ),
                if (_error != null)
                  Semantics(
                    liveRegion: true,
                    child: Text(
                      _error!,
                      style: AppTextStyle.footnote
                          .of(context)
                          .copyWith(color: colorScheme.error),
                    ),
                  ),
                const SizedBox(height: 6),
                FilledButton(
                  key: const ValueKey('ai-model-save-button'),
                  onPressed: _save,
                  child: Text(
                    isEdit
                        ? context.l10n.aiSettingsSaveParameters
                        : context.l10n.aiSettingsAddModel,
                  ),
                ),
                if (widget.allowDelete)
                  TextButton(
                    onPressed: () =>
                        Navigator.of(context)
                            .pop(const _ModelEditOutcome(deleted: true)),
                    style: ButtonStyle.from(foregroundColor: colorScheme.error),
                    child: Text(context.l10n.aiSettingsDeleteModel),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _FieldGroup extends StatelessWidget {
  const _FieldGroup({required this.label, required this.child});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 6,
      children: [
        Text(
          label,
          style: AppTextStyle.footnote
              .of(context, emphasized: true)
              .copyWith(color: context.colorScheme.onSurfaceVariant),
        ),
        child,
      ],
    );
  }
}

/// 模型编辑器中的布尔能力开关行。
class _EditorToggleCard extends StatelessWidget {
  const _EditorToggleCard({
    required this.title,
    required this.hint,
    required this.semanticLabel,
    required this.value,
    required this.onChanged,
  });

  final String title;
  final String hint;
  final String semanticLabel;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    return Card(
      radius: AppCorner.lg,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      onPressed: () => onChanged(!value),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 2,
              children: [
                Text(
                  title,
                  style: AppTextStyle.subheadline
                      .of(context, emphasized: true)
                      .copyWith(color: colorScheme.onSurface),
                ),
                Text(
                  hint,
                  style: AppTextStyle.caption1
                      .of(context)
                      .copyWith(color: colorScheme.onSurfaceVariant),
                ),
              ],
            ),
          ),
          Switch(
            value: value,
            semanticLabel: semanticLabel,
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }
}

/// 语义记忆召回与后台整理的配置卡片。
class _EmbeddingSettingsCard extends ConsumerStatefulWidget {
  const _EmbeddingSettingsCard();

  @override
  ConsumerState<_EmbeddingSettingsCard> createState() =>
      _EmbeddingSettingsCardState();
}

class _EmbeddingSettingsCardState
    extends ConsumerState<_EmbeddingSettingsCard> {
  late final TextEditingController _modelController;
  var _enabled = false;
  String? _providerId;
  var _saving = false;

  @override
  void initState() {
    super.initState();
    final embedding =
        ref.read(aiSettingsProvider).value?.embedding ??
        const AiEmbeddingSettings();
    _enabled = embedding.enabled;
    _providerId = embedding.providerId;
    _modelController = TextEditingController(text: embedding.modelId ?? '');
  }

  @override
  void dispose() {
    _modelController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    final l10n = context.l10n;
    final modelId = _modelController.text.trim();
    setState(() => _saving = true);
    try {
      await ref
          .read(aiSettingsProvider.notifier)
          .setEmbedding(
            AiEmbeddingSettings(
              enabled: _enabled,
              providerId: _providerId,
              modelId: modelId.isEmpty ? null : modelId,
            ),
          );
      if (!mounted) return;
      showAppToast(context, l10n.aiSettingsEmbeddingSaved);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colorScheme = context.colorScheme;
    final dividerColor = colorScheme.outlineVariant.withValues(alpha: 0.32);
    final settings = ref.watch(aiSettingsProvider).value;
    if (settings == null) return const SizedBox.shrink();
    final provider = settings.providers
        .where((item) => item.id == _providerId)
        .firstOrNull;
    return Card(
      radius: AppCorner.listGroup,
      inert: true,
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DecorationListItem(
            alignment: ListRowAlignment.top,
            leading: SizedBox.square(
              dimension: 34,
              child: DecoratedBox(
                decoration: ShapeDecoration(
                  color: colorScheme.primary.withValues(alpha: 0.12),
                  shape: AppShape.all(AppCorner.md),
                ),
                child: Center(
                  child: GlyphIcon(
                    AppGlyphs.sparkle,
                    size: 18,
                    color: colorScheme.primary,
                  ),
                ),
              ),
            ),
            title: Text(l10n.aiSettingsEmbeddingEnabled),
            subtitle: Text(l10n.aiSettingsEmbeddingSubtitle),
            trailing: Switch(
              value: _enabled,
              semanticLabel: l10n.aiSettingsEmbeddingEnabled,
              onChanged: (value) => setState(() => _enabled = value),
            ),
          ),
          Padding(
            padding: const EdgeInsetsDirectional.only(start: 62),
            child: ColoredBox(
              color: dividerColor,
              child: const SizedBox(height: 1),
            ),
          ),
          PopupAnchor(
            placement: PopupPlacement.belowPoint,
            targetBuilder: (open) => DecorationListItem(
              leading: SizedBox.square(
                dimension: 34,
                child: DecoratedBox(
                  decoration: ShapeDecoration(
                    color: colorScheme.onSurface.withValues(alpha: 0.06),
                    shape: AppShape.all(AppCorner.md),
                  ),
                  child: Center(
                    child: GlyphIcon(
                      provider == null
                          ? AppGlyphs.dns
                          : _providerGlyphFor(provider.id),
                      size: 17,
                      color: provider == null
                          ? colorScheme.onSurfaceVariant
                          : colorScheme.primary,
                    ),
                  ),
                ),
              ),
              title: Text(l10n.aiSettingsEmbeddingProvider),
              subtitle: Text(provider?.name ?? l10n.aiSettingsChooseModel),
              trailing: GlyphIcon(
                AppGlyphs.chevronDown,
                size: 18,
                color: colorScheme.onSurfaceVariant,
              ),
              onPressed: open,
            ),
            popupBuilder: (_) => PopupMenu(
              items: [
                for (final item in settings.providers)
                  PopupMenuItem(
                    label: item.name,
                    checked: item.id == _providerId,
                    onPressed: () => setState(() => _providerId = item.id),
                  ),
              ],
            ),
          ),
          ColoredBox(color: dividerColor, child: const SizedBox(height: 1)),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 12,
              children: [
                _FieldGroup(
                  label: l10n.aiSettingsEmbeddingModel,
                  child: FilledInputTheme(
                    borderRadius: AppRadius.md,
                    child: TextField(
                      key: const ValueKey('ai_settings_embedding_model'),
                      controller: _modelController,
                      textInputAction: TextInputAction.done,
                      decoration: InputDecoration(
                        hintText: l10n.aiSettingsEmbeddingModelHint,
                      ),
                    ),
                  ),
                ),
                Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: TonalButton(
                    key: ValueKey(!_saving),
                    size: TonalButtonSize.compact,
                    glyph: AppGlyphs.check,
                    label: l10n.aiHubSaveAction,
                    onPressed: _saving ? null : () => unawaited(_save()),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
