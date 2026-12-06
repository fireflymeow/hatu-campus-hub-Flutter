import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hatucampushub/data/ai/ai_assistant_models.dart';
import 'package:hatucampushub/data/ai/ai_assistant_store.dart';
import 'package:hatucampushub/data/ai/ai_conversation_models.dart';
import 'package:hatucampushub/data/app/app_store.dart';
import 'package:hatucampushub/data/core/school_cache_database.dart';

const _owner = AiPersona(
  id: 'owner',
  name: '学习助手',
  tagline: '',
  greeting: '',
  systemPrompt: '  # SOUL\n\n- 精确记录  \n',
  avatar: 'data:image/png;base64,aW1hZ2U=',
  soulHistory: ['# Rev 1', '# Rev 2\n'],
);
final _oldRecipient = _owner.copyWith(id: 'old-recipient');
final _newRecipient = _owner.copyWith(id: 'new-recipient');
const _memory = AiMemoryItem(
  id: 'study-note',
  content: '从例题开始',
  category: AiMemoryCategory.study,
  createdAt: 1,
  ownerPersonaId: 'owner',
  sharedPersonaIds: ['old-recipient'],
  automaticCore: true,
  coreOverride: false,
);

void main() {
  late SchoolCacheDatabase database;
  late AppStore appStore;
  late AiAssistantStore assistant;

  setUp(() {
    database = SchoolCacheDatabase(NativeDatabase.memory());
    appStore = AppStore(database);
    assistant = AiAssistantStore(appStore);
  });
  tearDown(() => database.close());

  test('抽取文本随会话持久化并随会话删除', () async {
    const file = AiImageAttachment(
      id: 'document',
      path: '',
      mimeType: '',
      name: 'scores.xlsx',
      sizeBytes: 100,
      documentText: 'sheet data',
      documentUnits: 2,
      omittedCharacters: 4,
    );
    final session = _session('document-session', _owner.id, 1).copyWith(
      messages: [
        AiChatTurnMessage(
          id: 'message',
          role: AiConversationRole.user,
          text: '',
          createdAt: 1,
          attachments: const [file],
        ),
      ],
    );
    await assistant.saveSession(session);
    final restored = await assistant.readSession(session.id);
    expect(restored?.messages.single.attachments.single, file);
    await assistant.deleteSession(session.id);
    expect(await assistant.readSession(session.id), isNull);
  });

  test('身份和记忆可往返且无主记忆不能绑定默认助手', () {
    expect(AiPersona.builtInPersonas, [AiPersona.defaultPersona]);
    final decodedPersona = AiPersona.fromJson(_owner.toJson());
    expect(decodedPersona, _owner);
    expect(decodedPersona.hashCode, _owner.hashCode);
    final decodedMemory = AiMemoryItem.fromJson(_memory.toJson());
    expect(decodedMemory, _memory);
    expect(decodedMemory.hashCode, _memory.hashCode);
    expect(decodedMemory.isCore, isFalse);
    expect(decodedMemory.copyWith(clearCoreOverride: true).isCore, isTrue);
    expect(decodedMemory.isVisibleTo(_owner.id), isTrue);
    expect(decodedMemory.isVisibleTo(_oldRecipient.id), isTrue);
    expect(decodedMemory.isVisibleTo(_newRecipient.id), isFalse);
    expect(
      () => AiMemoryItem.fromJson(_memory.toJson()..remove('ownerPersonaId')),
      throwsFormatException,
    );
  });

  test('新命名空间独立存储默认助手覆盖、记忆和选中助手', () async {
    final defaultOverride = AiPersona.defaultPersona.copyWith(
      name: '我的助手',
      avatar: 'sparkles',
      systemPrompt: _owner.systemPrompt,
      soulHistory: _owner.soulHistory,
    );
    await appStore.writeDevicePreference(
      'ai-assistant-custom-personas',
      jsonEncode([_owner.toJson()]),
    );
    await appStore.writeDevicePreference(
      'ai-assistant-selected-persona',
      _owner.id,
    );
    await appStore.writeDevicePreference(
      'ai-assistant-memories',
      jsonEncode([_memory.toJson()..remove('ownerPersonaId')]),
    );
    expect(await assistant.readCustomPersonas(), isEmpty);
    expect(await assistant.readMemories(), isEmpty);
    expect(await assistant.readSelectedPersonaId(), AiPersona.defaultPersonaId);

    await Future.wait([
      assistant.writeCustomPersonas([defaultOverride, _owner, _oldRecipient]),
      assistant.writeSelectedPersonaId(_owner.id),
      assistant.writeMemories([_memory]),
    ]);
    final raw = await appStore.readDevicePreference('ai-assistant-identity');
    expect(jsonDecode(raw!), {
      'personas': [
        defaultOverride.toJson(),
        _owner.toJson(),
        _oldRecipient.toJson(),
      ],
      'memories': [_memory.withFingerprint().toJson()],
      'selectedPersonaId': _owner.id,
    });
    final reopened = AiAssistantStore(appStore);
    expect(await reopened.readCustomPersonas(), [
      defaultOverride,
      _owner,
      _oldRecipient,
    ]);
    expect(await reopened.readSelectedPersonaId(), _owner.id);
    expect(await reopened.readMemories(), [_memory]);
    final snapshot = await reopened.createBackup(DateTime.utc(2026, 12, 1));
    expect(snapshot.personas, [defaultOverride, _owner, _oldRecipient]);
    expect((await assistant.readBackups()).single.personas, snapshot.personas);
  });

  test('自动备份关闭时跳过、启用后并发到期只写一份，并保留手动备份', () async {
    final now = DateTime.utc(2026, 12, 1);
    expect(
      await assistant.readBackupSettings(),
      const AiAssistantBackupSettings(),
    );
    expect(await assistant.backupIfDue(now), isNull);
    final manual = await assistant.createBackup(now);
    await assistant.writeBackupSettings(
      const AiAssistantBackupSettings(enabled: true, intervalDays: 2),
    );
    final attempts = await Future.wait([
      assistant.backupIfDue(now),
      AiAssistantStore(appStore).backupIfDue(now),
    ]);
    final firstAutomatic = attempts.whereType<AiAssistantBackup>().single;
    expect(firstAutomatic.id, isNot(manual.id));
    expect(
      await assistant.backupIfDue(now.add(const Duration(days: 1))),
      isNull,
    );
    for (var step = 1; step <= 5; step++) {
      expect(
        await assistant.backupIfDue(now.add(Duration(days: step * 2))),
        isNotNull,
      );
    }
    final reopened = AiAssistantStore(appStore);
    expect(
      await reopened.readBackupSettings(),
      const AiAssistantBackupSettings(enabled: true, intervalDays: 2),
    );
    final backups = await reopened.readBackups();
    expect(backups, hasLength(6));
    expect(backups.map((backup) => backup.id), contains(manual.id));
    expect(
      backups.map((backup) => backup.id),
      isNot(contains(firstAutomatic.id)),
    );
    await reopened.deleteBackup(backups.first.id);
    expect(
      await reopened.backupIfDue(now.add(const Duration(days: 10))),
      isNull,
    );
    expect(await reopened.readBackups(), hasLength(5));
  });

  test('按记忆恢复补入所属助手，授权只合并有效现行和勾选记录', () async {
    final now = DateTime.utc(2026, 12, 1);
    await assistant.writeCustomPersonas([_owner, _oldRecipient, _newRecipient]);
    await assistant.writeMemories([_memory]);
    await assistant.saveSession(_session('conversation', _owner.id, 1));
    final snapshot = await assistant.createBackup(now);
    expect(snapshot.personas, [
      AiPersona.defaultPersona,
      _owner,
      _oldRecipient,
      _newRecipient,
    ]);
    expect(snapshot.memories, [_memory]);
    final raw = await appStore.readDevicePreference('ai-assistant-backups');
    expect(raw, isNot(contains('conversation')));
    await assistant.writeCustomPersonas([_oldRecipient, _newRecipient]);
    await assistant.clearAllSessions();
    await assistant.restoreBackup(
      snapshot.id,
      memoryIds: {_memory.id},
      restoreShares: {(_memory.id, _newRecipient.id)},
    );
    expect(await assistant.readCustomPersonas(), [
      _oldRecipient,
      _newRecipient,
      _owner,
    ]);
    expect(await assistant.readMemories(), [
      _memory.copyWith(sharedPersonaIds: []),
    ]);
    expect(await assistant.readSessionIndex(), isEmpty);

    await assistant.writeMemories([
      _memory.copyWith(sharedPersonaIds: [_newRecipient.id]),
    ]);
    await assistant.restoreBackup(snapshot.id);
    expect(await assistant.readMemories(), [
      _memory.copyWith(sharedPersonaIds: [_newRecipient.id]),
    ]);
    await assistant.restoreBackup(
      snapshot.id,
      memoryIds: {_memory.id},
      restoreShares: {(_memory.id, _oldRecipient.id)},
    );
    expect((await assistant.readMemories()).single.sharedPersonaIds, [
      _newRecipient.id,
      _oldRecipient.id,
    ]);
    await assistant.writeCustomPersonas([_owner, _newRecipient]);
    await assistant.restoreBackup(
      snapshot.id,
      memoryIds: {_memory.id},
      restoreShares: {(_memory.id, _oldRecipient.id)},
    );
    expect(await assistant.readMemories(), [
      _memory.copyWith(sharedPersonaIds: [_newRecipient.id]),
    ]);
  });

  test('整份恢复替换身份与记忆，并在所选助手不存在时选中默认助手', () async {
    await assistant.writeCustomPersonas([_owner]);
    await assistant.writeMemories([_memory]);
    final snapshot = await assistant.createBackup(DateTime.utc(2026, 12, 1));
    await assistant.writeCustomPersonas([_newRecipient]);
    await assistant.writeSelectedPersonaId(_newRecipient.id);
    await assistant.writeMemories([
      _memory.copyWith(id: 'current', ownerPersonaId: _newRecipient.id),
    ]);

    await assistant.restoreBackup(snapshot.id);

    expect(await assistant.readCustomPersonas(), [
      AiPersona.defaultPersona,
      _owner,
    ]);
    expect(await assistant.readMemories(), [
      _memory.copyWith(sharedPersonaIds: []),
    ]);
    expect(await assistant.readSelectedPersonaId(), AiPersona.defaultPersonaId);
  });

  test('清除指定助手的会话时保留其他助手正文与索引', () async {
    final keep = _session('keep', AiPersona.defaultPersonaId, 1);
    final first = _session('first', _owner.id, 2);
    final second = _session('second', _owner.id, 3);
    await assistant.saveSession(keep);
    await assistant.saveSession(first);
    await assistant.saveSession(second);

    expect(await assistant.clearSessionsForPersona(_owner.id), [
      keep.toSummary(),
    ]);
    expect(await assistant.readSessionIndex(), [keep.toSummary()]);
    expect(await assistant.readSession(keep.id), keep);
    expect(await assistant.readSession(first.id), isNull);
    expect(await assistant.readSession(second.id), isNull);
    expect(await assistant.readCurrentSessionId(), keep.id);
  });
}

AiChatSession _session(String id, String personaId, int time) => AiChatSession(
  id: id,
  title: id,
  personaId: personaId,
  createdAt: time,
  updatedAt: time,
);
