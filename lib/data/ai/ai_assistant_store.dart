import 'dart:convert';

import '../app/app_store.dart';
import 'ai_assistant_models.dart';

part 'ai_assistant_backup.dart';

/// 持久化 AI 助手的人格、记忆和会话。会话上限按助手计算。
///
/// 全部写操作均经过内部串行锁队列，避免并发覆写。
class AiAssistantStore {
  AiAssistantStore(this.store);

  final AppStore store;

  static const maxSessions = 30;

  static const _identityKey = 'ai-assistant-identity';
  static const _backupsKey = 'ai-assistant-backups';
  static const _sessionIndexKey = 'ai-assistant-session-index';
  static const _currentSessionIdKey = 'ai-assistant-current-session-id';
  static const _sessionPrefix = 'ai-assistant-session:';
  static const _deviceIdKey = 'ai-memory-device-id';

  static String _sessionKey(String id) => '$_sessionPrefix$id';

  static final _writeTails = Expando<Future<void>>();

  Future<T> _serial<T>(Future<T> Function() action) {
    final next = (_writeTails[store] ?? Future<void>.value()).then(
      (_) => action(),
    );
    _writeTails[store] = next.then<void>(
      (_) {},
      onError: (Object _, StackTrace _) {},
    );
    return next;
  }

  Future<_AiIdentityState> _readIdentity() async {
    final raw = await store.readDevicePreference(_identityKey);
    return raw == null
        ? _AiIdentityState()
        : _AiIdentityState.fromJson(_decodeObject(raw));
  }

  Future<void> _writeIdentity(_AiIdentityState identity) =>
      store.writeDevicePreference(_identityKey, jsonEncode(identity.toJson()));

  Future<List<AiPersona>> readCustomPersonas() =>
      _serial(() async => (await _readIdentity()).personas);

  Future<void> writeCustomPersonas(List<AiPersona> personas) =>
      _serial(() async {
        final current = await _readIdentity();
        await _writeIdentity(current.copyWith(personas: personas));
      });

  Future<String> readSelectedPersonaId() =>
      _serial(() async => (await _readIdentity()).selectedPersonaId);

  Future<void> writeSelectedPersonaId(String personaId) => _serial(() async {
    final current = await _readIdentity();
    await _writeIdentity(current.copyWith(selectedPersonaId: personaId.trim()));
  });

  Future<List<AiMemoryItem>> readMemories() =>
      _serial(() async => (await _readIdentity()).memories);

  Future<void> writeMemories(List<AiMemoryItem> memories) => _serial(() async {
    final current = await _readIdentity();
    await _writeIdentity(current.copyWith(memories: memories));
  });

  Future<void> clearAllMemories() => writeMemories(const []);

  /// 读取或生成用于备份同步元数据的匿名设备标识。
  Future<String> readOrCreateMemoryDeviceId() => _serial(() async {
    final raw = await store.readDevicePreference(_deviceIdKey);
    final trimmed = raw?.trim() ?? '';
    if (trimmed.isNotEmpty) return trimmed;
    final id = 'dev-${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}';
    await store.writeDevicePreference(_deviceIdKey, id);
    return id;
  });

  /// 同时修改人格与记忆底座；导入等多步操作必须在同一串行段内原子提交。
  Future<T> mutateMemoryAndPersonas<T>(
    T Function(List<AiPersona> personas, AiMemoryMutable mutable) mutate,
  ) => _serial(() async {
    final identity = await _readIdentity();
    final personas = [...identity.personas];
    final mutable = AiMemoryMutable.fromData(identity.memoryData);
    final result = mutate(personas, mutable);
    await _writeIdentity(
      identity.copyWith(
        personas: personas,
        memories: mutable.memories,
        revisions: mutable.revisions,
        operations: mutable.operations,
        lastCurationAt: mutable.lastCurationAt,
        lastCurationReason: mutable.lastCurationReason,
      ),
    );
    return result;
  });

  /// 读取完整记忆底座（条目、版本历史、整理记录与整理时间）。
  Future<AiMemoryData> readMemoryData() =>
      _serial(() async => (await _readIdentity()).memoryData);

  /// 在同一串行段内完成「读最新状态 → 应用变更 → 写盘」。
  ///
  /// 回调抛出异常时放弃写入，保证合并、归档、导入等多步操作原子提交。
  Future<T> mutateMemoryData<T>(T Function(AiMemoryMutable mutable) mutate) =>
      _serial(() async {
        final identity = await _readIdentity();
        final mutable = AiMemoryMutable.fromData(identity.memoryData);
        final result = mutate(mutable);
        await _writeIdentity(
          identity.copyWith(
            memories: mutable.memories,
            revisions: mutable.revisions,
            operations: mutable.operations,
            lastCurationAt: mutable.lastCurationAt,
            lastCurationReason: mutable.lastCurationReason,
          ),
        );
        return result;
      });

