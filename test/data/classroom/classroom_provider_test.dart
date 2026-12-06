import 'dart:async';

import 'package:dio/dio.dart';
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hatucampushub/data/app/app_controller.dart';
import 'package:hatucampushub/data/app/app_providers.dart';
import 'package:hatucampushub/data/app/app_store.dart';
import 'package:hatucampushub/data/borrow/borrow_protocol.dart';
import 'package:hatucampushub/data/borrow/borrow_provider.dart';
import 'package:hatucampushub/data/classroom/classroom_models.dart';
import 'package:hatucampushub/data/classroom/classroom_provider.dart';
import 'package:hatucampushub/data/classroom/classroom_repository.dart';
import 'package:hatucampushub/data/core/feature_response.dart';
import 'package:hatucampushub/data/core/school_api.dart';
import 'package:hatucampushub/data/core/school_cache_database.dart';
import 'package:hatucampushub/data/core/school_session.dart';
import 'package:hatucampushub/data/core/student_profile.dart';
import 'package:hatucampushub/data/core/week_date.dart';
import 'package:hatucampushub/data/core/week_timetable.dart';
import 'package:hatucampushub/data/security/credential_vault.dart';
import 'package:hatucampushub/data/security/password_protection.dart';
import 'package:hatucampushub/data/security/secure_secret_store.dart';
import 'package:hatucampushub/data/security/session_vault.dart';

import 'classroom_query_controller_test.dart' show roomBody, until;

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
    final storage = _Secrets();
    app = AppController(
      store: store,
      sessions: SessionVault(storage: storage),
      credentials: CredentialVault(storage: storage),
      api: school,
      hasPendingBorrow: store.borrows.pending,
    );
    addTearDown(app.dispose);
    container = ProviderContainer(
      overrides: [
        appControllerProvider.overrideWith((_) => app),
        appStoreProvider.overrideWith((_) => store),
        academicStoreProvider.overrideWith((_) => store),
      ],
    );
    addTearDown(container.dispose);
    await app.initialize();
    await app.importFromWeb('first', 'password');
  });

  test('教室和借用记录按会话重建并取消上一个账号的在途读取', () async {
    container.listen(classroomQueryControllerProvider, (_, _) {});
    container.listen(borrowRecordsControllerProvider, (_, _) {});
    final rooms = await container.read(classroomQueryControllerProvider.future);
    final records = await container.read(
      borrowRecordsControllerProvider.future,
    );
    await rooms.ready;
    records.setPageActive(true);
    await until('首个账号的记录', () => records.state, (state) => !state.busy);
    expect(rooms.state.rooms.single.name, 'first');
    expect(records.state.records.single.title, 'first');
    rooms.selectCampus(const ClassroomChoice('first-campus', '旧校区'));
    final answer = Completer<FeatureResponse>();
    final started = Completer<CancelToken>();
    school.records = (token) {
      started.complete(token);
      return answer.future;
    };
    records.refresh();
    final oldToken = await started.future;

    final change = app.importFromWeb('second', 'password');
    expect(rooms.state.rooms, isEmpty);
    expect(records.state.records, isEmpty);
    expect(oldToken.isCancelled, isTrue);
    school.records = null;
    await change;
    await container.pump();
    final newRooms = await container.read(
      classroomQueryControllerProvider.future,
    );
    final newRecords = await container.read(
      borrowRecordsControllerProvider.future,
    );
    expect(newRooms, isNot(same(rooms)));
    expect(newRecords, isNot(same(records)));
    expect(newRooms.state.campus, ClassroomChoice.all);
    expect(newRecords.state.records, isEmpty);
    await newRooms.ready;
    newRecords.setPageActive(true);
    await until('新账号的记录', () => newRecords.state, (state) => !state.busy);
    expect(newRooms.state.rooms.single.name, 'second');
    expect(newRecords.state.records.single.title, 'second');
    answer.complete(_records('late'));
    await Future<void>.delayed(Duration.zero);
    expect(records.state.records, isEmpty);
    expect(newRecords.state.records.single.title, 'second');

    await app.importFromWeb('second', 'password');
    await container.pump();
    final relogged = await container.read(
      classroomQueryControllerProvider.future,
    );
    expect(relogged, isNot(same(newRooms)));
    await relogged.ready;
    expect(relogged.state.rooms.single.name, 'second');

    await app.logout();
    await container.pump();
    final signedOut = await container.read(
      borrowRecordsControllerProvider.future,
    );
    expect(newRecords.state.records, isEmpty);
    expect(signedOut.state.records, isEmpty);
  });

  test('切号过渡期重建的课堂控制器保持惰性', () async {
    container.listen(classroomQueryControllerProvider, (_, _) {});
    final early = await container.read(classroomQueryControllerProvider.future);
    await early.ready;
    school.reads.clear();
    final gate = school.loginGate = Completer<void>();
    final change = app.importFromWeb('second', 'password');
    await container.pump();
    await container.pump();
    final transitional = await container.read(
      classroomQueryControllerProvider.future,
    );
    expect(transitional.state.filtersReady, isFalse);
    expect(transitional.state.pageActive, isTrue);
    transitional.setPageActive(false);
    expect(transitional.state.pageActive, isTrue, reason: '过渡期不认作当前作用域');
    expect(school.reads, isEmpty);
    gate.complete();
    await change;
    await container.pump();
    final fresh = await container.read(classroomQueryControllerProvider.future);
    expect(fresh, isNot(same(transitional)));
    await fresh.ready;
    expect(fresh.state.rooms.single.name, 'second');
  });

  test('借用 Provider 的写请求在退出时取消并保留原账号锁', () async {
    final submission = await container.read(borrowSubmissionProvider.future);
    submission.confirmDraft(
      BorrowDraft(
        roomId: 'r1',
        roomLabel: '测试教室',
        date: WeekDate.today().addDays(1),
        start: 1,
        end: 1,
        phone: '13800000000',
        reason: '测试',
        reviewerIds: const ['reviewer'],
      ),
      const [(id: 'reviewer', name: '测试审批人')],
    );
    final result = submission.submit();
    final token = await school.sending.future;
    expect(app.state.borrowSubmissionPending, isTrue);
    final logout = app.logout();
    expect(token.isCancelled, isTrue);
    await logout;
    expect(await result, BorrowOutcome.unconfirmed);
    school.answer.complete(FeatureResponse(const {'code': 1}));
    expect(await store.borrows.pending('first'), isTrue);
    expect(app.state.borrowSubmissionPending, isFalse);
    expect(submission.confirmation, isNull);
  });
}

