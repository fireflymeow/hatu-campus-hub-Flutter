import 'dart:async';

import 'package:hatucampushub/data/core/course.dart';
import 'package:hatucampushub/data/core/academic_suite_data.dart';
import 'package:hatucampushub/data/reminder/course_reminder_scheduler.dart';
import 'package:hatucampushub/data/reminder/reminder_controller.dart';
import 'package:hatucampushub/data/reminder/reminder_identity.dart';
import 'package:hatucampushub/data/reminder/reminder_ports.dart';
import 'package:hatucampushub/data/reminder/reminder_store.dart';
import 'package:hatucampushub/data/reminder/reminder_timetable_target.dart';
import 'package:hatucampushub/data/reminder/schedule_reminder_scheduler.dart';
import 'package:hatucampushub/data/schedule/schedule_models.dart';
import 'package:hatucampushub/data/schedule/schedule_provider.dart';

import 'package:dio/dio.dart';
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hatucampushub/data/app/app_controller.dart';
import 'package:hatucampushub/data/app/app_providers.dart';
import 'package:hatucampushub/data/app/app_state.dart';
import 'package:hatucampushub/data/app/app_store.dart';
import 'package:hatucampushub/data/core/feature_response.dart';
import 'package:hatucampushub/data/core/school_api.dart';
import 'package:hatucampushub/data/core/school_cache_database.dart';
import 'package:hatucampushub/data/core/school_endpoints.dart';
import 'package:hatucampushub/data/core/school_errors.dart';
import 'package:hatucampushub/data/core/school_parser.dart';
import 'package:hatucampushub/data/core/school_session.dart';
import 'package:hatucampushub/data/core/semester_importer.dart';
import 'package:hatucampushub/data/core/student_profile.dart';
import 'package:hatucampushub/data/core/week_date.dart';
import 'package:hatucampushub/data/core/week_timetable.dart';
import 'package:hatucampushub/data/grade/grades.dart';
import 'package:hatucampushub/data/security/credential_vault.dart';
import 'package:hatucampushub/data/security/password_protection.dart';
import 'package:hatucampushub/data/security/secure_secret_store.dart';
import 'package:hatucampushub/data/security/session_vault.dart';

import '../reminder/fake_reminder_platform.dart';
import '../reminder/reminder_fixtures.dart' as reminder;

const _noticePath = '/noticeList';

class _Secrets implements SecretStorage, KeySecurityLevelProbe {
  final entries = <SecretPurpose, String>{};

  @override
  Future<String?> read(SecretPurpose purpose) async => entries[purpose];

  @override
  Future<void> write(SecretPurpose purpose, String value) async {
    entries[purpose] = value;
  }

  @override
  Future<void> delete(SecretPurpose purpose) async {
    entries.remove(purpose);
  }

  @override
  Future<KeySecurityLevel> levelFor(
    SecretPurpose purpose, {
    required bool create,
  }) async => KeySecurityLevel.tee;
}

class _CacheDatabase extends SchoolCacheDatabase {
  _CacheDatabase() : super(NativeDatabase.memory());

  Future<void> Function(String?)? beforeAccountCommit;
  Future<void> Function(String, String)? beforeRead;

  @override
  Future<({int revision, String? body})> readEntry(
    String account,
    String key, {
    String scope = '',
  }) async {
    if (beforeRead != null) await beforeRead!(account, key);
    return super.readEntry(account, key, scope: scope);
  }

  bool failFeatureVersion = false;

  @override
  Future<int> readRevision(String account, String key, {String scope = ''}) {
    if (failFeatureVersion && key == 'feature-epoch') {
      throw StateError('Feature version read failed');
    }
    return super.readRevision(account, key, scope: scope);
  }

  @override
  Future<void> replaceEntry(
    String account,
    String key,
    String? body, {
    String scope = '',
  }) async {
    if (key == 'active-account') await beforeAccountCommit?.call(body);
    await super.replaceEntry(account, key, body, scope: scope);
  }
}

class _School implements SchoolDataSource {
  int? failedWeek;
  WeekDate firstDate = WeekDate.parse('2099-10-05');
  List<Course> courses = const [];
  List<int> teachingWeeks = const [1, 2, 3, 4, 5, 6, 7];
  final calls = <(String, int)>[];
  Future<SchoolSession> Function(String)? nextLogin;
  Future<FeatureResponse> Function(SchoolSession, CancelToken)? feature;
  Future<FeatureResponse> Function(String, SchoolSession, CancelToken)?
  featureByPath;
  Future<void> Function(int? week, CancelToken? cancelToken)? beforeTimetable;
  int loginCount = 0;

  Future<SchoolSession> login(
    String account,
    String password, {
    CancelToken? cancelToken,
  }) async {
    loginCount++;
    return nextLogin?.call(account) ?? _session(account, 'initial');
  }

  Future<FeatureResponse> readFeature(
    String path,
    SchoolSession session, {
    Map<String, String> params = const {},
    CancelToken? cancelToken,
  }) async {
    if (featureByPath != null) {
      return featureByPath!(path, session, cancelToken!);
    }
    return feature?.call(session, cancelToken!) ??
        FeatureResponse({'code': '1'});
  }

  @override
  Future<StudentProfile> profile(
    SchoolSession session, {
    CancelToken? cancelToken,
  }) async => session.profile;

  @override
  Future<List<int>> weeks(
    SchoolSession session, {
    CancelToken? cancelToken,
  }) async => teachingWeeks;