  Future<_AiBackupState> _readBackupState() async {
    final raw = await store.readDevicePreference(_backupsKey);
    return raw == null
        ? _AiBackupState()
        : _AiBackupState.fromJson(_decodeObject(raw));
  }

  Future<void> _writeBackupState(_AiBackupState backups) =>
      store.writeDevicePreference(_backupsKey, jsonEncode(backups.toJson()));

  Future<AiAssistantBackupSettings> readBackupSettings() =>
      _serial(() async => (await _readBackupState()).settings);

  Future<void> writeBackupSettings(AiAssistantBackupSettings settings) =>
      _serial(() async {
        if (settings.intervalDays <= 0) {
          throw ArgumentError.value(settings.intervalDays, 'intervalDays');
        }
        final backups = await _readBackupState();
        backups.settings = settings;
        await _writeBackupState(backups);
      });

  Future<List<AiAssistantBackup>> readBackups() => _serial(() async {
    final backups = await _readBackupState();
    return List.unmodifiable(backups.snapshots.map((entry) => entry.backup));
  });

  Future<AiAssistantBackup?> backupIfDue(DateTime now) => _serial(() async {
    final backups = await _readBackupState();
    if (!backups.settings.enabled) return null;
    final last = backups.lastAutomaticAt;
    if (last != null &&
        now
                .difference(
                  DateTime.fromMillisecondsSinceEpoch(last, isUtc: true),
                )
                .inDays <
            backups.settings.intervalDays) {
      return null;
    }
    return _createBackup(backups, now, automatic: true);
  });

  Future<AiAssistantBackup> createBackup(DateTime now) => _serial(
    () async => _createBackup(await _readBackupState(), now, automatic: false),
  );

  Future<AiAssistantBackup> _createBackup(
    _AiBackupState backups,
    DateTime now, {
    required bool automatic,
  }) async {
    final current = await _readIdentity();
    final backup = backups.add(current, now, automatic: automatic);
    await _writeBackupState(backups);
    return backup;
  }

  Future<void> deleteBackup(String id) => _serial(() async {
    final backups = await _readBackupState();
    final index = backups.snapshots.indexWhere(
      (entry) => entry.backup.id == id,
    );
    if (index == -1) return;
    backups.snapshots.removeAt(index);
    await _writeBackupState(backups);
  });

  Future<void> restoreBackup(
    String id, {
    Set<String>? personaIds,
    Set<String>? memoryIds,
    Set<(String, String)> restoreShares = const {},
  }) => _serial(() async {
    final backups = await _readBackupState();
    final backup = backups.snapshots
        .map((entry) => entry.backup)
        .where((backup) => backup.id == id)
        .firstOrNull;
    if (backup == null) throw ArgumentError.value(id, 'id');
    final current = await _readIdentity();
    final restored = current.restore(
      backup,
      personaIds: personaIds,
      memoryIds: memoryIds,
      restoreShares: restoreShares,
    );
    final previous = {for (final memory in current.memories) memory.id: memory};
    final changed = [
      for (final memory in restored.memories)
        if (previous[memory.id] != memory) memory.id,
    ];
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    await _writeIdentity(
      restored.copyWith(
        operations: [
          AiMemoryOperation(
            id: 'memop-restore-$nowMs-${changed.length}',
            kind: AiMemoryOperationKind.restore,
            actor: AiMemoryOperationActor.user,
            memoryIds: List.unmodifiable(changed),
            result: 'applied',
            createdAt: nowMs,
            reason: '从本机快照恢复',
          ),
          ...restored.operations,
        ],
      ),
    );
  });

  Future<List<AiChatSessionSummary>> readSessionIndex() =>
      _serial(_readSessionIndexUnlocked);

  Future<List<AiChatSessionSummary>> _readSessionIndexUnlocked() async {
    final raw = await store.readDevicePreference(_sessionIndexKey);
    if (raw == null || raw.trim().isEmpty) return const [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const [];
      final items = <AiChatSessionSummary>[];
      final seen = <String>{};
      for (final entry in decoded) {
        if (entry is Map) {
          final parsed = AiChatSessionSummary.fromJson(
            entry is Map<String, dynamic>
                ? entry
                : Map<String, dynamic>.from(entry),
          );
          if (parsed.id.isNotEmpty && seen.add(parsed.id)) {
            items.add(parsed);
          }
        }
      }
      items.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
      return List.unmodifiable(items);
    } on Object {
      return const [];
    }
  }

