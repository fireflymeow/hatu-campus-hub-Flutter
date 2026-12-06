import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hatucampushub/data/ai/ai_assistant_models.dart';
import 'package:hatucampushub/data/ai/ai_assistant_store.dart';
import 'package:hatucampushub/data/ai/ai_memory_backup_codec.dart';
import 'package:hatucampushub/data/ai/ai_memory_engine.dart';
import 'package:hatucampushub/data/ai/ai_memory_importer.dart';
import 'package:hatucampushub/data/app/app_store.dart';
import 'package:hatucampushub/data/core/school_cache_database.dart';

const _owner = 'owner';
const _password = 'correct horse battery';

const _testCodec = AiMemoryBackupCodec(
  kdfMemoryKiB: 512,
  kdfIterations: 1,
  kdfLanes: 1,
);

AiMemoryItem _memory(
  String id,
  String content, {
  int revision = 1,
  AiMemoryStatus status = AiMemoryStatus.active,
  String owner = _owner,
  AiMemoryCategory category = AiMemoryCategory.life,
  int updatedAt = 1000,
  String fingerprint = '',
}) => AiMemoryItem(
  id: id,
  content: status == AiMemoryStatus.deleted ? '' : content,
  category: category,
  createdAt: 1000,
  updatedAt: updatedAt,
  ownerPersonaId: owner,
  status: status,
  revision: revision,
  contentFingerprint: fingerprint.isEmpty
      ? memoryContentFingerprint(content)
      : fingerprint,
).withFingerprint();

AiMemoryExportData _payload({
  List<AiMemoryItem>? memories,
  List<AiPersona>? personas,
  String backupId = 'backup-1',
}) => AiMemoryExportData(
  backupId: backupId,
  deviceId: 'device-1',
  createdAt: 1700000000000,
  personas:
      personas ??
      const [
        AiPersona(
          id: _owner,
          name: '学习助手',
          tagline: '复习',
          greeting: '你好',
          systemPrompt: '# SOUL\n喜欢简洁',
        ),
      ],
  memories: memories ?? [_memory('m1', '我喜欢在图书馆自习')],
  revisions: const [
    AiMemoryRevision(
      memoryId: 'm1',
      revision: 1,
      beforeContent: '',
      afterContent: '我喜欢在图书馆自习',
      category: AiMemoryCategory.life,
      status: AiMemoryStatus.active,
      actor: AiMemoryOperationActor.dialogueModel,
      createdAt: 1000,
    ),
  ],
  operations: const [
    AiMemoryOperation(
      id: 'op-1',
      kind: AiMemoryOperationKind.add,
      actor: AiMemoryOperationActor.dialogueModel,
      memoryIds: ['m1'],
      result: 'applied',
      createdAt: 1000,
    ),
  ],
);

