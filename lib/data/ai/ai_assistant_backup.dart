part of 'ai_assistant_store.dart';

Map<String, dynamic> _decodeObject(String raw) =>
    jsonDecode(raw) as Map<String, dynamic>;

List<T> _decodeList<T>(Object? raw, T Function(Map<String, dynamic>) decode) =>
    raw is List
    ? [
        for (final entry in raw)
          if (entry is Map<String, dynamic>) decode(entry),
      ]
    : const [];

class _AiIdentityState {
  factory _AiIdentityState({
    List<AiPersona> personas = const [],
    List<AiMemoryItem> memories = const [],
    String selectedPersonaId = AiPersona.defaultPersonaId,
    List<AiMemoryRevision> revisions = const [],
    List<AiMemoryOperation> operations = const [],
    int? lastCurationAt,
    String lastCurationReason = '',
  }) {
    final saved = <String, AiPersona>{
      for (final persona in personas)
        if (persona.id.isNotEmpty && persona.name.isNotEmpty)
          persona.id: persona.copyWith(
            isBuiltIn: persona.id == AiPersona.defaultPersonaId,
          ),
    };
    final ids = {AiPersona.defaultPersonaId, ...saved.keys};
    final validMemories = <String, AiMemoryItem>{
      for (final memory in memories)
        if (memory.id.isNotEmpty &&
            (memory.content.isNotEmpty || memory.isForgotten) &&
            ids.contains(memory.ownerPersonaId))
          memory.id: memory
              .copyWith(
                sharedPersonaIds: List.unmodifiable({
                  for (final recipient in memory.sharedPersonaIds)
                    if (recipient != memory.ownerPersonaId &&
                        ids.contains(recipient))
                      recipient,
                }),
                content: memory.isForgotten ? '' : memory.content,
              )
              .withFingerprint(),
    };
    return _AiIdentityState._(
      List.unmodifiable(saved.values),
      List.unmodifiable(validMemories.values),
      ids.contains(selectedPersonaId)
          ? selectedPersonaId
          : AiPersona.defaultPersonaId,
      List.unmodifiable(revisions),
      List.unmodifiable(operations),
      lastCurationAt,
      lastCurationReason,
    );
  }

  const _AiIdentityState._(
    this.personas,
    this.memories,
    this.selectedPersonaId,
    this.revisions,
    this.operations,
    this.lastCurationAt,
    this.lastCurationReason,
  );

  factory _AiIdentityState.fromJson(Map<String, dynamic> json) =>
      _AiIdentityState(
        personas: _decodeList(json['personas'], AiPersona.fromJson),
        memories: _decodeList(json['memories'], AiMemoryItem.fromJson),
        selectedPersonaId: json['selectedPersonaId'] as String? ?? '',
        revisions: _decodeList(
          json['memoryRevisions'],
          AiMemoryRevision.fromJson,
        ),
        operations: _decodeList(
          json['memoryOperations'],
          AiMemoryOperation.fromJson,
        ),
        lastCurationAt: json['lastCurationAt'] as int?,
        lastCurationReason: json['lastCurationReason'] as String? ?? '',
      );

  final List<AiPersona> personas;
  final List<AiMemoryItem> memories;
  final String selectedPersonaId;
  final List<AiMemoryRevision> revisions;
  final List<AiMemoryOperation> operations;
  final int? lastCurationAt;
  final String lastCurationReason;

  _AiIdentityState copyWith({
    List<AiPersona>? personas,
    List<AiMemoryItem>? memories,
    String? selectedPersonaId,
    List<AiMemoryRevision>? revisions,
    List<AiMemoryOperation>? operations,
    int? lastCurationAt,
    bool clearLastCurationAt = false,
    String? lastCurationReason,
  }) => _AiIdentityState(
    personas: personas ?? this.personas,
    memories: memories ?? this.memories,
    selectedPersonaId: selectedPersonaId ?? this.selectedPersonaId,
    revisions: revisions ?? this.revisions,
    operations: operations ?? this.operations,
    lastCurationAt: clearLastCurationAt
        ? null
        : (lastCurationAt ?? this.lastCurationAt),
    lastCurationReason: lastCurationReason ?? this.lastCurationReason,
  );