  Future<String?> readCurrentSessionId() => _serial(() async {
    final raw = await store.readDevicePreference(_currentSessionIdKey);
    final trimmed = raw?.trim() ?? '';
    return trimmed.isEmpty ? null : trimmed;
  });

  Future<void> writeCurrentSessionId(String? sessionId) => _serial(() {
    final trimmed = sessionId?.trim() ?? '';
    if (trimmed.isEmpty) {
      return store.deleteDevicePreference(_currentSessionIdKey);
    }
    return store.writeDevicePreference(_currentSessionIdKey, trimmed);
  });

  Future<AiChatSession?> readSession(String sessionId) => _serial(() async {
    final id = sessionId.trim();
    if (id.isEmpty) return null;
    final raw = await store.readDevicePreference(_sessionKey(id));
    if (raw == null || raw.trim().isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return AiChatSession.fromJson(decoded);
      }
      if (decoded is Map) {
        return AiChatSession.fromJson(Map<String, dynamic>.from(decoded));
      }
    } on Object {
      return null;
    }
    return null;
  });

  /// 只裁剪当前助手超出保留上限的旧会话。
  Future<List<AiChatSessionSummary>> saveSession(
    AiChatSession session, {
    String? retainSessionId,
  }) => _serial(() async {
    final summary = session.toSummary();
    await store.writeDevicePreference(
      _sessionKey(session.id),
      jsonEncode(session.toJson()),
    );
    await store.writeDevicePreference(_currentSessionIdKey, session.id);

    final currentIndex = await _readSessionIndexUnlocked();
    final next = <AiChatSessionSummary>[
      summary,
      for (final item in currentIndex)
        if (item.id != session.id) item,
    ]..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));

    var personaCount = next
        .where((item) => item.personaId == session.personaId)
        .length;
    while (personaCount > maxSessions) {
      final index = next.lastIndexWhere(
        (item) =>
            item.personaId == session.personaId &&
            item.id != retainSessionId &&
            item.id != session.id,
      );
      final old = next.removeAt(index);
      await store.deleteDevicePreference(_sessionKey(old.id));
      personaCount--;
    }
    await store.writeDevicePreference(
      _sessionIndexKey,
      jsonEncode([for (final item in next) item.toJson()]),
    );
    return List.unmodifiable(next);
  });

  Future<List<AiChatSessionSummary>> deleteSession(String sessionId) =>
      _serial(() async {
        final id = sessionId.trim();
        final current = await _readSessionIndexUnlocked();
        return id.isEmpty ? current : _deleteSessions(current, {id});
      });

  Future<List<AiChatSessionSummary>> clearSessionsForPersona(
    String personaId,
  ) => _serial(() async {
    final current = await _readSessionIndexUnlocked();
    return _deleteSessions(current, {
      for (final item in current)
        if (item.personaId == personaId) item.id,
    });
  });

  Future<List<AiChatSessionSummary>> _deleteSessions(
    List<AiChatSessionSummary> current,
    Set<String> ids,
  ) async {
    if (ids.isEmpty) return current;
    for (final id in ids) {
      await store.deleteDevicePreference(_sessionKey(id));
    }
    final next = [
      for (final item in current)
        if (!ids.contains(item.id)) item,
    ];
    final activeId = await store.readDevicePreference(_currentSessionIdKey);
    if (ids.contains(activeId?.trim())) {
      if (next.isEmpty) {
        await store.deleteDevicePreference(_currentSessionIdKey);
      } else {
        await store.writeDevicePreference(_currentSessionIdKey, next.first.id);
      }
    }
    // 最后更新索引，保证写入中断后仍能根据索引重试清理。
    if (next.isEmpty) {
      await store.deleteDevicePreference(_sessionIndexKey);
    } else {
      await store.writeDevicePreference(
        _sessionIndexKey,
        jsonEncode([for (final item in next) item.toJson()]),
      );
    }
    return List.unmodifiable(next);
  }

  Future<void> clearAllSessions() => _serial(() async {
    final current = await _readSessionIndexUnlocked();
    for (final item in current) {
      await store.deleteDevicePreference(_sessionKey(item.id));
    }
    await store.deleteDevicePreference(_sessionIndexKey);
    await store.deleteDevicePreference(_currentSessionIdKey);
  });
}
