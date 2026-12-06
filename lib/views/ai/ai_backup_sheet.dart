part of 'ai_persona_memory_sheet.dart';

class _AiBackupSheet extends ConsumerStatefulWidget {
  const _AiBackupSheet();

  @override
  ConsumerState<_AiBackupSheet> createState() => _AiBackupSheetState();
}

class _AiBackupSheetState extends ConsumerState<_AiBackupSheet> {
  final _interval = TextEditingController();
  AiAssistantBackupSettings? _settings;
  List<AiAssistantBackup> _backups = const [];
  var _enabled = false;
  var _loading = true;
  var _saving = false;
  var _exporting = false;
  var _importing = false;

  AiAssistantController get _controller =>
      ref.read(aiAssistantControllerProvider.notifier);

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  @override
  void dispose() {
    _interval.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final controller = _controller;
      final (settings, backups) = await (
        controller.readBackupSettings(),
        controller.readBackups(),
      ).wait;
      if (!mounted) return;
      _interval.text = settings.intervalDays.toString();
      setState(() {
        _settings = settings;
        _enabled = settings.enabled;
        _backups = backups.toList()
          ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
      });
    } on ParallelWaitError {
      if (mounted && _settings != null) {
        showAppToast(
          context,
          context.l10n.aiHubBackupLoadError,
          level: BannerLevel.error,
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _save(int interval) async {
    if (_saving) return;
    final l10n = context.l10n;
    setState(() => _saving = true);
    try {
      final settings = AiAssistantBackupSettings(
        enabled: _enabled,
        intervalDays: interval,
      );
      await _writeSheet(context, () async {
        await _controller.writeBackupSettings(settings);
        if (!mounted) return;
        setState(() => _settings = settings);
        showAppToast(context, l10n.aiHubBackupSettingsSaved);
        if (settings.enabled) await _load();
      });
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _exportBackup(BuildContext context) async {
    if (_exporting) return;
    final l10n = context.l10n;
    final password = await _askBackupPassword(
      context,
      title: l10n.aiHubBackupExportTitle,
      confirm: true,
    );
    if (password == null || !context.mounted) return;
    setState(() => _exporting = true);
    try {
      final envelope = await _controller.exportMemoryBackup(password: password);
      if (!context.mounted) return;
      final stamp = DateFormat('yyyyMMdd-HHmm').format(DateTime.now());
      final saved = await NativeBridge.saveMemoryBackupFile(
        fileName: 'hatu-memory-$stamp.hatubackup',
        content: envelope,
      );
      if (!context.mounted) return;
      showAppToast(
        context,
        saved ? l10n.aiHubBackupExportSuccess : l10n.aiHubBackupExportCancelled,
        level: saved ? BannerLevel.success : BannerLevel.info,
      );
    } on AiMemoryBackupException catch (error) {
      if (!context.mounted) return;
      showAppToast(
        context,
        _backupErrorLabel(l10n, error.error),
        level: BannerLevel.error,
      );
    } on Object {
      if (context.mounted) {
        showAppToast(
          context,
          l10n.aiHubBackupExportFailed,
          level: BannerLevel.error,
        );
      }
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  Future<void> _importBackup(BuildContext context) async {
    if (_importing) return;
    final l10n = context.l10n;
    setState(() => _importing = true);
    try {
      final envelope = await NativeBridge.pickMemoryBackupFile();
      if (!context.mounted) return;
      if (envelope == null || envelope.trim().isEmpty) return;
      final password = await _askBackupPassword(
        context,
        title: l10n.aiHubBackupImportPasswordTitle,
        confirm: false,
      );
      if (password == null || !context.mounted) return;
      final preview = await _controller.previewMemoryBackup(
        password: password,
        envelope: envelope,
      );
      if (!context.mounted) return;
      if (preview.isEmpty) {
        showAppToast(context, l10n.aiHubBackupImportEmpty);
        return;
      }
      final choice = await showFormSheet<({bool restoreForgotten})>(
        context: context,
        props: const SheetProps(detents: [0.72, 0.92]),
        builder: (_) => _MemoryImportPreviewSheet(preview: preview),
      );
      if (choice == null || !context.mounted) return;
      final result = await _controller.importMemoryBackup(
        password: password,
        envelope: envelope,
        restoreForgotten: choice.restoreForgotten,
      );
      if (!context.mounted) return;
      showAppToast(
        context,
        l10n.aiHubBackupImportSuccess(result.importedMemories),
        level: BannerLevel.success,
      );
    } on AiMemoryBackupException catch (error) {
      if (!context.mounted) return;
      showAppToast(
        context,
        _backupErrorLabel(l10n, error.error),
        level: BannerLevel.error,
      );
    } on Object {
      if (context.mounted) {
        showAppToast(
          context,
          l10n.aiHubBackupImportFailed,
          level: BannerLevel.error,
        );
      }
    } finally {
      if (mounted) setState(() => _importing = false);
    }
  }

  Future<String?> _askBackupPassword(
    BuildContext context, {
    required String title,
    required bool confirm,
  }) async {
    final l10n = context.l10n;
    final first = TextEditingController();
    final second = TextEditingController();
    String? error;
    try {
      return await showFloatingDialog<String>(
        context: context,
        child: StatefulBuilder(
          builder: (context, setDialogState) => AlertDialog(
            title: title,
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: Text(l10n.uiCancel),
              ),
              TextButton(
                onPressed: () {
                  final value = first.text;
                  if (value.length < AiMemoryBackupCodec.minPasswordLength) {
                    setDialogState(
                      () => error = l10n.aiHubBackupExportPasswordTooShort,
                    );
                    return;
                  }
                  if (confirm && value != second.text) {
                    setDialogState(
                      () => error = l10n.aiHubBackupExportPasswordMismatch,
                    );
                    return;
                  }
                  Navigator.of(context).pop(value);
                },
                child: Text(
                  confirm
                      ? l10n.aiHubBackupExportAction
                      : l10n.aiHubBackupImportAction,
                ),
              ),
            ],
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 10,
              children: [
                if (confirm)
                  Text(
                    l10n.aiHubBackupExportPasswordHint,
                    style: AppTextStyle.footnote.of(context),
                  ),
                if (confirm)
                  Text(
                    l10n.aiHubBackupExportWarning,
                    style: AppTextStyle.footnote.of(context),
                  ),
                FilledInputTheme(
                  borderRadius: AppRadius.md,
                  child: TextField(
                    key: const ValueKey('ai_backup_password'),
                    controller: first,
                    obscureText: true,
                    decoration: InputDecoration(
                      hintText: confirm
                          ? l10n.aiHubBackupExportPassword
                          : l10n.aiHubBackupImportPasswordTitle,
                    ),
                  ),
                ),
                if (confirm)
                  FilledInputTheme(
                    borderRadius: AppRadius.md,
                    child: TextField(
                      key: const ValueKey('ai_backup_password_confirm'),
                      controller: second,
                      obscureText: true,
                      decoration: InputDecoration(
                        hintText: l10n.aiHubBackupExportPasswordConfirm,
                      ),
                    ),
                  ),
                if (error != null)
                  Text(
                    error!,
                    style: AppTextStyle.footnote
                        .of(context)
                        .copyWith(color: context.colorScheme.error),
                  ),
              ],
            ),
          ),
        ),
      );
    } finally {
      first.dispose();
      second.dispose();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final settings = _settings;
    return PageScaffold(
      title: l10n.aiHubBackupTitle,
      isLoading: _loading,
      resizeToAvoidBottomInset: true,
      actions: [
        if (settings != null)
          ValueListenableBuilder<TextEditingValue>(
            valueListenable: _interval,
            builder: (context, value, _) {
              final days = int.tryParse(value.text, radix: 10);
              final ready =
                  !_saving &&
                  days != null &&
                  days > 0 &&
                  (settings.enabled != _enabled ||
                      settings.intervalDays != days);
              return _sheetAction(
                enabled: ready,
                glyph: AppGlyphs.check,
                label: l10n.aiHubSaveAction,
                onPressed: () {
                  if (days != null) unawaited(_save(days));
                },
              );
            },
          ),
      ],
      body: settings == null
          ? _loading
                ? const SizedBox.shrink()
                : Center(
                    child: _SheetStatus(
                      label: l10n.aiHubBackupLoadError,
                      action: TextButton(
                        onPressed: () {
                          setState(() => _loading = true);
                          unawaited(_load());
                        },
                        child: Text(l10n.aiHubSheetRetry),
                      ),
                    ),
                  )
          : _SheetList(
              children: [
                _MemoryBackupTransferCard(
                  exporting: _exporting,
                  importing: _importing,
                  onExport: () => unawaited(_exportBackup(context)),
                  onImport: () => unawaited(_importBackup(context)),
                ),
                const SizedBox(height: 16),
                generateGroup([
                  DecorationListItem(
                    title: Text(l10n.aiHubBackupEnabled),
                    subtitle: Text(l10n.aiHubBackupScope),
                    trailing: Switch(
                      semanticLabel: l10n.aiHubBackupEnabled,
                      value: _enabled,
                      onChanged: _saving
                          ? null
                          : (value) => setState(() => _enabled = value),
                    ),
                  ),
                ]),
                _SheetFieldGroup(
                  label: l10n.aiHubBackupInterval,
                  child: FilledInputTheme(
                    borderRadius: AppRadius.md,
                    child: TextField(
                      controller: _interval,
                      keyboardType: TextInputType.number,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      decoration: InputDecoration(
                        hintText: l10n.aiHubBackupIntervalHint,
                      ),
                    ),
                  ),
                ),
                if (_backups.isEmpty)
                  _SheetStatus(label: l10n.aiHubBackupEmpty)
                else ...[
                  Text(
                    l10n.aiHubBackupList,
                    style: AppTextStyle.headline.of(context),
                  ),
                  generateGroup([
                    for (final backup in _backups)
                      DecorationListItem(
                        title: Text(
                          _backupTimeFormat.format(
                            DateTime.fromMillisecondsSinceEpoch(
                              backup.createdAt,
                            ),
                          ),
                        ),
                        subtitle: Text(
                          l10n.aiHubBackupSummary(
                            backup.personas.length,
                            backup.memories.length,
                          ),
                        ),
                        onPressed: () => unawaited(
                          showFormSheet<void>(
                            context: context,
                            props: const SheetProps(detents: [0.9, 0.96]),
                            builder: (_) =>
                                _AiBackupRestoreSheet(backup: backup),
                          ),
                        ),
                      ),
                  ]),
                ],
              ],
            ),
    );
  }
}

final _backupTimeFormat = DateFormat('yyyy-MM-dd HH:mm');

class _AiBackupRestoreSheet extends ConsumerStatefulWidget {
  const _AiBackupRestoreSheet({required this.backup});

  final AiAssistantBackup backup;

  @override
  ConsumerState<_AiBackupRestoreSheet> createState() =>
      _AiBackupRestoreSheetState();
}

class _AiBackupRestoreSheetState extends ConsumerState<_AiBackupRestoreSheet> {
  late final Set<String> _personaIds = {
    for (final p in widget.backup.personas) p.id,
  };
  late final Set<String> _memoryIds = {
    for (final m in widget.backup.memories) m.id,
  };
  final _restoreShares = <(String, String)>{};
  var _restoring = false;
  var _restoreEntireBackup = false;

  void _choose<T>(Set<T> choices, T id, bool selected) => setState(() {
    if (selected) {
      choices.add(id);
    } else {
      choices.remove(id);
    }
  });

  Future<void> _restore(
    Set<String> availablePersonas,
    Set<String> eligibleMemoryIds,
  ) async {
    if (_restoring) return;
    setState(() => _restoring = true);
    try {
      final l10n = context.l10n;
      final confirmed = await _confirmSheetAction(
        context,
        title: l10n.aiHubBackupRestoreTitle,
        message: _restoreEntireBackup
            ? l10n.aiHubBackupConfirmEntire
            : l10n.aiHubBackupConfirm(
                _personaIds.length,
                eligibleMemoryIds.length,
              ),
        action: l10n.aiHubRestoreAction,
        destructive: true,
      );
      if (!confirmed || !mounted) return;
      await _writeSheet(context, () async {
        final controller = ref.read(aiAssistantControllerProvider.notifier);
        await controller.restoreBackup(
          widget.backup.id,
          personaIds: _restoreEntireBackup ? null : Set.of(_personaIds),
          memoryIds: _restoreEntireBackup ? null : eligibleMemoryIds,
          restoreShares: {
            for (final share in _restoreShares)
              if (eligibleMemoryIds.contains(share.$1) &&
                  availablePersonas.contains(share.$2))
                share,
          },
        );
        if (mounted) {
          showAppToast(
            context,
            l10n.aiHubBackupRestored,
            level: BannerLevel.success,
          );
          Navigator.of(context).pop();
        }
      });
    } finally {
      if (mounted) setState(() => _restoring = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final backup = widget.backup;
    final (personaSlice, memorySlice) = ref.watch(
      aiAssistantControllerProvider.select(
        (data) => (
          _SheetItems(data.value?.personas),
          _SheetItems(data.value?.memories),
        ),
      ),
    );
    final personas = personaSlice.items;
    final memories = memorySlice.items;
    final namesById = {
      for (final persona in backup.personas) persona.id: persona.name,
      for (final persona in personas ?? const <AiPersona>[])
        persona.id: persona.name,
    };
    final available = {
      if (_restoreEntireBackup)
        for (final persona in backup.personas) persona.id
      else ...[
        ..._personaIds,
        for (final persona in personas ?? const <AiPersona>[]) persona.id,
      ],
    };
    final existingShares = {
      for (final memory in memories ?? const <AiMemoryItem>[])
        memory.id: memory.sharedPersonaIds.toSet(),
    };
    final eligibleIds = {
      for (final memory in backup.memories)
        if ((_restoreEntireBackup || _memoryIds.contains(memory.id)) &&
            available.contains(memory.ownerPersonaId))
          memory.id,
    };
    final canRestore =
        !_restoring &&
        personas != null &&
        (_restoreEntireBackup ||
            _personaIds.isNotEmpty ||
            eligibleIds.isNotEmpty);
    final allSelected =
        _personaIds.length == backup.personas.length &&
        _memoryIds.length == backup.memories.length;
    return PageScaffold(
      title: l10n.aiHubBackupRestoreTitle,
      actions: [
        _sheetAction(
          enabled: canRestore,
          glyph: HatuGlyphs.history,
          label: l10n.aiHubRestoreAction,
          onPressed: () => unawaited(_restore(available, eligibleIds)),
        ),
      ],
      body: _SheetList(
        children: [
          Text(
            l10n.aiHubBackupRestorePermissions,
            style: AppTextStyle.footnote.of(context),
          ),
          generateGroup([
            _SelectionRow(
              title: Text(l10n.aiHubBackupRestoreEntire),
              selected: _restoreEntireBackup,
              onChanged: _restoring
                  ? null
                  : (selected) =>
                        setState(() => _restoreEntireBackup = selected),
            ),
            if (!_restoreEntireBackup)
              _SelectionRow(
                title: Text(l10n.aiHubBackupSelectAll),
                selected: allSelected,
                onChanged: _restoring
                    ? null
                    : (selected) => setState(() {
                        _personaIds.clear();
                        _memoryIds.clear();
                        if (selected) {
                          _personaIds.addAll(
                            backup.personas.map((persona) => persona.id),
                          );
                          _memoryIds.addAll(
                            backup.memories.map((memory) => memory.id),
                          );
                        }
                      }),
              ),
          ]),
          if (backup.personas.isNotEmpty) ...[
            Text(
              l10n.aiHubSheetPersonaTab,
              style: AppTextStyle.headline.of(context),
            ),
            generateGroup([
              for (final persona in backup.personas)
                _SelectionRow(
                  leading: AiPersonaAvatar(persona: persona, size: 32),
                  title: Text(persona.name),
                  selected:
                      _restoreEntireBackup || _personaIds.contains(persona.id),
                  onChanged: _restoring || _restoreEntireBackup
                      ? null
                      : (value) => _choose(_personaIds, persona.id, value),
                ),
            ]),
          ],
          if (backup.memories.isNotEmpty)
            Text(
              l10n.aiHubSheetMemoryTab,
              style: AppTextStyle.headline.of(context),
            ),
          for (final memory in backup.memories)
            generateGroup([
              _SelectionRow(
                title: Text(
                  memory.content,
                  maxLines: 4,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: Text(
                  available.contains(memory.ownerPersonaId)
                      ? l10n.aiHubBackupMemoryOwner(
                          namesById[memory.ownerPersonaId] ??
                              l10n.aiHubPersonaUnknown,
                        )
                      : l10n.aiHubBackupMemoryMissingOwner,
                ),
                selected: eligibleIds.contains(memory.id),
                onChanged:
                    _restoring ||
                        _restoreEntireBackup ||
                        !available.contains(memory.ownerPersonaId)
                    ? null
                    : (value) => _choose(_memoryIds, memory.id, value),
              ),
              if (eligibleIds.contains(memory.id))
                for (final personaId in memory.sharedPersonaIds)
                  _oldShareRow(
                    l10n,
                    memory.id,
                    personaId,
                    name: namesById[personaId] ?? l10n.aiHubPersonaUnknown,
                    hasCurrentShare:
                        existingShares[memory.id]?.contains(personaId) ?? false,
                    isAvailable: available.contains(personaId),
                  ),
            ]),
        ],
      ),
    );
  }

  Widget _oldShareRow(
    AppLocalizations l10n,
    String memoryId,
    String personaId, {
    required String name,
    required bool hasCurrentShare,
    required bool isAvailable,
  }) {
    final id = (memoryId, personaId);
    return _SelectionRow(
      title: Text(l10n.aiHubBackupOldShare(name)),
      subtitle: Text(
        hasCurrentShare
            ? l10n.aiHubBackupCurrentShare
            : isAvailable
            ? l10n.aiHubBackupOldShareHint
            : l10n.aiHubBackupMissingRecipient,
      ),
      selected: hasCurrentShare || (isAvailable && _restoreShares.contains(id)),
      onChanged: _restoring || hasCurrentShare || !isAvailable
          ? null
          : (value) => _choose(_restoreShares, id, value),
    );
  }
}

String _backupErrorLabel(AppLocalizations l10n, AiMemoryBackupError error) =>
    switch (error) {
      AiMemoryBackupError.passwordTooShort =>
        l10n.aiHubBackupExportPasswordTooShort,
      AiMemoryBackupError.wrongPasswordOrTampered =>
        l10n.aiHubBackupImportWrongPassword,
      AiMemoryBackupError.unsupportedVersion =>
        l10n.aiHubBackupImportUnsupported,
      AiMemoryBackupError.corrupt => l10n.aiHubBackupImportCorrupt,
      AiMemoryBackupError.empty => l10n.aiHubBackupImportPickFailed,
    };

/// 加密导出与导入入口。
class _MemoryBackupTransferCard extends StatelessWidget {
  const _MemoryBackupTransferCard({
    required this.exporting,
    required this.importing,
    required this.onExport,
    required this.onImport,
  });

  final bool exporting;
  final bool importing;
  final VoidCallback onExport;
  final VoidCallback onImport;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Card(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 10,
        children: [
          Text(
            l10n.aiHubBackupExportTitle,
            style: AppTextStyle.subheadline.of(context),
          ),
          Text(
            l10n.aiHubBackupExportSubtitle,
            style: AppTextStyle.footnote
                .of(context)
                .copyWith(color: context.colorScheme.onSurfaceVariant),
          ),
          Row(
            spacing: 10,
            children: [
              Expanded(
                child: TonalButton(
                  key: ValueKey(!exporting),
                  size: TonalButtonSize.compact,
                  glyph: AppGlyphs.export,
                  label: l10n.aiHubBackupExportAction,
                  onPressed: exporting || importing ? null : onExport,
                ),
              ),
              Expanded(
                child: TonalButton(
                  key: ValueKey(!importing),
                  size: TonalButtonSize.compact,
                  glyph: AppGlyphs.importFile,
                  label: l10n.aiHubBackupImportAction,
                  onPressed: exporting || importing ? null : onImport,
                ),
              ),
            ],
          ),
          Text(
            l10n.aiHubBackupImportSubtitle,
            style: AppTextStyle.footnote
                .of(context)
                .copyWith(color: context.colorScheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}

/// 导入预览：人格、记忆、归档、冲突与遗忘保护。
class _MemoryImportPreviewSheet extends StatefulWidget {
  const _MemoryImportPreviewSheet({required this.preview});

  final AiMemoryImportPreview preview;

  @override
  State<_MemoryImportPreviewSheet> createState() =>
      _MemoryImportPreviewSheetState();
}

class _MemoryImportPreviewSheetState extends State<_MemoryImportPreviewSheet> {
  var _restoreForgotten = false;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final preview = widget.preview;
    final style = AppTextStyle.footnote
        .of(context)
        .copyWith(color: context.colorScheme.onSurfaceVariant);
    return PageScaffold(
      title: l10n.aiHubBackupImportPreviewTitle,
      actions: [
        AppBarActionButton(
          data: IconButtonData(
            glyph: AppGlyphs.check,
            tooltip: l10n.aiHubBackupImportMergeAction,
            onPressed: () =>
                Navigator.of(context)
                    .pop((restoreForgotten: _restoreForgotten)),
          ),
        ),
      ],
      body: ListView(
        padding: context.listInsets.page(
          top: context.contentTopPadding,
          bottom: 24 + context.bottomInset,
        ),
        children: [
          Card(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 8,
              children: [
                Text(
                  l10n.aiHubBackupImportPreviewSummary(
                    preview.personas,
                    preview.memories,
                    preview.archived,
                    preview.conflictCount,
                  ),
                  style: AppTextStyle.subheadline.of(context),
                ),
                if (preview.forgottenSkipped > 0)
                  Text(
                    _restoreForgotten
                        ? l10n.aiHubBackupImportPreviewRestoring(
                            preview.forgottenSkipped,
                          )
                        : l10n.aiHubBackupImportPreviewForgotten(
                            preview.forgottenSkipped,
                          ),
                    style: style,
                  ),
                if (preview.conflicts.isNotEmpty)
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      for (final conflict in preview.conflicts.take(6))
                        MetaChip(label: conflict.memoryId),
                    ],
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          generateGroup([
            DecorationListItem(
              title: Text(l10n.aiHubBackupImportPreviewRestoreForgotten),
              subtitle: Text(l10n.aiHubMemoryForgetMessage),
              trailing: Switch(
                value: _restoreForgotten,
                semanticLabel: l10n.aiHubBackupImportPreviewRestoreForgotten,
                onChanged: (value) => setState(() => _restoreForgotten = value),
              ),
            ),
          ]),
        ],
      ),
    );
  }
}