  Map<String, dynamic> toJson() => {
    'personas': [for (final persona in personas) persona.toJson()],
    'memories': [for (final memory in memories) memory.toJson()],
    'selectedPersonaId': selectedPersonaId,
    if (revisions.isNotEmpty)
      'memoryRevisions': [for (final item in revisions) item.toJson()],
    if (operations.isNotEmpty)
      'memoryOperations': [for (final item in operations) item.toJson()],
    if (lastCurationAt != null) 'lastCurationAt': lastCurationAt,
    if (lastCurationReason.isNotEmpty) 'lastCurationReason': lastCurationReason,
  };

  _AiIdentityState restore(
    AiAssistantBackup backup, {
    required Set<String>? personaIds,
    required Set<String>? memoryIds,
    required Set<(String, String)> restoreShares,
  }) {
    final full = personaIds == null && memoryIds == null;
    final backupPersonas = {
      for (final persona in backup.personas) persona.id: persona,
    };
    final backupMemories = {
      for (final memory in backup.memories) memory.id: memory,
    };
    final currentMemories = {for (final memory in memories) memory.id: memory};
    final nextPersonas = <String, AiPersona>{
      if (!full)
        for (final persona in personas) persona.id: persona,
      for (final persona in backup.personas)
        if (full || (personaIds?.contains(persona.id) ?? false))
          persona.id: persona,
    };
    final nextMemories = <String, AiMemoryItem>{if (!full) ...currentMemories};
    final forgottenFingerprints = {
      for (final memory in memories)
        if (memory.isForgotten && memory.contentFingerprint.isNotEmpty)
          memory.contentFingerprint,
    };
    for (final memory in backup.memories) {
      if (!full && !(memoryIds?.contains(memory.id) ?? false)) continue;
      final explicitlySelected = memoryIds?.contains(memory.id) ?? false;
      // 默认尊重当前已遗忘状态：旧备份不静默复活被遗忘条目。
      if (!explicitlySelected &&
          (currentMemories[memory.id]?.isForgotten == true ||
              (memory.contentFingerprint.isNotEmpty &&
                  forgottenFingerprints.contains(memory.contentFingerprint)))) {
        final tombstone = currentMemories[memory.id];
        if (tombstone != null) nextMemories[memory.id] = tombstone;
        continue;
      }
      final ownerId = memory.ownerPersonaId;
      if (ownerId != AiPersona.defaultPersonaId &&
          !nextPersonas.containsKey(ownerId)) {
        final owner = backupPersonas[ownerId];
        if (owner == null) {
          throw StateError('Missing backup memory owner: $ownerId');
        }
        nextPersonas[ownerId] = owner;
      }
      nextMemories[memory.id] = memory;
    }

    return _AiIdentityState(
      personas: nextPersonas.values.toList(),
      memories: [
        for (final memory in nextMemories.values)
          memory.copyWith(
            sharedPersonaIds: List.of({
              ...?currentMemories[memory.id]?.sharedPersonaIds,
              for (final recipient
                  in backupMemories[memory.id]?.sharedPersonaIds ??
                      const <String>[])
                if (restoreShares.contains((memory.id, recipient))) recipient,
            }),
          ),
      ],
      selectedPersonaId: selectedPersonaId,
      revisions: revisions,
      operations: operations,
      lastCurationAt: lastCurationAt,
      lastCurationReason: lastCurationReason,
    );
  }
}

extension on _AiIdentityState {
  AiMemoryData get memoryData => AiMemoryData(
    memories: memories,
    revisions: revisions,
    operations: operations,
    lastCurationAt: lastCurationAt,
    lastCurationReason: lastCurationReason,
  );
}

/// 记忆读改写的可变缓冲；只有整段回调成功才落盘。
class AiMemoryMutable {
  AiMemoryMutable({
    required List<AiMemoryItem> memories,
    required List<AiMemoryRevision> revisions,
    required List<AiMemoryOperation> operations,
    this.lastCurationAt,
    this.lastCurationReason = '',
  }) : memories = [...memories],
       revisions = [...revisions],
       operations = [...operations];

  factory AiMemoryMutable.fromData(AiMemoryData data) => AiMemoryMutable(
    memories: data.memories,
    revisions: data.revisions,
    operations: data.operations,
    lastCurationAt: data.lastCurationAt,
    lastCurationReason: data.lastCurationReason,
  );

  static const int maxRevisions = 300;
  static const int maxOperations = 300;

  final List<AiMemoryItem> memories;
  final List<AiMemoryRevision> revisions;
  final List<AiMemoryOperation> operations;
  int? lastCurationAt;
  String lastCurationReason;

  AiMemoryItem? byId(String id) {
    for (final item in memories) {
      if (item.id == id) return item;
    }
    return null;
  }

