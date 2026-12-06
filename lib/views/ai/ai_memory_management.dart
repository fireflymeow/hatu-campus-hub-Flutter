part of 'ai_persona_memory_sheet.dart';

String _memoryOperationKindLabel(
  AppLocalizations l10n,
  AiMemoryOperationKind kind,
) => switch (kind) {
  AiMemoryOperationKind.add => l10n.aiHubMemoryOperationAdd,
  AiMemoryOperationKind.update => l10n.aiHubMemoryOperationUpdate,
  AiMemoryOperationKind.merge => l10n.aiHubMemoryOperationMerge,
  AiMemoryOperationKind.archive => l10n.aiHubMemoryOperationArchive,
  AiMemoryOperationKind.restore => l10n.aiHubMemoryOperationRestore,
  AiMemoryOperationKind.forget => l10n.aiHubMemoryOperationForget,
  AiMemoryOperationKind.import => l10n.aiHubMemoryOperationImport,
  AiMemoryOperationKind.curation => l10n.aiHubMemoryOperationCuration,
};

String _memoryActorLabel(AppLocalizations l10n, AiMemoryOperationActor actor) =>
    switch (actor) {
      AiMemoryOperationActor.user => l10n.aiHubMemoryActorUser,
      AiMemoryOperationActor.dialogueModel => l10n.aiHubMemoryActorDialogue,
      AiMemoryOperationActor.background => l10n.aiHubMemoryActorBackground,
      AiMemoryOperationActor.import => l10n.aiHubMemoryActorImport,
    };

String _recallDegradationLabel(
  AppLocalizations l10n,
  AiMemoryRecallDegradation degradation,
) => switch (degradation) {
  AiMemoryRecallDegradation.none => '',
  AiMemoryRecallDegradation.noEmbeddingRoute =>
    l10n.aiHubMemoryDegradationNoRoute,
  AiMemoryRecallDegradation.embeddingDisabled =>
    l10n.aiHubMemoryDegradationDisabled,
  AiMemoryRecallDegradation.embeddingTimeout =>
    l10n.aiHubMemoryDegradationTimeout,
  AiMemoryRecallDegradation.embeddingFailed =>
    l10n.aiHubMemoryDegradationFailed,
  AiMemoryRecallDegradation.embeddingRateLimited =>
    l10n.aiHubMemoryDegradationRateLimited,
  AiMemoryRecallDegradation.sensitiveQuery =>
    l10n.aiHubMemoryDegradationSensitive,
  AiMemoryRecallDegradation.noSemanticSignal =>
    l10n.aiHubMemoryDegradationNoSignal,
};

/// 记忆页顶部工具条：全文搜索、五类分类与有效/已归档状态。
class _MemoryToolbar extends StatelessWidget {
  const _MemoryToolbar({
    required this.searchController,
    required this.category,
    required this.archivedOnly,
    required this.onCategoryChanged,
    required this.onArchivedChanged,
    required this.onSearchChanged,
  });

  final TextEditingController searchController;
  final AiMemoryCategory? category;
  final bool archivedOnly;
  final ValueChanged<AiMemoryCategory?> onCategoryChanged;
  final ValueChanged<bool> onArchivedChanged;
  final VoidCallback onSearchChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 10,
      children: [
        FilledInputTheme(
          borderRadius: AppRadius.md,
          child: TextField(
            key: const ValueKey('ai_memory_search'),
            controller: searchController,
            textInputAction: TextInputAction.search,
            onChanged: (_) => onSearchChanged(),
            decoration: InputDecoration(
              hintText: l10n.aiHubMemorySearchHint,
              prefixIcon: const Padding(
                padding: EdgeInsetsDirectional.only(start: 12, end: 8),
                child: GlyphIcon(AppGlyphs.search, size: 18),
              ),
            ),
          ),
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            spacing: 8,
            children: [
              Chip(
                key: const ValueKey('ai_memory_filter_all'),
                label: l10n.aiHubMemoryFilterAll,
                selected: category == null,
                onPressed: () => onCategoryChanged(null),
              ),
              for (final item in AiMemoryCategory.values)
                Chip(
                  key: ValueKey('ai_memory_filter_${item.name}'),
                  label: _memoryCategoryLabel(l10n, item),
                  selected: category == item,
                  onPressed: () => onCategoryChanged(item),
                ),
            ],
          ),
        ),
        Row(
          spacing: 8,
          children: [
            Chip(
              key: const ValueKey('ai_memory_status_active'),
              label: l10n.aiHubMemoryStatusFilterActive,
              selected: !archivedOnly,
              onPressed: () => onArchivedChanged(false),
            ),
            Chip(
              key: const ValueKey('ai_memory_status_archived'),
              label: l10n.aiHubMemoryStatusFilterArchived,
              selected: archivedOnly,
              onPressed: () => onArchivedChanged(true),
            ),
          ],
        ),
      ],
    );
  }
}

