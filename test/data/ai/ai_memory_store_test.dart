import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hatucampushub/data/ai/ai_assistant_models.dart';
import 'package:hatucampushub/data/ai/ai_assistant_store.dart';
import 'package:hatucampushub/data/ai/ai_conversation_models.dart';
import 'package:hatucampushub/data/ai/ai_memory_engine.dart';
import 'package:hatucampushub/data/app/app_store.dart';
import 'package:hatucampushub/data/core/school_cache_database.dart';

const _owner = 'owner';

void main() {
  late SchoolCacheDatabase database;
  late AppStore appStore;
  late AiAssistantStore assistant;
  late AiMemoryRepository repository;
  late DateTime clock;
  late int idSeed;

  setUp(() async {
    database = SchoolCacheDatabase(NativeDatabase.memory());
    appStore = AppStore(database);
    assistant = AiAssistantStore(appStore);
    clock = DateTime.utc(2026, 3, 1, 8);
    idSeed = 0;
    repository = AiMemoryRepository(
      store: assistant,
      now: () => clock,
      nextId: (prefix) => '$prefix-${++idSeed}',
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

  test('五类分类映射与未知序列化值回退', () {
    expect(AiMemoryCategory.fromWire('profile'), AiMemoryCategory.profile);
    expect(AiMemoryCategory.fromWire('study'), AiMemoryCategory.study);
    expect(AiMemoryCategory.fromWire('life'), AiMemoryCategory.life);
    expect(AiMemoryCategory.fromWire('task'), AiMemoryCategory.task);
    expect(
      AiMemoryCategory.fromWire('assistantHabit'),
      AiMemoryCategory.assistantHabit,
    );
    // 旧别名不再映射，统一按未知值回退到画像分类。
    expect(AiMemoryCategory.fromWire('preference'), AiMemoryCategory.profile);
    expect(AiMemoryCategory.fromWire('habit'), AiMemoryCategory.profile);
    expect(AiMemoryCategory.fromWire('unknown'), AiMemoryCategory.profile);
    expect(AiMemoryCategory.fromWire('学习'), AiMemoryCategory.study);
    expect(AiMemoryCategory.profile.defaultScope, AiMemoryScope.sharedProfile);
    expect(AiMemoryCategory.task.defaultScope, AiMemoryScope.personaPrivate);
  });

  test('保存写入 revision、来源与操作日志，重复内容不产生重复条目', () async {
    final first = await repository.save(
      personaId: _owner,
      draft: const AiMemoryDraft(
        content: '我喜欢在图书馆三楼自习',
        category: AiMemoryCategory.life,
        sourceSessionId: 'session-1',
        sourceMessageId: 'message-1',
      ),
    );
    expect(first.ok, isTrue);
    expect(first.item!.revision, 1);
    expect(first.item!.sourceSessionId, 'session-1');
    expect(first.item!.contentFingerprint, isNotEmpty);

    clock = clock.add(const Duration(minutes: 5));
    final second = await repository.save(
      personaId: _owner,
      draft: const AiMemoryDraft(
        content: '我喜欢在图书馆三楼自习。',
        category: AiMemoryCategory.life,
      ),
    );
    expect(second.ok, isTrue);
    expect(second.item!.id, first.item!.id);
    expect(second.item!.revision, 2);

    final data = await repository.read();
    expect(data.memories, hasLength(1));
    expect(data.revisions, hasLength(2));
    expect(data.revisions.first.revision, 2);
    expect(data.operations.first.kind, AiMemoryOperationKind.update);
    expect(data.operations, hasLength(2));
  });

  test('revision 乐观锁拒绝过期写入且不落盘', () async {
    final created = await repository.save(
      personaId: _owner,
      draft: const AiMemoryDraft(
        content: '周三有实验课',
        category: AiMemoryCategory.study,
      ),
    );
    final item = created.item!;
    final stale = await repository.save(
      personaId: _owner,
      draft: AiMemoryDraft(
        memoryId: item.id,
        content: '周四有实验课',
        category: AiMemoryCategory.study,
        expectedRevision: item.revision - 1,
      ),
    );
    expect(stale.ok, isFalse);
    expect(stale.failure, AiMemoryWriteFailure.revisionConflict);
    final data = await repository.read();
    expect(data.byId(item.id)!.content, '周三有实验课');
    expect(data.revisions, hasLength(1));
  });

  test('遗忘只清除长期记忆正文，历史与日志不保留原文', () async {
    final created = await repository.save(
      personaId: _owner,
      draft: const AiMemoryDraft(
        content: '我住在四号宿舍楼',
        category: AiMemoryCategory.life,
        sourceSessionId: 'session-forget',
      ),
    );
    final id = created.item!.id;
    clock = clock.add(const Duration(minutes: 1));
    expect(await repository.forget(id), isTrue);

    final data = await repository.read();
    final forgotten = data.byId(id)!;
    expect(forgotten.status, AiMemoryStatus.deleted);
    expect(forgotten.content, isEmpty);
    expect(forgotten.contentFingerprint, isNotEmpty);
    expect(
      data.operations.where(
        (entry) => entry.kind == AiMemoryOperationKind.forget,
      ),
      hasLength(1),
    );
    for (final revision in data.revisions) {
      expect(revision.beforeContent, isNot(contains('四号宿舍楼')));
      expect(revision.afterContent, isNot(contains('四号宿舍楼')));
    }
    for (final operation in data.operations) {
      expect(operation.contentPreview, isNot(contains('四号宿舍楼')));
    }
    final raw = await appStore.readDevicePreference('ai-assistant-identity');
    expect(raw, isNot(contains('四号宿舍楼')));
  });

  test('合并归档旧条目并保留前后关系', () async {
    final a = await repository.save(
      personaId: _owner,
      draft: const AiMemoryDraft(
        content: '每周一晚上有班会',
        category: AiMemoryCategory.task,
      ),
    );
    final b = await repository.save(
      personaId: _owner,
      draft: const AiMemoryDraft(
        content: '班会一般在周一 19 点',
        category: AiMemoryCategory.task,
      ),
    );
    final merged = await repository.merge(
      personaId: _owner,
      memoryIds: [a.item!.id, b.item!.id],
      content: '每周一 19 点有班会',
      category: AiMemoryCategory.task,
    );
    expect(merged.ok, isTrue);
    final data = await repository.read();
    expect(data.byId(a.item!.id)!.status, AiMemoryStatus.archived);
    expect(data.byId(b.item!.id)!.status, AiMemoryStatus.archived);
    final operation = data.operations.firstWhere(
      (entry) => entry.kind == AiMemoryOperationKind.merge,
    );
    expect(operation.memoryIds, containsAll([a.item!.id, b.item!.id]));
    expect(operation.memoryIds, contains(merged.item!.id));
  });

  test('常驻预算超限整批失败且不写入任何条目', () async {
    final small = AiMemoryRepository(
      store: assistant,
      now: () => clock,
      nextId: (prefix) => '$prefix-${++idSeed}',
      budget: const AiMemoryBudget(
        profile: 20,
        study: 20,
        life: 20,
        task: 20,
        assistantHabit: 20,
        total: 80,
      ),
    );
    final result = await small.applyBatch(
      personaId: _owner,
      drafts: const [
        AiMemoryDraft(
          content: '画像一',
          category: AiMemoryCategory.profile,
          core: true,
        ),
        AiMemoryDraft(
          content: '这是一条明显超过预算上限的画像记忆内容',
          category: AiMemoryCategory.profile,
          core: true,
        ),
      ],
    );
    expect(result.ok, isFalse);
    expect(result.failures, [AiMemoryWriteFailure.budgetExceeded]);
    expect(result.budget.ok, isFalse);
    expect(await repository.read(), isA<AiMemoryData>());
    expect((await repository.read()).memories, isEmpty);
  });

  test('禁用后的核心记忆立即退出常驻与预算统计', () async {
    final created = await repository.save(
      personaId: _owner,
      draft: const AiMemoryDraft(
        content: '我是软件工程专业的学生',
        category: AiMemoryCategory.profile,
        core: true,
      ),
    );
    expect(created.item!.isCore, isTrue);
    await repository.configure(created.item!.id, enabled: false);
    final disabled = (await repository.read()).byId(created.item!.id)!;
    expect(disabled.enabled, isFalse);
    expect(disabled.isCore, isFalse);
    final usage = AiMemoryBudget.standard.usage([
      for (final item in (await repository.read()).memories)
        if (item.isCore) (item.category, item.content),
    ]);
    expect(usage.total, 0);
  });

  test('共享画像跨人格可见，人格私有记忆不越界', () async {
    await repository.save(
      personaId: _owner,
      draft: const AiMemoryDraft(
        content: '我是软件工程专业的学生',
        category: AiMemoryCategory.profile,
      ),
    );
    await repository.save(
      personaId: _owner,
      draft: const AiMemoryDraft(
        content: '我的实验课在周三',
        category: AiMemoryCategory.study,
      ),
    );
    final data = await repository.read();
    expect(data.injectableFor('another-persona').map((item) => item.content), [
      '我是软件工程专业的学生',
    ]);
    expect(data.injectableFor(_owner), hasLength(2));
  });

  test('串行写回调抛错时放弃整次写入', () async {
    await repository.save(
      personaId: _owner,
      draft: const AiMemoryDraft(
        content: '保留这条记忆',
        category: AiMemoryCategory.life,
      ),
    );
    await expectLater(
      assistant.mutateMemoryData((mutable) {
        mutable.memories.clear();
        throw StateError('模拟写盘失败');
      }),
      throwsStateError,
    );
    final data = await repository.read();
    expect(data.memories.single.content, '保留这条记忆');
  });

  test('本机快照恢复默认不复活已遗忘条目', () async {
    final created = await repository.save(
      personaId: _owner,
      draft: const AiMemoryDraft(
        content: '我习惯早上七点跑步',
        category: AiMemoryCategory.life,
      ),
    );
    final backup = await assistant.createBackup(clock);
    await repository.forget(created.item!.id);
    clock = clock.add(const Duration(days: 1));
    await assistant.restoreBackup(backup.id);
    final data = await repository.read();
    expect(data.byId(created.item!.id)!.status, AiMemoryStatus.deleted);
    expect(data.memories.where((item) => item.content.isNotEmpty), isEmpty);
  });

  test('遗忘长期记忆不删除原始聊天', () async {
    final session = AiChatSession(
      id: 'chat-with-memory',
      title: '实验课',
      personaId: _owner,
      createdAt: 1,
      updatedAt: 1,
      messages: [
        AiChatTurnMessage(
          id: 'm1',
          role: AiConversationRole.user,
          text: '我周三下午有实验课',
          createdAt: 1,
        ),
      ],
    );
    await assistant.saveSession(session);
    final created = await repository.save(
      personaId: _owner,
      draft: const AiMemoryDraft(
        content: '我周三下午有实验课',
        category: AiMemoryCategory.study,
        sourceSessionId: 'chat-with-memory',
      ),
    );
    await repository.forget(created.item!.id);
    final restored = await assistant.readSession(session.id);
    expect(restored, isNotNull);
    expect(restored!.messages.single.text, '我周三下午有实验课');
    expect(
      (await repository.read()).byId(created.item!.id)!.isForgotten,
      isTrue,
    );
  });

  test('任务归档保留摘要记忆并可继续召回', () async {
    final task = await repository.save(
      personaId: _owner,
      draft: const AiMemoryDraft(
        content: '完成数据结构实验报告并提交',
        category: AiMemoryCategory.task,
        sourceSessionId: 'task-session',
      ),
    );
    final archived = await repository.setArchived(
      task.item!.id,
      archived: true,
      reason: '任务完成后归档并保留摘要',
      summaryDraft: const AiMemoryDraft(
        content: '数据结构实验报告已完成',
        category: AiMemoryCategory.task,
        fromDialogue: false,
        summaryOfSessionId: 'task-session',
        actor: AiMemoryOperationActor.user,
        reason: '任务归档摘要',
      ),
    );
    expect(archived, isTrue);
    final data = await repository.read();
    expect(data.byId(task.item!.id)!.status, AiMemoryStatus.archived);
    final summary = data.memories
        .where((item) => item.isInjectable && item.content == '数据结构实验报告已完成')
        .single;
    expect(summary.summaryOfSessionId, 'task-session');
    expect(
      data.operations.any(
        (operation) => operation.kind == AiMemoryOperationKind.archive,
      ),
      isTrue,
    );
  });

  test('持久化 JSON 只包含五类分类名与安全字段', () async {
    await repository.save(
      personaId: _owner,
      draft: const AiMemoryDraft(
        content: '我更喜欢上午学习',
        category: AiMemoryCategory.profile,
        core: true,
      ),
    );
    final raw = await appStore.readDevicePreference('ai-assistant-identity');
    final json = jsonDecode(raw!) as Map<String, dynamic>;
    final memories = json['memories'] as List;
    expect((memories.single as Map)['category'], 'profile');
    expect((memories.single as Map)['status'], 'active');
    expect((memories.single as Map)['contentFingerprint'], isNotEmpty);
    expect(json['memoryRevisions'], isA<List>());
    expect(json['memoryOperations'], isA<List>());
  });
}