  void upsert(AiMemoryItem item) {
    final index = memories.indexWhere((entry) => entry.id == item.id);
    if (index < 0) {
      memories.insert(0, item);
    } else {
      memories[index] = item;
    }
  }

  void addRevision(AiMemoryRevision revision) {
    revisions.insert(0, revision);
    if (revisions.length > maxRevisions) {
      revisions.removeRange(maxRevisions, revisions.length);
    }
  }

  void addOperation(AiMemoryOperation operation) {
    operations.insert(0, operation);
    if (operations.length > maxOperations) {
      operations.removeRange(maxOperations, operations.length);
    }
  }

  /// 遗忘后清除正文与版本正文，避免被遗忘内容经日志重新注入。
  void purgeContent(String memoryId) {
    for (var i = 0; i < revisions.length; i++) {
      final revision = revisions[i];
      if (revision.memoryId != memoryId) continue;
      revisions[i] = AiMemoryRevision(
        memoryId: revision.memoryId,
        revision: revision.revision,
        beforeContent: '',
        afterContent: '',
        category: revision.category,
        status: revision.status,
        actor: revision.actor,
        createdAt: revision.createdAt,
        reason: revision.reason,
      );
    }
    for (var i = 0; i < operations.length; i++) {
      final operation = operations[i];
      if (!operation.memoryIds.contains(memoryId)) continue;
      operations[i] = AiMemoryOperation(
        id: operation.id,
        kind: operation.kind,
        actor: operation.actor,
        memoryIds: operation.memoryIds,
        result: operation.result,
        createdAt: operation.createdAt,
        reason: operation.reason,
        category: operation.category,
        conflictCount: operation.conflictCount,
      );
    }
  }
}

typedef _BackupSnapshot = ({AiAssistantBackup backup, bool automatic});

class _AiBackupState {
  _AiBackupState({
    this.settings = const AiAssistantBackupSettings(),
    this.lastAutomaticAt,
    List<_BackupSnapshot>? snapshots,
  }) : snapshots = snapshots ?? [];

  static const _maxAutomaticSnapshots = 5;

  factory _AiBackupState.fromJson(Map<String, dynamic> json) => _AiBackupState(
    settings: AiAssistantBackupSettings(
      enabled: json['enabled'] as bool,
      intervalDays: json['intervalDays'] as int,
    ),
    lastAutomaticAt: json['lastAutomaticAt'] as int?,
    snapshots: _decodeList(
      json['snapshots'],
      (entry) => (
        automatic: entry['automatic'] as bool,
        backup: AiAssistantBackup(
          id: entry['id'] as String,
          createdAt: entry['createdAt'] as int,
          personas: _decodeList(entry['personas'], AiPersona.fromJson),
          memories: _decodeList(entry['memories'], AiMemoryItem.fromJson),
        ),
      ),
    ),
  );

  AiAssistantBackupSettings settings;
  int? lastAutomaticAt;
  final List<_BackupSnapshot> snapshots;

  AiAssistantBackup add(
    _AiIdentityState identity,
    DateTime now, {
    required bool automatic,
  }) {
    final prefix = 'backup-${now.microsecondsSinceEpoch}';
    final ids = {for (final entry in snapshots) entry.backup.id};
    var id = prefix;
    for (var suffix = 1; ids.contains(id); suffix++) {
      id = '$prefix-$suffix';
    }
    final backup = AiAssistantBackup(
      id: id,
      createdAt: now.millisecondsSinceEpoch,
      personas: {
        AiPersona.defaultPersonaId: AiPersona.defaultPersona,
        for (final persona in identity.personas) persona.id: persona,
      }.values.toList(),
      memories: identity.memories,
    );
    snapshots.insert(0, (backup: backup, automatic: automatic));
    if (automatic) {
      lastAutomaticAt = backup.createdAt;
      var count = 0;
      snapshots.removeWhere(
        (entry) => entry.automatic && ++count > _maxAutomaticSnapshots,
      );
    }
    return backup;
  }

  Map<String, dynamic> toJson() => {
    'enabled': settings.enabled,
    'intervalDays': settings.intervalDays,
    'lastAutomaticAt': lastAutomaticAt,
    'snapshots': [
      for (final entry in snapshots)
        {
          'id': entry.backup.id,
          'createdAt': entry.backup.createdAt,
          'automatic': entry.automatic,
          'personas': [
            for (final persona in entry.backup.personas) persona.toJson(),
          ],
          'memories': [
            for (final memory in entry.backup.memories) memory.toJson(),
          ],
        },
    ],
  };
}
