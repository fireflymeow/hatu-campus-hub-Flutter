import 'dart:math';

import 'ai_assistant_models.dart';
import 'ai_assistant_store.dart';

/// 记忆写入失败原因。
enum AiMemoryWriteFailure {
  empty,
  sensitive,
  tooLong,
  notFound,
  revisionConflict,
  forbidden,
  budgetExceeded,
  invalidCategory,
}

/// 单条记忆写入草案；批量提交时全部校验通过才落盘。
class AiMemoryDraft {
  const AiMemoryDraft({
    this.memoryId,
    required this.content,
    required this.category,
    this.core,
    this.fromDialogue = true,
    this.sourceSessionId,
    this.sourceMessageId,
    this.summaryOfSessionId,
    this.importance,
    this.retentionHint,
    this.actor = AiMemoryOperationActor.dialogueModel,
    this.reason = '',
    this.expectedRevision,
    this.supersedeCandidateIds = const [],
  });

  final String? memoryId;
  final String content;
  final AiMemoryCategory category;
  final bool? core;
  final bool fromDialogue;
  final String? sourceSessionId;
  final String? sourceMessageId;
  final String? summaryOfSessionId;
  final int? importance;
  final AiMemoryRetention? retentionHint;
  final AiMemoryOperationActor actor;
  final String reason;
  final int? expectedRevision;

  /// 无法原位更新时，本次写入取代的旧条目。
  final List<String> supersedeCandidateIds;
}

/// 写入结果：成功时 [item] 非空，失败时 [failure] 说明原因。
class AiMemoryWriteResult {
  const AiMemoryWriteResult._({
    this.item,
    this.failure,
    this.budget,
    this.updatedExisting = false,
  });

  factory AiMemoryWriteResult.success(
    AiMemoryItem item, {
    bool updatedExisting = false,
  }) => AiMemoryWriteResult._(item: item, updatedExisting: updatedExisting);

  factory AiMemoryWriteResult.failed(
    AiMemoryWriteFailure failure, {
    AiMemoryBudgetCheck? budget,
  }) => AiMemoryWriteResult._(failure: failure, budget: budget);

  final AiMemoryItem? item;
  final AiMemoryWriteFailure? failure;
  final AiMemoryBudgetCheck? budget;
  final bool updatedExisting;

  bool get ok => item != null;
}

/// 批量写入结果；任一条目失败则整批不落盘。
class AiMemoryBatchResult {
  const AiMemoryBatchResult({
    required this.items,
    required this.failures,
    required this.budget,
  });

  final List<AiMemoryItem> items;
  final List<AiMemoryWriteFailure> failures;
  final AiMemoryBudgetCheck budget;

  bool get ok => failures.isEmpty;
}

class _DraftFailure implements Exception {
  const _DraftFailure(this.failure);
  final AiMemoryWriteFailure failure;
}

class _BudgetFailure implements Exception {
  const _BudgetFailure(this.check);
  final AiMemoryBudgetCheck check;
}

/// 记忆底座读写仓库：所有写路径串行、带 revision 乐观锁并原子提交。
class AiMemoryRepository {
  AiMemoryRepository({
    required this.store,
    required this.now,
    required this.nextId,
    this.budget = AiMemoryBudget.standard,
  });

  final AiAssistantStore store;
  final DateTime Function() now;
  final String Function(String prefix) nextId;
  final AiMemoryBudget budget;

  static const int maxContentLength = 240;

  int get _nowMs => now().millisecondsSinceEpoch;

  Future<AiMemoryData> read() => store.readMemoryData();

  /// 校验并写入单条记忆（可原位更新或新增）。
  Future<AiMemoryWriteResult> save({
    required String personaId,
    required AiMemoryDraft draft,
  }) async {
    try {
      final batch = await applyBatch(personaId: personaId, drafts: [draft]);
      if (!batch.ok) {
        return AiMemoryWriteResult.failed(
          batch.failures.first,
          budget: batch.budget,
        );
      }
      return AiMemoryWriteResult.success(
        batch.items.single,
        updatedExisting: draft.memoryId != null,
      );
    } on _BudgetFailure catch (error) {
      return AiMemoryWriteResult.failed(
        AiMemoryWriteFailure.budgetExceeded,
        budget: error.check,
      );
    }
  }

