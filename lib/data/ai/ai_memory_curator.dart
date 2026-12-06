import 'package:flutter/foundation.dart';

import 'ai_assistant_models.dart';
import 'ai_memory_engine.dart';

/// 后台整理报告：可解释前后关系，供整理记录页展示。
@immutable
class AiMemoryCurationReport {
  const AiMemoryCurationReport({
    required this.ranAt,
    this.mergedGroups = 0,
    this.archived = 0,
    this.importanceRaised = 0,
    this.importanceLowered = 0,
    this.skipped = 0,
    this.skippedReason = '',
  });

  final int ranAt;
  final int mergedGroups;
  final int archived;
  final int importanceRaised;
  final int importanceLowered;
  final int skipped;
  final String skippedReason;

  bool get changed =>
      mergedGroups > 0 ||
      archived > 0 ||
      importanceRaised > 0 ||
      importanceLowered > 0;

  Map<String, dynamic> toJson() => {
    'ranAt': ranAt,
    'mergedGroups': mergedGroups,
    'archived': archived,
    'importanceRaised': importanceRaised,
    'importanceLowered': importanceLowered,
    'skipped': skipped,
    'skippedReason': skippedReason,
  };
}

/// 有界、可审查的后台整理：去重合并、归档已完成任务、调整重要性。
///
/// 不调用外部模型，不删除有效事实；所有写入在同一个串行事务内完成，并在写入
/// 前重新读取源条目，revision 变化或源已删除时跳过。
class AiMemoryCurator {
  AiMemoryCurator({
    required this.repository,
    required this.clock,
    this.minInterval = const Duration(hours: 24),
    this.maxItems = 20,
    this.staleTaskAfter = const Duration(days: 21),
    this.demoteCoreAfter = const Duration(days: 120),
    this.maxContentLength = AiMemoryRepository.maxContentLength,
  });

  final AiMemoryRepository repository;
  final DateTime Function() clock;
  final Duration minInterval;
  final int maxItems;
  final Duration staleTaskAfter;
  final Duration demoteCoreAfter;
  final int maxContentLength;

  static const int _mergeSimilarityThresholdPercent = 88;

