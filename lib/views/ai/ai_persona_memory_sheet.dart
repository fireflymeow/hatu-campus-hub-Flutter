import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hatucampushub/data/ai/ai_assistant_controller.dart';
import 'package:hatucampushub/data/ai/ai_assistant_models.dart';
import 'package:hatucampushub/data/ai/ai_memory_backup_codec.dart';
import 'package:hatucampushub/data/ai/ai_memory_importer.dart';
import 'package:hatucampushub/data/ai/ai_memory_recall.dart';
import 'package:hatucampushub/data/ai/ai_persona_avatar_presets.dart';
import 'package:hatucampushub/data/ai/ai_providers.dart';
import 'package:hatucampushub/data/core/native_bridge.dart';
import 'package:hatucampushub/l10n/l10n.dart';
import 'package:hatucampushub/ui/feedback/app_message.dart';
import 'package:hatucampushub/ui/icons/icons.dart';
import 'package:hatucampushub/ui/page/page_scaffold.dart';
import 'package:intl/intl.dart';
import 'package:prism_ui/prism_ui.dart';

import 'ai_persona_avatar.dart';

part 'ai_backup_sheet.dart';
part 'ai_memory_management.dart';

enum _SoulImportMode { create, replace }

enum _PersonaMemoryTab { persona, memory }

/// 打开 AI 人设与长期记忆管理弹窗。
Future<void> showAiPersonaMemorySheet(BuildContext context) => showSheet<void>(
  context: context,
  props: const SheetProps(detents: [0.5, 0.76, 0.94]),
  builder: (_) => const _AiPersonaMemorySheet(),
);

class _AiPersonaMemorySheet extends ConsumerStatefulWidget {
  const _AiPersonaMemorySheet();

  @override
  ConsumerState<_AiPersonaMemorySheet> createState() =>
      _AiPersonaMemorySheetState();
}

class _AiPersonaMemorySheetState extends ConsumerState<_AiPersonaMemorySheet> {
  var _tab = _PersonaMemoryTab.persona;
  var _importing = false;
  var _curating = false;
  var _archivedOnly = false;
  AiMemoryCategory? _memoryCategory;
  final _memorySearch = TextEditingController();

  AiAssistantController get _controller =>
      ref.read(aiAssistantControllerProvider.notifier);

  @override
  void dispose() {
    _memorySearch.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final (personaSlice, currentId, failed) = ref.watch(
      aiAssistantControllerProvider.select(
        (data) => (
          _SheetItems(data.value?.personas),
          data.value?.selectedPersonaId,
          data.hasError,
        ),
      ),
    );
    final personas = personaSlice.items;
    final selected = personas
        ?.where((persona) => persona.id == currentId)
        .firstOrNull;
    final memoryTab = _tab == _PersonaMemoryTab.memory;
    final visible = memoryTab && currentId != null
        ? ref
                  .watch(
                    aiAssistantControllerProvider.select(
                      (data) => _SheetItems(
                        data.value?.memories
                            .where((item) => item.isVisibleTo(currentId))
                            .toList(),
                      ),
                    ),
                  )
                  .items ??
              const <AiMemoryItem>[]
        : const <AiMemoryItem>[];
    final owned = visible
        .where(
          (memory) => memory.ownerPersonaId == currentId && !memory.isForgotten,
        )
        .toList();

    return PageScaffold(
      title: l10n.aiHubCapPersonaMemoryTitle,
      isLoading: personas == null && !failed,
      iconActions: [
        if (selected != null)
          IconButtonData(
            glyph: AppGlyphs.add,
            tooltip: _tab == _PersonaMemoryTab.persona
                ? l10n.aiHubPersonaAddButton
                : l10n.aiHubMemoryAddButton,
            onPressed: () {
              if (_tab == _PersonaMemoryTab.persona) {
                unawaited(_openPersonaForm(context));
              } else {
                unawaited(_openMemoryForm(context));
              }
            },
          ),
        if (selected != null && !memoryTab)
          IconButtonData(
            glyph: AppGlyphs.upload,
            tooltip: l10n.aiHubSoulImport,
            onPressed: () => unawaited(_importSoul(selected)),
          ),
        if (memoryTab && owned.isNotEmpty)
          IconButtonData(
            glyph: AppGlyphs.clearAll,
            tooltip: l10n.aiHubMemoryClearAllButton,
            onPressed: () => unawaited(_confirmClearMemories(context, owned)),
          ),
        if (selected != null)
          IconButtonData(
            glyph: AppGlyphs.cloudSync,
            tooltip: l10n.aiHubBackupTitle,
            onPressed: () => unawaited(
              showFormSheet<void>(
                context: context,
                builder: (_) => const _AiBackupSheet(),
              ),
            ),
          ),
      ],
      body: personas == null
          ? failed
                ? Center(
                    child: _SheetStatus(
                      label: l10n.aiHubAssistantLoadError,
                      action: TextButton(
                        onPressed: () =>
                            ref.invalidate(aiAssistantControllerProvider),
                        child: Text(l10n.aiHubSheetRetry),
                      ),
                    ),
                  )
                : const SizedBox.shrink()
          : Builder(
              builder: (context) => ListView(
                padding: context.listInsets.page(
                  top: context.contentTopPadding,
                  bottom: 24 + context.bottomInset,
                ),
                children: [
                  SegmentedControl<_PersonaMemoryTab>(
                    size: TonalButtonSize.section,
                    stretches: true,
                    segments: [
                      (_PersonaMemoryTab.persona, l10n.aiHubSheetPersonaTab),
                      (_PersonaMemoryTab.memory, l10n.aiHubSheetMemoryTab),
                    ],
                    value: _tab,
                    onChanged: (next) => setState(() => _tab = next),
                  ),
                  const SizedBox(height: 14),
                  if (memoryTab)
                    ..._buildMemoryCenter(
                      context,
                      memories: visible,
                      personas: personas,
                      selectedId: currentId,
                    )
                  else
                    ..._buildPersonaList(
                      context,
                      personas: personas,
                      selectedPersonaId:
                          currentId ?? AiPersona.defaultPersonaId,
                    ),
                ],
              ),
            ),
    );
  }

  Future<void> _openSoul(String id) => showSheet<void>(
    context: context,
    props: const SheetProps(detents: [0.76, 0.94]),
    builder: (_) => _AiSoulSheet(personaId: id),
  );