  /// 批量写入：全部校验通过且最终常驻预算满足才提交。
  Future<AiMemoryBatchResult> applyBatch({
    required String personaId,
    required List<AiMemoryDraft> drafts,
    bool checkBudget = true,
  }) async {
    try {
      return await store.mutateMemoryData((mutable) {
        final written = <AiMemoryItem>[];
        for (final draft in drafts) {
          written.add(_applyDraft(mutable, draft, personaId));
        }
        final check = _budgetCheck(mutable);
        if (checkBudget && !check.ok) throw _BudgetFailure(check);
        return AiMemoryBatchResult(
          items: List.unmodifiable(written),
          failures: const [],
          budget: check,
        );
      });
    } on _DraftFailure catch (error) {
      return AiMemoryBatchResult(
        items: const [],
        failures: [error.failure],
        budget: _budgetCheckFromMemoryData(await read()),
      );
    } on _BudgetFailure catch (error) {
      return AiMemoryBatchResult(
        items: const [],
        failures: const [AiMemoryWriteFailure.budgetExceeded],
        budget: error.check,
      );
    }
  }

  /// 合并多条记忆为一条新内容，并归档被合并条目。
  Future<AiMemoryWriteResult> merge({
    required String personaId,
    required List<String> memoryIds,
    required String content,
    AiMemoryCategory? category,
    AiMemoryOperationActor actor = AiMemoryOperationActor.background,
    String reason = '合并重复记忆',
  }) async {
    final uniqueIds = {
      for (final id in memoryIds)
        if (id.trim().isNotEmpty) id.trim(),
    }.toList();
    if (uniqueIds.isEmpty) {
      return AiMemoryWriteResult.failed(AiMemoryWriteFailure.notFound);
    }
    try {
      return await store.mutateMemoryData((mutable) {
        final sources = <AiMemoryItem>[];
        for (final id in uniqueIds) {
          final item = mutable.byId(id);
          if (item == null || item.isForgotten) {
            throw const _DraftFailure(AiMemoryWriteFailure.notFound);
          }
          if (!item.isSharedProfile && item.ownerPersonaId != personaId) {
            throw const _DraftFailure(AiMemoryWriteFailure.forbidden);
          }
          sources.add(item);
        }
        final trimmed = content.trim();
        _validateContent(trimmed);
        final nowMs = _nowMs;
        final targetCategory = category ?? sources.first.category;
        final merged = AiMemoryItem(
          id: nextId('mem'),
          content: trimmed,
          category: targetCategory,
          createdAt: nowMs,
          updatedAt: nowMs,
          fromDialogue: true,
          ownerPersonaId: sources.first.ownerPersonaId,
          status: AiMemoryStatus.active,
          revision: 1,
          contentFingerprint: memoryContentFingerprint(trimmed),
          importance: sources
              .map((item) => item.importance)
              .reduce((a, b) => a > b ? a : b),
          retentionHint: sources.first.retentionHint,
          sourceSessionId: sources.first.sourceSessionId,
          sourceMessageId: sources.first.sourceMessageId,
          summaryOfSessionId: sources.first.summaryOfSessionId,
          embedding: sources.first.embedding,
          embeddingModel: sources.first.embeddingModel,
          embeddingUpdatedAt: sources.first.embeddingUpdatedAt,
        );
        mutable.upsert(merged);
        for (final source in sources) {
          final archived = source.copyWith(
            status: AiMemoryStatus.archived,
            enabled: false,
            revision: source.revision + 1,
            updatedAt: nowMs,
            contentFingerprint: source.contentFingerprint.isEmpty
                ? memoryContentFingerprint(source.content)
                : source.contentFingerprint,
          );
          mutable.upsert(archived);
          mutable.addRevision(
            _revision(
              memoryId: archived.id,
              revision: archived.revision,
              before: source.content,
              after: archived.content,
              category: archived.category,
              status: archived.status,
              actor: actor,
              reason: '合并进 ${merged.id}',
            ),
          );
        }
        mutable.addRevision(
          _revision(
            memoryId: merged.id,
            revision: merged.revision,
            before: '',
            after: merged.content,
            category: merged.category,
            status: merged.status,
            actor: actor,
            reason: reason,
          ),
        );
        mutable.addOperation(
          AiMemoryOperation(
            id: nextId('memop'),
            kind: AiMemoryOperationKind.merge,
            actor: actor,
            memoryIds: [merged.id, ...uniqueIds],
            result: 'applied',
            createdAt: nowMs,
            reason: reason,
            contentPreview: safeMemoryPreview(merged.content),
            category: merged.category,
          ),
        );
        final check = _budgetCheck(mutable);
        if (!check.ok) throw _BudgetFailure(check);
        return AiMemoryWriteResult.success(merged);
      });
    } on _DraftFailure catch (error) {
      return AiMemoryWriteResult.failed(error.failure);
    } on _BudgetFailure catch (error) {
      return AiMemoryWriteResult.failed(
        AiMemoryWriteFailure.budgetExceeded,
        budget: error.check,
      );
    }
  }

