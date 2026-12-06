import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hatucampushub/data/app/app_controller.dart';
import 'package:hatucampushub/data/app/app_store.dart';
import 'package:hatucampushub/data/app/feature_reader.dart';
import 'package:hatucampushub/data/borrow/borrow_journal.dart';
import 'package:hatucampushub/data/borrow/borrow_protocol.dart';
import 'package:hatucampushub/data/borrow/borrow_repository.dart';
import 'package:hatucampushub/data/borrow/borrow_submission.dart';
import 'package:hatucampushub/data/classroom/classroom_repository.dart';
import 'package:hatucampushub/data/core/feature_cache.dart';
import 'package:hatucampushub/data/core/feature_response.dart';
import 'package:hatucampushub/data/core/school_cache_database.dart';
import 'package:hatucampushub/data/core/school_errors.dart';
import 'package:hatucampushub/data/core/week_date.dart';
import 'package:hatucampushub/data/security/credential_vault.dart';
import 'package:hatucampushub/data/security/password_protection.dart';
import 'package:hatucampushub/data/security/secure_secret_store.dart';
import 'package:hatucampushub/data/security/session_vault.dart';

const _account = 'student-account-should-not-leak';
const _phone = '13800000000';
final _today = WeekDate.parse('2026-11-24');

void main() {
  test('acceptedSubmitClearsTheLockAfterOneWrite', () async {
    final world = await _World.open();
    world.submission.confirmDraft(world.draft(), world.reviewers);
    expect(await world.submission.submit(), BorrowOutcome.accepted);
    expect(world.submission.confirmation, isNull);
    expect(world.submits, 1);
    expect(world.invalidations, 1);
    expect(world.pendingFlag, isFalse);
    expect(await world.journal.pending(_account), isFalse);
    expect(world.idleParams.single['campusId'], '');
    expect(world.idleParams.single['buildingId'], '');
    expect(world.idleParams.single['nodeId'], '12');
  });

  test('timeoutDisconnectAndParseFailureLockTheAccount', () async {
    for (final error in [
      TimeoutException('timeout'),
      const SocketException('dropped'),
      const FormatException('broken'),
      const BorrowSubmissionUnknownException(),
    ]) {
      final world = await _World.open();
      world.submitImpl = (payload, {cancelToken}) async => throw error;
      world.submission.confirmDraft(world.draft(), world.reviewers);
      expect(await world.submission.submit(), BorrowOutcome.unconfirmed);
      expect(world.submission.pending, isTrue);
      expect(world.pendingFlag, isTrue);
      world.submission.confirmDraft(world.draft(), world.reviewers);
      await expectLater(
        world.submission.submit(),
        throwsA(
          isA<BorrowException>().having(
            (failure) => failure.problem,
            'problem',
            BorrowProblem.pending,
          ),
        ),
      );
      expect(world.submits, 1);
    }
  });

  test('anExistingLockRefusesAnotherSubmit', () async {
    final world = await _World.open();
    expect(
      await world.journal.begin(_account, 10, isCurrent: () => true),
      isNotNull,
    );
    world.generation++;
    await world.submission.bindAccount(_account);
    world.submission.confirmDraft(world.draft(), world.reviewers);
    await expectLater(
      world.submission.submit(),
      throwsA(
        isA<BorrowException>().having(
          (failure) => failure.problem,
          'problem',
          BorrowProblem.pending,
        ),
      ),
    );
    expect(world.submits, 0);
  });

  test('twoExplicitStepsUnlockAndASingleTapDoesNot', () async {
    final world = await _World.open();
    world.submitImpl = (payload, {cancelToken}) async {
      throw const BorrowSubmissionUnknownException();
    };
    await world.submission.bindAccount(_account);
    world.submission.confirmDraft(world.draft(), world.reviewers);
    expect(await world.submission.submit(), BorrowOutcome.unconfirmed);
    expect(await world.submission.confirmUnlock(), isFalse);
    expect(await world.journal.pending(_account), isTrue);
    world.submission.armUnlock();
    expect(await world.submission.confirmUnlock(), isTrue);
    expect(world.pendingFlag, isFalse);
    world.submitImpl = null;
    world.submission.confirmDraft(world.draft(), world.reviewers);
    expect(await world.submission.submit(), BorrowOutcome.accepted);
    expect(world.submits, 2);
  });

  test(
    'knownRejectionClearsTheLockAndAuthenticationExpiresTheSession',
    () async {
      final rejected = await _World.open();
      rejected.submitImpl = (payload, {cancelToken}) async {
        throw const BorrowRejectedException(reason: '时段冲突');
      };
      rejected.submission.confirmDraft(rejected.draft(), rejected.reviewers);
      expect(await rejected.submission.submit(), BorrowOutcome.rejected);
      expect(rejected.submission.lastRejectionReason, '时段冲突');
      expect(rejected.pendingFlag, isFalse);
      expect(rejected.authNotes, 0);

      final expired = await _World.open();
      expired.submitImpl = (payload, {cancelToken}) async {
        throw const BorrowRejectedException(authentication: true);
      };
      expired.submission.confirmDraft(expired.draft(), expired.reviewers);
      expect(
        await expired.submission.submit(),
        BorrowOutcome.authenticationRejected,
      );
      expect(expired.authNotes, 1);
      expect(await expired.journal.pending(_account), isFalse);
    },
  );

  test('aVerifyFailureDoesNotLockOrWrite', () async {
    final missing = await _World.open()
      ..roomAvailable = false;
    missing.submission.confirmDraft(missing.draft(), missing.reviewers);
    await expectLater(
      missing.submission.submit(),
      throwsA(
        isA<BorrowException>().having(
          (failure) => failure.problem,
          'problem',
          BorrowProblem.roomUnavailable,
        ),
      ),
    );
    expect(missing.submits, 0);
    expect(missing.submission.confirmation, isNull);
    expect(await missing.journal.pending(_account), isFalse);

    final denied = await _World.open()
      ..permission = false;
    denied.submission.confirmDraft(denied.draft(), denied.reviewers);
    await expectLater(
      denied.submission.submit(),
      throwsA(
        isA<BorrowException>().having(
          (failure) => failure.problem,
          'problem',
          BorrowProblem.permissionDenied,
        ),
      ),
    );
    expect(denied.submits, 0);
  });

  test('aGenerationChangeAfterTheWriteKeepsTheLock', () async {
    final world = await _World.open();
    world.submitImpl = (payload, {cancelToken}) async {
      world.generation = 99;
      return FeatureResponse(const {'code': '1'});
    };
    world.submission.confirmDraft(world.draft(), world.reviewers);
    expect(await world.submission.submit(), BorrowOutcome.unconfirmed);
    expect(world.submission.busy, isFalse);
    expect(world.invalidations, 0);
    expect(await world.journal.pending(_account), isTrue);
    expect(world.pendingFlag, isTrue);
  });

  test('拒绝后清锁失败按未确认处理', () async {
    final world = await _World.open();
    world.submitImpl = (payload, {cancelToken}) async =>
        throw const BorrowRejectedException();
    world.journal.failClear = true;
    world.submission.confirmDraft(world.draft(), world.reviewers);
    expect(await world.submission.submit(), BorrowOutcome.unconfirmed);
    expect(world.submission.pending, isTrue);
    expect(world.pendingFlag, isTrue);
    expect(world.authNotes, 0);
  });

  test('aGenerationChangeBeforeTheWriteSendsNothing', () async {
    final world = await _World.open();
    world.onReviewers = () async => world.generation = 99;
    world.submission.confirmDraft(world.draft(), world.reviewers);
    await expectLater(
      world.submission.submit(),
      throwsA(isA<SchoolRequestCancelled>()),
    );
    expect(world.submits, 0);
    expect(await world.journal.pending(_account), isFalse);
  });

  test('同账号重新登录后，旧解锁不能清除未决记录', () async {
    final world = await _World.open()
      ..submitImpl = (payload, {cancelToken}) async =>
          throw const BorrowSubmissionUnknownException();
    world.submission.confirmDraft(world.draft(), world.reviewers);
    await world.submission.submit();
    world.submission.armUnlock();
    final checked = Completer<void>();
    final release = Completer<void>();
    world.journal.beforeClear = () async {
      checked.complete();
      await release.future;
    };
    final unlock = world.submission.confirmUnlock();
    await checked.future;
    world.generation++;
    await world.submission.bindAccount(_account);
    world.submission.armUnlock();
    release.complete();
    expect(await unlock, isFalse);
    expect(await world.journal.pending(_account), isTrue);
    expect(world.submission.pending, isTrue);
    expect(world.submission.armed, isTrue);
  });

  test('切换账号后，晚到的落盘结果不能派发请求或污染新锁', () async {
    final world = await _World.open();
    final written = Completer<void>();
    final release = Completer<void>();
    world.journal.afterBegin = () async {
      written.complete();
      await release.future;
    };
    world.submission.confirmDraft(world.draft(), world.reviewers);
    final old = expectLater(
      world.submission.submit(),
      throwsA(isA<SchoolRequestCancelled>()),
    );
    await written.future;
    await world.switchAccount('new');
    release.complete();
    await old;
    expect(world.submits, 0);
    expect(world.submission.busy, isFalse);
    expect(world.submission.pending, isFalse);
    expect(world.pendingFlag, isFalse);
    expect(await world.journal.pending(_account), isTrue);
    expect(await world.journal.pending('new'), isFalse);
  });

  test('解锁落盘后的晚到结果不能清除新账号的内存锁', () async {
    final world = await _World.open()
      ..submitImpl = (payload, {cancelToken}) async =>
          throw const BorrowSubmissionUnknownException();
    world.submission.confirmDraft(world.draft(), world.reviewers);
    await world.submission.submit();
    world.submission.armUnlock();
    final cleared = Completer<void>();
    final release = Completer<void>();
    world.journal.afterClear = () async {
      cleared.complete();
      await release.future;
    };
    final unlock = world.submission.confirmUnlock();
    await cleared.future;
    await world.journal.begin('new', 100, isCurrent: () => true);
    await world.switchAccount('new');
    world.submission.armUnlock();
    release.complete();
    expect(await unlock, isFalse);
    expect(world.submission.pending, isTrue);
    expect(world.submission.armed, isTrue);
    expect(world.pendingFlag, isTrue);
    expect(await world.journal.pending(_account), isFalse);
    expect(await world.journal.pending('new'), isTrue);
  });

  test('切换账号会取消验证，旧提交结束不会清除新提交的状态', () async {
    final world = await _World.open();
    final reached = Completer<CancelToken>();
    final releaseVerify = Completer<void>();
    world._reader.onReviewers = (token) async {
      reached.complete(token!);
      await releaseVerify.future;
    };
    world.submission.confirmDraft(world.draft(), world.reviewers);
    final old = expectLater(
      world.submission.submit(),
      throwsA(isA<SchoolRequestCancelled>()),
    );
    final token = await reached.future;
    await world.switchAccount('new');
    expect(token.isCancelled, isTrue);
    expect(world.submission.busy, isFalse);
    world._reader.onReviewers = null;
    final sending = Completer<CancelToken>();
    final answer = Completer<FeatureResponse>();
    world.submitImpl = (payload, {cancelToken}) {
      sending.complete(cancelToken!);
      return answer.future;
    };
    final fresh = world.submission.confirmDraft(world.draft(), world.reviewers);
    final newer = world.submission.submit();
    final newToken = await sending.future;
    releaseVerify.complete();
    await old;
    expect(newToken.isCancelled, isFalse);
    expect(world.submission.busy, isTrue);
    expect(world.submission.confirmation, same(fresh));
    answer.complete(FeatureResponse(const {'code': 1}));
    expect(await newer, BorrowOutcome.accepted);
    expect(world.submission.confirmation, isNull);
  });

  test('解锁落盘失败时保锁，重试成功后才放开', () async {
    final world = await _World.open()
      ..submitImpl = (payload, {cancelToken}) async =>
          throw const BorrowSubmissionUnknownException();
    world.submission.confirmDraft(world.draft(), world.reviewers);
    await world.submission.submit();
    world.journal.failClear = true;
    world.submission.armUnlock();
    expect(await world.submission.confirmUnlock(), isFalse);
    expect(world.submission.pending, isTrue);
    expect(world.pendingFlag, isTrue);
    expect(await world.journal.pending(_account), isTrue);

    world.journal.failClear = false;
    world.submission.armUnlock();
    expect(await world.submission.confirmUnlock(), isTrue);
    expect(world.submission.pending, isFalse);
    expect(world.submission.armed, isFalse);
    expect(world.pendingFlag, isFalse);
    expect(await world.journal.pending(_account), isFalse);
  });

  test('磁盘锁已消失时 confirmUnlock 自愈内存锁', () async {
    final world = await _World.open()
      ..submitImpl = (payload, {cancelToken}) async =>
          throw const BorrowSubmissionUnknownException();
    world.submission.confirmDraft(world.draft(), world.reviewers);
    await world.submission.submit();
    expect(world.submission.pending, isTrue);
    expect(world.pendingFlag, isTrue);
    final revision = await world.journal.revision(_account);
    expect(revision, isNotNull);
    // 另一处清理先把磁盘锁清掉，内存里还留着旧代际的锁。
    expect(
      await world.journal.clear(_account, revision!, isCurrent: () => true),
      isTrue,
    );
    expect(await world.journal.pending(_account), isFalse);

    world.submission.armUnlock();
    expect(await world.submission.confirmUnlock(), isTrue);
    expect(world.submission.pending, isFalse);
    expect(world.submission.armed, isFalse);
    expect(world.pendingFlag, isFalse);
  });

  test('磁盘锁换成新代际时 confirmUnlock 不释放内存锁', () async {
    final world = await _World.open()
      ..submitImpl = (payload, {cancelToken}) async =>
          throw const BorrowSubmissionUnknownException();
    world.submission.confirmDraft(world.draft(), world.reviewers);
    await world.submission.submit();
    final revision = await world.journal.revision(_account);
    expect(
      await world.journal.clear(_account, revision!, isCurrent: () => true),
      isTrue,
    );
    expect(
      await world.journal.begin(_account, 99, isCurrent: () => true),
      isNotNull,
    );

    world.submission.armUnlock();
    expect(await world.submission.confirmUnlock(), isFalse);
    expect(world.submission.pending, isTrue);
    expect(world.pendingFlag, isTrue);
    expect(await world.journal.pending(_account), isTrue);
  });

  test('parallelBeginsHaveOneWinnerAndTheStoredBodyIsOnlyTheTime', () async {
    final world = await _World.open();
    final results = await Future.wait([
      world.journal.begin(_account, 111, isCurrent: () => true),
      world.journal.begin(_account, 222, isCurrent: () => true),
    ]);
    expect(results.whereType<int>(), hasLength(1));
    final rows = await world.database
        .customSelect('SELECT account, entry_key, body FROM cache_entries')
        .get();
    expect(rows, isNotEmpty);
    for (final row in rows) {
      final account = row.read<String>('account');
      final body = row.readNullable<String>('body');
      expect(account, isNot(contains(_account)));
      expect(account, startsWith('borrow:'));
      expect(body, anyOf('111', '222'));
      expect(body, isNot(contains(_phone)));
      expect(body, isNot(contains('synthetic')));
    }
  });

  test('storageFailureBeforeTheWriteDoesNotPretendTheAttemptStarted', () async {
    final world = await _World.open();
    world.onReviewers = () =>
        world.database.customStatement('DROP TABLE cache_entries');
    world.submission.confirmDraft(world.draft(), world.reviewers);
    await expectLater(
      world.submission.submit(),
      throwsA(
        isA<BorrowException>().having(
          (failure) => failure.problem,
          'problem',
          BorrowProblem.storage,
        ),
      ),
    );
    expect(world.submits, 0);
  });

  test('signOutKeepsTheLockAndTheNextControllerReadsIt', () async {
    final database = SchoolCacheDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final store = AppStore(database);
    final secrets = _Secrets();
    await store.setActiveAccount(_account);
    expect(
      await store.borrows.begin(_account, 50, isCurrent: () => true),
      isNotNull,
    );
    final app = AppController(
      store: store,
      sessions: SessionVault(storage: secrets),
      credentials: CredentialVault(storage: secrets, probe: secrets),
      hasPendingBorrow: store.borrows.pending,
      login: (account, password, {cancelToken}) async =>
          throw StateError('no network'),
    );
    addTearDown(app.dispose);
    await app.initialize();
    expect(app.state.borrowSubmissionPending, isTrue);
    expect(app.state.account, _account);
    await app.logout();
    expect(app.state.account, isEmpty);
    expect(await store.borrows.pending(_account), isTrue);
    await store.setActiveAccount(_account);
    final restarted = AppController(
      store: store,
      sessions: SessionVault(storage: secrets),
      credentials: CredentialVault(storage: secrets, probe: secrets),
      hasPendingBorrow: store.borrows.pending,
    );
    addTearDown(restarted.dispose);
    await restarted.initialize();
    expect(restarted.state.borrowSubmissionPending, isTrue);
    await store.clearAccount(_account);
    expect(await store.borrows.pending(_account), isTrue);
  });
}

