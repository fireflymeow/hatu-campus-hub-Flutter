import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hatucampushub/data/ai/ai_assistant_models.dart';
import 'package:hatucampushub/data/ai/ai_assistant_store.dart';
import 'package:hatucampushub/data/ai/ai_memory_curator.dart';
import 'package:hatucampushub/data/ai/ai_memory_engine.dart';
import 'package:hatucampushub/data/app/app_store.dart';
import 'package:hatucampushub/data/core/school_cache_database.dart';

const _owner = 'owner';

void main() {
  late SchoolCacheDatabase database;
  late AiAssistantStore assistant;
  late AiMemoryRepository repository;
  late AiMemoryCurator curator;
  late DateTime clock;
  late int idSeed;

  setUp(() async {
    database = SchoolCacheDatabase(NativeDatabase.memory());
    assistant = AiAssistantStore(AppStore(database));
    clock = DateTime.utc(2026, 6, 1);
    idSeed = 0;
    repository = AiMemoryRepository(
      store: assistant,
      now: () => clock,
      nextId: (prefix) => '$prefix-${++idSeed}',
    );
    curator = AiMemoryCurator(repository: repository, clock: () => clock);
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

  Future<AiMemoryItem> insert(
    String content, {
    AiMemoryCategory category = AiMemoryCategory.life,
    int importance = 50,
    bool core = false,
    int recallCount = 0,
    AiMemoryRetention retention = AiMemoryRetention.durable,
    AiMemoryStatus status = AiMemoryStatus.active,
  }) async {
    final item = AiMemoryItem(
      id: 'mem-${++idSeed}',
      content: content,
      category: category,
      createdAt: clock.millisecondsSinceEpoch,
      updatedAt: clock.millisecondsSinceEpoch,
      ownerPersonaId: _owner,
      importance: importance,
      automaticCore: core,
      recallCount: recallCount,
      retentionHint: retention,
      status: status,
      revision: 1,
    ).withFingerprint();
    await assistant.mutateMemoryData((mutable) {
      mutable.upsert(item);
      return true;
    });
    return item;
  }

  test('完全相同条目合并归档，保留操作日志', () async {
    await insert('我喜欢在图书馆自习');
    await insert('我喜欢在图书馆自习。');
    final report = await curator.run(force: true);
    expect(report, isNotNull);
    expect(report!.mergedGroups, 1);
    final data = await repository.read();
    final active = data.memories.where((item) => item.isInjectable);
    expect(active, hasLength(1));
    expect(
      data.memories.where((item) => item.status == AiMemoryStatus.archived),
      hasLength(1),
    );
    expect(
      data.operations.any(
        (entry) => entry.kind == AiMemoryOperationKind.curation,
      ),
      isTrue,
    );
  });

  test('高度重叠条目按最新说法合并，不产生重复事实', () async {
    final older = await insert('每周一晚上七点有班会');
    clock = clock.add(const Duration(days: 1));
    final newer = await insert('每周一晚上七点有班会课');
    final report = await curator.run(force: true);
    expect(report!.mergedGroups, 1);
    final data = await repository.read();
    expect(data.byId(older.id)!.status, AiMemoryStatus.archived);
    expect(data.byId(newer.id)!.status, AiMemoryStatus.archived);
    final merged = data.memories.where(
      (item) =>
          item.isInjectable &&
          item.content.contains('班会') &&
          item.id != older.id,
    );
    expect(merged, hasLength(1));
    expect(merged.single.content, '每周一晚上七点有班会课');
  });

  test('高频普通记忆提升重要性，长期未用核心记忆降级但不删除', () async {
    final frequent = await insert('我喜欢用列表整理笔记', recallCount: 6);
    final stale = await insert(
      '我习惯周末去图书馆',
      core: true,
      category: AiMemoryCategory.life,
    );
    clock = clock.add(const Duration(days: 200));
    final report = await curator.run(force: true);
    expect(report!.importanceRaised, 1);
    expect(report.importanceLowered, 1);
    final data = await repository.read();
    expect(data.byId(frequent.id)!.importance, 60);
    expect(data.byId(stale.id)!.isCore, isFalse);
    expect(data.byId(stale.id)!.content, isNotEmpty);
  });

  test('长期未更新的任务记忆归档，内容仍可检索', () async {
    final task = await insert(
      '准备数据结构实验报告',
      category: AiMemoryCategory.task,
      retention: AiMemoryRetention.untilCompleted,
    );
    clock = clock.add(const Duration(days: 40));
    final report = await curator.run(force: true);
    expect(report!.archived, 1);
    final data = await repository.read();
    expect(data.byId(task.id)!.status, AiMemoryStatus.archived);
    expect(data.byId(task.id)!.content, isNotEmpty);
  });

  test('限频：未到间隔跳过，强制整理可运行', () async {
    await insert('我喜欢晨跑');
    expect(await curator.run(), isNotNull);
    clock = clock.add(const Duration(hours: 1));
    expect(await curator.run(), isNull);
    expect(await curator.run(force: true), isNotNull);
  });

  test('不删除有效事实，遗忘与自动清理严格区分', () async {
    final forgotten = await insert('我住在四号宿舍楼');
    await repository.forget(forgotten.id);
    await insert('我喜欢喝无糖咖啡');
    await curator.run(force: true);
    final data = await repository.read();
    expect(
      data.memories.where((item) => item.status == AiMemoryStatus.deleted),
      hasLength(1),
    );
    expect(data.memories.where((item) => item.isInjectable), hasLength(1));
  });

  test('取消整理时不写入任何变更', () async {
    await insert('我喜欢在图书馆自习');
    await insert('我喜欢在图书馆自习。');
    final report = await curator.run(force: true, cancelled: () => true);
    expect(report, isNotNull);
    expect(report!.skippedReason, 'cancelled');
    expect(report.mergedGroups, 0);
    final data = await repository.read();
    expect(data.memories, hasLength(2));
    expect(
      data.memories.every((item) => item.status == AiMemoryStatus.active),
      isTrue,
    );
    expect(data.lastCurationAt, isNull);
  });

  test('源条目已归档或被遗忘时跳过合并', () async {
    final a = await insert('我每周三下午有实验课');
    final b = await insert('我每周三下午有实验课实验', status: AiMemoryStatus.archived);
    final report = await curator.run(force: true);
    expect(report, isNotNull);
    final data = await repository.read();
    expect(data.byId(a.id)!.status, AiMemoryStatus.active);
    expect(data.byId(b.id)!.status, AiMemoryStatus.archived);
  });
}