  Future<void> _importSoul(AiPersona persona) async {
    if (_importing) return;
    _importing = true;
    try {
      final mode = await showSheet<_SoulImportMode>(
        context: context,
        builder: (context) {
          final l10n = context.l10n;
          return PageScaffold(
            title: l10n.aiHubSoulImport,
            body: _SheetList(
              children: [
                generateGroup([
                  DecorationListItem(
                    title: Text(l10n.aiHubSoulImportCreate),
                    onPressed: () =>
                        Navigator.of(context).pop(_SoulImportMode.create),
                  ),
                  DecorationListItem(
                    title: Text(l10n.aiHubSoulImportReplace(persona.name)),
                    subtitle: Text(l10n.aiHubSoulImportReplaceHint),
                    onPressed: () =>
                        Navigator.of(context).pop(_SoulImportMode.replace),
                  ),
                ]),
              ],
            ),
          );
        },
      );
      if (!mounted || mode == null) return;
      final soul = await NativeBridge.pickSoulFile();
      if (!mounted || soul == null) return;
      if (!_validSoul(soul)) {
        showAppToast(
          context,
          context.l10n.aiHubSoulImportError,
          level: BannerLevel.error,
        );
        return;
      }
      if (mode == _SoulImportMode.create) {
        await _openPersonaForm(context, importedSoul: soul);
        return;
      }
      final l10n = context.l10n;
      final confirmed = await _confirmSheetAction(
        context,
        title: l10n.aiHubSoulImportReplace(persona.name),
        message: l10n.aiHubSoulImportReplaceHint,
        action: l10n.aiHubConfirmAction,
      );
      if (!confirmed || !mounted) return;
      await _writeSheet(
        context,
        () => _controller.updatePersonaSoul(persona.id, soul),
        success: l10n.aiHubSoulSaved,
      );
    } on PlatformException {
      if (mounted) {
        showAppToast(
          context,
          context.l10n.aiHubSoulImportError,
          level: BannerLevel.error,
        );
      }
    } finally {
      _importing = false;
    }
  }

  List<Widget> _buildPersonaList(
    BuildContext context, {
    required List<AiPersona> personas,
    required String selectedPersonaId,
  }) {
    final l10n = context.l10n;
    final colorScheme = context.colorScheme;
    return [
      generateGroup([
        for (final persona in personas)
          _buildPersonaItem(
            context,
            persona: persona,
            isActive: persona.id == selectedPersonaId,
            colorScheme: colorScheme,
            l10n: l10n,
          ),
      ]),
    ];
  }

  Widget _buildPersonaItem(
    BuildContext context, {
    required AiPersona persona,
    required bool isActive,
    required ColorScheme colorScheme,
    required AppLocalizations l10n,
  }) {
    return DecorationListItem(
      isSelected: isActive,
      leading: AiPersonaAvatar(persona: persona, size: 36),
      title: Row(
        spacing: 6,
        children: [
          Flexible(
            child: Text(
              persona.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          if (isActive)
            TonalChip(
              label: l10n.aiHubPersonaActiveTag,
              color: colorScheme.primaryContainer,
              foregroundColor: colorScheme.onPrimaryContainer,
            ),
        ],
      ),
      subtitle: Text(
        persona.tagline,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            key: ValueKey('ai_persona_edit_${persona.id}'),
            tooltip: l10n.aiHubEditAction,
            icon: GlyphIcon(
              AppGlyphs.edit,
              size: 18,
              color: colorScheme.onSurfaceVariant,
            ),
            onPressed: () =>
                unawaited(_openPersonaForm(context, initial: persona)),
          ),
          if (!persona.isBuiltIn)
            IconButton(
              key: ValueKey('ai_persona_delete_${persona.id}'),
              tooltip: l10n.aiHubDeleteAction,
              icon: GlyphIcon(
                AppGlyphs.delete,
                size: 18,
                color: colorScheme.onSurfaceVariant,
              ),
              onPressed: () =>
                  unawaited(_confirmDeletePersona(context, persona)),
            ),
        ],
      ),
      onPressed: isActive
          // 当前使用中的人格：整行可点进详情（含完整 SOUL），不再需要单独的「查看」按钮。
          ? () => unawaited(_openSoul(persona.id))
          : () => unawaited(
              _writeSheet(
                context,
                () => _controller.selectPersona(persona.id),
                success: l10n.aiHubPersonaSwitchedToast(persona.name),
              ),
            ),
    );
  }

  List<Widget> _buildMemoryCenter(
    BuildContext context, {
    required List<AiMemoryItem> memories,
    required List<AiPersona> personas,
    required String? selectedId,
  }) {
    final l10n = context.l10n;
    final colorScheme = context.colorScheme;
    final memoryData = ref.watch(
      aiAssistantControllerProvider.select((data) => data.value?.memoryData),
    );
    final settings = ref.watch(
      aiSettingsProvider.select((value) => value.value?.embedding),
    );
    final lastRecall = ref.watch(
      aiAssistantControllerProvider.select((data) => data.value?.lastRecall),
    );
    final query = _memorySearch.text.trim().toLowerCase();
    final filtered =
        [
          for (final item in memories)
            if (item.status ==
                    (_archivedOnly
                        ? AiMemoryStatus.archived
                        : AiMemoryStatus.active) &&
                (_memoryCategory == null || item.category == _memoryCategory) &&
                (query.isEmpty || item.content.toLowerCase().contains(query)))
              item,
        ]..sort((a, b) {
          final byImportance = b.importance.compareTo(a.importance);
          return byImportance != 0
              ? byImportance
              : b.effectiveUpdatedAt.compareTo(a.effectiveUpdatedAt);
        });
    const budget = AiMemoryBudget.standard;
    final usage = budget.usage([
      for (final item in memoryData?.memories ?? memories)
        if (item.isCore && item.isVisibleTo(selectedId ?? ''))
          (item.category, item.content),
    ]);
    return [
      _MemoryToolbar(
        searchController: _memorySearch,
        category: _memoryCategory,
        archivedOnly: _archivedOnly,
        onCategoryChanged: (value) => setState(() => _memoryCategory = value),
        onArchivedChanged: (value) => setState(() => _archivedOnly = value),
        onSearchChanged: () => setState(() {}),
      ),
      const SizedBox(height: 12),
      _MemoryStatusCard(
        budget: budget,
        usage: usage,
        semanticEnabled: settings?.isConfigured ?? false,
        lastRecall: lastRecall,
        lastCurationAt: memoryData?.lastCurationAt,
        operationCount: memoryData?.operations.length ?? 0,
        curating: _curating,
        onCuration: () => unawaited(_runCuration(context)),
        onOperations: () => unawaited(_openOperations(context)),
      ),
      const SizedBox(height: 12),
      Text(
        l10n.aiHubMemoryCountSummary(filtered.length),
        style: AppTextStyle.footnote
            .of(context)
            .toTabular
            .copyWith(color: colorScheme.onSurfaceVariant),
      ),
      const SizedBox(height: 10),
      if (filtered.isEmpty)
        _SheetStatus(
          label: query.isNotEmpty
              ? l10n.aiHubMemorySearchEmpty
              : l10n.aiHubMemoryEmpty,
        )
      else
        generateGroup([
          for (final item in filtered)
            _MemoryItemTile(
              item: item,
              isOwned: item.ownerPersonaId == selectedId,
              ownerName:
                  personas
                      .where((persona) => persona.id == item.ownerPersonaId)
                      .firstOrNull
                      ?.name ??
                  l10n.aiHubPersonaUnknown,
              onEdit: () => unawaited(_openMemoryForm(context, initial: item)),
              onView: () => unawaited(_viewMemory(context, item)),
              onToggle: (value) => unawaited(
                _writeSheet(
                  context,
                  () => _controller.toggleMemory(item.id, value),
                ),
              ),
              onArchive: () => unawaited(_archiveMemory(context, item)),
              onRestore: () => unawaited(_restoreMemory(context, item)),
              onToggleCore: () => unawaited(_toggleMemoryCore(context, item)),
              onHistory: () => unawaited(_openHistory(context, item)),
              onForget: () => unawaited(_forgetMemory(context, item)),
            ),
        ]),
    ];
  }