  /// 归档（可同时写入摘要记忆）或恢复条目。
  Future<bool> setArchived(
    String memoryId, {
    required bool archived,
    String reason = '',
    AiMemoryOperationActor actor = AiMemoryOperationActor.user,
    AiMemoryDraft? summaryDraft,
  }) async {
    try {
      return await store.mutateMemoryData((mutable) {
        final item = mutable.byId(memoryId);
        if (item == null || item.isForgotten) {
          throw const _DraftFailure(AiMemoryWriteFailure.notFound);
        }
        final nowMs = _nowMs;
        final next = item.copyWith(
          status: archived ? AiMemoryStatus.archived : AiMemoryStatus.active,
          revision: item.revision + 1,
          updatedAt: nowMs,
          clearSupersedes: !archived,
        );
        mutable.upsert(next);
        mutable.addRevision(
          _revision(
            memoryId: item.id,
            revision: next.revision,
            before: item.content,
            after: next.content,
            category: next.category,
            status: next.status,
            actor: actor,
            reason: reason,
          ),
        );
        mutable.addOperation(
          AiMemoryOperation(
            id: nextId('memop'),
            kind: archived
                ? AiMemoryOperationKind.archive
                : AiMemoryOperationKind.restore,
            actor: actor,
            memoryIds: [item.id],
            result: 'applied',
            createdAt: nowMs,
            reason: reason,
            contentPreview: safeMemoryPreview(item.content),
            category: item.category,
          ),
        );
        if (archived && summaryDraft != null) {
          _applyDraft(mutable, summaryDraft, item.ownerPersonaId);
        }
        final check = _budgetCheck(mutable);
        if (!check.ok) throw _BudgetFailure(check);
        return true;
      });
    } on _DraftFailure {
      return false;
    } on _BudgetFailure {
      return false;
    }
  }

  /// 遗忘：只删除提炼出的长期记忆，原始聊天保留。
  Future<bool> forget(
    String memoryId, {
    AiMemoryOperationActor actor = AiMemoryOperationActor.user,
    String reason = '用户要求忘记',
  }) async {
    try {
      return await store.mutateMemoryData((mutable) {
        final item = mutable.byId(memoryId);
        if (item == null || item.isForgotten) {
          throw const _DraftFailure(AiMemoryWriteFailure.notFound);
        }
        final nowMs = _nowMs;
        final forgotten = item.copyWith(
          status: AiMemoryStatus.deleted,
          enabled: false,
          content: '',
          revision: item.revision + 1,
          updatedAt: nowMs,
          clearEmbedding: true,
          clearEmbeddingModel: true,
          clearEmbeddingUpdatedAt: true,
          contentFingerprint: item.contentFingerprint.isEmpty
              ? memoryContentFingerprint(item.content)
              : item.contentFingerprint,
        );
        mutable.upsert(forgotten);
        mutable.addOperation(
          AiMemoryOperation(
            id: nextId('memop'),
            kind: AiMemoryOperationKind.forget,
            actor: actor,
            memoryIds: [item.id],
            result: 'applied',
            createdAt: nowMs,
            reason: reason,
            category: item.category,
          ),
        );
        mutable.purgeContent(item.id);
        return true;
      });
    } on _DraftFailure {
      return false;
    }
  }