class _World {
  _World._(this.database, this.journal, this.submission, this._reader);

  final SchoolCacheDatabase database;
  final _Journal journal;
  final BorrowSubmission submission;
  final _Reader _reader;
  int submits = 0;
  int invalidations = 0;
  int authNotes = 0;
  bool pendingFlag = false;
  int generation = 1;
  String account = _account;
  Future<FeatureResponse> Function(
    Map<String, String> payload, {
    CancelToken? cancelToken,
  })?
  submitImpl;

  List<Map<String, String>> get idleParams => _reader.idleParams;
  bool get roomAvailable => _reader.roomAvailable;
  set roomAvailable(bool value) => _reader.roomAvailable = value;
  set permission(bool value) => _reader.permission = value;
  set onReviewers(Future<void> Function()? value) =>
      _reader.onReviewers = value == null ? null : (_) => value();
  List<BorrowReviewer> get reviewers => _reader.reviewers;

  static Future<_World> open() async {
    final database = SchoolCacheDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final journal = _Journal(database);
    final reader = _Reader();
    late final _World world;
    final submission = BorrowSubmission(
      repository: BorrowRepository(reader),
      journal: journal,
      submit: (payload, {cancelToken}) {
        world.submits++;
        final impl = world.submitImpl;
        if (impl != null) return impl(payload, cancelToken: cancelToken);
        return Future.value(FeatureResponse(const {'code': '1'}));
      },
      onPending: (pending) => world.pendingFlag = pending,
      onAuthenticationFailure: () async => world.authNotes++,
      invalidateRecords: () async => world.invalidations++,
      generation: () => world.generation,
      currentAccount: () => world.account,
      now: () => DateTime.utc(2026, 11, 24, 1),
      today: () => _today,
    );
    world = _World._(database, journal, submission, reader);
    await submission.bindAccount(_account);
    return world;
  }

