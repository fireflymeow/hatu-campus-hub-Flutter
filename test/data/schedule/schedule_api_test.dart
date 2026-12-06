import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hatucampushub/data/ai/ai_config_store.dart';
import 'package:hatucampushub/data/ai/ai_models.dart';
import 'package:hatucampushub/data/app/app_store.dart';
import 'package:hatucampushub/data/core/school_cache_database.dart';
import 'package:hatucampushub/data/schedule/schedule_import_api.dart';
import 'package:hatucampushub/data/schedule/schedule_models.dart';

import '../homework/homework_fakes.dart';

void main() {
  late SchoolCacheDatabase db;
  late AppStore store;
  late AiConfigStore aiStore;
  late MemorySecrets secrets;

  Future<void> seedActiveAi({
    String baseUrl = 'https://example.invalid/v1',
    String modelId = 'fixture',
    String apiKey = 'fixture-key',
  }) async {
    await aiStore.writeState(
      AiSettingsState(
        providers: [
          AiProviderConfig(
            id: 'test-provider',
            name: 'Test',
            baseUrl: baseUrl,
            protocol: AiProtocol.chatCompletions,
            models: [
              AiModelConfig(
                id: modelId,
                displayName: modelId,
                providerId: 'test-provider',
              ),
            ],
          ),
        ],
        activeProviderId: 'test-provider',
        activeModelId: modelId,
      ),
    );
    await aiStore.saveApiKey('test-provider', apiKey);
  }

  setUp(() {
    db = SchoolCacheDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    store = AppStore(db);
    secrets = MemorySecrets();
    aiStore = AiConfigStore(store, storage: secrets);
  });

  test('独立模式和共用模式分别请求对应服务商和模型', () async {
    await seedActiveAi();
    final current = await aiStore.readState();
    final configured = current.copyWith(
      providers: [
        ...current.providers,
        const AiProviderConfig(
          id: 'schedule-provider',
          name: 'Schedule',
          baseUrl: 'https://schedule.example.invalid/v1',
          protocol: AiProtocol.chatCompletions,
          models: [
            AiModelConfig(
              id: 'schedule-model',
              displayName: 'Schedule model',
              providerId: 'schedule-provider',
            ),
          ],
        ),
      ],
      shareScheduleModel: false,
      scheduleSelection: ('schedule-provider', 'schedule-model'),
    );
    await aiStore.saveApiKey('schedule-provider', 'schedule-key');
    await aiStore.writeState(configured);
    final adapter = FixtureAdapter(
      (_) => body(
        jsonEncode({
          'choices': [
            {
              'message': {'content': '[{"title":"Review","date":null}]'},
            },
          ],
        }),
      ),
    );
    final api = ScheduleImportApi(aiStore, adapter: adapter);
    addTearDown(api.close);
    await api.call('Review', CancelToken());
    await aiStore.writeState(configured.copyWith(shareScheduleModel: true));
    await api.call('Review', CancelToken());

    final [independent, shared] = adapter.requests;
    expect(independent.uri.host, 'schedule.example.invalid');
    expect(independent.headers['Authorization'], 'Bearer schedule-key');
    expect(independent.data['model'], 'schedule-model');
    expect(shared.uri.host, 'example.invalid');
    expect(shared.headers['Authorization'], 'Bearer fixture-key');
    expect(shared.data['model'], 'fixture');
  });

  test('未配置 AI 接口或缺少密钥时抛出 missingKey', () async {
    final api = ScheduleImportApi(
      aiStore,
      adapter: FixtureAdapter((_) => body('{}')),
    );
    addTearDown(api.close);

    await expectLater(
      api.call('明天交作业', CancelToken()),
      throwsA(
        isA<ImportFailure>().having(
          (e) => e.issue,
          'issue',
          ImportIssue.missingKey,
        ),
      ),
    );
  });

  test('合成 HTTP 协议、上海日期、课程列表注入与未排期响应', () async {
    await seedActiveAi();
    const raw =
        '[{"title":"交作业","date":"2026-09-29","courseName":"高等数学"},{"title":"整理笔记","date":null}]';
    final adapter = FixtureAdapter(
      (_) => body(
        jsonEncode({
          'choices': [
            {
              'message': {'content': raw},
            },
          ],
        }),
      ),
    );
    final api = ScheduleImportApi(
      aiStore,
      adapter: adapter,
      now: () => DateTime.utc(2026, 9, 28, 16, 5),
    );
    addTearDown(api.close);
    final courses = [
      ' 高等数学 ',
      '高等数学',
      '',
      for (var i = 1; i <= 25; i++) '课程$i',
    ];
    final result = await api.call('明天交作业', CancelToken(), courseNames: courses);
    final r = adapter.requests.single;
    expect(r.method, 'POST');
    expect(r.uri.toString(), 'https://example.invalid/v1/chat/completions');
    expect(r.headers['Authorization'], 'Bearer fixture-key');
    expect(
      r.headers.keys.map((s) => s.toLowerCase()),
      isNot(contains('cookie')),
    );
    expect(r.followRedirects, false);
    expect(r.connectTimeout, const Duration(seconds: 20));
    expect(r.receiveTimeout, const Duration(seconds: 90));
    expect(r.data['temperature'], 0.1);
    expect(r.data['model'], 'fixture');
    final sysPrompt = r.data['messages'][0]['content'] as String;
    expect(sysPrompt, contains('2026-09-29 周二'));
    expect(sysPrompt, contains('00:05'));
    expect(sysPrompt, contains('未明确日期时填 null'));
    expect(sysPrompt, contains('高等数学'));
    expect(sysPrompt, isNot(contains('课程20')));
    expect(r.data['messages'][1], {
      'role': 'user',
      'content': '把这句话整理成日程：明天交作业',
    });
    expect(result.raw, raw);
    expect(result.tasks.first.date, DateTime.utc(2026, 9, 29));
    expect(result.tasks.first.courseName, '高等数学');
    expect(result.tasks.last.when, const ScheduleUnscheduled());
  });

  test('HTTP 400 带状态码并裁剪空白详情', () async {
    await seedActiveAi(apiKey: 'fixture');
    final api = ScheduleImportApi(
      aiStore,
      adapter: FixtureAdapter(
        (_) => body(
          jsonEncode({
            'error': {'message': '  fixture  '},
          }),
          status: 400,
        ),
      ),
    );
    addTearDown(api.close);
    await expectLater(
      api.call('x', CancelToken()),
      throwsA(
        isA<ImportFailure>()
            .having((e) => e.issue, 'issue', ImportIssue.http)
            .having((e) => e.detail, 'detail', 'fixture')
            .having((e) => e.statusCode, 'status', 400),
      ),
    );
  });

  test('空白详情与取消都不伪装成导入失败', () async {
    await seedActiveAi(apiKey: 'fixture');
    final blank = ScheduleImportApi(
      aiStore,
      adapter: FixtureAdapter(
        (_) => body(
          jsonEncode({
            'error': {'message': '   '},
          }),
          status: 400,
        ),
      ),
    );
    addTearDown(blank.close);
    await expectLater(
      blank.call('x', CancelToken()),
      throwsA(
        isA<ImportFailure>()
            .having((e) => e.issue, 'issue', ImportIssue.http)
            .having((e) => e.detail, 'detail', isNull),
      ),
    );
    final cancelled = ScheduleImportApi(
      aiStore,
      adapter: FixtureAdapter(
        (r) => throw DioException(
          requestOptions: r,
          type: DioExceptionType.cancel,
        ),
      ),
    );
    addTearDown(cancelled.close);
    await expectLater(
      cancelled.call('x', CancelToken()),
      throwsA(isNot(isA<ImportFailure>())),
    );
  });

  for (final (status, payload, issue) in [
    (401, '', ImportIssue.rejectedKey),
    (403, '', ImportIssue.rejectedKey),
    (429, '', ImportIssue.quota),
    (502, '', ImportIssue.server),
    (400, '{"error":{"message":"fixture"}}', ImportIssue.http),
    (200, '{}', ImportIssue.missingContent),
    (200, '{"choices":[{"message":{"content":"[]"}}]}', ImportIssue.noTasks),
  ]) {
    test('HTTP $status / ${issue.name}', () async {
      await seedActiveAi(apiKey: 'fixture');
      final api = ScheduleImportApi(
        aiStore,
        adapter: FixtureAdapter((_) => body(payload, status: status)),
      );
      addTearDown(api.close);
      await expectLater(
        api.call('x', CancelToken()),
        throwsA(
          isA<ImportFailure>()
              .having((e) => e.issue, 'issue', issue)
              .having(
                (e) => e.detail,
                'detail',
                status == 400 ? 'fixture' : null,
              ),
        ),
      );
    });
  }

  for (final (type, cause, issue) in [
    (
      DioExceptionType.connectionError,
      const SocketException('Failed host lookup'),
      ImportIssue.dns,
    ),
    (DioExceptionType.receiveTimeout, null, ImportIssue.timeout),
    (DioExceptionType.connectionError, null, ImportIssue.network),
  ]) {
    test('传输错误 ${issue.name}', () async {
      await seedActiveAi(apiKey: 'fixture');
      final api = ScheduleImportApi(
        aiStore,
        adapter: FixtureAdapter(
          (r) =>
              throw DioException(requestOptions: r, type: type, error: cause),
        ),
      );
      addTearDown(api.close);
      await expectLater(
        api.call('x', CancelToken()),
        throwsA(isA<ImportFailure>().having((e) => e.issue, 'issue', issue)),
      );
    });
  }
}
