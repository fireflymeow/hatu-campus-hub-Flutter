import 'dart:async';

import 'package:dio/dio.dart';
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hatucampushub/data/ai/ai_harness_school_data.dart';
import 'package:hatucampushub/data/app/app_controller.dart';
import 'package:hatucampushub/data/app/app_providers.dart';
import 'package:hatucampushub/data/app/app_store.dart';
import 'package:hatucampushub/data/core/feature_response.dart';
import 'package:hatucampushub/data/core/school_api.dart';
import 'package:hatucampushub/data/core/school_cache_database.dart';
import 'package:hatucampushub/data/core/school_errors.dart';
import 'package:hatucampushub/data/core/school_session.dart';
import 'package:hatucampushub/data/core/student_profile.dart';
import 'package:hatucampushub/data/security/credential_vault.dart';
import 'package:hatucampushub/data/security/session_vault.dart';

import '../homework/homework_fakes.dart';

class _School extends SchoolApi {
  bool offline = false;
  String name = '测试同学';
  String score = '91';
  Future<StudentProfile>? pendingProfile;
  final started = Completer<void>();

  @override
  Future<StudentProfile> profile(
    SchoolSession session, {
    CancelToken? cancelToken,
  }) async {
    if (!started.isCompleted) started.complete();
    if (offline) throw const SchoolNetworkException();
    if (pendingProfile case final pending?) return pending;
    return StudentProfile(
      account: session.account,
      name: name,
      department: '测试院系',
      birthday: '2000-01-01',
    );
  }

  @override
  Future<FeatureResponse> readFeature(
    String path,
    SchoolSession session, {
    Map<String, String> params = const {},
    CancelToken? cancelToken,
  }) async {
    expect(path, '/student/termGPA');
    if (offline) throw const SchoolNetworkException();
    return FeatureResponse({
      'code': '1',
      'data': [
        {
          'pjxfjd': '3.8',
          'achievement': [
            {'courseName': '测试课程', 'fraction': score, 'credit': '3'},
          ],
        },
      ],
    });
  }
}

void main() {
  late DateTime now;
  late _School school;
  late AppController app;
  late AiHarnessSchoolData data;

  setUp(() async {
    now = DateTime.utc(2026, 11, 20, 9);
    final database = SchoolCacheDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final store = AppStore(database, now: () => now);
    final secrets = MemorySecrets();
    final sessions = SessionVault(storage: secrets, probe: Hardware());
    await store.setActiveAccount('account-test');
    await store.recordAttempt('account-test', now.millisecondsSinceEpoch);
    await sessions.save('account-test', 'session-test');
    school = _School();
    app = AppController(
      store: store,
      sessions: sessions,
      credentials: CredentialVault(storage: secrets, probe: Hardware()),
      api: school,
      now: () => now,
    );
    addTearDown(app.dispose);
    await app.initialize();
    expect(app.state.authenticated, isTrue);
    final container = ProviderContainer(
      overrides: [appControllerProvider.overrideWith((_) async => app)],
    );
    addTearDown(container.dispose);
    data = container.read(
      Provider((ref) => AiHarnessSchoolData(ref, now: () => now)),
    );
  });

  test('账号和成绩优先请求最新数据，离线回退标记原始获取时间', () async {
    final account = await data.account();
    final grades = await data.grades();
    expect(account.data['name'], '测试同学');
    expect(account.data.keys, isNot(contains('birthday')));
    expect(account.rows, contains('院系：测试院系'));
    expect(grades.rows, contains('测试课程 · 91 · 学分：3'));

    now = now.add(const Duration(hours: 1));
    school.name = '最新姓名';
    school.score = '95';
    final latest = await data.account();
    expect(latest.data['name'], '最新姓名');
    expect(latest.fetchedAt, now);
    expect(latest.fromCache, isFalse);
    expect((await data.grades()).rows, contains('测试课程 · 95 · 学分：3'));

    final cachedAt = now.millisecondsSinceEpoch;
    now = now.add(const Duration(hours: 1));
    school.offline = true;
    for (final snapshot in [await data.account(), await data.grades()]) {
      expect(snapshot.status, AiHarnessSchoolStatus.ok);
      expect(snapshot.fromCache, isTrue);
      expect(snapshot.fetchedAt?.millisecondsSinceEpoch, cachedAt);
    }
  });

  test('查询过程中退出账号会取消结果且不展示旧账号', () async {
    final pending = Completer<StudentProfile>();
    school.pendingProfile = pending.future;
    final request = data.account();
    final rejected = expectLater(
      request,
      throwsA(isA<SchoolRequestCancelled>()),
    );
    await school.started.future;
    await app.logout();
    pending.complete(const StudentProfile(account: 'account-test'));
    await rejected;
    final snapshot = await data.account();
    expect(snapshot.status, AiHarnessSchoolStatus.requiresLogin);
    expect(snapshot.rows, isEmpty);
  });
}
