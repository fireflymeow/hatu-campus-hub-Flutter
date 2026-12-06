import 'package:flutter/foundation.dart';

import 'ai_assistant_models.dart';
import 'ai_assistant_store.dart';
import 'ai_memory_backup_codec.dart';

/// 导入冲突类型。
enum AiMemoryImportConflictKind {
  newerLocal,
  divergent,
  forgotten,
  missingOwner,
}

@immutable
class AiMemoryImportConflict {
  const AiMemoryImportConflict({required this.memoryId, required this.kind});

  final String memoryId;
  final AiMemoryImportConflictKind kind;
}

/// 导入预览：先解密、验证完整性，再展示将恢复的内容与冲突。
@immutable
class AiMemoryImportPreview {
  const AiMemoryImportPreview({
    required this.backupId,
    required this.createdAt,
    required this.personas,
    required this.memories,
    required this.archived,
    required this.conflicts,
    required this.forgottenSkipped,
    required this.deletedMarkers,
    required this.restoreForgotten,
  });

  final String backupId;
  final int createdAt;
  final int personas;
  final int memories;
  final int archived;
  final List<AiMemoryImportConflict> conflicts;
  final int forgottenSkipped;
  final int deletedMarkers;
  final bool restoreForgotten;

  int get conflictCount => conflicts.length;

  bool get isEmpty => memories == 0 && personas == 0 && deletedMarkers == 0;

  AiMemoryImportPreview copyWith({bool? restoreForgotten}) =>
      AiMemoryImportPreview(
        backupId: backupId,
        createdAt: createdAt,
        personas: personas,
        memories: memories,
        archived: archived,
        conflicts: conflicts,
        forgottenSkipped: forgottenSkipped,
        deletedMarkers: deletedMarkers,
        restoreForgotten: restoreForgotten ?? this.restoreForgotten,
      );
}

/// 导入结果；失败时抛出异常且现有数据完全不变。
@immutable
class AiMemoryImportResult {
  const AiMemoryImportResult({
    required this.importedMemories,
    required this.importedPersonas,
    required this.skipped,
    required this.conflicts,
    required this.restoredForgotten,
  });

  final int importedMemories;
  final int importedPersonas;
  final int skipped;
  final int conflicts;
  final int restoredForgotten;
}

/// 加密备份合入器：按记忆 ID、revision、更新时间和内容指纹识别冲突。
class AiMemoryImporter {
  AiMemoryImporter({
    required this.store,
    required this.now,
    required this.nextId,
  });

  final AiAssistantStore store;
  final DateTime Function() now;
  final String Function(String prefix) nextId;

  AiMemoryImportPreview preview({
    required AiMemoryData current,
    required AiMemoryExportData data,
    bool restoreForgotten = false,
  }) {
    final localById = {for (final item in current.memories) item.id: item};
    final localForgottenFingerprints = {
      for (final item in current.memories)
        if (item.isForgotten && item.contentFingerprint.isNotEmpty)
          item.contentFingerprint,
    };
    final conflicts = <AiMemoryImportConflict>[];
    var memories = 0;
    var archived = 0;
    var forgottenSkipped = 0;
    var deletedMarkers = 0;
    for (final imported in data.memories) {
      if (imported.isForgotten) {
        deletedMarkers += 1;
        if (!restoreForgotten && localById[imported.id]?.isForgotten != true) {
          // 删除标记本身不产生正文，只用于阻止旧条目复活。
        }
        continue;
      }
      final local = localById[imported.id];
      final forgottenByFingerprint =
          imported.contentFingerprint.isNotEmpty &&
          localForgottenFingerprints.contains(imported.contentFingerprint);
      if (local?.isForgotten == true || forgottenByFingerprint) {
        if (!restoreForgotten) {
          forgottenSkipped += 1;
          conflicts.add(
            AiMemoryImportConflict(
              memoryId: imported.id,
              kind: AiMemoryImportConflictKind.forgotten,
            ),
          );
          continue;
        }
      }
      if (local != null && !local.isForgotten) {
        if (local.contentFingerprint == imported.contentFingerprint) {
          continue;
        }
        final importedNewer =
            imported.revision > local.revision &&
            imported.effectiveUpdatedAt > local.effectiveUpdatedAt;
        if (!importedNewer) {
          conflicts.add(
            AiMemoryImportConflict(
              memoryId: imported.id,
              kind: imported.effectiveUpdatedAt <= local.effectiveUpdatedAt
                  ? AiMemoryImportConflictKind.newerLocal
                  : AiMemoryImportConflictKind.divergent,
            ),
          );
          continue;
        }
      }
      memories += 1;
      if (imported.status == AiMemoryStatus.archived) archived += 1;
    }
    final importedPersonaIds = {
      AiPersona.defaultPersonaId,
      for (final persona in data.personas) persona.id,
    };
    final missingOwners = {
      for (final imported in data.memories)
        if (!imported.isForgotten) imported.ownerPersonaId,
    }.difference(importedPersonaIds);
    return AiMemoryImportPreview(
      backupId: data.backupId,
      createdAt: data.createdAt,
      personas: data.personas.length,
      memories: memories,
      archived: archived,
      conflicts: List.unmodifiable([
        ...conflicts,
        for (final owner in missingOwners)
          AiMemoryImportConflict(
            memoryId: owner,
            kind: AiMemoryImportConflictKind.missingOwner,
          ),
      ]),
      forgottenSkipped: forgottenSkipped,
      deletedMarkers: deletedMarkers,
      restoreForgotten: restoreForgotten,
    );
  }

