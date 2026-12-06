import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hatucampushub/data/classroom/borrow_records_controller.dart';
import 'package:hatucampushub/data/classroom/classroom_messages.dart';
import 'package:hatucampushub/data/classroom/classroom_repository.dart';
import 'package:hatucampushub/data/core/feature_error.dart';
import 'package:hatucampushub/data/core/feature_response.dart';
import 'package:hatucampushub/data/core/response_meta.dart';
import 'package:hatucampushub/data/core/school_errors.dart';
import 'package:hatucampushub/l10n/generated/app_localizations_zh.dart';

void main() {
  final strings = AppLocalizationsZh();

  BorrowRecordsController start(RecordsSchool school) {
    final holder = BorrowRecordsController(school.request);
    addTearDown(holder.dispose);
    holder.setPageActive(true);
    return holder;
  }

  test('theListArrivesWhenThePageBecomesVisible', () async {
    final school = RecordsSchool();
    final holder = BorrowRecordsController(school.request);
    addTearDown(holder.dispose);
    expect(holder.state.records, isEmpty);
    expect(holder.state.pageActive, isFalse);
    holder.setPageActive(true);
    final state = await until(
      'records',
      () => holder.state,
      (state) => !state.busy,
    );
    expect(state.records.map((record) => record.title), ['数据结构']);
    expect(state.queriedAt, greaterThan(0));
    expect(state.cachedAt, 0);
    expect(state.error, isNull);
    expect(state.authFailure, isFalse);
    expect(school.asked, [ClassroomRepository.borrowRecordsPath]);
  });

  test('aCachedListKeepsItsSavedTimestampAndReadsAsStale', () async {
    final school = RecordsSchool()
      ..records = recordRows(
        ['操作系统'],
        meta: const ResponseMeta(cachedAt: 1700000000000, refreshFailed: true),
      );
    final holder = start(school);
    final state = await until(
      'cached records',
      () => holder.state,
      (state) => !state.busy,
    );
    expect(state.cachedAt, 1700000000000);
    expect(state.queriedAt, 1700000000000);
    expect(state.error, isA<ClassroomRecordsCachedOnly>());
    expect(
      classroomRecordsMessage(state.error, strings),
      strings.classroomRecordsStale,
    );
  });

  test('aCachedListWithoutAFailedRefreshShowsNoError', () async {
    final school = RecordsSchool()
      ..records = recordRows([
        '操作系统',
      ], meta: const ResponseMeta(cachedAt: 1700000000000));
    final holder = start(school);
    final state = await until(
      'cached records',
      () => holder.state,
      (state) => !state.busy,
    );
    expect(state.error, isNull);
  });

  test('aFailedRefreshThatLostTheSessionAsksForALogin', () async {
    final school = RecordsSchool()
      ..records = recordRows(
        <String>[],
        meta: const ResponseMeta(
          refreshFailed: true,
          authenticationFailed: true,
        ),
      );
    final holder = start(school);
    final state = await until(
      'auth records',
      () => holder.state,
      (state) => !state.busy,
    );
    expect(state.authFailure, isTrue);
    expect(
      state.error,
      isA<ClassroomRecordsSync>().having(
        (failure) => failure.error,
        'error',
        isA<AuthFailed>(),
      ),
    );
    expect(
      classroomRecordsMessage(state.error, strings),
      strings.schoolErrorSessionExpired,
    );
  });

  test(
    'aLoginErrorCountsAsAnAuthFailureEvenThoughItIsNotAnAuthError',
    () async {
      final school = RecordsSchool()..failure = const SchoolLoginException();
      final holder = start(school);
      final state = await until(
        'login records',
        () => holder.state,
        (state) => !state.busy,
      );
      expect(state.authFailure, isTrue);
      expect(
        classroomRecordsMessage(state.error, strings),
        strings.schoolErrorLoginFailed,
      );
    },
  );

  test('aPlainFailureKeepsTheExceptionMessage', () async {
    final school = RecordsSchool()..failure = Exception('借用接口超时');
    final holder = start(school);
    final state = await until(
      'failed records',
      () => holder.state,
      (state) => !state.busy,
    );
    expect(state.authFailure, isFalse);
    expect(classroomRecordsMessage(state.error, strings), '借用接口超时');
  });

  test('aMalformedPayloadKeepsTheParserWording', () async {
    final school = RecordsSchool()
      ..records = FeatureResponse(const {'code': '1'});
    final holder = start(school);
    final state = await until(
      'malformed records',
      () => holder.state,
      (state) => !state.busy,
    );
    expect(
      classroomRecordsMessage(state.error, strings),
      strings.classroomMalformed,
    );
    expect(state.authFailure, isFalse);
  });

  test('refreshingOnlyRunsWhenTheListIsIdle', () async {
    final gate = Completer<FeatureResponse>();
    var calls = 0;
    final holder = BorrowRecordsController((path, params, {cancelToken}) {
      calls++;
      return gate.future;
    });
    addTearDown(holder.dispose);
    holder.setPageActive(true);
    await until(
      'in flight',
      () => holder.state,
      (state) => state.busy && calls == 1,
    );
    holder.refresh();
    expect(calls, 1);
    gate.complete(recordRows(['数据结构']));
    await until('first load', () => holder.state, (state) => !state.busy);
    holder.refresh();
    final state = await until(
      'refresh',
      () => holder.state,
      (state) => !state.busy && state.records.isNotEmpty,
    );
    expect(state.records.map((record) => record.title), ['数据结构']);
    expect(calls, 2);
  });

  test('becomingVisibleAgainLoadsTheListAgain', () async {
    final school = RecordsSchool();
    final holder = start(school);
    await until('records', () => holder.state, (state) => !state.busy);
    school.records = recordRows(['操作系统', '计算机网络']);
    holder.setPageActive(false);
    holder.setPageActive(true);
    final state = await until(
      'reloaded',
      () => holder.state,
      (state) => state.records.length == 2 && !state.busy,
    );
    expect(state.records.map((record) => record.title), ['操作系统', '计算机网络']);
    expect(school.asked.length, greaterThanOrEqualTo(2));
  });

  test('anExpiredSessionIsWordedWithoutAnExceptionMessage', () async {
    final school = RecordsSchool()
      ..failure = const SchoolAuthenticationException();
    final holder = start(school);
    final state = await until(
      'auth',
      () => holder.state,
      (state) => !state.busy,
    );
    expect(
      classroomRecordsMessage(state.error, strings),
      strings.schoolErrorSessionExpired,
    );
  });

  test('hidingThePageDoesNotCancelTheLoadAlreadyRunning', () async {
    final gate = Completer<FeatureResponse>();
    var calls = 0;
    final holder = BorrowRecordsController((path, params, {cancelToken}) {
      calls++;
      return gate.future;
    });
    addTearDown(holder.dispose);
    holder.setPageActive(true);
    await until('in flight', () => calls, (value) => value == 1);
    holder.setPageActive(false);
    expect(calls, 1);
    gate.complete(recordRows(['数据结构']));
    final state = await until(
      'published while hidden',
      () => holder.state,
      (state) => state.records.isNotEmpty && !state.busy,
    );
    expect(state.pageActive, isFalse);
    expect(state.records.single.title, '数据结构');
  });
}

Future<T> until<T>(
  String what,
  T Function() read,
  bool Function(T value) done,
) async {
  final deadline = DateTime.now().add(const Duration(seconds: 5));
  while (DateTime.now().isBefore(deadline)) {
    final value = read();
    if (done(value)) return value;
    await Future<void>.delayed(const Duration(milliseconds: 5));
  }
  fail('$what timed out: ${read()}');
}

FeatureResponse recordRows(
  List<String> courses, {
  ResponseMeta meta = const ResponseMeta(),
}) {
  return FeatureResponse({
    'data': [
      for (final course in courses)
        {
          'courseName': course,
          'weekly': '第3周',
          'dayweek': '周一',
          'node': '1-2',
          'campus': '主校区',
          'tchBuilding': '2号楼',
          'classroomCapacity': '40',
          'state': '审核通过',
        },
    ],
  }, meta: meta);
}

class RecordsSchool {
  FeatureResponse records = recordRows(['数据结构']);
  Exception? failure;
  final asked = <String>[];

  Future<FeatureResponse> request(
    String path,
    Map<String, String> params, {
    CancelToken? cancelToken,
  }) async {
    asked.add(path);
    final error = failure;
    if (error != null) throw error;
    return records;
  }
}
