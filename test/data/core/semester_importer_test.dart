import 'dart:async';
import 'dart:math';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hatucampushub/data/core/school_api.dart';
import 'package:hatucampushub/data/core/school_errors.dart';
import 'package:hatucampushub/data/core/school_session.dart';
import 'package:hatucampushub/data/core/semester_importer.dart';
import 'package:hatucampushub/data/core/student_profile.dart';
import 'package:hatucampushub/data/core/week_date.dart';
import 'package:hatucampushub/data/core/week_timetable.dart';

const _session = SchoolSession(
  account: 'synthetic',
  token: 'synthetic-token',
  profile: StudentProfile(account: 'synthetic'),
);

WeekTimetable _table(int week, {String semester = 'synthetic-semester'}) =>
    WeekTimetable(
      semesterId: semester,
      week: week,
      currentWeek: 6,
      maxWeek: 18,
      dates: List.generate(7, WeekDate.parse('2099-10-05').addDays),
      periods: const [1, 2],
      courses: const [],
      syncedAt: 0,
    );

class _Source implements SchoolDataSource {
  _Source({this.read, this.metadataDelay = 700, this.metadataError});

  final Future<WeekTimetable> Function(_Source, int?, CancelToken)? read;
  final int metadataDelay;
  final Exception? metadataError;
  final requests = <int>[];
  int inFlight = 0;
  int peak = 0;

  @override
  Future<StudentProfile> profile(
    SchoolSession session, {
    CancelToken? cancelToken,
  }) async => session.profile;

  @override
  Future<List<int>> weeks(
    SchoolSession session, {
    CancelToken? cancelToken,
  }) async {
    if (metadataError case final error?) throw error;
    await delay(metadataDelay, cancelToken!);
    return List.generate(18, (i) => i + 1);
  }

  @override
  Future<WeekTimetable> timetable(
    SchoolSession session, {
    int? week,
    CancelToken? cancelToken,
  }) async {
    requests.add(week ?? 6);
    inFlight++;
    peak = max(peak, inFlight);
    try {
      return await (read?.call(this, week, cancelToken!) ??
          tableAfter(700, week, cancelToken!));
    } finally {
      inFlight--;
    }
  }

  Future<WeekTimetable> tableAfter(
    int millis,
    int? week,
    CancelToken token,
  ) async {
    await delay(millis, token);
    return _table(week ?? 6);
  }

  Future<void> delay(int millis, CancelToken token) async {
    final done = Completer<void>();
    final timer = Timer(Duration(milliseconds: millis), done.complete);
    try {
      await Future.any([
        done.future,
        token.whenCancel.then<void>(
          (_) => throw const SchoolRequestCancelled(),
        ),
      ]);
    } finally {
      timer.cancel();
    }
  }
}

class _Run {
  _Run(this.tester);

  final WidgetTester tester;
  final received = <int>[];
  final progress = <int>[];
  DateTime now() => tester.binding.clock.now();

  Future<({ImportProgress? result, Object? error, int elapsed})> run(
    _Source source, {
    int selected = 6,
    int Function()? selection,
    Future<void> Function(WeekTimetable)? onTable,
    List<int> priority = const [],
    Set<int> completed = const {},
    String? semester,
    Duration deadline = const Duration(seconds: 60),
    bool cancel = false,
    Future<void> Function()? flush,
    ({String semesterId, List<int> weeks})? cachedWeeks,
  }) async {
    final token = CancelToken();
    final started = now();
    late int elapsed;
    ImportProgress? result;
    Object? error;
    unawaited(
      SemesterImporter(source, now: now, deadline: deadline)
          .import(
            _session,
            selectedWeek: selection ?? () => selected,
            onTable: (table) async {
              received.add(table.week);
              await onTable?.call(table);
            },
            onProgress: (value) => progress.add(value.completed),
            priorityWeeks: priority,
            completedWeeks: completed,
            completedSemester: semester,
            cancelToken: token,
            flush: flush,
            cachedWeeks: cachedWeeks,
          )
          .then<void>(
            (value) {
              result = value;
              elapsed = now().difference(started).inMilliseconds;
            },
            onError: (Object failure) {
              error = failure;
              elapsed = now().difference(started).inMilliseconds;
            },
          ),
    );
    if (cancel) Timer(const Duration(milliseconds: 100), token.cancel);
    await tester.pump(deadline + const Duration(milliseconds: 1));
    return (result: result, error: error, elapsed: elapsed);
  }
}

void _virtualTest(String name, Future<void> Function(_Run) body) =>
    testWidgets(name, (tester) => body(_Run(tester)));