  /// 原子合入：人格与记忆在同一串行段内写盘，任何异常都不落盘。
  Future<AiMemoryImportResult> apply({
    required AiMemoryExportData data,
    bool restoreForgotten = false,
  }) => store.mutateMemoryAndPersonas((personas, mutable) {
    final nowMs = now().millisecondsSinceEpoch;
    final existingPersonas = {for (final persona in personas) persona.id: true};
    var importedPersonas = 0;
    for (final persona in data.personas) {
      if (persona.id.isEmpty || persona.name.isEmpty) continue;
      if (existingPersonas.containsKey(persona.id)) continue;
      personas.add(persona);
      existingPersonas[persona.id] = true;
      importedPersonas += 1;
    }
    if (!existingPersonas.containsKey(AiPersona.defaultPersonaId)) {
      personas.insert(0, AiPersona.defaultPersona);
    }

    final localById = {for (final item in mutable.memories) item.id: item};
    final localForgottenFingerprints = {
      for (final item in mutable.memories)
        if (item.isForgotten && item.contentFingerprint.isNotEmpty)
          item.contentFingerprint,
    };
    var importedMemories = 0;
    var skipped = 0;
    var conflicts = 0;
    var restoredForgotten = 0;
    for (final imported in data.memories) {
      final local = localById[imported.id];
      if (imported.isForgotten) {
        if (local == null) {
          mutable.upsert(
            imported.copyWith(
              content: '',
              enabled: false,
              clearEmbedding: true,
              clearEmbeddingModel: true,
              clearEmbeddingUpdatedAt: true,
            ),
          );
        }
        continue;
      }
      final forgottenByFingerprint =
          imported.contentFingerprint.isNotEmpty &&
          localForgottenFingerprints.contains(imported.contentFingerprint);
      final wasForgotten = local?.isForgotten == true || forgottenByFingerprint;
      if (wasForgotten && !restoreForgotten) {
        skipped += 1;
        continue;
      }
      if (local != null && !local.isForgotten) {
        if (local.contentFingerprint == imported.contentFingerprint) {
          skipped += 1;
          continue;
        }
        final importedNewer =
            imported.revision > local.revision &&
            imported.effectiveUpdatedAt > local.effectiveUpdatedAt;
        if (!importedNewer) {
          conflicts += 1;
          skipped += 1;
          continue;
        }
        mutable.upsert(
          imported.copyWith(
            id: local.id,
            ownerPersonaId: local.ownerPersonaId,
            updatedAt: imported.effectiveUpdatedAt,
          ),
        );
        importedMemories += 1;
        continue;
      }
      if (!existingPersonas.containsKey(imported.ownerPersonaId)) {
        conflicts += 1;
        skipped += 1;
        continue;
      }
      mutable.upsert(imported);
      if (wasForgotten) restoredForgotten += 1;
      importedMemories += 1;
    }

    final existingRevisions = {
      for (final revision in mutable.revisions)
        '${revision.memoryId}:${revision.revision}',
    };
    for (final revision in data.revisions.reversed) {
      if (!existingRevisions.add('${revision.memoryId}:${revision.revision}')) {
        continue;
      }
      mutable.revisions.insert(0, revision);
    }
    if (mutable.revisions.length > AiMemoryMutable.maxRevisions) {
      mutable.revisions.removeRange(
        AiMemoryMutable.maxRevisions,
        mutable.revisions.length,
      );
    }
    final existingOperations = {
      for (final operation in mutable.operations) operation.id,
    };
    for (final operation in data.operations.reversed) {
      if (!existingOperations.add(operation.id)) continue;
      mutable.operations.insert(0, operation);
    }
    if (mutable.operations.length > AiMemoryMutable.maxOperations) {
      mutable.operations.removeRange(
        AiMemoryMutable.maxOperations,
        mutable.operations.length,
      );
    }
    mutable.addOperation(
      AiMemoryOperation(
        id: nextId('memop'),
        kind: AiMemoryOperationKind.import,
        actor: AiMemoryOperationActor.import,
        memoryIds: [
          for (final imported in data.memories)
            if (!imported.isForgotten) imported.id,
        ].take(20).toList(),
        result: 'applied',
        createdAt: nowMs,
        reason: '从加密备份合入',
        conflictCount: conflicts,
      ),
    );
    return AiMemoryImportResult(
      importedMemories: importedMemories,
      importedPersonas: importedPersonas,
      skipped: skipped,
      conflicts: conflicts,
      restoredForgotten: restoredForgotten,
    );
  });
}
