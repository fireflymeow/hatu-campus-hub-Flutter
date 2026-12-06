import 'package:dio/dio.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hatucampushub/data/ai/ai_assistant_models.dart';
import 'package:hatucampushub/data/ai/ai_assistant_store.dart';
import 'package:hatucampushub/data/ai/ai_client.dart';
import 'package:hatucampushub/data/ai/ai_embedding_gateway.dart';
import 'package:hatucampushub/data/ai/ai_memory_engine.dart';
import 'package:hatucampushub/data/ai/ai_memory_index.dart';
import 'package:hatucampushub/data/ai/ai_memory_recall.dart';
import 'package:hatucampushub/data/ai/ai_models.dart';
import 'package:hatucampushub/data/app/app_store.dart';
import 'package:hatucampushub/data/core/school_cache_database.dart';

const _owner = 'owner';
const _other = 'other';

const _provider = AiProviderConfig(
  id: 'p1',
  name: '测试服务',
  baseUrl: 'https://api.example.com/v1',
);
const _embeddingModel = AiModelConfig(
  id: 'text-embedding-3-small',
  displayName: 'embedding',
  providerId: 'p1',
);

class _FakeGateway implements AiEmbeddingGateway {
  _FakeGateway(this.handler);

  final Future<List<List<double>>> Function(List<String> inputs) handler;
  final List<List<String>> requests = [];

  @override
  Future<List<List<double>>> embedTexts({
    required AiProviderConfig provider,
    required AiModelConfig model,
    required String apiKey,
    required List<String> inputs,
    CancelToken? cancelToken,
  }) {
    requests.add(List.unmodifiable(inputs));
    return handler(inputs);
  }
}

