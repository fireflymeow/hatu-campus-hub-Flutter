import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hatucampushub/data/ai/ai_assistant_models.dart';
import 'package:hatucampushub/data/ai/ai_conversation_models.dart';
import 'package:hatucampushub/data/ai/ai_harness_campus_data.dart';
import 'package:hatucampushub/data/app/app_controller.dart';
import 'package:hatucampushub/data/app/app_providers.dart';
import 'package:hatucampushub/data/app/app_store.dart';
import 'package:hatucampushub/data/classroom/classroom_repository.dart';
import 'package:hatucampushub/data/core/feature_response.dart';
import 'package:hatucampushub/data/core/school_api.dart';
import 'package:hatucampushub/data/core/school_cache_database.dart';
import 'package:hatucampushub/data/core/school_errors.dart';
import 'package:hatucampushub/data/core/school_session.dart';
import 'package:hatucampushub/data/plugins/plugin_manager.dart';
import 'package:hatucampushub/data/security/credential_vault.dart';
import 'package:hatucampushub/data/security/session_vault.dart';

import '../../helpers/official_plugin_suites.dart';
import '../homework/homework_fakes.dart';

class _BorrowSchool extends SchoolApi {
  bool offline = false;
  String status = '待审核';

  @override
  Future<FeatureResponse> readFeature(
    String path,
    SchoolSession session, {
    Map<String, String> params = const {},
    CancelToken? cancelToken,
  }) async {
    expect(path, ClassroomRepository.borrowRecordsPath);
    if (offline) throw const SchoolNetworkException();
    return FeatureResponse({
      'code': '1',
      'data': [
        {
          'courseName': '课程讨论',
          'state': status,
          'jsmc': '教学楼 401',
          'phone': 'contact-fixture',
          'remarks': 'private-note-fixture',
        },
      ],
    });
  }
}

void main() {
  test('校园工具遵守已启用节点及借用查询隐私和时间边界', () async {
    var now = DateTime.utc(2026, 11, 20, 9);
    DateTime clock() => now;
    final database = SchoolCacheDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final store = AppStore(database, now: clock);
    await seedOfficialSuites(store, homework: false);
    final secrets = MemorySecrets();
    final sessions = SessionVault(storage: secrets, probe: Hardware());
    await store.setActiveAccount('account-fixture');
    await store.recordAttempt('account-fixture', now.millisecondsSinceEpoch);
    await sessions.save('account-fixture', 'session-fixture');
    final api = _BorrowSchool();
    final app = AppController(
      store: store,
      sessions: sessions,
      credentials: CredentialVault(storage: secrets, probe: Hardware()),
      api: api,
      now: clock,
    );
    addTearDown(app.dispose);
    await app.initialize();
    final container = ProviderContainer(
      overrides: [
        appStoreProvider.overrideWith((_) async => store),
        appControllerProvider.overrideWith((_) async => app),
      ],
    );
    addTearDown(container.dispose);
    await container.read(installedPluginsProvider.future);
    final ref = container.read(Provider((ref) => ref));
    const plugin = AiHarnessCampusData();
    expect(plugin.buildToolSpecs(ref).map((tool) => tool.name), [
      'list_borrow_records',
      'list_library_databases',
    ]);

    const borrowing = AiToolCall(
      id: 'borrow',
      name: 'list_borrow_records',
      argumentsJson: '{}',
    );
    final initial = (await plugin.tryExecute(ref, borrowing, now: clock))!;
    expect(initial.result.outputJson, isNot(contains('课程讨论')));
    expect(
      (initial.cards.single as AiHarnessCard).rows.single,
      contains('待审核'),
    );

    now = now.add(const Duration(hours: 1));
    api.status = '已通过';
    final latest = (await const AiHarnessCampusData(shareAnalysis: true)
        .tryExecute(ref, borrowing, now: clock))!;
    final latestCard = latest.cards.single as AiHarnessCard;
    expect(latestCard.fetchedAt, now);
    expect(latestCard.stale, isFalse);
    expect(latestCard.rows.single, contains('已通过'));
    expect(latest.result.outputJson, contains('已通过'));
    expect(latest.result.outputJson, isNot(contains('contact-fixture')));
    expect(latest.result.outputJson, isNot(contains('private-note-fixture')));
    expect(latest.result.outputJson, isNot(contains('account-fixture')));

    final actualFetchedAt = now;
    now = now.add(const Duration(hours: 1));
    api.offline = true;
    final cached = (await plugin.tryExecute(ref, borrowing, now: clock))!;
    final cachedCard = cached.cards.single as AiHarnessCard;
    expect(cachedCard.stale, isTrue);
    expect(
      cachedCard.fetchedAt?.millisecondsSinceEpoch,
      actualFetchedAt.millisecondsSinceEpoch,
    );

    const library = AiToolCall(
      id: 'library',
      name: 'list_library_databases',
      argumentsJson: '{"keyword":"中国知网"}',
    );
    final resources = (await plugin.tryExecute(ref, library, now: clock))!;
    expect(jsonDecode(resources.result.outputJson), {
      'status': 'ok',
      'count': 1,
    });
    expect(
      (resources.cards.single as AiHarnessCard).rows.single,
      contains('中国知网'),
    );
    await container
        .read(installedPluginsProvider.notifier)
        .setFeatureNodeEnabled(
          loadOfficialHatuCampusSuite().id,
          'hatu.lib.databases',
          false,
        );
    expect(plugin.buildToolSpecs(ref).map((tool) => tool.name), [
      'list_borrow_records',
    ]);
    expect(await plugin.tryExecute(ref, library, now: clock), isNull);
  });
}