  Future<void> _viewMemory(BuildContext context, AiMemoryItem item) async {
    final l10n = context.l10n;
    await showFormSheet<void>(
      context: context,
      props: const SheetProps(detents: [0.6, 0.85]),
      builder: (_) => PageScaffold(
        title: l10n.aiHubMemoryOwnerBadge(
          ref
                  .read(aiAssistantControllerProvider)
                  .value
                  ?.personas
                  .where((persona) => persona.id == item.ownerPersonaId)
                  .firstOrNull
                  ?.name ??
              l10n.aiHubPersonaUnknown,
        ),
        body: ListView(
          padding: context.listInsets.page(
            top: context.contentTopPadding,
            bottom: 24 + context.bottomInset,
          ),
          children: [
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: [
                MetaChip(label: _memoryCategoryLabel(l10n, item.category)),
                if (item.isSharedProfile)
                  MetaChip(label: l10n.aiHubMemorySharedBadge),
                if (item.isCore) MetaChip(label: l10n.aiHubMemoryCore),
              ],
            ),
            const SizedBox(height: 12),
            SelectableText(item.content),
          ],
        ),
      ),
    );
  }

  Future<void> _runCuration(BuildContext context) async {
    if (_curating) return;
    final l10n = context.l10n;
    setState(() => _curating = true);
    try {
      final report = await _controller.curateMemories(force: true);
      if (!context.mounted) return;
      if (report == null) {
        showAppToast(
          context,
          l10n.aiHubMemoryCurationFailed,
          level: BannerLevel.error,
        );
      } else if (!report.changed) {
        showAppToast(context, l10n.aiHubMemoryCurationNoChange);
      } else {
        showAppToast(
          context,
          l10n.aiHubMemoryCurationDone(report.mergedGroups, report.archived),
        );
      }
    } on Object {
      if (context.mounted) {
        showAppToast(
          context,
          l10n.aiHubMemoryCurationFailed,
          level: BannerLevel.error,
        );
      }
    } finally {
      if (mounted) setState(() => _curating = false);
    }
  }

  Future<void> _openOperations(BuildContext context) async {
    final operations =
        ref.read(aiAssistantControllerProvider).value?.memoryOperations ??
        const <AiMemoryOperation>[];
    await showFormSheet<void>(
      context: context,
      props: const SheetProps(detents: [0.8, 0.94]),
      builder: (_) => _MemoryOperationsSheet(operations: operations),
    );
  }

  Future<void> _openHistory(BuildContext context, AiMemoryItem item) async {
    final revisions =
        ref.read(aiAssistantControllerProvider).value?.revisionsFor(item.id) ??
        const <AiMemoryRevision>[];
    await showFormSheet<void>(
      context: context,
      props: const SheetProps(detents: [0.72, 0.9]),
      builder: (_) => _MemoryHistorySheet(revisions: revisions),
    );
  }

  Future<void> _archiveMemory(BuildContext context, AiMemoryItem item) async {
    final withSummary = item.category == AiMemoryCategory.task;
    await _writeSheet(
      context,
      () => _controller.archiveMemory(item.id, withSummary: withSummary),
      success: withSummary
          ? context.l10n.aiHubMemoryArchiveToast
          : context.l10n.aiHubMemoryArchivePlainToast,
    );
  }

  Future<void> _restoreMemory(BuildContext context, AiMemoryItem item) =>
      _writeSheet(
        context,
        () => _controller.restoreMemory(item.id),
        success: context.l10n.aiHubMemoryRestoreToast,
      );

  Future<void> _toggleMemoryCore(BuildContext context, AiMemoryItem item) =>
      _writeSheet(
        context,
        () => _controller.configureMemory(
          item.id,
          coreOverride: item.isCore ? false : true,
        ),
        success: context.l10n.aiHubMemoryCoreToast,
      );

  Future<void> _forgetMemory(BuildContext context, AiMemoryItem item) async {
    final l10n = context.l10n;
    final confirmed = await _confirmSheetAction(
      context,
      title: l10n.aiHubMemoryForgetTitle,
      message: l10n.aiHubMemoryForgetMessage,
      action: l10n.aiHubDeleteAction,
      destructive: true,
    );
    if (!confirmed || !context.mounted) return;
    await _writeSheet(
      context,
      () => _controller.deleteMemory(item.id),
      success: l10n.aiHubMemoryForgetToast,
    );
  }

  Future<void> _confirmDeletePersona(
    BuildContext context,
    AiPersona persona,
  ) async {
    final l10n = context.l10n;
    final confirmed = await _confirmSheetAction(
      context,
      title: l10n.aiHubPersonaDeleteTitle,
      message: l10n.aiHubPersonaDeleteMessage(persona.name),
      action: l10n.aiHubDeleteAction,
      destructive: true,
    );
    if (!confirmed || !context.mounted) return;
    await _writeSheet(
      context,
      () => _controller.deletePersona(persona.id),
      success: l10n.aiHubPersonaDeletedToast(persona.name),
    );
  }

  Future<void> _openMemoryForm(
    BuildContext context, {
    AiMemoryItem? initial,
  }) async {
    final saved = await showFormSheet<bool>(
      context: context,
      props: const SheetProps(detents: [0.68, 0.9]),
      builder: (_) => _AiMemoryFormSheet(initial: initial),
    );
    if (saved != true || !context.mounted) return;
    showAppToast(
      context,
      context.l10n.aiHubMemorySavedToast,
      level: BannerLevel.success,
    );
  }

  Future<void> _confirmClearMemories(
    BuildContext context,
    List<AiMemoryItem> owned,
  ) async {
    final l10n = context.l10n;
    final confirmed = await _confirmSheetAction(
      context,
      title: l10n.aiHubMemoryClearConfirmTitle,
      message: l10n.aiHubMemoryClearConfirmMessage(owned.length),
      action: l10n.aiHubConfirmAction,
      destructive: true,
    );
    if (!confirmed || !context.mounted) return;
    final currentId = ref
        .read(aiAssistantControllerProvider)
        .value
        ?.selectedPersonaId;
    if (currentId != owned.first.ownerPersonaId) return;
    await _writeSheet(
      context,
      _controller.clearAllMemories,
      success: l10n.aiHubMemoryClearedToast,
    );
  }
}