  /// 执行一次整理；未到最小间隔且非强制时返回 null，取消时放弃本次写入。
  Future<AiMemoryCurationReport?> run({
    bool force = false,
    bool Function()? cancelled,
  }) async {
    final now = clock();
    final data = await repository.read();
    final last = data.lastCurationAt;
    if (!force &&
        last != null &&
        now.difference(DateTime.fromMillisecondsSinceEpoch(last)) <
            minInterval) {
      return null;
    }
    final nowMs = now.millisecondsSinceEpoch;
    try {
      return await repository.store.mutateMemoryData((mutable) {
        if (cancelled?.call() == true) throw const _CurationCancelled();
        var mergedGroups = 0;
        var archived = 0;
        var raised = 0;
        var lowered = 0;
        var skipped = 0;
        var processed = 0;

        final active = [
          for (final item in mutable.memories)
            if (item.isInjectable && item.content.isNotEmpty) item,
        ];

        // 1. 完全相同指纹（跨人格共享画像与同人格）合并。
        final byFingerprint = <String, List<AiMemoryItem>>{};
        for (final item in active) {
          final fingerprint = item.contentFingerprint.isEmpty
              ? memoryContentFingerprint(item.content)
              : item.contentFingerprint;
          byFingerprint.putIfAbsent(fingerprint, () => []).add(item);
        }
        for (final group in byFingerprint.values) {
          if (cancelled?.call() == true) throw const _CurationCancelled();
          if (group.length < 2 || processed >= maxItems) continue;
          final ordered = [...group]
            ..sort((a, b) {
              final byOwner = a.isSharedProfile == b.isSharedProfile
                  ? 0
                  : (a.isSharedProfile ? -1 : 1);
              if (byOwner != 0) return byOwner;
              final byImportance = b.importance.compareTo(a.importance);
              if (byImportance != 0) return byImportance;
              return b.effectiveUpdatedAt.compareTo(a.effectiveUpdatedAt);
            });
          final keep = ordered.first;
          final drop = ordered.skip(1).toList();
          if (drop.any((item) => item.ownerPersonaId != keep.ownerPersonaId)) {
            // 跨人格相同正文不做自动合并，避免越界改动他人记忆。
            skipped += 1;
            continue;
          }
          for (final item in drop) {
            if (mutable.byId(item.id)?.revision != item.revision) {
              skipped += 1;
              continue;
            }
            mutable.upsert(
              item.copyWith(
                status: AiMemoryStatus.archived,
                revision: item.revision + 1,
                updatedAt: nowMs,
              ),
            );
            mutable.addRevision(
              AiMemoryRevision(
                memoryId: item.id,
                revision: item.revision + 1,
                beforeContent: item.content,
                afterContent: item.content,
                category: item.category,
                status: AiMemoryStatus.archived,
                actor: AiMemoryOperationActor.background,
                createdAt: nowMs,
                reason: '与 ${keep.id} 完全重复',
              ),
            );
            archived += 1;
            processed += 1;
          }
          mutable.addOperation(
            AiMemoryOperation(
              id: 'memop-curate-$nowMs-$mergedGroups',
              kind: AiMemoryOperationKind.curation,
              actor: AiMemoryOperationActor.background,
              memoryIds: [keep.id, for (final item in drop) item.id],
              result: 'applied',
              createdAt: nowMs,
              reason: '合并完全相同的记忆',
              contentPreview: safeMemoryPreview(keep.content),
              category: keep.category,
            ),
          );
          mergedGroups += 1;
        }

        // 2. 高度重叠候选合并（同人格、同分类、最新说法优先）。
        final activeAfter = [
          for (final item in mutable.memories)
            if (item.isInjectable && item.content.isNotEmpty) item,
        ];
        for (var i = 0; i < activeAfter.length && processed < maxItems; i++) {
          if (cancelled?.call() == true) throw const _CurationCancelled();
          final base = activeAfter[i];
          if (mutable.byId(base.id)?.status != AiMemoryStatus.active) continue;
          final overlap = <AiMemoryItem>[];
          for (var j = i + 1; j < activeAfter.length; j++) {
            final other = activeAfter[j];
            if (other.ownerPersonaId != base.ownerPersonaId) continue;
            if (other.category != base.category) continue;
            if (mutable.byId(other.id)?.status != AiMemoryStatus.active) {
              continue;
            }
            final similarity =
                memorySimilarity(base.content, other.content) * 100;
            if (similarity >= _mergeSimilarityThresholdPercent) {
              overlap.add(other);
            }
          }
          if (overlap.isEmpty) continue;
          final sources = [base, ...overlap];
          final newest =
              ([...sources]..sort(
                    (a, b) =>
                        b.effectiveUpdatedAt.compareTo(a.effectiveUpdatedAt),
                  ))
                  .first;
          final mergedContent = newest.content.length <= maxContentLength
              ? newest.content
              : newest.content.substring(0, maxContentLength);
          final merged = AiMemoryItem(
            id: 'mem-merged-$nowMs-$i',
            content: mergedContent,
            category: newest.category,
            createdAt: nowMs,
            updatedAt: nowMs,
            fromDialogue: newest.fromDialogue,
            ownerPersonaId: newest.ownerPersonaId,
            automaticCore: newest.automaticCore,
            coreOverride: newest.coreOverride,
            revision: 1,
            contentFingerprint: memoryContentFingerprint(mergedContent),
            importance: sources
                .map((item) => item.importance)
                .reduce((a, b) => a > b ? a : b),
            retentionHint: newest.retentionHint,
            sourceSessionId: newest.sourceSessionId,
            sourceMessageId: newest.sourceMessageId,
          );
          var stale = false;
          for (final source in sources) {
            if (mutable.byId(source.id)?.revision != source.revision) {
              stale = true;
              break;
            }
          }
          if (stale) {
            skipped += 1;
            continue;
          }
          mutable.upsert(merged);
          for (final source in sources) {
            mutable.upsert(
              source.copyWith(
                status: AiMemoryStatus.archived,
                revision: source.revision + 1,
                updatedAt: nowMs,
              ),
            );
            mutable.addRevision(
              AiMemoryRevision(
                memoryId: source.id,
                revision: source.revision + 1,
                beforeContent: source.content,
                afterContent: source.content,
                category: source.category,
                status: AiMemoryStatus.archived,
                actor: AiMemoryOperationActor.background,
                createdAt: nowMs,
                reason: '合并进 ${merged.id}',
              ),
            );
          }
          mutable.addOperation(
            AiMemoryOperation(
              id: 'memop-curate-merge-$nowMs-$i',
              kind: AiMemoryOperationKind.merge,
              actor: AiMemoryOperationActor.background,
              memoryIds: [merged.id, for (final source in sources) source.id],
              result: 'applied',
              createdAt: nowMs,
              reason: '高度重叠记忆按最新说法合并',
              contentPreview: safeMemoryPreview(merged.content),
              category: merged.category,
            ),
          );
          mergedGroups += 1;
          processed += sources.length;
        }

        // 3. 重要性调整：高频普通记忆提升，长期未用的核心记忆降级（不删除）。
        final day = const Duration(days: 1).inMilliseconds;
        for (final item in [
          for (final entry in mutable.memories)
            if (entry.isInjectable && entry.content.isNotEmpty) entry,
        ]) {
          if (cancelled?.call() == true) throw const _CurationCancelled();
          if (processed >= maxItems) break;
          final current = mutable.byId(item.id);
          if (current == null) continue;
          if (current.recallCount >= 5 && current.importance < 80) {
            mutable.upsert(
              current.copyWith(importance: current.importance + 10),
            );
            raised += 1;
            processed += 1;
            continue;
          }
          final idleDays = (nowMs - current.effectiveUpdatedAt) ~/ day;
          final lastRecall = current.lastRecalledAt == null
              ? idleDays
              : (nowMs - current.lastRecalledAt!) ~/ day;
          if (current.isCore &&
              current.category != AiMemoryCategory.profile &&
              current.coreOverride == null &&
              idleDays >= demoteCoreAfter.inDays &&
              lastRecall >= demoteCoreAfter.inDays) {
            mutable.upsert(current.copyWith(automaticCore: false));
            mutable.addOperation(
              AiMemoryOperation(
                id: 'memop-curate-demote-$nowMs-${current.id}',
                kind: AiMemoryOperationKind.curation,
                actor: AiMemoryOperationActor.background,
                memoryIds: [current.id],
                result: 'applied',
                createdAt: nowMs,
                reason: '长期未使用的核心记忆降级为普通记忆',
                contentPreview: safeMemoryPreview(current.content),
                category: current.category,
              ),
            );
            lowered += 1;
            processed += 1;
          }
        }

        // 4. 已完成的旧任务归档，保留摘要仍可召回。
        for (final item in [
          for (final entry in mutable.memories)
            if (entry.isInjectable &&
                entry.category == AiMemoryCategory.task &&
                entry.retentionHint == AiMemoryRetention.untilCompleted)
              entry,
        ]) {
          if (cancelled?.call() == true) throw const _CurationCancelled();
          if (processed >= maxItems) break;
          final idle = nowMs - item.effectiveUpdatedAt;
          if (idle < staleTaskAfter.inMilliseconds) continue;
          final current = mutable.byId(item.id);
          if (current == null || current.revision != item.revision) {
            skipped += 1;
            continue;
          }
          mutable.upsert(
            current.copyWith(
              status: AiMemoryStatus.archived,
              revision: current.revision + 1,
              updatedAt: nowMs,
            ),
          );
          mutable.addOperation(
            AiMemoryOperation(
              id: 'memop-curate-archive-$nowMs-${current.id}',
              kind: AiMemoryOperationKind.archive,
              actor: AiMemoryOperationActor.background,
              memoryIds: [current.id],
              result: 'applied',
              createdAt: nowMs,
              reason: '长期未更新的任务记忆归档，摘要仍可召回',
              contentPreview: safeMemoryPreview(current.content),
              category: current.category,
            ),
          );
          archived += 1;
          processed += 1;
        }

        mutable.lastCurationAt = nowMs;
        mutable.lastCurationReason = '自动整理';
        return AiMemoryCurationReport(
          ranAt: nowMs,
          mergedGroups: mergedGroups,
          archived: archived,
          importanceRaised: raised,
          importanceLowered: lowered,
          skipped: skipped,
        );
      });
    } on _CurationCancelled {
      return AiMemoryCurationReport(ranAt: nowMs, skippedReason: 'cancelled');
    }
  }
}

class _CurationCancelled implements Exception {
  const _CurationCancelled();
}