  @override
  Future<WeekTimetable> timetable(
    SchoolSession session, {
    int? week,
    CancelToken? cancelToken,
  }) async {
    final prepare = beforeTimetable;
    if (prepare != null) await prepare(week, cancelToken);
    final actual = week ?? 3;
    calls.add((session.account, actual));
    if (actual == failedWeek) throw const SchoolResponseException.incomplete();
    return WeekTimetable(
      semesterId: 'semester',
      week: actual,
      currentWeek: 3,
      maxWeek: 7,
      dates: List.generate(7, firstDate.addDays),
      periods: const [1, 2],
      courses: courses,
      syncedAt: 100,
    );
  }
}

SchoolSession _session(String account, String token) => SchoolSession(
  account: account,
  token: token,
  profile: StudentProfile(account: account),
);

void _validate(JsonObject body) {
  if (body['code'] != '1') throw const FormatException('Invalid feature');
}

void main() {
  late AppController app;
  late _CacheDatabase database;
  late AppStore store;
  late SessionVault sessions;
  late CredentialVault credentials;
  late _School school;
  late DateTime now;
  late List<String> reminders;

  setUp(() {
    database = _CacheDatabase();
    addTearDown(database.close);
    final secrets = _Secrets();
    sessions = SessionVault(storage: secrets);
    credentials = CredentialVault(storage: secrets, probe: secrets);
    now = DateTime.utc(2026, 11, 24);
    reminders = [];
    store = AppStore(database, now: () => now);
    school = _School();
    app = AppController(
      store: store,
      sessions: sessions,
      credentials: credentials,
      source: school,
      login: school.login,
      requestFeature: school.readFeature,
      now: () => now,
      onSuccessfulSync: (account) async {
        expect(await store.lastSuccess(account), now.millisecondsSinceEpoch);
        expect((await store.timetable.load(account))?.timetables, hasLength(7));
        reminders.add(account);
      },
    );
    addTearDown(app.dispose);
  });

  test('账号恢复并发读取三项数据，全部读取结束前不发布状态', () async {
    await store.setActiveAccount('first');
    final gate = Completer<void>();
    final started = <String>{};
    final allStarted = Completer<void>();
    Future<void> onRead(String account, String key) async {
      if (account != 'first' || gate.isCompleted) return;
      started.add(key);
      if (started.length == 3) allStarted.complete();
      await gate.future;
    }

    database.beforeRead = onRead;
    final controller = AppController(
      store: store,
      sessions: sessions,
      credentials: credentials,
      source: school,
      login: school.login,
      requestFeature: school.readFeature,
      hasPendingBorrow: (account) async {
        await onRead(account, 'borrow');
        return true;
      },
    );
    addTearDown(controller.dispose);
    final loading = controller.initialize();
    try {
      await allStarted.future.timeout(const Duration(seconds: 5));
      expect(started, {'timetable', 'borrow', 'refresh-success'});
      expect(controller.state.restoring, isTrue);
    } finally {
      gate.complete();
      await loading;
    }
    expect(controller.state.account, 'first');
    expect(controller.state.borrowSubmissionPending, isTrue);
  });

  test('同号双教务独立保存业务数据，卸载仅清目标且保留个人日程', () async {
    final db = SchoolCacheDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final device = AppStore(db);
    final a = device.forAcademicSuite('suite');
    final b = device.forAcademicSuite('suite.extra');
    const account = 'same';
    final key = a.reminders.courseAccountKey(account);
    expect(key, isNot(b.reminders.courseAccountKey(account)));
    for (final scoped in [a, b]) {
      await scoped.setActiveAccount(account);
      await scoped.timetable.saveProfile(
        account,
        const StudentProfile(account: account),
      );
      await scoped.borrows.begin(account, 10, isCurrent: () => true);
      expect(
        await scoped.borrows.begin(account, 11, isCurrent: () => true),
        isNull,
      );
      await scoped.reminders.saveSuccessfulSnapshot(
        account,
        (await scoped.timetable.load(account))!,
      );
      await scoped.writeAcademicPreference('seen-same', '1');
    }
    final owner = ScheduleOwner.fromAccount(account);
    await device.schedules.save(
      owner,
      0,
      ScheduleData([], ['自定义分类']),
      () => true,
    );
    await device.writeDevicePreference('other-plugin', 'kept');
    final vault = _Secrets();
    await SessionVault(storage: vault).save(account, 'session');
    await CredentialVault(
      storage: vault,
      probe: vault,
    ).save(account, 'password');
    await clearAcademicSuiteData('suite', database: db, storage: vault);
    expect(vault.entries, isEmpty);
    expect(await a.activeAccount(), isEmpty);
    expect(await a.timetable.load(account), isNull);
    expect(await a.reminders.successfulSnapshot(account), isNull);
    expect(await a.borrows.pending(account), isFalse);
    expect(await a.readAcademicPreference('seen-same'), isNull);
    expect(await b.activeAccount(), account);
    expect(await b.timetable.load(account), isNotNull);
    expect(await b.reminders.successfulSnapshot(account), isNotNull);
    expect(await b.borrows.pending(account), isTrue);
    expect(await b.readAcademicPreference('seen-same'), '1');
    expect(
      (await device.schedules.read(owner)).data.customCategories,
      contains('自定义分类'),
    );
    expect(await device.readDevicePreference('other-plugin'), 'kept');
  });

  test('切换时丢弃迟到响应，切回恢复未持久化的会话', () async {
    final scoped = store.forAcademicSuite('A');
    AppController controller({SchoolSession? resumed}) => AppController(
      store: scoped,
      sessions: sessions,
      credentials: credentials,
      source: school,
      login: school.login,
      requestFeature: school.readFeature,
      resumedSession: resumed,
    );
    final first = controller();
    await first.initialize();
    await first.importFromWeb('same', 'password');
    final started = Completer<CancelToken>();
    final answer = Completer<FeatureResponse>();
    school.feature = (_, token) {
      started.complete(token);
      return answer.future;
    };
    final pending = expectLater(
      first.requestFeature(_noticePath, {}, validate: _validate),
      throwsA(isA<SchoolRequestCancelled>()),
    );
    final token = await started.future;
    final resumed = first.resumableSession;
    await first.dispose();
    expect(token.isCancelled, isTrue);
    answer.complete(FeatureResponse({'code': '1'}));
    await pending;
    expect(await store.forAcademicSuite('B').activeAccount(), isEmpty);
    // 上一次持久化的令牌可能早于本次仅在内存中保存的 Web 登录。
    await sessions.save('same', 'older-token');
    final restored = controller(resumed: resumed);
    addTearDown(restored.dispose);
    await restored.initialize();
    expect(restored.state.authenticated, isTrue);
    expect(restored.state.sessionSaved, isFalse);
    expect(restored.resumableSession?.token, resumed!.token);
    expect(
      await restored.cachedFeature(_noticePath, {}, validate: _validate),
      isNull,
    );
  });

  test('提醒接线等完整 flush，失败刷新与换号按账号处理', () async {
    final platform = FakeReminderPlatform()..notificationsAllowed = false;
    DateTime clock() =>
        DateTime.fromMillisecondsSinceEpoch(reminder.at(7), isUtc: true);
    final reminderController = ReminderController(
      CourseReminderScheduler(
        store: store.reminders,
        platform: platform,
        activeAccount: store.activeAccount,
        readTimetable: store.timetable.load,
        now: clock,
      ),
      ScheduleReminderScheduler(
        store: store.reminders,
        schedules: store.schedules,
        platform: platform,
        activeAccount: store.activeAccount,
        now: clock,
      ),
    );
    addTearDown(reminderController.dispose);
    final localApp = AppController(
      store: store,
      sessions: sessions,
      credentials: credentials,
      source: school,
      login: school.login,
      reminders: reminderController,
      now: clock,
    );
    addTearDown(localApp.dispose);
    const first = 'first';
    final firstKey = reminderAccountKey(first);
    school
      ..firstDate = reminder.date.addDays(-3)
      ..courses = [reminder.course()]
      ..failedWeek = 7;
    await localApp.initialize();
    await localApp.importFromWeb(first, 'password');
    expect((await store.timetable.load(first))?.timetables, hasLength(6));
    expect(await store.reminders.successfulSnapshot(first), isNull);
    expect(
      await store.reminders.permissionGuide(firstKey),
      ReminderPermissionGuide.unoffered,
    );
    expect(platform.courseAlarms[CourseAlarmKind.chain], isNull);
    school.failedWeek = null;
    await localApp.refresh(force: true);
    expect(localApp.state.error, isNull);
    final snapshot = await store.reminders.successfulSnapshot(first);
    expect(snapshot?.timetables, hasLength(7));
    expect(snapshot?.profile, isNull);
    expect(
      await store.reminders.permissionGuide(firstKey),
      ReminderPermissionGuide.pending,
    );
    expect(platform.chain.atMillis, reminder.at(9, 45));

    final payload = <String, Object>{
      'action': ReminderTimetableTarget.action,
      'reminder_account_key': firstKey,
      'reminder_semester': 'semester',
      'reminder_week': 4,
      'reminder_date': reminder.date.date,
      'reminder_course_ids': ['a'],
    };
    expect(await localApp.openReminderPayload(payload), isTrue);
    expect(localApp.state.selectedWeek, 4);
    expect(localApp.state.reminderTarget, isA<ReminderTimetableTarget>());
    localApp.selectWeek(3);
    expect(localApp.state.reminderTarget, isNull);

    final oldAlarm = platform.chain;
    await reminderController.stopCourse(
      firstKey,
      oldAlarm.events.single.instanceKey,
    );
    school
      ..failedWeek = 7
      ..courses = [reminder.course(start: '11:00', end: '11:45')];
    await localApp.refresh(force: true);
    expect(localApp.state.error, isA<SemesterImportException>());
    expect(
      (await store.reminders.successfulSnapshot(first))?.timetables[3],
      snapshot?.timetables[3],
    );

    final container = ProviderContainer(
      overrides: [
        appControllerProvider.overrideWith((_) async => localApp),
        appStoreProvider.overrideWith((_) async => store),
      ],
    );
    addTearDown(container.dispose);
    container.listen(scheduleControllerProvider, (_, _) {});
    final schedule = await container.read(scheduleControllerProvider.future);
    await schedule.saveTask(
      ScheduleTask(
        id: 'task',
        title: 'task',
        when: ScheduleOnDay(DateTime.utc(2026, 10, 15), time: '10:00'),
        reminderMinutes: 15,
      ),
    );
    expect(platform.scheduleAlarms['task']?.atMillis, reminder.at(9, 45));

    await localApp.importFromWeb('second', 'password');
    expect(platform.scheduleAlarms, isEmpty);
    expect(await store.reminders.successfulSnapshot(first), isNull);
    expect(
      (await store.reminders.ledger(firstKey))
          .states[oldAlarm.events.single.instanceKey]
          ?.stopped,
      isTrue,
    );
    expect(await localApp.openReminderPayload(payload), isFalse);
    expect(localApp.state.reminderTarget, isNull);
    await localApp.logout();
    expect(platform.courseAlarms, isEmpty);
  });

  test('日程通过账号绑定入口在换号与退出时隔离且跨退登保留', () async {
    await app.initialize();
    await app.importFromWeb('first', 'password');
    final container = ProviderContainer(
      overrides: [
        appControllerProvider.overrideWith((_) async => app),
        appStoreProvider.overrideWith((_) async => store),
      ],
    );
    addTearDown(container.dispose);
    container.listen(scheduleControllerProvider, (_, _) {});
    final first = await container.read(scheduleControllerProvider.future);
    await first.saveTask(
      ScheduleTask(id: 'first-task', title: '作业', when: ScheduleOnDay(now)),
    );
    expect(
      await store.schedules.reminderRevision(AccountScheduleOwner('first')),
      1,
    );
    await app.importFromWeb('second', 'password');
    await container.pump();
    final second = await container.read(scheduleControllerProvider.future);
    expect(second.account, 'second');
    expect(second.data.tasks, isEmpty);
    expect(
      (await store.schedules.read(AccountScheduleOwner('first')))
          .data
          .tasks
          .single
          .id,
      'first-task',
    );
    expect(
      await store.schedules.reminderRevision(AccountScheduleOwner('first')),
      1,
    );
    await second.saveTask(
      ScheduleTask(id: 'second-task', title: '考试', when: ScheduleOnDay(now)),
    );
    await app.logout();
    await container.pump();
    final guest = await container.read(scheduleControllerProvider.future);
    expect(guest.account, '');
    expect(guest.isGuest, isTrue);
    expect(
      (await store.schedules.read(AccountScheduleOwner('second')))
          .data
          .tasks
          .single
          .id,
      'second-task',
    );
    expect(
      await store.schedules.reminderRevision(AccountScheduleOwner('second')),
      1,
    );
  });

  test('退出登录兜底撤掉与活动账号失配的提醒残留', () async {
    final platform = FakeReminderPlatform();
    DateTime clock() =>
        DateTime.fromMillisecondsSinceEpoch(reminder.at(7), isUtc: true);
    final reminderController = ReminderController(
      CourseReminderScheduler(
        store: store.reminders,
        platform: platform,
        activeAccount: store.activeAccount,
        readTimetable: store.timetable.load,
        now: clock,
      ),
      ScheduleReminderScheduler(
        store: store.reminders,
        schedules: store.schedules,
        platform: platform,
        activeAccount: store.activeAccount,
        now: clock,
      ),
    );
    addTearDown(reminderController.dispose);
    final localApp = AppController(
      store: store,
      sessions: sessions,
      credentials: credentials,
      source: school,
      login: school.login,
      requestFeature: school.readFeature,
      reminders: reminderController,
      now: () => now,
    );
    addTearDown(localApp.dispose);
    await localApp.initialize();
    await localApp.importFromWeb('first', 'password');
    // 活动账号已空且 owner 失配：按账号清理碰不到这两处残留。
    final ghost = reminderAccountKey('ghost');
    await store.reminders.saveCourseOwner(ghost);
    await store.reminders.saveScheduleAlarms(ghost, {
      'task': reminder.at(9, 45),
    });
    platform.courseAlarms[CourseAlarmKind.chain] = CourseAlarm(
      ghost,
      reminder.at(9, 45),
    );
    platform.scheduleAlarms['task'] = ScheduleAlarm('task', reminder.at(9, 45));
    await store.setActiveAccount('');
    await localApp.logout();
    expect(platform.courseAlarms, isEmpty);
    expect(platform.scheduleAlarms, isEmpty);
    expect(await store.reminders.courseOwner(), isNull);
    expect((await store.reminders.scheduleAlarms()).accountKey, isNull);
  });

  test(
    'renewalIsSingleFlightAndLateOldTokenFailureCannotExpireNewSession',
    () async {
      await app.initialize();
      await app.importFromWeb('first', 'password');
      await app.resolveSaveCredentials(true);
      final requestStarted = Completer<void>();
      final oldRead = Completer<FeatureResponse>();
      school.feature = (session, _) {
        expect(session.token, 'initial');
        requestStarted.complete();
        return oldRead.future;
      };
      final old = app.requestFeature(_noticePath, {}, validate: _validate);
      final expired = expectLater(old, throwsA(isA<SchoolRequestCancelled>()));
      await requestStarted.future;

      final loginStarted = Completer<void>();
      final renewed = Completer<SchoolSession>();
      school.nextLogin = (_) {
        loginStarted.complete();
        return renewed.future;
      };
      final first = app.renewSession();
      final second = app.renewSession();
      expect(second, same(first));
      await loginStarted.future;
      renewed.complete(_session('first', 'renewed'));
      expect(await first, isTrue);
      expect(await second, isTrue);
      oldRead.completeError(const SchoolAuthenticationException());
      await expired;

      expect(school.loginCount, 2);
      expect(app.state.authenticated, isTrue);
      expect(app.state.sessionSaved, isTrue);
      expect(await sessions.load('first'), 'renewed');
    },
  );

  test('查询取消及非法成绩响应均保留同作用域的有效缓存', () async {
    await app.initialize();
    await app.importFromWeb('first', 'password');
    const path = '/student/termGPA';
    const query = (semester: 'A', mode: GradeMode.first);
    final valid = FeatureResponse({
      'code': 1,
      'data': [
        {
          'achievement': [
            {'fraction': '优秀'},
          ],
        },
      ],
    });
    school.feature = (_, _) async => valid;
    await app.requestFeature(path, query.params, validate: parseGrades);
    final started = Completer<CancelToken>();
    final lateResponse = Completer<FeatureResponse>();
    school.feature = (_, token) {
      started.complete(token);
      return lateResponse.future;
    };
    final token = CancelToken();
    final read = app.requestFeature(
      path,
      query.params,
      validate: parseGrades,
      cancelToken: token,
    );
    final cancelled = expectLater(read, throwsA(isA<SchoolRequestCancelled>()));
    expect(await started.future, same(token));
    token.cancel();
    await cancelled;
    lateResponse.completeError(const SchoolAuthenticationException());
    school.feature = (_, _) async => FeatureResponse({'code': 1, 'data': []});
    await expectLater(
      app.requestFeature(path, query.params, validate: parseGrades),
      throwsA(isA<SchoolResponseException>()),
    );
    final saved = await app.cachedFeature(
      path,
      query.params,
      validate: parseGrades,
    );
    expect(parseGrades(saved!.body).courses.single.score, '优秀');
    expect(app.state.authenticated, isTrue);
    expect(
      await app.cachedFeature(
        path,
        (semester: 'A', mode: GradeMode.best).params,
        validate: parseGrades,
      ),
      isNull,
    );
  });

  test('accountSwitchCancelsAndDiscardsLateFeatureResults', () async {
    await app.initialize();
    await app.importFromWeb('first', 'old-password');
    await app.resolveSaveCredentials(true);
    final requested = Completer<CancelToken>();
    final response = Completer<FeatureResponse>();
    school.feature = (_, token) {
      requested.complete(token);
      return response.future;
    };
    final pending = app.requestFeature(_noticePath, {}, validate: _validate);
    final discarded = expectLater(
      pending,
      throwsA(isA<SchoolRequestCancelled>()),
    );
    final token = await requested.future;

    await app.importFromWeb(' second ', ' new-password ');
    await discarded;
    expect(token.isCancelled, isTrue);
    response.complete(
      FeatureResponse({
        'code': '1',
        'data': ['old account'],
      }),
    );
    expect(
      await app.cachedFeature(_noticePath, {}, validate: _validate),
      isNull,
    );
    expect(await store.timetable.load('first'), isNull);
    expect(await sessions.load('first'), isNull);
    expect(await credentials.load('first'), isNull);
    expect(app.state.account, 'second');
    expect(app.state.authenticated, isTrue);
    expect(app.state.saveCredentialPrompt, isTrue);
    await app.resolveSaveCredentials(true);
    expect(await credentials.load('second'), ' new-password ');
  });

  test('换号提交失败时保留当前账号、缓存和凭据', () async {
    await app.initialize();
    await app.importFromWeb('first', 'old-password');
    await app.resolveSaveCredentials(true);
    await app.requestFeature(_noticePath, {}, validate: _validate);
    final failure = StateError('Active account write failed');
    database.beforeAccountCommit = (account) async {
      if (account == 'second') throw failure;
    };

    await app.importFromWeb('second', 'new-password');

    expect(app.state.error, same(failure));
    expect(await store.activeAccount(), 'first');
    expect(app.state.account, 'first');
    expect(app.state.authenticated, isTrue);
    expect(app.state.timetables, hasLength(7));
    expect((await store.timetable.load('first'))?.timetables, hasLength(7));
    expect(
      await app.cachedFeature(_noticePath, {}, validate: _validate),
      isNotNull,
    );
    expect(await sessions.load('first'), 'initial');
    expect(await credentials.load('first'), 'old-password');
  });

  test('正在提交的换号在后续登录失败后仍与持久化账号一致', () async {
    await app.initialize();
    await app.importFromWeb('first', 'old-password');
    await app.resolveSaveCredentials(true);
    final writing = Completer<void>();
    final finishWrite = Completer<void>();
    database.beforeAccountCommit = (account) async {
      if (account == 'second') {
        writing.complete();
        await finishWrite.future;
      }
    };

    final second = app.importFromWeb('second', 'new-password');
    await writing.future;
    school.nextLogin = (_) async {
      throw const SchoolAuthenticationException();
    };
    final third = app.importFromWeb('third', 'invalid-password');
    finishWrite.complete();
    await Future.wait([second, third]);

    expect(await store.activeAccount(), 'second');
    expect(app.state.account, 'second');
    expect(app.state.authenticated, isTrue);
    expect(app.resumableSession?.account, 'second');
    expect(app.state.saveCredentialPrompt, isFalse);
    expect(await store.timetable.load('first'), isNull);
    expect(await sessions.load('first'), isNull);
    expect(await credentials.load('first'), isNull);
  });

  test('网页登录首轮同步认证失效时保留已导入课表并要求重新登录', () async {
    await app.initialize();
    expect(await sessions.save('first', 'old-session'), isTrue);
    school.beforeTimetable = (week, _) async {
      if (week == 1) throw const SchoolAuthenticationException();
    };

    await app.importFromWeb('first', 'password');

    expect(app.state.authenticated, isFalse);
    expect(app.state.requiresLogin, isTrue);
    expect(app.state.sessionSaved, isFalse);
    expect(app.state.saveCredentialPrompt, isFalse);
    expect(app.state.syncing, isFalse);
    expect(app.state.error, isA<SchoolAuthenticationException>());
    expect(await sessions.load('first'), isNull);
    expect((await store.timetable.load('first'))?.timetables, contains(3));
    expect(reminders, isEmpty);
    await app.resolveSaveCredentials(true);
    expect(await credentials.load('first'), isNull);
  });

  test(
    'partialImportFlushesValidWeeksWithoutAdvancingSuccessOrReminders',
    () async {
      await app.initialize();
      school.failedWeek = 7;
      await app.importFromWeb('first', 'password');
      expect(app.state.error, isA<SemesterImportException>());
      expect(app.state.saveCredentialPrompt, isTrue);
      expect(await store.lastSuccess('first'), 0);
      expect(reminders, isEmpty);
      final partial = await store.timetable.snapshot('first');
      expect(
        partial.data?.timetables.keys,
        unorderedEquals([1, 2, 3, 4, 5, 6]),
      );
      expect(partial.revision, 5); // 资料、当前周、周次列表、四周批次、尾批。

      school.failedWeek = null;
      await app.refresh(force: true);
      final successTime = await store.lastSuccess('first');
      expect(successTime, now.millisecondsSinceEpoch);
      expect(app.state.progress?.completed, 7);
      expect(reminders, ['first']);

      now = now.add(const Duration(hours: 3));
      school.failedWeek = 1;
      await app.refresh();
      expect(app.state.error, isA<SemesterImportException>());
      expect(await store.lastSuccess('first'), successTime);
      expect(reminders, ['first']);
    },
  );

  test('budgetExpiryPersistsInMemoryTailWithoutAdvancingSuccess', () async {
    // 挡住第 4 周。当前周立即提交，其余 5 周每满 4 周再提交，
    // 预算到期时内存里只剩 1 周尾批。
    final localSchool = _School();
    const deadline = Duration(seconds: 60);
    localSchool.beforeTimetable = (week, token) {
      if (week != 4) return Future<void>.value();
      return token!.whenCancel.then<void>(
        (_) => throw const SchoolRequestCancelled(),
      );
    };
    final localApp = AppController(
      store: store,
      sessions: sessions,
      credentials: credentials,
      source: localSchool,
      importer: SemesterImporter(
        localSchool,
        deadline: deadline,
        requestTimeout: const Duration(seconds: 30),
        now: () => now,
      ),
      login: localSchool.login,
      requestFeature: localSchool.readFeature,
      now: () => now,
      onSuccessfulSync: (_) async => reminders.add('called'),
    );
    addTearDown(localApp.dispose);
    final previousSuccess = now
        .subtract(const Duration(days: 1))
        .millisecondsSinceEpoch;
    await store.recordSuccess('first', previousSuccess, 0, () => true);
    await localApp.initialize();
    final tailReady = localApp.changes.firstWhere(
      (state) => state.progress?.completed == 6,
    );
    final expire = Completer<void>();
    final pending = runZoned(
      () => localApp.importFromWeb('first', 'password'),
      zoneSpecification: ZoneSpecification(
        createTimer: (_, parent, zone, delay, callback) {
          if (delay != deadline) {
            return parent.createTimer(zone, delay, callback);
          }
          // 只控制同步预算，保留 Drift 的事件循环和定时器。
          final timer = parent.createTimer(
            zone,
            const Duration(days: 1),
            callback,
          );
          unawaited(
            expire.future.then((_) {
              if (!timer.isActive) return;
              timer.cancel();
              callback();
            }),
          );
          return timer;
        },
      ),
    );
    try {
      final progress = await Future.any([
        tailReady,
        pending.then((_) => localApp.state),
      ]);
      expect(progress.progress?.completed, 6);
      expect(progress.timetables, hasLength(5));
      expect((await store.timetable.load('first'))!.timetables, hasLength(5));
    } finally {
      expire.complete();
      await pending;
    }

    expect(
      localApp.state.error,
      isA<SemesterImportException>().having(
        (error) => error.deadline,
        'deadline',
        deadline,
      ),
    );
    expect(await store.lastSuccess('first'), previousSuccess);
    expect(localApp.state.lastSuccessAt, previousSuccess);
    expect(reminders, isEmpty);
    expect(
      (await store.timetable.snapshot('first')).data?.timetables.keys,
      unorderedEquals([1, 2, 3, 5, 6, 7]),
    );
  });

  test('restoresNonConsecutiveSchoolWeeksAfterPartialImport', () async {
    school.teachingWeeks = [7, 3, 5, 5];
    school.failedWeek = 7;
    await app.initialize();
    await app.importFromWeb('first', 'password');

    expect(school.calls.map((call) => call.$2), [3, 5, 7]);
    expect(app.state.availableWeeks, [3, 5, 7]);
    expect(app.state.progress?.total, 3);
    expect(app.state.timetables.keys, [3, 5]);

    final restored = AppController(
      store: store,
      sessions: sessions,
      credentials: credentials,
      source: school,
      login: school.login,
      now: () => now,
    );
    addTearDown(restored.dispose);
    await restored.initialize();
    expect(restored.state.availableWeeks, [3, 5, 7]);
    expect(restored.state.timetables.keys, [3, 5]);
    restored.selectWeek(7);
    restored.selectWeek(4);
    expect(restored.state.selectedWeek, 7);
  });

  test(
    'refreshSingleFlightRecordsAttemptsAndManualRefreshBypassesThrottle',
    () async {
      await app.initialize();
      await app.importFromWeb('first', 'password');
      expect(await store.lastAttempt('first'), 0);
      school.calls.clear();

      await Future.wait([
        app.refresh(),
        app.refresh(),
        app.refresh(force: true),
      ]);
      expect(school.calls, hasLength(7));
      expect(await store.lastAttempt('first'), now.millisecondsSinceEpoch);
      await app.refresh();
      expect(school.calls, hasLength(7));
      await Future.wait([app.refresh(), app.refresh(force: true)]);
      expect(school.calls, hasLength(14));
      await app.logout();
      expect(await store.lastAttempt('first'), 0);
      expect(await store.activeAccount(), isEmpty);
      expect(app.state.account, isEmpty);
    },
  );

  test(
    'automaticNetworkFailurePreservesSecretsAndExplicitRejectionClearsThem',
    () async {
      await app.initialize();
      await app.importFromWeb('first', 'password');
      await app.resolveSaveCredentials(true);
      for (final failure in [
        const SchoolNetworkException(),
        const SchoolRateLimitException(2000),
      ]) {
        school.nextLogin = (_) async => throw failure;
        expect(await app.renewSession(), isFalse);
        expect(app.state.issue, AppIssue.automaticLoginFailed);
        expect(await credentials.load('first'), 'password');
        expect(await sessions.load('first'), 'initial');
        expect(app.state.authenticated, isTrue);
      }
      school.nextLogin = (_) async => throw const SchoolLoginException();
      expect(await app.renewSession(), isFalse);
      expect(app.state.issue, AppIssue.automaticLoginRejected);
      expect(await credentials.load('first'), isNull);
      expect(await sessions.load('first'), isNull);
      expect(app.state.requiresLogin, isTrue);
      expect(app.state.timetables, hasLength(7));
    },
  );

  test('教务缓存版本读取失败时仍验证在线响应并保留原缓存', () async {
    await app.initialize();
    await app.importFromWeb('first', 'password');
    school.feature = (_, _) async =>
        FeatureResponse({'code': '1', 'data': 'cached'});
    await app.requestFeature(_noticePath, {}, validate: _validate);
    database.failFeatureVersion = true;
    var requests = 0;
    school.feature = (session, _) async {
      expect(session.account, 'first');
      return FeatureResponse({
        'code': ++requests == 1 ? '1' : 'invalid',
        'data': 'online',
      });
    };

    final online = await app.requestFeature(
      _noticePath,
      {},
      validate: _validate,
    );
    expect(online.body['data'], 'online');
    expect(online.meta.cachedAt, 0);
    await expectLater(
      app.requestFeature(_noticePath, {}, validate: _validate),
      throwsFormatException,
    );
    expect(requests, 2);
    final cached = await app.cachedFeature(
      _noticePath,
      {},
      validate: _validate,
    );
    expect(cached?.body['data'], 'cached');
    expect(app.state.authenticated, isTrue);
  });

  test('featureAuthenticationFallsBackWithoutReplayingTheRequest', () async {
    await app.initialize();
    await app.importFromWeb('first', 'password');
    await app.resolveSaveCredentials(true);
    var featureReads = 0;
    school.feature = (_, _) async {
      if (++featureReads > 1) throw const SchoolAuthenticationException();
      return FeatureResponse({
        'code': '1',
        'data': ['cached result'],
      });
    };
    await app.requestFeature(_noticePath, {}, validate: _validate);
    final fallback = await app.requestFeature(
      _noticePath,
      {},
      validate: _validate,
    );
    expect(fallback.body['data'], ['cached result']);
    expect(fallback.meta.cachedAt, now.millisecondsSinceEpoch);
    expect(fallback.meta.authenticationFailed, isTrue);
    expect(fallback.meta.refreshFailed, isTrue);
    expect(app.state.requiresLogin, isTrue);
    expect(await sessions.load('first'), isNull);
    expect(await credentials.load('first'), 'password');
    expect(school.loginCount, 1);

    await app.refresh();
    expect(school.loginCount, 2);
    expect(featureReads, 2);
    expect(app.state.authenticated, isTrue);
  });

  test('未授权访问且控制端点探测失败时使全局会话失效且不递归探测', () async {
    await app.initialize();
    await app.importFromWeb('first', 'password');
    await app.resolveSaveCredentials(true);
    var probeCalls = 0;
    String? probedToken;
    school.featureByPath = (path, session, _) async {
      if (path == SchoolEndpoints.sessionProbePath) {
        probeCalls++;
        probedToken = session.token;
        SchoolParser.envelope('{"code":"0","Msg":"未授权访问：/currentTerm"}');
      }
      SchoolParser.envelope(
        '{"code":"0","Msg":"未授权访问：/student/getAcademicProgress"}',
      );
      return FeatureResponse({'code': '1'});
    };

    await expectLater(
      app.requestFeature(
        '/student/getAcademicProgress',
        const {},
        validate: _validate,
      ),
      throwsA(isA<SchoolAuthenticationException>()),
    );
    expect(probeCalls, 1);
    expect(probedToken, 'initial');
    expect(app.state.authenticated, isFalse);
    expect(app.state.requiresLogin, isTrue);
    expect(await sessions.load('first'), isNull);
    expect(school.loginCount, 1);
  });

  test('未授权访问但控制端点探测成功时仅抛不可用异常且保持会话有效', () async {
    await app.initialize();
    await app.importFromWeb('first', 'password');
    await app.resolveSaveCredentials(true);
    var probeCalls = 0;
    school.featureByPath = (path, session, _) async {
      if (path == SchoolEndpoints.sessionProbePath) {
        probeCalls++;
        expect(session.token, 'initial');
        return FeatureResponse({
          'code': '1',
          'data': [
            {'semesterId': '2099-2100-1'},
          ],
        });
      }
      SchoolParser.envelope(
        '{"code":"0","Msg":"未授权访问：/student/getAcademicProgress"}',
      );
      return FeatureResponse({'code': '1'});
    };

    await expectLater(
      app.requestFeature(
        '/student/getAcademicProgress',
        const {},
        validate: _validate,
      ),
      throwsA(
        isA<SchoolResponseException>().having(
          (error) => error.problem,
          'problem',
          SchoolResponseProblem.unavailable,
        ),
      ),
    );
    expect(probeCalls, 1);
    expect(app.state.authenticated, isTrue);
    expect(app.state.requiresLogin, isFalse);
    expect(await sessions.load('first'), 'initial');
    expect(school.loginCount, 1);
  });

  test('多个并发请求同时遇到未授权访问时仅触发一次控制端点探测', () async {
    await app.initialize();
    await app.importFromWeb('first', 'password');
    var probeCalls = 0;
    final probeGate = Completer<FeatureResponse>();
    school.featureByPath = (path, session, _) async {
      if (path == SchoolEndpoints.sessionProbePath) {
        probeCalls++;
        return probeGate.future;
      }
      SchoolParser.envelope('{"code":"0","Msg":"未授权访问：$path"}');
      return FeatureResponse({'code': '1'});
    };

    final futures = [
      app.requestFeature(
        '/student/getAcademicProgress',
        const {},
        validate: _validate,
      ),
      app.requestFeature('/student/getRelearn', const {}, validate: _validate),
      app.requestFeature(
        '/student/ScoreRanking',
        const {},
        validate: _validate,
      ),
    ];
    final checks = [
      for (final future in futures)
        expectLater(
          future,
          throwsA(
            isA<SchoolResponseException>().having(
              (error) => error.problem,
              'problem',
              SchoolResponseProblem.unavailable,
            ),
          ),
        ),
    ];

    // 等待全部并发请求进入共享探测阶段。
    for (var i = 0; i < 6; i++) {
      await Future<void>.delayed(Duration.zero);
    }
    expect(probeCalls, 1);

    probeGate.complete(FeatureResponse({'code': '1', 'data': const []}));
    await Future.wait(checks);
    expect(probeCalls, 1);
    expect(app.state.authenticated, isTrue);
    expect(app.state.requiresLogin, isFalse);
  });

  test('并发请求中会话已失效时迟到的成功探测仍按认证失效处理', () async {
    await app.initialize();
    await app.importFromWeb('first', 'password');
    final probeStarted = Completer<void>();
    final probeGate = Completer<FeatureResponse>();
    school.featureByPath = (path, session, _) async {
      if (path == SchoolEndpoints.sessionProbePath) {
        probeStarted.complete();
        return probeGate.future;
      }
      if (path == '/student/getRelearn') {
        throw const SchoolAuthenticationException();
      }
      SchoolParser.envelope('{"code":"0","Msg":"未授权访问：$path"}');
      return FeatureResponse({'code': '1'});
    };

    final waiting = expectLater(
      app.requestFeature(
        '/student/getAcademicProgress',
        const {},
        validate: _validate,
      ),
      throwsA(isA<SchoolAuthenticationException>()),
    );
    await probeStarted.future;

    await expectLater(
      app.requestFeature('/student/getRelearn', const {}, validate: _validate),
      throwsA(isA<SchoolAuthenticationException>()),
    );
    expect(app.state.authenticated, isFalse);
    expect(app.state.requiresLogin, isTrue);

    probeGate.complete(FeatureResponse({'code': '1', 'data': const []}));
    await waiting;
  });

  test('直接请求控制端点 /currentTerm 返回未授权时不递归探测并直接失效会话', () async {
    await app.initialize();
    await app.importFromWeb('first', 'password');
    var probeCalls = 0;
    school.featureByPath = (path, session, _) async {
      if (path == SchoolEndpoints.sessionProbePath) {
        probeCalls++;
        SchoolParser.envelope('{"code":"0","Msg":"未授权访问：/currentTerm"}');
      }
      return FeatureResponse({'code': '1'});
    };

    await expectLater(
      app.requestFeature(
        SchoolEndpoints.sessionProbePath,
        const {},
        validate: _validate,
      ),
      throwsA(isA<SchoolAuthenticationException>()),
    );
    expect(probeCalls, 1);
    expect(app.state.authenticated, isFalse);
    expect(app.state.requiresLogin, isTrue);
  });

  test('Riverpod publishes the restored state and completed login', () async {
    final container = ProviderContainer(
      overrides: [appControllerProvider.overrideWith((_) async => app)],
    );
    addTearDown(container.dispose);
    final restored = Completer<void>();
    final loggedIn = Completer<AppState>();
    container.listen(appStateProvider, (_, next) {
      final state = next.asData?.value;
      if (state == null || state.restoring) return;
      if (state.account.isEmpty && !restored.isCompleted) restored.complete();
      if (state.authenticated && !state.syncing && !loggedIn.isCompleted) {
        loggedIn.complete(state);
      }
    });
    await app.initialize();
    await restored.future;
    await app.importFromWeb('first', 'password');
    expect((await loggedIn.future).timetables, hasLength(7));
  });
}