Future<void> _openPersonaForm(
  BuildContext context, {
  AiPersona? initial,
  String? importedSoul,
}) async {
  final saved = await showFormSheet<AiPersona>(
    context: context,
    props: const SheetProps(detents: [0.82, 0.94]),
    builder: (_) =>
        _AiPersonaFormSheet(initial: initial, importedSoul: importedSoul),
  );
  if (saved == null || !context.mounted) return;
  showAppToast(
    context,
    context.l10n.aiHubPersonaSavedToast(saved.name),
    level: BannerLevel.success,
  );
}

class _AiPersonaFormSheet extends ConsumerStatefulWidget {
  const _AiPersonaFormSheet({this.initial, this.importedSoul});

  final AiPersona? initial;
  final String? importedSoul;

  @override
  ConsumerState<_AiPersonaFormSheet> createState() =>
      _AiPersonaFormSheetState();
}

class _AiPersonaFormSheetState extends ConsumerState<_AiPersonaFormSheet> {
  late final TextEditingController _nameController;
  late final TextEditingController _taglineController;
  late final TextEditingController _greetingController;
  late final TextEditingController _promptController;
  var _saving = false;
  late String _avatar;
  late String _avatarColor;
  late int _roleIndex;
  var _pickingAvatar = false;

  @override
  void initState() {
    super.initState();
    final initial = widget.initial;
    _nameController = TextEditingController(text: initial?.name ?? '');
    _taglineController = TextEditingController(text: initial?.tagline ?? '');
    _greetingController = TextEditingController(text: initial?.greeting ?? '');
    _promptController = TextEditingController(
      text: widget.importedSoul ?? initial?.systemPrompt ?? '',
    );
    _avatar = initial?.normalizedAvatar ?? AiPersonaAvatars.defaultKey;
    _avatarColor =
        initial?.effectiveAvatarColor ??
        AiPersonaAvatars.presetOf(_avatar).defaultColor;
    _roleIndex = AiPersonaAvatars.presets.indexWhere(
      (preset) => preset.key == _avatar,
    );
    if (_roleIndex < 0) _roleIndex = 0;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _taglineController.dispose();
    _greetingController.dispose();
    _promptController.dispose();
    super.dispose();
  }

  bool get _busy => _pickingAvatar || _saving;

  /// 当前角色名：相册图片头像显示「自定义照片」。
  String _avatarRoleName(AppLocalizations l10n) =>
      AiPersonaAvatars.isPickedImage(_avatar)
      ? l10n.aiHubPersonaAvatarPhoto
      : _avatarRoleLabel(l10n, _avatar);

  /// 左右切换角色：按环形顺序推进，切回预置角色时若旧底色不在新色板里则回落默认色。
  void _switchAvatarRole(int delta) {
    if (_busy) return;
    const presets = AiPersonaAvatars.presets;
    final next = (_roleIndex + delta + presets.length) % presets.length;
    final preset = presets[next];
    setState(() {
      _roleIndex = next;
      _avatar = preset.key;
      _avatarColor = preset.resolveColor(_avatarColor);
    });
  }

  void _selectAvatarColor(String hex) {
    if (_saving || _pickingAvatar) return;
    setState(() => _avatarColor = hex);
  }

  void _applyPickedAvatar(String avatar) {
    setState(() {
      _avatar = avatar;
      final index = AiPersonaAvatars.presets.indexWhere(
        (preset) => preset.key == avatar,
      );
      if (index >= 0) _roleIndex = index;
    });
  }

  Future<void> _pickAvatar() async {
    if (_pickingAvatar || _saving) return;
    setState(() => _pickingAvatar = true);
    try {
      final avatar = await NativeBridge.pickAssistantAvatar();
      if (avatar != null && mounted) _applyPickedAvatar(avatar);
    } on PlatformException {
      if (mounted) {
        showAppToast(
          context,
          context.l10n.aiHubPersonaAvatarError,
          level: BannerLevel.error,
        );
      }
    } finally {
      if (mounted) setState(() => _pickingAvatar = false);
    }
  }

  Future<void> _pasteAvatar() async {
    if (_pickingAvatar || _saving) return;
    setState(() => _pickingAvatar = true);
    try {
      final avatar = await NativeBridge.readClipboardAvatar();
      if (!mounted) return;
      if (avatar == null) {
        showAppToast(
          context,
          context.l10n.aiHubPersonaAvatarPasteEmpty,
          level: BannerLevel.warning,
        );
      } else {
        _applyPickedAvatar(avatar);
      }
    } on PlatformException {
      if (mounted) {
        showAppToast(
          context,
          context.l10n.aiHubPersonaAvatarError,
          level: BannerLevel.error,
        );
      }
    } finally {
      if (mounted) setState(() => _pickingAvatar = false);
    }
  }