void main() {
  late SchoolCacheDatabase database;
  late AiAssistantStore assistant;
  late AiMemoryRepository repository;
  late DateTime clock;
  late int idSeed;

  setUp(() async {
    database = SchoolCacheDatabase(NativeDatabase.memory());
    final appStore = AppStore(database);
    assistant = AiAssistantStore(appStore);
    clock = DateTime.utc(2026, 4, 1);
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
      AiPersona(
        id: _other,
        name: '生活助手',
        tagline: '',
        greeting: '',
        systemPrompt: '# SOUL',
      ),
    ]);
  });

  tearDown(() => database.close());

  Future<AiMemoryItem> seed(
    String content, {
    AiMemoryCategory category = AiMemoryCategory.life,
    String personaId = _owner,
    List<double>? embedding,
    bool enabled = true,
    AiMemoryStatus status = AiMemoryStatus.active,
    int importance = 50,
  }) async {
    final result = await repository.save(
      personaId: personaId,
      draft: AiMemoryDraft(
        content: content,
        category: category,
        fromDialogue: false,
      ),
    );
    final item = result.item!;
    var next = item.copyWith(
      enabled: enabled,
      status: status,
      importance: importance,
    );
    if (embedding != null) {
      next = next.copyWith(
        embedding: encodeVector(embedding),
        embeddingModel: _embeddingModel.id,
        embeddingUpdatedAt: clock.millisecondsSinceEpoch,
      );
    }
    await assistant.mutateMemoryData((mutable) {
      mutable.upsert(next);
      return true;
    });
    return next;
  }

  AiMemoryRecallService service({
    AiMemorySearchIndex? index,
    AiEmbeddingGateway? gateway,
    bool semantic = false,
  }) => AiMemoryRecallService(
    repository: repository,
    index: index,
    gateway: gateway,
    semanticEnabled: () => semantic,
    readCredentials: () async => semantic
        ? (
            provider: _provider,
            model: _embeddingModel,
            apiKey: 'sk-test-key-value',
          )
        : null,
    now: () => clock,
  );

  test('FTS5 二字切片命中中文短语，并支持同义关键词', () async {
    await seed('我喜欢在图书馆三楼自习', category: AiMemoryCategory.life);
    await seed('周三下午有实验课', category: AiMemoryCategory.study);
    final index = await AiMemoryFtsIndex.openMemory();
    expect(index, isNotNull);
    addTearDown(index!.close);

    final result = await service(index: index)
        .recall(personaId: _owner, query: '图书馆自习');
    expect(result.hits, hasLength(1));
    expect(result.hits.single.item.content, contains('图书馆'));
    expect(result.hits.single.reason, contains('keyword'));

    await index.sync(await repository.read().then((data) => data.memories));
    expect(await index.search('实验课'), isNotEmpty);
  });

  test('索引不可用时降级为有界关键词扫描', () async {
    await seed('每周一晚上有班会', category: AiMemoryCategory.task);
    final result = await service().recall(personaId: _owner, query: '班会');
    expect(result.hits.single.item.content, contains('班会'));
  });

  test('共享画像跨人格召回，人格私有记忆不越界', () async {
    await seed('我是软件工程专业的学生', category: AiMemoryCategory.profile);
    await seed('我的实验课在周三', category: AiMemoryCategory.study);
    final result = await service().recall(personaId: _other, query: '软件工程 实验课');
    expect(result.hits.map((hit) => hit.item.content), ['我是软件工程专业的学生']);
  });

  test('禁用、遗忘与归档条目退出自动召回，过去任务查询才含归档', () async {
    final disabled = await seed('我不喜欢早起上课', enabled: false);
    final forgotten = await seed('我住在四号宿舍楼');
    await repository.forget(forgotten.id);
    await seed(
      '上次期末复习用了三天',
      category: AiMemoryCategory.task,
      status: AiMemoryStatus.archived,
    );
    final normal = await service().recall(
      personaId: _owner,
      query: '早起 宿舍楼 期末复习',
    );
    expect(normal.hits, isEmpty);
    expect(disabled.id, isNotEmpty);
    final past = await service().recall(
      personaId: _owner,
      query: '上次期末复习是怎么安排的',
    );
    expect(past.hits.single.item.content, contains('期末复习'));
  });

  test('纯问候与确认不发起召回也不调用在线服务', () async {
    await seed('我喜欢喝无糖咖啡');
    final gateway = _FakeGateway(
      (inputs) async => [
        for (final _ in inputs) [1, 0],
      ],
    );
    final result = await service(
      gateway: gateway,
      semantic: true,
    ).recall(personaId: _owner, query: '你好！');
    expect(result.hits, isEmpty);
    expect(result.degradation, AiMemoryRecallDegradation.noSemanticSignal);
    expect(gateway.requests, isEmpty);
  });

  test('语义召回使用缓存向量并与关键词混合排序', () async {
    await seed('我更喜欢用番茄钟学习', embedding: [1, 0, 0]);
    await seed('我晚饭一般在二食堂', embedding: [0, 1, 0]);
    final gateway = _FakeGateway(
      (inputs) async => [
        [0.95, 0.05, 0],
      ],
    );
    final result = await service(
      gateway: gateway,
      semantic: true,
    ).recall(personaId: _owner, query: '怎么安排专注时间比较高效');
    expect(result.usedSemantic, isTrue);
    expect(result.hits.first.item.content, contains('番茄钟'));
    expect(gateway.requests.single, ['怎么安排专注时间比较高效']);
  });

  test('embedding 超时或失败降级关键词且不阻断召回', () async {
    await seed('我喜欢在图书馆自习', embedding: [1, 0]);
    final timeoutGateway = _FakeGateway((inputs) async {
      await Future<void>.delayed(const Duration(milliseconds: 50));
      return [
        [1, 0],
      ];
    });
    final timeoutResult = await service(gateway: timeoutGateway, semantic: true)
        .recall(
          personaId: _owner,
          query: '图书馆',
          options: const AiMemoryRecallOptions(
            semanticTimeout: Duration(milliseconds: 5),
          ),
        );
    expect(timeoutResult.usedSemantic, isFalse);
    expect(
      timeoutResult.degradation,
      AiMemoryRecallDegradation.embeddingTimeout,
    );
    expect(timeoutResult.hits, isNotEmpty);

    final failingGateway = _FakeGateway(
      (inputs) async => throw const AiClientException(AiClientErrorKind.quota),
    );
    final failed = await service(
      gateway: failingGateway,
      semantic: true,
    ).recall(personaId: _owner, query: '图书馆');
    expect(failed.usedSemantic, isFalse);
    expect(failed.degradation, AiMemoryRecallDegradation.embeddingRateLimited);
    expect(failed.hits, isNotEmpty);
  });

  test('语义失败后进入冷却，不在每轮重复空转', () async {
    await seed('我喜欢在图书馆自习', embedding: [1, 0]);
    final gateway = _FakeGateway(
      (inputs) async => throw const AiClientException(AiClientErrorKind.quota),
    );
    final recall = service(gateway: gateway, semantic: true);
    final first = await recall.recall(personaId: _owner, query: '图书馆');
    expect(first.degradation, AiMemoryRecallDegradation.embeddingRateLimited);
    expect(gateway.requests, hasLength(1));
    final second = await recall.recall(personaId: _owner, query: '图书馆');
    expect(second.degradation, AiMemoryRecallDegradation.embeddingRateLimited);
    expect(gateway.requests, hasLength(1));
    expect(second.hits, isNotEmpty);
    clock = clock.add(const Duration(minutes: 20));
    await recall.recall(personaId: _owner, query: '图书馆');
    expect(gateway.requests, hasLength(2));
  });

  test('敏感查询不发送在线请求，fixture 证明禁止数据未外发', () async {
    await seed('我习惯晚上学习', embedding: [1, 0]);
    final gateway = _FakeGateway(
      (inputs) async => [
        [1, 0],
      ],
    );
    final result = await service(
      gateway: gateway,
      semantic: true,
    ).recall(personaId: _owner, query: '我的银行卡密码是 123456');
    expect(result.usedSemantic, isFalse);
    expect(result.degradation, AiMemoryRecallDegradation.sensitiveQuery);
    expect(gateway.requests, isEmpty);
    expect(result.hits, isEmpty);
  });

  test('去重、分类多样性与字符预算限制召回条数', () async {
    for (var i = 0; i < 6; i++) {
      await seed('关于选课的经验第 $i 条，选课要提前准备', category: AiMemoryCategory.study);
    }
    await seed('选课系统在晚上开放', category: AiMemoryCategory.life);
    final result = await service().recall(personaId: _owner, query: '选课');
    expect(
      result.hits.where((hit) => hit.item.category == AiMemoryCategory.study),
      hasLength(3),
    );
    expect(result.hits.length, lessThanOrEqualTo(8));
    expect(
      result.hits.fold<int>(0, (sum, hit) => sum + hit.item.content.length + 1),
      lessThanOrEqualTo(1200),
    );
  });

  test('补算缺失向量只发送允许的记忆正文', () async {
    await seed('我通常在晚上十点休息');
    final gateway = _FakeGateway(
      (inputs) async => [
        for (final input in inputs) [input.length.toDouble(), 1],
      ],
    );
    final embedded = await service(
      gateway: gateway,
      semantic: true,
    ).embedPendingMemories();
    expect(embedded, 1);
    expect(gateway.requests.single, ['我通常在晚上十点休息']);
    final data = await repository.read();
    expect(data.memories.single.embedding, isNotNull);
    expect(data.memories.single.embeddingModel, _embeddingModel.id);
  });

  test('召回命中记录次数与时间但失败不影响结果', () async {
    final item = await seed('我喜欢晨跑');
    await service().recall(personaId: _owner, query: '晨跑');
    final data = await repository.read();
    expect(data.byId(item.id)!.recallCount, 1);
    expect(data.byId(item.id)!.lastRecalledAt, isNotNull);
  });
}