  Future<void> switchAccount(String next) {
    generation++;
    account = next;
    return submission.bindAccount(next);
  }

  BorrowDraft draft() => BorrowDraft(
    roomId: 'synthetic-room',
    roomLabel: '测试教室',
    date: _today.addDays(1),
    start: 1,
    end: 2,
    phone: _phone,
    reason: '合成申请测试，不提交',
    attendance: '12',
    reviewerIds: const ['reviewer-a', 'reviewer-b'],
  );
}

class _Journal extends BorrowJournal {
  _Journal(super.database);

  bool failClear = false;
  Future<void> Function()? afterBegin;
  Future<void> Function()? beforeClear;
  Future<void> Function()? afterClear;

  @override
  Future<int?> begin(
    String account,
    int epochMillis, {
    required bool Function() isCurrent,
  }) async {
    final revision = await super.begin(
      account,
      epochMillis,
      isCurrent: isCurrent,
    );
    await afterBegin?.call();
    return revision;
  }

  @override
  Future<bool> clear(
    String account,
    int revision, {
    bool Function()? isCurrent,
  }) async {
    if (failClear) throw StateError('fixture');
    await beforeClear?.call();
    final cleared = await super.clear(account, revision, isCurrent: isCurrent);
    await afterClear?.call();
    return cleared;
  }
}