FeatureResponse _records(String account) => FeatureResponse({
  'code': 1,
  'data': [
    {'courseName': account, 'phone': '13800000000'},
  ],
});

class _School extends SchoolApi {
  final sending = Completer<CancelToken>();
  final answer = Completer<FeatureResponse>();
  final reads = <String>[];
  Completer<void>? loginGate;
  Future<FeatureResponse> Function(CancelToken)? records;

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
      token: 'test-token',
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
    semesterId: 'semester',
    week: 1,
    currentWeek: 1,
    maxWeek: 1,
    dates: List.generate(7, WeekDate.parse('2025-03-10').addDays),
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
    reads.add(path);
    if (path == ClassroomRepository.borrowRecordsPath) {
      return records?.call(cancelToken!) ?? _records(session.account);
    }
    if (path == ClassroomRepository.idlePath) {
      return roomBody(session.account);
    }
    return FeatureResponse({
      'code': 1,
      'studentCanBorrow': 1,
      'data': switch (path) {
        ClassroomRepository.nodesPath => [
          {'nodeName': '1'},
        ],
        BorrowProtocol.reviewersPath => [
          {'userid': 'reviewer', 'userrealname': '测试审批人'},
        ],
        _ => <Object?>[],
      },
    });
  }

  @override
  Future<FeatureResponse> submitBorrow(
    SchoolSession session,
    Map<String, String> payload, {
    CancelToken? cancelToken,
  }) {
    sending.complete(cancelToken!);
    return answer.future;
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