/// 常驻预算、语义召回状态与整理入口。
class _MemoryStatusCard extends StatelessWidget {
  const _MemoryStatusCard({
    required this.budget,
    required this.usage,
    required this.semanticEnabled,
    required this.lastRecall,
    required this.lastCurationAt,
    required this.operationCount,
    required this.curating,
    required this.onCuration,
    required this.onOperations,
  });

  final AiMemoryBudget budget;
  final AiMemoryBudgetUsage usage;
  final bool semanticEnabled;
  final AiMemoryRecallStatus? lastRecall;
  final int? lastCurationAt;
  final int operationCount;
  final bool curating;
  final VoidCallback onCuration;
  final VoidCallback onOperations;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.colorScheme;
    final style = AppTextStyle.footnote
        .of(context)
        .copyWith(color: colors.onSurfaceVariant);
    final overBudget = [
      for (final category in AiMemoryCategory.values)
        if (usage.of(category) > budget.limitFor(category)) category,
      if (usage.total > budget.total) AiMemoryCategory.profile,
    ].isNotEmpty;
    final recall = lastRecall;
    final degradation = recall == null
        ? ''
        : _recallDegradationLabel(l10n, recall.degradation);
    final degradationIsError =
        recall != null &&
        recall.degradation != AiMemoryRecallDegradation.none &&
        recall.degradation != AiMemoryRecallDegradation.embeddingDisabled &&
        recall.degradation != AiMemoryRecallDegradation.noSemanticSignal;
    final curationTime = lastCurationAt == null
        ? l10n.aiHubMemoryCurationNever
        : l10n.aiHubMemoryCurationLast(
            DateFormat('MM-dd HH:mm')
                .format(DateTime.fromMillisecondsSinceEpoch(lastCurationAt!)),
          );
    return Card(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 8,
        children: [
          Text(
            l10n.aiHubMemoryBudgetTitle,
            style: AppTextStyle.subheadline.of(context),
          ),
          Text(
            l10n.aiHubMemoryBudgetTotal(usage.total, budget.total),
            style: style.toTabular,
          ),
          Wrap(
            spacing: 6,
            runSpacing: 4,
            children: [
              for (final category in AiMemoryCategory.values)
                MetaChip(
                  label:
                      '${_memoryCategoryLabel(l10n, category)} '
                      '${usage.of(category)}/${budget.limitFor(category)}',
                ),
            ],
          ),
          if (overBudget)
            Text(
              l10n.aiHubMemoryBudgetOver,
              style: style.copyWith(color: colors.error),
            ),
          const Divider(),
          Text(
            l10n.aiHubMemorySemanticTitle,
            style: AppTextStyle.subheadline.of(context),
          ),
          Text(
            semanticEnabled
                ? l10n.aiHubMemorySemanticOn
                : l10n.aiHubMemorySemanticOff,
            style: style,
          ),
          if (recall != null)
            Text(
              degradation.isEmpty
                  ? l10n.aiHubMemorySemanticLast(recall.hitCount)
                  : l10n.aiHubMemorySemanticDegraded(degradation),
              style: style.copyWith(
                color: degradationIsError ? colors.error : null,
              ),
            ),
          const Divider(),
          Row(
            children: [
              Expanded(child: Text(curationTime, style: style)),
              TonalButton(
                key: ValueKey(curating),
                size: TonalButtonSize.compact,
                glyph: AppGlyphs.sparkle,
                label: curating
                    ? l10n.aiHubMemoryCurationRunning
                    : l10n.aiHubMemoryCurationRun,
                onPressed: curating ? null : onCuration,
              ),
            ],
          ),
          DecorationListItem(
            title: Text(l10n.aiHubMemoryOperationsEntry),
            subtitle: Text(l10n.aiHubMemoryOperationsCount(operationCount)),
            onPressed: onOperations,
          ),
        ],
      ),
    );
  }
}

