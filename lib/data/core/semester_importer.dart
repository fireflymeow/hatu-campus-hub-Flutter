import 'dart:async';
import 'dart:math';

import 'package:dio/dio.dart';

import 'school_api.dart';
import 'school_errors.dart';
import 'school_session.dart';
import 'week_timetable.dart';

typedef ImportProgress = ({int completed, int total, Duration elapsed});

final class SemesterImportException implements Exception {
  const SemesterImportException.partial(this.failedWeeks) : deadline = null;
  const SemesterImportException.timeout(this.deadline) : failedWeeks = const {};

  final Set<int> failedWeeks;
  final Duration? deadline;
}

class SemesterImporter {
  SemesterImporter(
    this._source, {
    this.concurrency = 4,
    this.deadline = const Duration(seconds: 60),
    this.requestTimeout = const Duration(milliseconds: 5500),
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now {
    RangeError.checkValueInInterval(concurrency, 1, 4);
    if (deadline <= Duration.zero || requestTimeout <= Duration.zero) {
      throw ArgumentError('Import time limits must be positive');
    }
  }

  final SchoolDataSource _source;
  final int concurrency;
  final Duration deadline;
  final Duration requestTimeout;
  final DateTime Function() _now;

  Future<ImportProgress> import(
    SchoolSession session, {
    required int Function() selectedWeek,
    required Future<void> Function(WeekTimetable) onTable,
    void Function(List<int>)? onWeeks,
    Future<void> Function(String semesterId, List<int> weeks)? onSchoolWeeks,
    void Function(ImportProgress)? onProgress,
    void Function()? onTimeout,
    Future<void> Function()? flush,
    List<int> priorityWeeks = const [],
    Set<int> completedWeeks = const {},
    String? completedSemester,
    ({String semesterId, List<int> weeks})? cachedWeeks,
    CancelToken? cancelToken,
  }) async {
    final started = _now();
    final run = _ImportRun(requestTimeout);
    if (cancelToken?.isCancelled ?? false) {
      throw const SchoolRequestCancelled();
    }
    final weakRun = WeakReference(run);
    unawaited(
      cancelToken?.whenCancel.then((_) {
        weakRun.target?.stop(const SchoolRequestCancelled());
      }),
    );
    final timer = Timer(deadline, () {
      run.stop(SemesterImportException.timeout(deadline));
      onTimeout?.call();
    });
    late ImportProgress result;
    try {
      // 先发布当前周，再处理周次元数据的失败。
      final metadata = run
          .retry((token) => _source.weeks(session, cancelToken: token))
          .then<Object>(
            (weeks) => weeks,
            onError: (Object error, StackTrace stack) =>
                (error: error, stack: stack),
          );
      final current = await run.retry(
        (token) => _source.timetable(session, cancelToken: token),
      );
      if (current.semesterId.trim().isEmpty ||
          current.week < 1 ||
          current.week > current.maxWeek ||
          current.maxWeek > 60) {
        throw const SchoolResponseException.incomplete();
      }
      await run.guard(() => onTable(current));
      final response = await metadata;
      run.check();
      final matchingCache =
          cachedWeeks?.semesterId == current.semesterId &&
              cachedWeeks!.weeks.contains(current.week)
          ? cachedWeeks.weeks
          : null;
      final weeks = switch (response) {
        List<int>() => response.toSet().toList()..sort(),
        (
          error: SchoolNetworkException() || SchoolRateLimitException(),
          stack: _,
        ) =>
          matchingCache ?? List.generate(current.maxWeek, (index) => index + 1),
        (error: final Object error, stack: final StackTrace stack) =>
          Error.throwWithStackTrace(error, stack),
        _ => throw const SchoolResponseException.incomplete(),
      };
      if (!weeks.contains(current.week) ||
          weeks.any((week) => week < 1 || week > 60)) {
        throw const SchoolResponseException.incomplete();
      }
      final available = List<int>.unmodifiable(weeks);
      if (response is List<int>) {
        await onSchoolWeeks?.call(current.semesterId, available);
        run.check();
      }
      onWeeks?.call(available);
      final done =
          completedSemester == null || completedSemester == current.semesterId
          ? completedWeeks.intersection(weeks.toSet())
          : <int>{};
      done.add(current.week);
      ImportProgress progress() => (
        completed: done.length,
        total: weeks.length,
        elapsed: _now().difference(started),
      );
      onProgress?.call(progress());
      final ranks = {
        for (final (index, week) in priorityWeeks.indexed) week: index,
      };
      final pending = weeks.where((week) => !done.contains(week)).toList()
        ..sort((a, b) {
          final rank = (ranks[a] ?? priorityWeeks.length).compareTo(
            ranks[b] ?? priorityWeeks.length,
          );
          return rank == 0 ? a.compareTo(b) : rank;
        });
      final failed = <int>{};
      var publishing = Future<void>.value();
      Future<void> worker() async {
        try {
          while (pending.isNotEmpty) {
            run.check();
            final selected = pending.indexOf(selectedWeek());
            final week = pending.removeAt(selected < 0 ? 0 : selected);
            final WeekTimetable table;
            try {
              table = await run.retry(
                (token) =>
                    _source.timetable(session, week: week, cancelToken: token),
              );
              if (table.week != week ||
                  table.semesterId != current.semesterId) {
                throw const SchoolResponseException.incomplete();
              }
            } on Exception catch (error) {
              if (error is! SchoolNetworkException &&
                  error is! SchoolRateLimitException &&
                  error is! SchoolResponseException) {
                rethrow;
              }
              failed.add(week);
              continue;
            }
            publishing = publishing.then(
              (_) => run.guard(() async {
                await onTable(table);
                run.check();
                done.add(week);
                onProgress?.call(progress());
              }),
            );
            await publishing;
          }
        } on Object catch (error, stack) {
          run.stop(error, stack);
        }
      }

      await Future.wait(
        List.generate(min(concurrency, pending.length), (_) => worker()),
      );
      try {
        run.check();
      } on SemesterImportException catch (error) {
        if (cancelToken?.isCancelled ?? false) {
          throw const SchoolRequestCancelled();
        }
        if (error.deadline != null && flush != null) await flush();
        rethrow;
      }
      // 已启动的落盘必须收尾，超时仍禁止更新本轮成功标记。
      if (flush != null) await flush();
      run.check();
      if (failed.isNotEmpty) {
        throw SemesterImportException.partial(Set.unmodifiable(failed));
      }
      result = progress();
    } finally {
      timer.cancel();
      run.stop(const SchoolRequestCancelled());
    }
    return result;
  }
}

class _ImportRun {
  _ImportRun(this.requestTimeout);

  final Duration requestTimeout;
  final _stopped = Completer<({Object error, StackTrace stack})>();
  final _requests = <CancelToken>{};
  ({Object error, StackTrace stack})? _failure;

  void check() {
    if (_failure case final failure?) {
      Error.throwWithStackTrace(failure.error, failure.stack);
    }
  }

  void stop(Object error, [StackTrace? stack]) {
    if (_stopped.isCompleted) return;
    final failure = (error: error, stack: stack ?? StackTrace.current);
    _failure = failure;
    _stopped.complete(failure);
    for (final token in _requests) {
      token.cancel();
    }
  }

  Future<T> guard<T>(Future<T> Function() operation) {
    check();
    return Future.any([
      operation(),
      _stopped.future.then<T>(
        (failure) => Error.throwWithStackTrace(failure.error, failure.stack),
      ),
    ]);
  }

  Future<T> retry<T>(Future<T> Function(CancelToken) request) async {
    var retries = 0;
    while (true) {
      check();
      final token = CancelToken();
      _requests.add(token);
      late Duration backoff;
      try {
        final expired = Completer<T>();
        final timeout = Timer(requestTimeout, () {
          expired.completeError(const SchoolNetworkException());
          token.cancel();
        });
        try {
          return await guard(
            () => Future.any([expired.future, request(token)]),
          );
        } finally {
          timeout.cancel();
        }
      } on SchoolNetworkException {
        if (retries++ >= 1) rethrow;
        backoff = const Duration(milliseconds: 100);
      } on SchoolRateLimitException catch (error) {
        if (retries++ >= 2) rethrow;
        backoff = Duration(
          milliseconds: error.retryAfterMillis.clamp(100, 2000),
        );
      } finally {
        _requests.remove(token);
      }
      final ready = Completer<void>();
      final timer = Timer(backoff, ready.complete);
      try {
        await guard(() => ready.future);
      } finally {
        timer.cancel();
      }
    }
  }
}