  /// 批量遗忘（同一人格清理全部记忆时使用），单次原子提交。
  Future<int> forgetMany(
    Iterable<String> memoryIds, {
    AiMemoryOperationActor actor = AiMemoryOperationActor.user,
    String reason = '用户要求忘记',
  }) async {
    final ids = {
      for (final id in memoryIds)
        if (id.trim().isNotEmpty) id.trim(),
    };
    if (ids.isEmpty) return 0;
    return store.mutateMemoryData((mutable) {
      final nowMs = _nowMs;
      var removed = 0;
      for (final id in ids) {
        final item = mutable.byId(id);
        if (item == null || item.isForgotten) continue;
        mutable.upsert(
          item.copyWith(
            status: AiMemoryStatus.deleted,
            enabled: false,
            content: '',
            revision: item.revision + 1,
            updatedAt: nowMs,
            clearEmbedding: true,
            clearEmbeddingModel: true,
            clearEmbeddingUpdatedAt: true,
            contentFingerprint: item.contentFingerprint.isEmpty
                ? memoryContentFingerprint(item.content)
                : item.contentFingerprint,
          ),
        );
        mutable.purgeContent(id);
        removed += 1;
      }
      if (removed == 0) return 0;
      mutable.addOperation(
        AiMemoryOperation(
          id: nextId('memop'),
          kind: AiMemoryOperationKind.forget,
          actor: actor,
          memoryIds: List.unmodifiable(ids),
          result: 'applied',
          createdAt: nowMs,
          reason: reason,
        ),
      );
      return removed;
    });
  }

  /// 更新 Core 设置、启用状态与共享范围（不改动正文与 revision 语义）。
  Future<bool> configure(
    String memoryId, {
    bool? enabled,
    bool? core,
    bool clearCore = false,
    List<String>? sharedPersonaIds,
    AiMemoryOperationActor actor = AiMemoryOperationActor.user,
  }) async {
    try {
      return await store.mutateMemoryData((mutable) {
        final item = mutable.byId(memoryId);
        if (item == null || item.isForgotten) {
          throw const _DraftFailure(AiMemoryWriteFailure.notFound);
        }
        final next = item.copyWith(
          enabled: enabled,
          coreOverride: core,
          clearCoreOverride: clearCore,
          sharedPersonaIds: sharedPersonaIds == null
              ? null
              : List.unmodifiable(
                  sharedPersonaIds.where(
                    (id) => id != item.ownerPersonaId && id.trim().isNotEmpty,
                  ),
                ),
          updatedAt: _nowMs,
        );
        if (next == item) return true;
        mutable.upsert(next);
        mutable.addOperation(
          AiMemoryOperation(
            id: nextId('memop'),
            kind: AiMemoryOperationKind.update,
            actor: actor,
            memoryIds: [item.id],
            result: 'applied',
            createdAt: _nowMs,
            reason: '调整记忆状态',
            contentPreview: safeMemoryPreview(item.content),
            category: item.category,
          ),
        );
        final check = _budgetCheck(mutable);
        if (!check.ok) throw _BudgetFailure(check);
        return true;
      });
    } on _DraftFailure {
      return false;
    } on _BudgetFailure {
      return false;
    }
  }

  /// 记录自动召回命中（仅整理信号，不代表事实真实性）。
  Future<void> markRecalled(Iterable<String> memoryIds) async {
    final ids = {
      for (final id in memoryIds)
        if (id.isNotEmpty) id,
    };
    if (ids.isEmpty) return;
    await store.mutateMemoryData((mutable) {
      final nowMs = _nowMs;
      for (final id in ids) {
        final item = mutable.byId(id);
        if (item == null || !item.isInjectable) continue;
        mutable.upsert(
          item.copyWith(
            lastRecalledAt: nowMs,
            recallCount: item.recallCount + 1,
          ),
        );
      }
      return null;
    });
  }

  /// 写入缓存向量，供后续语义召回复用。
  Future<void> cacheEmbeddings(
    Map<String, List<double>> vectors, {
    required String model,
  }) async {
    if (vectors.isEmpty) return;
    await store.mutateMemoryData((mutable) {
      final nowMs = _nowMs;
      for (final entry in vectors.entries) {
        final item = mutable.byId(entry.key);
        if (item == null || !item.isInjectable) continue;
        mutable.upsert(
          item.copyWith(
            embedding: encodeVector(entry.value),
            embeddingModel: model,
            embeddingUpdatedAt: nowMs,
          ),
        );
      }
    });
  }

  /// 记录后台整理时间与结果，避免高频重复运行。
  Future<void> recordCuration({required int at, required String reason}) =>
      store.mutateMemoryData((mutable) {
        mutable.lastCurationAt = at;
        mutable.lastCurationReason = reason;
      });