  Future<void> _submit() async {
    final name = _nameController.text.trim();
    final prompt = _promptController.text;
    if (_saving || _pickingAvatar || name.isEmpty || !_validSoul(prompt)) {
      return;
    }
    setState(() => _saving = true);
    try {
      await _writeSheet(context, () async {
        final saved = await ref
            .read(aiAssistantControllerProvider.notifier)
            .saveCustomPersona(
              id: widget.initial?.id,
              name: name,
              tagline: _taglineController.text.trim(),
              greeting: _greetingController.text.trim(),
              systemPrompt: prompt,
              avatar: _avatar,
              avatarColor: _avatarColor,
              selectAfterSave: widget.initial == null,
            );
        if (mounted) Navigator.of(context).pop(saved);
      });
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final listenable = Listenable.merge([_nameController, _promptController]);

    return PageScaffold(
      title: widget.initial == null
          ? l10n.aiHubPersonaCreateTitle
          : l10n.aiHubPersonaEditTitle,
      resizeToAvoidBottomInset: true,
      actions: [
        ListenableBuilder(
          listenable: listenable,
          builder: (context, _) {
            final canSave =
                !_saving &&
                !_pickingAvatar &&
                _nameController.text.trim().isNotEmpty &&
                _validSoul(_promptController.text);
            return AppBarActionButton(
              key: ValueKey('ai_persona_form_save_$canSave'),
              data: IconButtonData(
                glyph: AppGlyphs.check,
                tooltip: l10n.aiHubSaveAction,
                onPressed: canSave ? () => unawaited(_submit()) : null,
              ),
            );
          },
        ),
      ],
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
              spacing: 14,
              children: [
                _SheetFieldGroup(
                  label: l10n.aiHubPersonaAvatarLabel,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: 12,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          IconButton(
                            key: const ValueKey('ai_persona_avatar_role_prev'),
                            tooltip: l10n.aiHubPersonaAvatarPrevRole,
                            onPressed: _busy
                                ? null
                                : () => _switchAvatarRole(-1),
                            icon: const GlyphIcon(AppGlyphs.chevronBack),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 18),
                            child: AiPersonaAvatar(
                              persona: AiPersona.defaultPersona.copyWith(
                                avatar: _avatar,
                                avatarColor: _avatarColor,
                              ),
                              size: 96,
                            ),
                          ),
                          IconButton(
                            key: const ValueKey('ai_persona_avatar_role_next'),
                            tooltip: l10n.aiHubPersonaAvatarNextRole,
                            onPressed: _busy
                                ? null
                                : () => _switchAvatarRole(1),
                            icon: const GlyphIcon(AppGlyphs.chevronForward),
                          ),
                        ],
                      ),
                      Semantics(
                        liveRegion: true,
                        child: Text(
                          _avatarRoleName(l10n),
                          key: const ValueKey('ai_persona_avatar_role_name'),
                          textAlign: TextAlign.center,
                          style: AppTextStyle.subheadline.of(
                            context,
                            emphasized: true,
                          ),
                        ),
                      ),
                      // 相册图片头像不参与底色选择。
                      if (!AiPersonaAvatars.isPickedImage(_avatar)) ...[
                        Text(
                          l10n.aiHubPersonaAvatarColorLabel,
                          style: AppTextStyle.footnote
                              .of(context, emphasized: true)
                              .copyWith(
                                color: context.colorScheme.onSurfaceVariant,
                              ),
                        ),
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          child: Row(
                            spacing: 4,
                            children: [
                              for (final color in AiPersonaAvatars.presetOf(
                                _avatar,
                              ).colors)
                                _AvatarColorTile(
                                  key: ValueKey(
                                    'ai_persona_avatar_color_${color.hex}',
                                  ),
                                  color: color,
                                  selected: _avatarColor == color.hex,
                                  label: l10n.aiHubPersonaAvatarColorSwatch(
                                    _avatarColorName(l10n, color.nameKey),
                                  ),
                                  onPressed: () =>
                                      _selectAvatarColor(color.hex),
                                ),
                            ],
                          ),
                        ),
                      ],
                      PopupAnchor(
                        key: const ValueKey('ai_persona_avatar_entry'),
                        placement: PopupPlacement.belowPoint,
                        targetBuilder: (open) => Center(
                          child: TonalButton(
                            key: ValueKey(_busy),
                            glyph: AppGlyphs.photos,
                            label: l10n.aiHubPersonaAvatarEntry,
                            onPressed: _busy ? null : open,
                          ),
                        ),
                        popupBuilder: (_) => PopupMenu(
                          items: [
                            PopupMenuItem(
                              glyph: AppGlyphs.photos,
                              label: l10n.aiHubPersonaAvatarUploadPhoto,
                              onPressed: _busy
                                  ? null
                                  : () => unawaited(_pickAvatar()),
                            ),
                            PopupMenuItem(
                              glyph: AppGlyphs.paste,
                              label: l10n.aiHubPersonaAvatarPastePhoto,
                              onPressed: _busy
                                  ? null
                                  : () => unawaited(_pasteAvatar()),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                _SheetFieldGroup(
                  label: l10n.aiHubPersonaNameLabel,
                  child: TextField(
                    controller: _nameController,
                    textInputAction: TextInputAction.next,
                    decoration: InputDecoration(
                      hintText: l10n.aiHubPersonaNameHint,
                    ),
                  ),
                ),
                _SheetFieldGroup(
                  label: l10n.aiHubPersonaTaglineLabel,
                  child: TextField(
                    controller: _taglineController,
                    textInputAction: TextInputAction.next,
                    decoration: InputDecoration(
                      hintText: l10n.aiHubPersonaTaglineHint,
                    ),
                  ),
                ),
                _SheetFieldGroup(
                  label: l10n.aiHubPersonaGreetingLabel,
                  child: TextField(
                    controller: _greetingController,
                    minLines: 2,
                    maxLines: 4,
                    decoration: InputDecoration(
                      hintText: l10n.aiHubPersonaGreetingHint,
                    ),
                  ),
                ),
                _SheetFieldGroup(
                  label: l10n.aiHubSoulTitle,
                  child: ValueListenableBuilder<TextEditingValue>(
                    valueListenable: _promptController,
                    builder: (context, value, _) => TextField(
                      controller: _promptController,
                      minLines: 4,
                      maxLines: 8,
                      decoration: InputDecoration(
                        hintText: l10n.aiHubPersonaPromptHint,
                        errorText: _soulTooLong(value.text)
                            ? l10n.aiHubSoulLengthError
                            : null,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _AiMemoryFormSheet extends ConsumerStatefulWidget {
  const _AiMemoryFormSheet({this.initial});

  final AiMemoryItem? initial;

  @override
  ConsumerState<_AiMemoryFormSheet> createState() => _AiMemoryFormSheetState();
}

class _AiMemoryFormSheetState extends ConsumerState<_AiMemoryFormSheet> {
  late final TextEditingController _contentController;
  late AiMemoryCategory _category;
  var _saving = false;

  @override
  void initState() {
    super.initState();
    _contentController = TextEditingController(
      text: widget.initial?.content ?? '',
    );
    _category = widget.initial?.category ?? AiMemoryCategory.profile;
  }

  @override
  void dispose() {
    _contentController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final content = _contentController.text.trim();
    if (_saving || content.isEmpty) return;
    setState(() => _saving = true);
    try {
      await _writeSheet(context, () async {
        final controller = ref.read(aiAssistantControllerProvider.notifier);
        final initial = widget.initial;
        if (initial == null) {
          await controller.addMemory(content: content, category: _category);
        } else {
          await controller.updateMemory(
            initial.id,
            content: content,
            category: _category,
          );
        }
        if (mounted) Navigator.of(context).pop(true);
      });
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _changeCore(AiMemoryItem item, {bool clear = false}) async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      await _writeSheet(
        context,
        () => ref
            .read(aiAssistantControllerProvider.notifier)
            .configureMemory(
              item.id,
              coreOverride: clear ? null : !item.isCore,
              clearCoreOverride: clear,
            ),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final initial = widget.initial;
    final item = initial == null
        ? null
        : ref.watch(
            aiAssistantControllerProvider.select(
              (data) => data.value?.memories
                  .where((memory) => memory.id == initial.id)
                  .firstOrNull,
            ),
          );

    return PageScaffold(
      title: widget.initial == null
          ? l10n.aiHubMemoryCreateTitle
          : l10n.aiHubMemoryEditTitle,
      resizeToAvoidBottomInset: true,
      actions: [
        ValueListenableBuilder<TextEditingValue>(
          valueListenable: _contentController,
          builder: (context, value, _) {
            final canSave =
                !_saving &&
                (initial == null || item != null) &&
                value.text.trim().isNotEmpty;
            return AppBarActionButton(
              key: ValueKey('ai_memory_form_save_$canSave'),
              data: IconButtonData(
                glyph: AppGlyphs.check,
                tooltip: l10n.aiHubSaveAction,
                onPressed: canSave ? () => unawaited(_submit()) : null,
              ),
            );
          },
        ),
      ],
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
              spacing: 14,
              children: [
                _SheetFieldGroup(
                  label: l10n.aiHubMemoryCategoryLabel,
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final category in AiMemoryCategory.values)
                        Chip(
                          label: _memoryCategoryLabel(l10n, category),
                          selected: _category == category,
                          onPressed: () => setState(() => _category = category),
                        ),
                    ],
                  ),
                ),
                _SheetFieldGroup(
                  label: l10n.aiHubMemoryContentLabel,
                  child: TextField(
                    controller: _contentController,
                    minLines: 3,
                    maxLines: 6,
                    decoration: InputDecoration(
                      hintText: l10n.aiHubMemoryContentHint,
                    ),
                  ),
                ),
                if (item != null)
                  generateGroup([
                    DecorationListItem(
                      title: Text(
                        item.isCore
                            ? l10n.aiHubMemoryUnpin
                            : l10n.aiHubMemoryPin,
                      ),
                      onPressed: _saving
                          ? null
                          : () => unawaited(_changeCore(item)),
                    ),
                    if (item.coreOverride != null)
                      DecorationListItem(
                        title: Text(l10n.aiHubMemoryResetCore),
                        onPressed: _saving
                            ? null
                            : () => unawaited(_changeCore(item, clear: true)),
                      ),
                    DecorationListItem(
                      title: Text(l10n.aiHubMemoryShareTitle),
                      subtitle: Text(
                        l10n.aiHubMemoryShareCount(
                          item.sharedPersonaIds.length,
                        ),
                      ),
                      onPressed: _saving
                          ? null
                          : () => unawaited(
                              showFormSheet<void>(
                                context: context,
                                builder: (_) => _MemoryShareSheet(item: item),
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

class _SheetFieldGroup extends StatelessWidget {
  const _SheetFieldGroup({required this.label, required this.child});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 6,
      children: [
        Text(
          label,
          style: AppTextStyle.footnote
              .of(context, emphasized: true)
              .copyWith(color: colorScheme.onSurfaceVariant),
        ),
        child,
      ],
    );
  }
}

String _avatarRoleLabel(AppLocalizations l10n, String key) => switch (key) {
  'book' => l10n.aiHubPersonaAvatarBook,
  'sparkle' => l10n.aiHubPersonaAvatarSparkle,
  'heart' => l10n.aiHubPersonaAvatarHeart,
  'schedule' => l10n.aiHubPersonaAvatarSchedule,
  'due' => l10n.aiHubPersonaAvatarDue,
  'campus' => l10n.aiHubPersonaAvatarCampus,
  _ => l10n.aiHubPersonaAvatarBot,
};

Color _avatarHexColor(String hex) =>
    Color(0xFF000000 | int.parse(hex.substring(1), radix: 16));

/// 头像角色选择子：真实头像 + 选中环，尺寸固定以免窄屏溢出一排。
/// 当前角色的一个可选底色块；选中态用同色粗环 + 对勾双重标识。
class _AvatarColorTile extends StatelessWidget {
  const _AvatarColorTile({
    super.key,
    required this.color,
    required this.label,
    required this.selected,
    required this.onPressed,
  });

  static const _size = 36.0;
  static const _dot = 28.0;
  static const _ring = 2.5;

  final AiPersonaAvatarColor color;
  final String label;
  final bool selected;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final fill = _avatarHexColor(color.hex);
    final check = ThemeData.estimateBrightnessForColor(fill) == Brightness.dark
        ? Colors.white
        : Colors.black;
    return SizedBox.square(
      dimension: _size,
      child: PressSurface(
        fill: Colors.transparent,
        shape: AppShape.circle,
        ringStandsOff: selected,
        selected: selected,
        childFills: true,
        onPressed: onPressed,
        child: Semantics(
          button: true,
          selected: selected,
          label: label,
          child: Stack(
            alignment: Alignment.center,
            children: [
              if (selected)
                DecoratedBox(
                  decoration: ShapeDecoration(
                    shape: AppShape.circle.copyWith(
                      side: BorderSide(color: fill, width: _ring),
                    ),
                  ),
                  child: const SizedBox.expand(),
                ),
              SizedBox.square(
                dimension: _dot,
                child: DecoratedBox(
                  decoration: ShapeDecoration(
                    color: fill,
                    shape: AppShape.circle,
                  ),
                ),
              ),
              if (selected)
                GlyphIcon(AppGlyphs.check, size: 16, fill: 1, color: check),
            ],
          ),
        ),
      ),
    );
  }
}

String _avatarColorName(AppLocalizations l10n, String key) => switch (key) {
  'originalLightCoolBlue' => l10n.aiHubPersonaAvatarColorOriginalLightCoolBlue,
  'lightCoral' => l10n.aiHubPersonaAvatarColorLightCoral,
  'sageGreen' => l10n.aiHubPersonaAvatarColorSageGreen,
  'wheatYellow' => l10n.aiHubPersonaAvatarColorWheatYellow,
  'skyAzure' => l10n.aiHubPersonaAvatarColorSkyAzure,
  'lotusPurple' => l10n.aiHubPersonaAvatarColorLotusPurple,
  'warmTerracotta' => l10n.aiHubPersonaAvatarColorWarmTerracotta,
  'grayBlue' => l10n.aiHubPersonaAvatarColorGrayBlue,
  'deepTeal' => l10n.aiHubPersonaAvatarColorDeepTeal,
  'deepIndigoPurple' => l10n.aiHubPersonaAvatarColorDeepIndigoPurple,
  'originalLightSageGreen' =>
    l10n.aiHubPersonaAvatarColorOriginalLightSageGreen,
  'maltYellow' => l10n.aiHubPersonaAvatarColorMaltYellow,
  'shallowWaterCyan' => l10n.aiHubPersonaAvatarColorShallowWaterCyan,
  'rosePottery' => l10n.aiHubPersonaAvatarColorRosePottery,
  'mossGreen' => l10n.aiHubPersonaAvatarColorMossGreen,
  'bluePurple' => l10n.aiHubPersonaAvatarColorBluePurple,
  'mistyBlueGray' => l10n.aiHubPersonaAvatarColorMistyBlueGray,
  'grayRose' => l10n.aiHubPersonaAvatarColorGrayRose,
  'pinkGrayRose' => l10n.aiHubPersonaAvatarColorPinkGrayRose,
  'mediumBlue' => l10n.aiHubPersonaAvatarColorMediumBlue,
  'grayPurpleBlue' => l10n.aiHubPersonaAvatarColorGrayPurpleBlue,
  'warmBrown' => l10n.aiHubPersonaAvatarColorWarmBrown,
  'cyanGray' => l10n.aiHubPersonaAvatarColorCyanGray,
  'deepPurpleGray' => l10n.aiHubPersonaAvatarColorDeepPurpleGray,
  'deepBlueGray' => l10n.aiHubPersonaAvatarColorDeepBlueGray,
  'originalMutedRose' => l10n.aiHubPersonaAvatarColorOriginalMutedRose,
  'lightLotusRoot' => l10n.aiHubPersonaAvatarColorLightLotusRoot,
  'mistySkyBlue' => l10n.aiHubPersonaAvatarColorMistySkyBlue,
  'lightWheat' => l10n.aiHubPersonaAvatarColorLightWheat,
  'lightSage' => l10n.aiHubPersonaAvatarColorLightSage,
  'warmPotteryPink' => l10n.aiHubPersonaAvatarColorWarmPotteryPink,
  'grayPurple' => l10n.aiHubPersonaAvatarColorGrayPurple,
  'deepMistBlue' => l10n.aiHubPersonaAvatarColorDeepMistBlue,
  'deepRoseGray' => l10n.aiHubPersonaAvatarColorDeepRoseGray,
  'originalMutedCoral' => l10n.aiHubPersonaAvatarColorOriginalMutedCoral,
  'lightPotteryPink' => l10n.aiHubPersonaAvatarColorLightPotteryPink,
  'lotusRootPurple' => l10n.aiHubPersonaAvatarColorLotusRootPurple,
  'originalLakeBlue' => l10n.aiHubPersonaAvatarColorOriginalLakeBlue,
  'shallowWaterGreen' => l10n.aiHubPersonaAvatarColorShallowWaterGreen,
  'lightPottery' => l10n.aiHubPersonaAvatarColorLightPottery,
  'mediumLakeBlue' => l10n.aiHubPersonaAvatarColorMediumLakeBlue,
  'deepWaterCyan' => l10n.aiHubPersonaAvatarColorDeepWaterCyan,
  'inkGreen' => l10n.aiHubPersonaAvatarColorInkGreen,
  'deepTealGray' => l10n.aiHubPersonaAvatarColorDeepTealGray,
  'mistyBlue' => l10n.aiHubPersonaAvatarColorMistyBlue,
  'waterCyanGray' => l10n.aiHubPersonaAvatarColorWaterCyanGray,
  'mistyPurple' => l10n.aiHubPersonaAvatarColorMistyPurple,
  _ => key,
};
String _memoryCategoryLabel(AppLocalizations l10n, AiMemoryCategory category) =>
    switch (category) {
      AiMemoryCategory.study => l10n.aiHubMemoryCategoryAcademic,
      AiMemoryCategory.life => l10n.aiHubMemoryCategoryLife,
      AiMemoryCategory.task => l10n.aiHubMemoryCategoryTask,
      AiMemoryCategory.profile => l10n.aiHubMemoryCategoryProfile,
      AiMemoryCategory.assistantHabit => l10n.aiHubMemoryCategoryHabit,
    };

class _AiSoulSheet extends ConsumerWidget {
  const _AiSoulSheet({required this.personaId});

  final String personaId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final persona = ref.watch(
      aiAssistantControllerProvider.select(
        (data) =>
            data.value?.personas.where((p) => p.id == personaId).firstOrNull,
      ),
    );
    return PageScaffold(
      title: l10n.aiHubSoulTitle,
      iconActions: [
        if (persona != null) ...[
          IconButtonData(
            glyph: AppGlyphs.edit,
            tooltip: l10n.aiHubEditAction,
            onPressed: () =>
                unawaited(_openPersonaForm(context, initial: persona)),
          ),
          IconButtonData(
            glyph: HatuGlyphs.history,
            tooltip: l10n.aiHubSoulHistory,
            onPressed: () => unawaited(_openHistory(context, ref, persona)),
          ),
        ],
      ],
      body: _SheetList(
        children: [if (persona != null) SelectableText(persona.systemPrompt)],
      ),
    );
  }

  Future<void> _openHistory(
    BuildContext context,
    WidgetRef ref,
    AiPersona persona,
  ) async {
    final l10n = context.l10n;
    final soul = await showSheet<String>(
      context: context,
      builder: (context) => PageScaffold(
        title: l10n.aiHubSoulHistory,
        body: _SheetList(
          children: [
            if (persona.soulHistory.isEmpty)
              _SheetStatus(label: l10n.aiHubSoulHistoryEmpty)
            else
              generateGroup([
                for (final (index, soul)
                    in persona.soulHistory.indexed.toList().reversed)
                  DecorationListItem(
                    title: Text(l10n.aiHubSoulVersion(index + 1)),
                    subtitle: Text(
                      soul,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    onPressed: () =>
                        unawaited(_openVersion(context, index + 1, soul)),
                  ),
              ]),
          ],
        ),
      ),
    );
    if (soul == null || !context.mounted) return;
    await _writeSheet(
      context,
      () => ref
          .read(aiAssistantControllerProvider.notifier)
          .updatePersonaSoul(personaId, soul),
      success: l10n.aiHubSoulSaved,
    );
  }

  Future<void> _openVersion(
    BuildContext context,
    int version,
    String soul,
  ) async {
    final l10n = context.l10n;
    final restore = await showSheet<bool>(
      context: context,
      builder: (context) => PageScaffold(
        title: l10n.aiHubSoulVersion(version),
        iconActions: [
          IconButtonData(
            glyph: HatuGlyphs.history,
            tooltip: l10n.aiHubRestoreAction,
            onPressed: () async {
              final confirmed = await _confirmSheetAction(
                context,
                title: l10n.aiHubSoulRestoreTitle,
                message: l10n.aiHubSoulRestoreHint,
                action: l10n.aiHubRestoreAction,
              );
              if (confirmed && context.mounted) Navigator.of(context).pop(true);
            },
          ),
        ],
        body: _SheetList(children: [SelectableText(soul)]),
      ),
    );
    if (restore == true && context.mounted) Navigator.of(context).pop(soul);
  }
}

class _MemoryShareSheet extends ConsumerStatefulWidget {
  const _MemoryShareSheet({required this.item});

  final AiMemoryItem item;

  @override
  ConsumerState<_MemoryShareSheet> createState() => _MemoryShareSheetState();
}

class _MemoryShareSheetState extends ConsumerState<_MemoryShareSheet> {
  late final Set<String> _selected = widget.item.sharedPersonaIds.toSet();
  var _saving = false;

  Future<void> _submit(List<AiPersona> eligible) async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      await _writeSheet(context, () async {
        await ref
            .read(aiAssistantControllerProvider.notifier)
            .configureMemory(
              widget.item.id,
              sharedPersonaIds: [
                for (final persona in eligible)
                  if (_selected.contains(persona.id)) persona.id,
              ],
            );
        if (mounted) Navigator.of(context).pop();
      });
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final personas = ref
        .watch(
          aiAssistantControllerProvider.select(
            (data) => _SheetItems(data.value?.personas),
          ),
        )
        .items;
    final eligible = [
      for (final persona in personas ?? const <AiPersona>[])
        if (persona.id != widget.item.ownerPersonaId) persona,
    ];
    final ready = !_saving && eligible.isNotEmpty;
    return PageScaffold(
      title: l10n.aiHubMemoryShareTitle,
      actions: [
        _sheetAction(
          enabled: ready,
          glyph: AppGlyphs.check,
          label: l10n.aiHubSaveAction,
          onPressed: () => unawaited(_submit(eligible)),
        ),
      ],
      body: _SheetList(
        children: [
          if (eligible.isEmpty)
            _SheetStatus(label: l10n.aiHubMemoryShareEmpty)
          else
            generateGroup([
              for (final persona in eligible)
                _SelectionRow(
                  title: Text(persona.name),
                  leading: AiPersonaAvatar(persona: persona, size: 32),
                  selected: _selected.contains(persona.id),
                  onChanged: _saving
                      ? null
                      : (value) => setState(() {
                          if (value) {
                            _selected.add(persona.id);
                          } else {
                            _selected.remove(persona.id);
                          }
                        }),
                ),
            ]),
        ],
      ),
    );
  }
}

class _SelectionRow extends StatelessWidget {
  const _SelectionRow({
    required this.title,
    required this.selected,
    required this.onChanged,
    this.leading,
    this.subtitle,
  });

  final Widget title;
  final Widget? leading;
  final Widget? subtitle;
  final bool selected;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final change = onChanged;
    return DecorationListItem(
      leading: leading,
      title: title,
      subtitle: subtitle,
      trailing: Checkbox(
        value: selected,
        onChanged: change == null ? null : (value) => change(value == true),
      ),
      onPressed: change == null ? null : () => change(!selected),
    );
  }
}

class _SheetList extends StatelessWidget {
  const _SheetList({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => ListView(
    padding: context.listInsets.page(
      top: context.contentTopPadding,
      bottom: 24 + context.bottomInset,
    ),
    children: [
      for (final child in children)
        Padding(padding: const EdgeInsets.only(bottom: 14), child: child),
    ],
  );
}

// 状态复制会重建列表，按条目比较能跳过与聊天流式更新无关的重建。
@immutable
class _SheetItems<T> {
  const _SheetItems(this.items);

  final List<T>? items;

  @override
  bool operator ==(Object other) =>
      other is _SheetItems<T> && listEquals(items, other.items);

  @override
  int get hashCode => Object.hashAll(items ?? const []);
}

class _SheetStatus extends StatelessWidget {
  const _SheetStatus({required this.label, this.action});

  final String label;
  final Widget? action;

  @override
  Widget build(BuildContext context) => NullStatus(
    label: label,
    action: action,
    illustration: const _AssistantIllustration(),
  );
}

class _AssistantIllustration implements Illustration {
  const _AssistantIllustration();

  @override
  Glyph get glyph => HatuGlyphs.bot;

  @override
  bool get isError => false;
}

Widget _sheetAction({
  required bool enabled,
  required Glyph glyph,
  required String label,
  required VoidCallback onPressed,
}) => AppBarActionButton(
  key: ValueKey(enabled),
  data: IconButtonData(
    glyph: glyph,
    tooltip: label,
    onPressed: enabled ? onPressed : null,
  ),
);

Future<void> _writeSheet(
  BuildContext context,
  Future<void> Function() action, {
  String? success,
}) async {
  try {
    await action();
    if (context.mounted && success != null) showAppToast(context, success);
  } catch (error) {
    if (error is! Exception &&
        error is! StateError &&
        error is! ArgumentError) {
      rethrow;
    }
    if (context.mounted) {
      showAppToast(
        context,
        context.l10n.aiHubAssistantWriteError,
        level: BannerLevel.error,
      );
    }
  }
}

const _maxSoulBytes = 64 * 1024;

bool _soulTooLong(String soul) =>
    soul.length > _maxSoulBytes || utf8.encode(soul).length > _maxSoulBytes;

bool _validSoul(String soul) => soul.trim().isNotEmpty && !_soulTooLong(soul);

Future<bool> _confirmSheetAction(
  BuildContext context, {
  required String title,
  required String message,
  required String action,
  bool destructive = false,
}) async {
  final cancel = context.l10n.aiHubCancelAction;
  return await showFloatingDialog<bool>(
        context: context,
        child: Builder(
          builder: (context) => AlertDialog(
            title: title,
            destructive: destructive,
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(false),
                child: Text(cancel),
              ),
              TextButton(
                onPressed: () => Navigator.of(context).pop(true),
                child: Text(action),
              ),
            ],
            child: Text(message, style: AppTextStyle.body.of(context)),
          ),
        ),
      ) ==
      true;
}