void main() {
  group('加密包', () {
    test('默认参数使用推荐的 Argon2id 成本', () {
      const codec = AiMemoryBackupCodec();
      expect(codec.kdfMemoryKiB, AiMemoryBackupCodec.recommendedMemoryKiB);
      expect(codec.kdfIterations, AiMemoryBackupCodec.recommendedIterations);
      expect(codec.kdfLanes, AiMemoryBackupCodec.recommendedLanes);
    });

    test('口令加密往返且包中无明文记忆、口令或凭据', () async {
      final envelope = await _testCodec.seal(
        password: _password,
        data: _payload(),
      );
      expect(envelope, isNot(contains('图书馆')));
      expect(envelope, isNot(contains(_password)));
      expect(envelope, isNot(contains('sk-')));
      final header = _testCodec.inspect(envelope);
      expect(header.version, 1);
      expect(header.backupId, 'backup-1');
      expect(header.contentDigest, hasLength(64));

      final opened = await _testCodec.open(
        password: _password,
        envelope: envelope,
      );
      expect(opened.memories.single.content, '我喜欢在图书馆自习');
      expect(opened.personas.single.systemPrompt, contains('喜欢简洁'));
      expect(opened.revisions, hasLength(1));
      expect(opened.operations, hasLength(1));
      expect(opened.syncItems.single['revision'], 1);
      expect(opened.syncItems.single['deleted'], isFalse);
    });

    test('错误口令、篡改密文与篡改头均拒绝解密', () async {
      final envelope = await _testCodec.seal(
        password: _password,
        data: _payload(),
      );
      await expectLater(
        _testCodec.open(password: 'wrong password', envelope: envelope),
        throwsA(
          isA<AiMemoryBackupException>().having(
            (error) => error.error,
            'error',
            AiMemoryBackupError.wrongPasswordOrTampered,
          ),
        ),
      );
      final json = jsonDecode(envelope) as Map<String, dynamic>;
      final ciphertext = base64Decode(json['ciphertext'] as String);
      ciphertext[0] = ciphertext[0] ^ 0xff;
      json['ciphertext'] = base64Encode(ciphertext);
      await expectLater(
        _testCodec.open(password: _password, envelope: jsonEncode(json)),
        throwsA(isA<AiMemoryBackupException>()),
      );
      final headerTampered = jsonDecode(envelope) as Map<String, dynamic>;
      headerTampered['createdAt'] = 1;
      await expectLater(
        _testCodec.open(
          password: _password,
          envelope: jsonEncode(headerTampered),
        ),
        throwsA(isA<AiMemoryBackupException>()),
      );
    });

    test('不支持版本、损坏格式与过短口令返回明确错误', () async {
      final envelope = await _testCodec.seal(
        password: _password,
        data: _payload(),
      );
      final json = jsonDecode(envelope) as Map<String, dynamic>;
      json['version'] = 99;
      expect(
        () => _testCodec.inspect(jsonEncode(json)),
        throwsA(
          isA<AiMemoryBackupException>().having(
            (error) => error.error,
            'error',
            AiMemoryBackupError.unsupportedVersion,
          ),
        ),
      );
      expect(
        () => _testCodec.inspect('{not json'),
        throwsA(
          isA<AiMemoryBackupException>().having(
            (error) => error.error,
            'error',
            AiMemoryBackupError.corrupt,
          ),
        ),
      );
      await expectLater(
        _testCodec.seal(password: 'short', data: _payload()),
        throwsA(
          isA<AiMemoryBackupException>().having(
            (error) => error.error,
            'error',
            AiMemoryBackupError.passwordTooShort,
          ),
        ),
      );
    });
  });

  group('导入合入', () {
    late SchoolCacheDatabase database;
    late AiAssistantStore assistant;
    late AiMemoryRepository repository;
    late AiMemoryImporter importer;

    setUp(() async {
      database = SchoolCacheDatabase(NativeDatabase.memory());
      assistant = AiAssistantStore(AppStore(database));
      var seed = 0;
      repository = AiMemoryRepository(
        store: assistant,
        now: () => DateTime.utc(2026, 8, 1),
        nextId: (prefix) => '$prefix-${++seed}',
      );
      importer = AiMemoryImporter(
        store: assistant,
        now: () => DateTime.utc(2026, 8, 1),
        nextId: (prefix) => '$prefix-${++seed}',
      );
      await assistant.writeCustomPersonas(const [
        AiPersona(
          id: _owner,
          name: '学习助手',
          tagline: '',
          greeting: '',
          systemPrompt: '# SOUL',
        ),
      ]);
    });

    tearDown(() => database.close());

    test('预览统计新增、冲突与已遗忘保护', () async {
      final existing = await repository.save(
        personaId: _owner,
        draft: const AiMemoryDraft(
          content: '我喜欢在图书馆自习',
          category: AiMemoryCategory.life,
        ),
      );
      final forgotten = await repository.save(
        personaId: _owner,
        draft: const AiMemoryDraft(
          content: '我住在四号宿舍楼',
          category: AiMemoryCategory.life,
        ),
      );
      await repository.forget(forgotten.item!.id);
      final current = await repository.read();
      final preview = importer.preview(
        current: current,
        data: _payload(
          memories: [
            existing.item!,
            forgotten.item!,
            _memory('m2', '我每周三有实验课'),
            _memory('m3', '这条被本地遗忘', status: AiMemoryStatus.deleted),
          ],
        ),
      );
      expect(preview.memories, 1);
      expect(preview.forgottenSkipped, 1);
      expect(preview.deletedMarkers, 1);
      expect(
        preview.conflicts.any(
          (conflict) => conflict.kind == AiMemoryImportConflictKind.forgotten,
        ),
        isTrue,
      );
    });

    test('合入不产生重复条目，重复导入结果稳定', () async {
      final data = _payload(
        memories: [_memory('m1', '我喜欢在图书馆自习'), _memory('m2', '我每周三有实验课')],
      );
      final first = await importer.apply(data: data);
      expect(first.importedMemories, 2);
      final second = await importer.apply(data: data);
      expect(second.importedMemories, 0);
      expect(second.skipped, 2);
      final current = await repository.read();
      expect(current.memories, hasLength(2));
      expect(current.operations.first.kind, AiMemoryOperationKind.import);
      expect(current.operations.first.actor, AiMemoryOperationActor.import);
    });

    test('默认不复活已遗忘条目，明确选择后恢复', () async {
      final created = await repository.save(
        personaId: _owner,
        draft: const AiMemoryDraft(
          content: '我住在四号宿舍楼',
          category: AiMemoryCategory.life,
        ),
      );
      await repository.forget(created.item!.id);
      final data = _payload(memories: [created.item!]);
      final skipped = await importer.apply(data: data);
      expect(skipped.importedMemories, 0);
      expect(skipped.restoredForgotten, 0);
      final stillForgotten = await repository.read();
      expect(stillForgotten.byId(created.item!.id)!.isForgotten, isTrue);

      final restored = await importer.apply(data: data, restoreForgotten: true);
      expect(restored.restoredForgotten, 1);
      final current = await repository.read();
      expect(current.byId(created.item!.id)!.isForgotten, isFalse);
      expect(current.byId(created.item!.id)!.content, '我住在四号宿舍楼');
    });

    test('本地更新版本优先，冲突计数且不覆盖', () async {
      final created = await repository.save(
        personaId: _owner,
        draft: const AiMemoryDraft(
          content: '我周三有实验课',
          category: AiMemoryCategory.study,
        ),
      );
      final importedOlder = created.item!.copyWith(
        content: '我周一有实验课',
        contentFingerprint: memoryContentFingerprint('我周一有实验课'),
        updatedAt: created.item!.effectiveUpdatedAt - 1000,
      );
      final preview = importer.preview(
        current: await repository.read(),
        data: _payload(memories: [importedOlder]),
      );
      expect(
        preview.conflicts.single.kind,
        AiMemoryImportConflictKind.newerLocal,
      );
      final result = await importer.apply(
        data: _payload(memories: [importedOlder]),
      );
      expect(result.conflicts, 1);
      final current = await repository.read();
      expect(current.byId(created.item!.id)!.content, '我周三有实验课');
    });

    test('写盘失败时现有数据完全不变', () async {
      await repository.save(
        personaId: _owner,
        draft: const AiMemoryDraft(
          content: '保留这条记忆',
          category: AiMemoryCategory.life,
        ),
      );
      await expectLater(
        assistant.mutateMemoryAndPersonas<void>((personas, mutable) {
          mutable.memories.clear();
          throw StateError('模拟导入失败');
        }),
        throwsStateError,
      );
      final current = await repository.read();
      expect(current.memories.single.content, '保留这条记忆');
    });
  });
}