  AiMemoryItem _applyDraft(
    AiMemoryMutable mutable,
    AiMemoryDraft draft,
    String personaId,
  ) {
    final content = draft.content.trim();
    _validateContent(content);
    if (draft.fromDialogue && isSensitiveMemoryContent(content)) {
      throw const _DraftFailure(AiMemoryWriteFailure.sensitive);
    }
    final nowMs = _nowMs;
    final fingerprint = memoryContentFingerprint(content);
    final existing = draft.memoryId == null
        ? null
        : mutable.byId(draft.memoryId!);
    if (draft.memoryId != null && existing == null) {
      throw const _DraftFailure(AiMemoryWriteFailure.notFound);
    }
    if (existing != null && existing.isForgotten) {
      throw const _DraftFailure(AiMemoryWriteFailure.notFound);
    }
    if (existing != null) {
      final ownsIt =
          existing.ownerPersonaId == personaId || existing.isSharedProfile;
      if (!ownsIt && draft.actor != AiMemoryOperationActor.import) {
        throw const _DraftFailure(AiMemoryWriteFailure.forbidden);
      }
      if (draft.expectedRevision != null &&
          existing.revision != draft.expectedRevision) {
        throw const _DraftFailure(AiMemoryWriteFailure.revisionConflict);
      }
    }
    if (draft.memoryId == null) {
      final duplicate = _findDuplicate(mutable, fingerprint, personaId);
      if (duplicate != null) {
        return _writeUpdate(
          mutable,
          duplicate,
          content: content,
          category: draft.category,
          core: draft.core,
          sourceSessionId: draft.sourceSessionId,
          sourceMessageId: draft.sourceMessageId,
          actor: draft.actor,
          reason: '内容重复，更新已有条目',
        );
      }
    }
    if (existing != null) {
      return _writeUpdate(
        mutable,
        existing,
        content: content,
        category: draft.category,
        core: draft.core,
        sourceSessionId: draft.sourceSessionId,
        sourceMessageId: draft.sourceMessageId,
        actor: draft.actor,
        reason: draft.reason,
      );
    }
    final owner = personaId;
    final item = AiMemoryItem(
      id: nextId('mem'),
      content: content,
      category: draft.category,
      createdAt: nowMs,
      updatedAt: nowMs,
      fromDialogue: draft.fromDialogue,
      ownerPersonaId: owner,
      automaticCore: draft.core ?? false,
      sourceSessionId: draft.sourceSessionId,
      sourceMessageId: draft.sourceMessageId,
      summaryOfSessionId: draft.summaryOfSessionId,
      revision: 1,
      contentFingerprint: fingerprint,
      importance: (draft.importance ?? _defaultImportance(draft.category))
          .clamp(0, 100),
      retentionHint: draft.retentionHint ?? _defaultRetention(draft.category),
    );
    mutable.upsert(item);
    for (final id in draft.supersedeCandidateIds) {
      final old = mutable.byId(id);
      if (old == null || old.isForgotten || old.id == item.id) continue;
      mutable.upsert(
        old.copyWith(
          status: AiMemoryStatus.archived,
          enabled: false,
          revision: old.revision + 1,
          updatedAt: nowMs,
        ),
      );
    }
    mutable.addRevision(
      _revision(
        memoryId: item.id,
        revision: item.revision,
        before: '',
        after: item.content,
        category: item.category,
        status: item.status,
        actor: draft.actor,
        reason: draft.reason.isEmpty ? '新增记忆' : draft.reason,
        sourceSessionId: draft.sourceSessionId,
      ),
    );
    mutable.addOperation(
      AiMemoryOperation(
        id: nextId('memop'),
        kind: AiMemoryOperationKind.add,
        actor: draft.actor,
        memoryIds: [item.id, ...draft.supersedeCandidateIds],
        result: 'applied',
        createdAt: nowMs,
        reason: draft.reason,
        contentPreview: safeMemoryPreview(item.content),
        category: item.category,
      ),
    );
    return item;
  }

