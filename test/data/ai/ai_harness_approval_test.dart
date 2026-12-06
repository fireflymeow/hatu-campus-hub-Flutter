import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hatucampushub/data/ai/ai_client.dart';
import 'package:hatucampushub/data/ai/ai_harness_approval.dart';
import 'package:hatucampushub/data/ai/ai_models.dart';
import 'package:hatucampushub/data/app/app_providers.dart';
import 'package:hatucampushub/data/app/app_store.dart';
import 'package:hatucampushub/data/core/school_cache_database.dart';

import '../homework/homework_fakes.dart';

const _testProvider = AiProviderConfig(
  id: 'p',
  name: 'Test',
  baseUrl: 'https://test.invalid/v1',
  protocol: AiProtocol.chatCompletions,
);

const _testModel = AiModelConfig(
  id: 'm',
  displayName: 'Test Model',
  providerId: 'p',
);

void main() {
  group('AiHarnessPermissionNotifier', () {
    test('默认返回 YOLO 模式，三档持久化均可读写恢复', () async {
      final db = SchoolCacheDatabase(NativeDatabase.memory());
      final store = AppStore(db);
      addTearDown(db.close);

      ProviderContainer makeContainer() => ProviderContainer(
        overrides: [appStoreProvider.overrideWith((_) async => store)],
      );

      final first = makeContainer();
      expect(
        await first.read(aiHarnessPermissionProvider.future),
        AiHarnessPermission.autoReview,
      );
      await first
          .read(aiHarnessPermissionProvider.notifier)
          .setPermission(AiHarnessPermission.requireApproval);
      expect(
        first.read(aiHarnessPermissionProvider).value,
        AiHarnessPermission.requireApproval,
      );
      first.dispose();

      final second = makeContainer();
      expect(
        await second.read(aiHarnessPermissionProvider.future),
        AiHarnessPermission.requireApproval,
      );
      await second
          .read(aiHarnessPermissionProvider.notifier)
          .setPermission(AiHarnessPermission.fullAccess);
      second.dispose();

      final third = makeContainer();
      expect(
        await third.read(aiHarnessPermissionProvider.future),
        AiHarnessPermission.fullAccess,
      );
      await third
          .read(aiHarnessPermissionProvider.notifier)
          .setPermission(AiHarnessPermission.autoReview);
      third.dispose();

      final fourth = makeContainer();
      expect(
        await fourth.read(aiHarnessPermissionProvider.future),
        AiHarnessPermission.autoReview,
      );
      fourth.dispose();
    });
  });

  group('reviewAiHarnessCall', () {
    test('requireApproval 不调用审查模型并始终返回 confirm', () async {
      var requests = 0;
      final client = AiClient(
        adapter: FixtureAdapter((_) {
          requests += 1;
          return body(
            jsonEncode({
              'choices': [
                {
                  'message': {'content': '{"decision":"allow"}'},
                },
              ],
            }),
          );
        }),
      );
      addTearDown(client.close);

      for (final requiresUserApproval in [false, true]) {
        final decision = await reviewAiHarnessCall(
          permission: AiHarnessPermission.requireApproval,
          client: client,
          provider: _testProvider,
          model: _testModel,
          apiKey: 'test-key',
          userInstruction: '切换深色模式',
          operation: '修改外观或课表显示设置',
          requiresUserApproval: requiresUserApproval,
        );
        expect(decision, AiHarnessReviewDecision.confirm);
      }
      expect(requests, 0);
    });

    test('fullAccess 不调用审查模型并始终返回 allow', () async {
      var requests = 0;
      final client = AiClient(
        adapter: FixtureAdapter((_) {
          requests += 1;
          return body(
            jsonEncode({
              'choices': [
                {
                  'message': {'content': '{"decision":"confirm"}'},
                },
              ],
            }),
          );
        }),
      );
      addTearDown(client.close);

      for (final requiresUserApproval in [false, true]) {
        final decision = await reviewAiHarnessCall(
          permission: AiHarnessPermission.fullAccess,
          client: client,
          provider: _testProvider,
          model: _testModel,
          apiKey: 'test-key',
          userInstruction: '删除日程',
          operation: '变更 1 项日程，动作：delete',
          requiresUserApproval: requiresUserApproval,
        );
        expect(decision, AiHarnessReviewDecision.allow);
      }
      expect(requests, 0);
    });

    test('autoReview 常规放行、高风险拦截、审查确认与异常兜底', () async {
      var reply = '{"decision":"allow"}';
      var fail = false;
      final client = AiClient(
        adapter: FixtureAdapter((_) {
          if (fail) {
            throw DioException(requestOptions: RequestOptions(path: '/chat'));
          }
          return body(
            jsonEncode({
              'choices': [
                {
                  'message': {'content': reply},
                },
              ],
            }),
          );
        }),
      );
      addTearDown(client.close);

      expect(
        await reviewAiHarnessCall(
          permission: AiHarnessPermission.autoReview,
          client: client,
          provider: _testProvider,
          model: _testModel,
          apiKey: 'test-key',
          userInstruction: '切换深色模式',
          operation: '修改外观或课表显示设置',
          requiresUserApproval: false,
        ),
        AiHarnessReviewDecision.allow,
      );

      expect(
        await reviewAiHarnessCall(
          permission: AiHarnessPermission.autoReview,
          client: client,
          provider: _testProvider,
          model: _testModel,
          apiKey: 'test-key',
          userInstruction: '删除实验课提醒',
          operation: '变更 1 项日程，动作：delete',
          requiresUserApproval: true,
        ),
        AiHarnessReviewDecision.confirm,
      );

      reply = '{"decision":"confirm"}';
      expect(
        await reviewAiHarnessCall(
          permission: AiHarnessPermission.autoReview,
          client: client,
          provider: _testProvider,
          model: _testModel,
          apiKey: 'test-key',
          userInstruction: '切换深色模式',
          operation: '修改外观或课表显示设置',
          requiresUserApproval: false,
        ),
        AiHarnessReviewDecision.confirm,
      );

      fail = true;
      expect(
        await reviewAiHarnessCall(
          permission: AiHarnessPermission.autoReview,
          client: client,
          provider: _testProvider,
          model: _testModel,
          apiKey: 'test-key',
          userInstruction: '切换深色模式',
          operation: '修改外观或课表显示设置',
          requiresUserApproval: false,
        ),
        AiHarnessReviewDecision.unavailable,
      );
    });

    test('取消令牌已取消时所有档位均抛出取消异常', () async {
      final client = AiClient(adapter: FixtureAdapter((_) => body('{}')));
      addTearDown(client.close);
      final token = CancelToken()..cancel('user cancelled');

      for (final permission in AiHarnessPermission.values) {
        await expectLater(
          reviewAiHarnessCall(
            permission: permission,
            client: client,
            provider: _testProvider,
            model: _testModel,
            apiKey: 'test-key',
            userInstruction: '切换深色模式',
            operation: '修改外观或课表显示设置',
            requiresUserApproval: false,
            cancelToken: token,
          ),
          throwsA(isA<DioException>()),
        );
      }
    });
  });
}