void main() {
  _virtualTest(
    'all18WeeksUnderFiveSecondsWith700msEndpointsAndFourRequestLimit',
    (run) async {
      final source = _Source();
      final outcome = await run.run(
        source,
        selected: 18,
        onTable: (_) => Future<void>.delayed(const Duration(milliseconds: 5)),
      );
      expect(outcome.error, isNull);
      expect(run.received.toSet(), hasLength(18));
      expect(run.received.first, 6);
      expect(source.requests[1], 18);
      expect(source.peak, 4);
      expect(outcome.elapsed, lessThan(5000));
      expect(run.progress, List.generate(18, (i) => i + 1));
    },
  );

  _virtualTest('switchingToPendingWeekMovesItIntoNextFreeSlot', (run) async {
    final source = _Source();
    var selected = 18;
    var nextSlot = -1;
    final outcome = await run.run(
      source,
      selection: () => selected,
      onTable: (table) async {
        if (table.week == 18) {
          nextSlot = source.requests.length;
          selected = 17;
        }
      },
    );
    expect(outcome.error, isNull);
    expect(source.requests.indexOf(17), nextSlot);
  });

  _virtualTest(
    'authenticationFailureCancelsOtherRequestsAndPreservesCurrentWeek',
    (run) async {
      final source = _Source(
        read: (source, week, token) async {
          if (week == 1) {
            await source.delay(10, token);
            throw const SchoolAuthenticationException();
          }
          return source.tableAfter(700, week, token);
        },
      );
      final outcome = await run.run(source, selected: 1);
      expect(outcome.error, isA<SchoolAuthenticationException>());
      expect(run.received, [6]);
      expect(source.inFlight, 0);
    },
  );

  _virtualTest('rateLimitRetriesOnlyLimitedTimes', (run) async {
    var calls = 0;
    final source = _Source(
      read: (source, week, token) {
        if (week == 1 && calls++ < 2) throw const SchoolRateLimitException(100);
        return source.tableAfter(700, week, token);
      },
    );
    final outcome = await run.run(source, selected: 1);
    expect(outcome.error, isNull);
    expect(calls, 3);
    expect(run.received, hasLength(18));
  });

  _virtualTest('rejectsMixedSemesterBeforePublishingIt', (run) async {
    final source = _Source(
      read: (source, week, token) async {
        final table = await source.tableAfter(700, week, token);
        return week == 1 ? _table(week!, semester: 'different') : table;
      },
    );
    final published = <WeekTimetable>[];
    final outcome = await run.run(
      source,
      selected: 1,
      onTable: (table) async => published.add(table),
    );
    expect(outcome.error, isA<SemesterImportException>());
    expect(
      published.every((table) => table.semesterId == 'synthetic-semester'),
      isTrue,
    );
  });

  _virtualTest('stalledWeekCannotHoldOtherWeeksOrLeaveImportRunning', (
    run,
  ) async {
    final source = _Source(
      read: (source, week, token) async {
        if (week == 1) {
          await token.whenCancel;
          throw const SchoolRequestCancelled();
        }
        return source.tableAfter(700, week, token);
      },
    );
    final outcome = await run.run(source, selected: 1);
    expect(
      outcome.error,
      isA<SemesterImportException>().having(
        (e) => e.failedWeeks,
        'failed weeks',
        {1},
      ),
    );
    expect(run.received, hasLength(17));
    expect(source.requests.where((week) => week == 1), hasLength(2));
    expect(outcome.elapsed, lessThanOrEqualTo(12000));
    expect(source.inFlight, 0);
  });

  _virtualTest('repeatedSlowImportsEachRespectDeadlineAndReleaseRequests', (
    run,
  ) async {
    final source = _Source(
      read: (source, week, token) => source.tableAfter(20000, week, token),
    );
    for (var i = 0; i < 3; i++) {
      final outcome = await run.run(source);
      expect(outcome.error, isA<SchoolNetworkException>());
      expect(outcome.elapsed, lessThanOrEqualTo(12000));
      expect(source.inFlight, 0);
    }
  });

  _virtualTest('retryPrioritizesMissingAndOldWeeksAfterVisibleWeek', (
    run,
  ) async {
    final source = _Source();
    final outcome = await run.run(source, selected: 18, priority: [15, 14, 13]);
    expect(outcome.error, isNull);
    expect(source.requests.take(5), [6, 18, 15, 14, 13]);
  });

  _virtualTest('malformedSingleWeekDoesNotDiscardOtherWeeks', (run) async {
    final source = _Source(
      read: (source, week, token) {
        if (week == 1) throw const SchoolResponseException.incomplete();
        return source.tableAfter(700, week, token);
      },
    );
    final outcome = await run.run(source, selected: 1);
    expect(outcome.error, isA<SemesterImportException>());
    expect(run.received, hasLength(17));
    expect(source.inFlight, 0);
  });

  _virtualTest('modestConnectionJitterDoesNotCancelHealthyFirstRequest', (
    run,
  ) async {
    final source = _Source(
      read: (source, week, token) =>
          source.tableAfter(week == null ? 1650 : 550, week, token),
    );
    final outcome = await run.run(source);
    expect(outcome.error, isNull);
    expect(source.requests.where((week) => week == 6), hasLength(1));
    expect(run.received, hasLength(18));
    expect(outcome.elapsed, lessThan(5000));
  });

  _virtualTest('renewalResumeDoesNotRefetchCompletedWeeks', (run) async {
    const completed = {1, 2, 3, 4, 5, 7, 8};
    final source = _Source();
    final outcome = await run.run(source, selected: 18, completed: completed);
    expect(source.requests.where(completed.contains), isEmpty);
    expect(run.received, hasLength(11));
    expect(outcome.result?.completed, 18);
  });

  _virtualTest('metadataNetworkFailureUsesValidatedCurrentSemesterRange', (
    run,
  ) async {
    final outcome = await run.run(
      _Source(metadataError: const SchoolNetworkException()),
    );
    expect(outcome.error, isNull);
    expect(run.received, hasLength(18));
    expect(outcome.elapsed, lessThan(5000));
  });

  _virtualTest('metadataNetworkFailureReusesOnlyMatchingCachedSchoolWeeks', (
    run,
  ) async {
    const failure = SchoolNetworkException();
    final source = _Source(metadataError: failure);
    final cached = await run.run(
      source,
      cachedWeeks: (semesterId: _table(6).semesterId, weeks: [3, 6, 9]),
    );
    expect(cached.error, isNull);
    expect(cached.result?.total, 3);
    expect(source.requests, [6, 3, 9]);

    final newSemester = _Source(metadataError: failure);
    final uncached = await run.run(
      newSemester,
      cachedWeeks: (semesterId: 'previous-semester', weeks: [3, 6, 9]),
    );
    expect(uncached.error, isNull);
    expect(uncached.result?.total, 18);
  });

  _virtualTest(
    'healthyOneSecondRequestsReproduceOldHalfImportButCompleteWithForegroundBudget',
    (run) async {
      final source = _Source(
        metadataDelay: 1000,
        read: (source, week, token) => source.tableAfter(1000, week, token),
      );
      final old = await run.run(source, deadline: const Duration(seconds: 5));
      expect(
        old.error,
        isA<SemesterImportException>().having(
          (e) => e.deadline,
          'deadline',
          const Duration(seconds: 5),
        ),
      );
      expect(run.received.length, inInclusiveRange(1, 17));
      run.received.clear();
      final outcome = await run.run(source);
      expect(outcome.error, isNull);
      expect(run.received, hasLength(18));
      expect(outcome.elapsed, 6000);
    },
  );

  _virtualTest('healthyReadsAboveFormerAttemptLimitAreNotCancelled', (
    run,
  ) async {
    final source = _Source(
      read: (source, week, token) => source.tableAfter(2500, week, token),
    );
    final outcome = await run.run(source);
    expect(outcome.error, isNull);
    expect(run.received, hasLength(18));
    expect(source.requests, hasLength(18));
    expect(outcome.elapsed, 15000);
  });

  _virtualTest('rateLimitHonorsServerBackoffInsteadOfRetryingAfterHalfSecond', (
    run,
  ) async {
    final attempts = <DateTime>[];
    final source = _Source(
      read: (source, week, token) {
        if (week == 1) {
          attempts.add(run.now());
          if (attempts.length == 1) throw const SchoolRateLimitException(2000);
        }
        return source.tableAfter(700, week, token);
      },
    );
    final outcome = await run.run(source, selected: 1);
    expect(outcome.error, isNull);
    expect(attempts, hasLength(2));
    expect(attempts.last.difference(attempts.first).inMilliseconds, 2000);
  });

  _virtualTest('parentCancellationIsNeverConvertedToTimeoutOrSuccess', (
    run,
  ) async {
    final source = _Source();
    var flushed = 0;
    final outcome = await run.run(
      source,
      cancel: true,
      flush: () async => flushed++,
    );
    expect(outcome.error, isA<SchoolRequestCancelled>());
    expect(flushed, 0);
    expect(outcome.elapsed, 100);
    expect(source.inFlight, 0);
  });

  _virtualTest('semesterChangeDoesNotSkipOldCompletedWeeks', (run) async {
    final source = _Source();
    final outcome = await run.run(
      source,
      completed: {1, 2, 3},
      semester: 'old-semester',
    );
    expect(outcome.error, isNull);
    expect(source.requests, containsAll([1, 2, 3]));
  });
}