class _Reader implements FeatureReader {
  bool permission = true;
  bool roomAvailable = true;
  final idleParams = <Map<String, String>>[];
  Future<void> Function(CancelToken?)? onReviewers;
  final reviewers = const [
    (id: 'reviewer-a', name: '甲'),
    (id: 'reviewer-b', name: '乙'),
  ];

  @override
  int get featureGeneration => 1;

  @override
  Future<FeatureResponse?> cachedFeature(
    String path,
    Map<String, String> params, {
    required ValidateFeature validate,
  }) async => null;

  @override
  Future<FeatureResponse> requestFeature(
    String path,
    Map<String, String> params, {
    required ValidateFeature validate,
    bool allowFallback = true,
    CancelToken? cancelToken,
  }) async {
    final FeatureResponse response;
    if (path == ClassroomRepository.nodesPath) {
      response = FeatureResponse({
        'studentCanBorrow': permission ? '1' : '0',
        'data': [
          for (final node in [1, 2, 3, 4]) {'nodeName': '$node'},
        ],
      });
    } else if (path == ClassroomRepository.idlePath) {
      idleParams.add(params);
      response = FeatureResponse({
        'data': roomAvailable
            ? [
                {'classroomId': 'synthetic-room', 'classroomName': 'A101'},
              ]
            : <Object?>[],
      });
    } else if (path == BorrowProtocol.reviewersPath) {
      await onReviewers?.call(cancelToken);
      response = FeatureResponse({
        'code': 1,
        'data': [
          for (final reviewer in reviewers)
            {'userid': reviewer.id, 'userrealname': reviewer.name},
        ],
      });
    } else {
      throw StateError(path);
    }
    validate(response.body);
    return response;
  }
}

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
