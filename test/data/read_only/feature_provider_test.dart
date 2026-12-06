import 'dart:async';

import 'package:dio/dio.dart';
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hatucampushub/data/app/app_controller.dart';
import 'package:hatucampushub/data/app/app_providers.dart';
import 'package:hatucampushub/data/app/app_store.dart';
import 'package:hatucampushub/data/app/feature_query.dart';
import 'package:hatucampushub/data/core/feature_response.dart';
import 'package:hatucampushub/data/core/school_api.dart';
import 'package:hatucampushub/data/core/school_cache_database.dart';
import 'package:hatucampushub/data/core/school_session.dart';
import 'package:hatucampushub/data/core/student_profile.dart';
import 'package:hatucampushub/data/core/week_date.dart';
import 'package:hatucampushub/data/core/week_timetable.dart';
import 'package:hatucampushub/data/execution/execution_provider.dart';
import 'package:hatucampushub/data/grade/grades_provider.dart';
import 'package:hatucampushub/data/notice/notice_provider.dart';
import 'package:hatucampushub/data/security/credential_vault.dart';
import 'package:hatucampushub/data/security/password_protection.dart';
import 'package:hatucampushub/data/security/secure_secret_store.dart';
import 'package:hatucampushub/data/security/session_vault.dart';

void main() {
  late AppController app;
  late AppStore store;
  late _School school;
  late ProviderContainer container;

  setUp(() async {
    final database = SchoolCacheDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    store = AppStore(database);
    school = _School();
    final secrets = _Secrets();
    app = AppController(
      store: store,
      sessions: SessionVault(storage: secrets),
      credentials: CredentialVault(storage: secrets),
      api: school,
      hasPendingBorrow: store.borrows.pending,
    );
    addTearDown(app.dispose);
    container = ProviderContainer(
      overrides: [
        appControllerProvider.overrideWith((_) => app),
        appStoreProvider.overrideWith((_) => store),
      ],
    );
    addTearDown(container.dispose);
    await app.initialize();
    await app.importFromWeb('first', 'password');
  });

  test('成绩、通知、执行计划按账号与代际重建并取消上一账号在途请求', () async {
    container.listen(gradesControllerProvider, (_, _) {});
    container.listen(noticeControllerProvider, (_, _) {});
    container.listen(executionControllerProvider, (_, _) {});

    final grades = (await container.read(gradesControllerProvider.future))!;
    final notices = (await container.read(noticeControllerProvider.future))!;
    final plan = (await container.read(executionControllerProvider.future))!;
    await Future.wait([grades.pending, notices.pending, plan.pending]);

    expect(grades.result!.courses.single.name, 'first-grade');
    expect(notices.result!.single.title, 'first-notice');
    expect(plan.result!.single.name, 'first-plan');

    final delayed = Completer<FeatureResponse>();
    final started = Completer<CancelToken>();
    school.onNotice = (token) {
      started.complete(token);
      return delayed.future;
    };
    notices.refresh();
    final oldToken = await started.future;

    final switching = app.importFromWeb('second', 'password');
    expect(grades.result, isNull);
    expect(notices.result, isNull);
    expect(plan.result, isNull);
    expect(oldToken.isCancelled, isTrue);

    school.onNotice = null;
    await switching;
    await container.pump();

    final newGrades = (await container.read(gradesControllerProvider.future))!;
    final newNotices = (await container.read(noticeControllerProvider.future))!;
    final newPlan = (await container.read(executionControllerProvider.future))!;
    expect(newGrades, isNot(same(grades)));
    expect(newNotices, isNot(same(notices)));
    expect(newPlan, isNot(same(plan)));

    await Future.wait([newGrades.pending, newNotices.pending, newPlan.pending]);
    expect(newGrades.result!.courses.single.name, 'second-grade');
    expect(newNotices.result!.single.title, 'second-notice');
    expect(newPlan.result!.single.name, 'second-plan');

    delayed.complete(_noticeResponse('late'));
    await Future<void>.delayed(Duration.zero);
    expect(notices.result, isNull);
    expect(newNotices.result!.single.title, 'second-notice');

    // 同账号重新登录也会因代际推进而重建控制器。
    await app.importFromWeb('second', 'password');
    await container.pump();
    final reloggedGrades = (await container.read(
      gradesControllerProvider.future,
    ))!;
    expect(reloggedGrades, isNot(same(newGrades)));
    await reloggedGrades.pending;
    expect(reloggedGrades.result!.courses.single.name, 'second-grade');

    // 退出登录后不向网络请求并报告认证失效。
    school.reads.clear();
    await app.logout();
    await container.pump();
    final signedOut = (await container.read(noticeControllerProvider.future))!;
    await signedOut.pending;
    expect(school.reads, isEmpty);
    expect(signedOut.issue, ReadIssue.authentication);
  });

  test('切号过渡期内三类只读 Provider 返回空且不误发教务请求', () async {
    container.listen(gradesControllerProvider, (_, _) {});
    container.listen(noticeControllerProvider, (_, _) {});
    container.listen(executionControllerProvider, (_, _) {});

    final earlyGrades = (await container.read(
      gradesControllerProvider.future,
    ))!;
    final earlyNotices = (await container.read(
      noticeControllerProvider.future,
    ))!;
    final earlyPlan = (await container.read(
      executionControllerProvider.future,
    ))!;
    await Future.wait([
      earlyGrades.pending,
      earlyNotices.pending,
      earlyPlan.pending,
    ]);
    school.reads.clear();

    final gate = school.loginGate = Completer<void>();
    final switching = app.importFromWeb('second', 'password');
    await container.pump();
    await container.pump();

    expect(await container.read(gradesControllerProvider.future), isNull);
    expect(await container.read(noticeControllerProvider.future), isNull);
    expect(await container.read(executionControllerProvider.future), isNull);
    expect(school.reads, isEmpty);

    gate.complete();
    await switching;
    await container.pump();

    final nextGrades = (await container.read(gradesControllerProvider.future))!;
    final nextNotices = (await container.read(
      noticeControllerProvider.future,
    ))!;
    final nextPlan = (await container.read(
      executionControllerProvider.future,
    ))!;
    await Future.wait([
      nextGrades.pending,
      nextNotices.pending,
      nextPlan.pending,
    ]);
    expect(nextGrades.result!.courses.single.name, 'second-grade');
    expect(nextNotices.result!.single.title, 'second-notice');
    expect(nextPlan.result!.single.name, 'second-plan');
  });
}