/// 单条记忆：分类、共享/归档标识与操作菜单。
class _MemoryItemTile extends StatelessWidget {
  const _MemoryItemTile({
    required this.item,
    required this.isOwned,
    required this.ownerName,
    required this.onEdit,
    required this.onView,
    required this.onToggle,
    required this.onArchive,
    required this.onRestore,
    required this.onToggleCore,
    required this.onHistory,
    required this.onForget,
  });

  final AiMemoryItem item;
  final bool isOwned;
  final String ownerName;
  final VoidCallback onEdit;
  final VoidCallback onView;
  final ValueChanged<bool> onToggle;
  final VoidCallback onArchive;
  final VoidCallback onRestore;
  final VoidCallback onToggleCore;
  final VoidCallback onHistory;
  final VoidCallback onForget;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.colorScheme;
    final archived = item.status == AiMemoryStatus.archived;
    return DecorationListItem(
      key: ValueKey('ai_memory_item_${item.id}'),
      alignment: ListRowAlignment.center,
      title: Text(
        item.content.isEmpty ? l10n.aiHubMemoryForgottenBadge : item.content,
        maxLines: 3,
        overflow: TextOverflow.ellipsis,
        style: AppTextStyle.subheadline
            .of(context)
            .copyWith(
              color: archived || !item.enabled
                  ? colors.onSurfaceVariant
                  : colors.onSurface,
            ),
      ),
      subtitle: Align(
        alignment: AlignmentDirectional.centerStart,
        child: Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Wrap(
            spacing: 6,
            runSpacing: 4,
            children: [
              MetaChip(label: _memoryCategoryLabel(l10n, item.category)),
              if (item.isSharedProfile)
                MetaChip(label: l10n.aiHubMemorySharedBadge),
              if (!isOwned)
                MetaChip(label: l10n.aiHubMemoryOwnerBadge(ownerName)),
              if (item.isCore) MetaChip(label: l10n.aiHubMemoryCore),
              if (archived) MetaChip(label: l10n.aiHubMemoryArchivedBadge),
              if (!archived && !item.enabled)
                MetaChip(label: l10n.aiHubMemoryDisabled),
            ],
          ),
        ),
      ),
      trailing: !isOwned
          ? null
          : Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (isOwned && !archived)
                  Switch(
                    value: item.enabled,
                    semanticLabel: l10n.aiHubMemoryEnabled,
                    onChanged: onToggle,
                  ),
                PopupAnchor(
                  placement: PopupPlacement.belowPoint,
                  targetBuilder: (open) => IconButton(
                    key: ValueKey('ai_memory_menu_${item.id}'),
                    tooltip: l10n.aiHubEditAction,
                    style: ButtonStyle.from(
                      fixedSize: const Size.square(32),
                      minimumSize: const Size.square(32),
                      padding: EdgeInsets.zero,
                    ),
                    icon: GlyphIcon(
                      AppGlyphs.more,
                      size: 18,
                      color: colors.onSurfaceVariant,
                    ),
                    onPressed: isOwned ? open : null,
                  ),
                  popupBuilder: (_) => PopupMenu(
                    items: [
                      PopupMenuItem(
                        label: l10n.aiHubEditAction,
                        glyph: AppGlyphs.edit,
                        onPressed: onEdit,
                      ),
                      PopupMenuItem(
                        label: item.isCore
                            ? l10n.aiHubMemoryActionClearCore
                            : l10n.aiHubMemoryActionSetCore,
                        glyph: AppGlyphs.pin,
                        onPressed: onToggleCore,
                      ),
                      PopupMenuItem(
                        label: archived
                            ? l10n.aiHubMemoryActionRestore
                            : l10n.aiHubMemoryActionArchive,
                        glyph: archived ? AppGlyphs.undo : AppGlyphs.export,
                        onPressed: archived ? onRestore : onArchive,
                      ),
                      PopupMenuItem(
                        label: l10n.aiHubMemoryActionHistory,
                        glyph: HatuGlyphs.history,
                        onPressed: onHistory,
                      ),
                      PopupMenuItem(
                        label: l10n.aiHubDeleteAction,
                        glyph: AppGlyphs.delete,
                        danger: true,
                        onPressed: onForget,
                      ),
                    ],
                  ),
                ),
              ],
            ),
      onPressed: isOwned ? onEdit : onView,
    );
  }
}