  AiMemoryItem _writeUpdate(
    AiMemoryMutable mutable,
    AiMemoryItem existing, {
    required String content,
    required AiMemoryCategory category,
    required bool? core,
    required String? sourceSessionId,
    required String? sourceMessageId,
    required AiMemoryOperationActor actor,
    required String reason,
  }) {
    final nowMs = _nowMs;
    final next = existing.copyWith(
      content: content,
      category: category,
      enabled: true,
      status: AiMemoryStatus.active,
      updatedAt: nowMs,
      revision: existing.revision + 1,
      sourceSessionId: sourceSessionId,
      sourceMessageId: sourceMessageId,
      automaticCore: core,
      coreOverride: core ?? existing.coreOverride,
      contentFingerprint: memoryContentFingerprint(content),
      clearEmbedding: true,
      clearEmbeddingModel: true,
      clearEmbeddingUpdatedAt: true,
    );
    if (next == existing) return existing;
    mutable.upsert(next);
    mutable.addRevision(
      _revision(
        memoryId: next.id,
        revision: next.revision,
        before: existing.content,
        after: next.content,
        category: next.category,
        status: next.status,
        actor: actor,
        reason: reason.isEmpty ? '更新记忆' : reason,
        sourceSessionId: sourceSessionId,
      ),
    );
    mutable.addOperation(
      AiMemoryOperation(
        id: nextId('memop'),
        kind: AiMemoryOperationKind.update,
        actor: actor,
        memoryIds: [next.id],
        result: 'applied',
        createdAt: nowMs,
        reason: reason,
        contentPreview: safeMemoryPreview(next.content),
        category: next.category,
      ),
    );
    return next;
  }

  AiMemoryItem? _findDuplicate(
    AiMemoryMutable mutable,
    String fingerprint,
    String personaId,
  ) {
    if (fingerprint.isEmpty) return null;
    for (final item in mutable.memories) {
      if (!item.isInjectable) continue;
      if (!item.isVisibleTo(personaId)) continue;
      if (item.contentFingerprint == fingerprint) return item;
    }
    return null;
  }

  AiMemoryRevision _revision({
    required String memoryId,
    required int revision,
    required String before,
    required String after,
    required AiMemoryCategory category,
    required AiMemoryStatus status,
    required AiMemoryOperationActor actor,
    required String reason,
    String? sourceSessionId,
  }) => AiMemoryRevision(
    memoryId: memoryId,
    revision: revision,
    beforeContent: safeMemoryPreview(before, maxChars: 240),
    afterContent: safeMemoryPreview(after, maxChars: 240),
    category: category,
    status: status,
    actor: actor,
    createdAt: _nowMs,
    sourceSessionId: sourceSessionId,
    reason: reason,
  );

  void _validateContent(String content) {
    if (content.isEmpty) throw const _DraftFailure(AiMemoryWriteFailure.empty);
    if (content.length > maxContentLength) {
      throw const _DraftFailure(AiMemoryWriteFailure.tooLong);
    }
  }

  AiMemoryBudgetCheck _budgetCheck(AiMemoryMutable mutable) {
    final core = [
      for (final item in mutable.memories)
        if (item.isCore) item,
    ];
    return _checkBudget(core);
  }

  AiMemoryBudgetCheck _budgetCheckFromMemoryData(AiMemoryData data) =>
      _checkBudget([
        for (final item in data.memories)
          if (item.isCore) item,
      ]);

  AiMemoryBudgetCheck _checkBudget(List<AiMemoryItem> core) {
    final usage = budget.usage([
      for (final item in core) (item.category, item.content),
    ]);
    final over = <AiMemoryCategory>[
      for (final category in AiMemoryCategory.values)
        if (usage.of(category) > budget.limitFor(category)) category,
    ];
    return AiMemoryBudgetCheck(
      budget: budget,
      usage: usage,
      overBudget: over,
      totalExceeded: usage.total > budget.total,
      coreItems: [
        for (final item in core)
          (id: item.id, category: item.category, content: item.content),
      ],
    );
  }

  static int _defaultImportance(AiMemoryCategory category) =>
      switch (category) {
        AiMemoryCategory.profile => 70,
        AiMemoryCategory.assistantHabit => 65,
        AiMemoryCategory.task => 55,
        AiMemoryCategory.study => 60,
        AiMemoryCategory.life => 50,
      };

  static AiMemoryRetention _defaultRetention(AiMemoryCategory category) =>
      switch (category) {
        AiMemoryCategory.task => AiMemoryRetention.untilCompleted,
        AiMemoryCategory.study => AiMemoryRetention.semester,
        _ => AiMemoryRetention.durable,
      };
}

/// 关键词相似度（中文二字切片 + 拉丁词元），用于纠错与整理候选。
double memorySimilarity(String a, String b) {
  final left = memorySearchTokens(a);
  final right = memorySearchTokens(b);
  if (left.isEmpty || right.isEmpty) return 0;
  final overlap = left.intersection(right).length;
  return overlap / min(left.length, right.length);
}