FeatureResponse _noticeResponse(String title) => FeatureResponse({
  'code': 1,
  'data': [
    {'msgId': title, 'msgTitle': title, 'msgDes': '<p>$title</p>'},
  ],
});

class _School extends SchoolApi {
  final reads = <String>[];
  Completer<void>? loginGate;
  Future<FeatureResponse> Function(CancelToken)? onNotice;

  @override
  Future<StudentProfile> profile(
    SchoolSession session, {
    CancelToken? cancelToken,
  }) async => session.profile;

  @override
  Future<SchoolSession> login(
    String account,
    String password, {
    CancelToken? cancelToken,
  }) async {
    await loginGate?.future;
    return SchoolSession(
      account: account,
      token: 'token-$account',
      profile: StudentProfile(account: account),
    );
  }

  @override
  Future<List<int>> weeks(
    SchoolSession session, {
    CancelToken? cancelToken,
  }) async => const [1];

  @override
  Future<WeekTimetable> timetable(
    SchoolSession session, {
    int? week,
    CancelToken? cancelToken,
  }) async => WeekTimetable(
    semesterId: '2026-2027-1',
    week: 1,
    currentWeek: 1,
    maxWeek: 1,
    dates: List.generate(7, WeekDate.parse('2026-09-07').addDays),
    periods: const [1],
    courses: const [],
    syncedAt: 1,
  );

  @override
  Future<FeatureResponse> readFeature(
    String path,
    SchoolSession session, {
    Map<String, String> params = const {},
    CancelToken? cancelToken,
  }) async {
    reads.add('$path:${session.account}');
    switch (path) {
      case '/student/termGPA':
        return FeatureResponse({
          'code': 1,
          'data': [
            {
              'pjxfjd': '3.80',
              'achievement': [
                {
                  'cj0708id': '${session.account}-1',
                  'courseName': '${session.account}-grade',
                  'fraction': '92',
                  'credit': '3',
                  'curSemesterName': '2026-2027-1',
                },
              ],
            },
          ],
        });
      case '/noticeList':
        if (onNotice != null) {
          return onNotice!(cancelToken!);
        }
        return _noticeResponse('${session.account}-notice');
      case '/student/executionPlan':
        return FeatureResponse({
          'code': 1,
          'data': [
            {'COURSENAME': '${session.account}-plan', 'COURSECODE': 'CS101'},
          ],
        });
      case '/semesterList':
        return FeatureResponse({
          'code': 1,
          'data': [
            {'semesterId': '2026-2027-1', 'semesterName': '2026-2027-1'},
          ],
        });
      default:
        throw UnsupportedError('Unexpected path: $path');
    }
  }
}

class _Secrets implements SecretStorage {
  @override
  Future<String?> read(SecretPurpose purpose) async => null;

  @override
  Future<void> write(SecretPurpose purpose, String value) async {}

  @override
  Future<void> delete(SecretPurpose purpose) async {}
}