/// 历史版本列表：展示 revision、变更前后安全快照与来源会话。
class _MemoryHistorySheet extends StatelessWidget {
  const _MemoryHistorySheet({required this.revisions});

  final List<AiMemoryRevision> revisions;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final style = AppTextStyle.footnote
        .of(context)
        .copyWith(color: context.colorScheme.onSurfaceVariant);
    return PageScaffold(
      title: l10n.aiHubMemoryHistoryTitle,
      body: revisions.isEmpty
          ? Center(child: _SheetStatus(label: l10n.aiHubMemoryHistoryEmpty))
          : ListView.separated(
              padding: context.listInsets.page(
                top: context.contentTopPadding,
                bottom: 24 + context.bottomInset,
              ),
              itemCount: revisions.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (context, index) {
                final revision = revisions[index];
                return Card(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: 6,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              l10n.aiHubMemoryHistoryRevision(
                                revision.revision,
                              ),
                              style: AppTextStyle.subheadline.of(context),
                            ),
                          ),
                          MetaChip(
                            label: _memoryActorLabel(l10n, revision.actor),
                          ),
                          const SizedBox(width: 6),
                          MetaChip(
                            label: DateFormat('MM-dd HH:mm').format(
                              DateTime.fromMillisecondsSinceEpoch(
                                revision.createdAt,
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (revision.beforeContent.isNotEmpty)
                        Text(
                          '${l10n.aiHubMemoryHistoryBefore}：'
                          '${revision.beforeContent}',
                          style: style,
                        ),
                      if (revision.afterContent.isNotEmpty)
                        Text(
                          '${l10n.aiHubMemoryHistoryAfter}：'
                          '${revision.afterContent}',
                          style: style,
                        ),
                      if (revision.reason.isNotEmpty)
                        Text(
                          l10n.aiHubMemoryHistoryReason(revision.reason),
                          style: style,
                        ),
                      if (revision.sourceSessionId != null)
                        Text(
                          l10n.aiHubMemoryHistorySource(
                            revision.sourceSessionId!,
                          ),
                          style: style,
                        ),
                    ],
                  ),
                );
              },
            ),
    );
  }
}

/// 整理记录：自动合并、更新、归档、导入与失败原因。
class _MemoryOperationsSheet extends StatelessWidget {
  const _MemoryOperationsSheet({required this.operations});

  final List<AiMemoryOperation> operations;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final style = AppTextStyle.footnote
        .of(context)
        .copyWith(color: context.colorScheme.onSurfaceVariant);
    return PageScaffold(
      title: l10n.aiHubMemoryOperationsTitle,
      body: operations.isEmpty
          ? Center(child: _SheetStatus(label: l10n.aiHubMemoryOperationsEmpty))
          : ListView.separated(
              padding: context.listInsets.page(
                top: context.contentTopPadding,
                bottom: 24 + context.bottomInset,
              ),
              itemCount: operations.length,
              separatorBuilder: (_, _) => const SizedBox(height: 8),
              itemBuilder: (context, index) {
                final operation = operations[index];
                return Card(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: 4,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              l10n.aiHubMemoryOperationResult(
                                _memoryOperationKindLabel(l10n, operation.kind),
                                _memoryActorLabel(l10n, operation.actor),
                              ),
                              style: AppTextStyle.subheadline.of(context),
                            ),
                          ),
                          MetaChip(
                            label: DateFormat('MM-dd HH:mm').format(
                              DateTime.fromMillisecondsSinceEpoch(
                                operation.createdAt,
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (operation.contentPreview.isNotEmpty)
                        Text(
                          operation.contentPreview,
                          style: style,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        )
                      else
                        Text(
                          l10n.aiHubMemoryOperationPreviewEmpty,
                          style: style,
                        ),
                      if (operation.conflictCount > 0)
                        Text(
                          l10n.aiHubMemoryOperationConflicts(
                            operation.conflictCount,
                          ),
                          style: style,
                        ),
                      if (operation.reason.isNotEmpty)
                        Text(
                          l10n.aiHubMemoryHistoryReason(operation.reason),
                          style: style,
                        ),
                      Text(
                        operation.memoryIds.length > 2
                            ? operation.memoryIds.take(2).join(' · ')
                            : operation.memoryIds.join(' · '),
                        style: style,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                );
              },
            ),
    );
  }
}
