import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../core/feature_error.dart';
import '../core/school_errors.dart';
import 'classroom_messages.dart';
import 'classroom_query_controller.dart';
import 'classroom_models.dart';
import 'classroom_parser.dart';
import 'classroom_repository.dart';

/// 隐藏页面不取消正在进行的读取；再次显示时取消上一次并重新加载。
/// 忙碌时的刷新直接忽略。
class BorrowRecordsController extends ChangeNotifier {
  BorrowRecordsController(
    this._request, {
    DateTime Function()? now,
    this._isCurrent,
  }) : _now = now ?? DateTime.now;

  final ClassroomRequest _request;
  final DateTime Function() _now;
  final bool Function()? _isCurrent;
  ClassroomRecordsState _state = const ClassroomRecordsState();
  ClassroomRecordsState get state =>
      _valid ? _state : const ClassroomRecordsState();
  bool get _valid => !_disposed && (_isCurrent?.call() ?? true);
  CancelToken? _token;
  bool _disposed = false;

  void setPageActive(bool active) {
    if (state.pageActive == active) return;
    _publish(state.copyWith(pageActive: active));
    if (active) _load();
  }

  void refresh() {
    if (state.busy) return;
    _load();
  }

  @override
  void dispose() {
    _disposed = true;
    _token?.cancel();
    super.dispose();
  }

  void _load() {
    if (!_valid) return;
    _token?.cancel();
    final token = CancelToken();
    _token = token;
    _publish(state.copyWith(busy: true, error: null, authFailure: false));
    unawaited(_fetch(token));
  }

  Future<void> _fetch(CancelToken token) async {
    if (!_live(token)) return;
    try {
      final response = await _request(
        ClassroomRepository.borrowRecordsPath,
        const {},
        cancelToken: token,
      );
      if (!_live(token)) return;
      final records = ClassroomParser.records(response.body);
      final meta = response.meta;
      final failure = meta.refreshFailed
          ? (meta.authenticationFailed
                ? const ClassroomRecordsSync(AuthFailed())
                : const ClassroomRecordsCachedOnly())
          : null;
      final queriedAt = meta.cachedAt > 0
          ? meta.cachedAt
          : meta.refreshFailed
          ? state.queriedAt
          : _now().millisecondsSinceEpoch;
      _publish(
        state.copyWith(
          records: records,
          cachedAt: meta.cachedAt,
          queriedAt: queriedAt,
          authFailure: meta.authenticationFailed,
          error: failure,
          busy: false,
        ),
      );
    } on SchoolRequestCancelled {
      return;
    } catch (error) {
      if (!_live(token)) return;
      _publish(
        state.copyWith(
          error: ClassroomRecordsSync(classroomFeatureError(error)),
          authFailure: classroomAuthFailure(error),
          busy: false,
        ),
      );
    }
  }

  bool _live(CancelToken token) => _valid && !token.isCancelled;

  void _publish(ClassroomRecordsState next) {
    if (!_valid) return;
    _state = next;
    notifyListeners();
  }
}

class ClassroomRecordsState {
  const ClassroomRecordsState({
    this.records = const [],
    this.busy = true,
    this.error,
    this.authFailure = false,
    this.cachedAt = 0,
    this.queriedAt = 0,
    this.pageActive = false,
  });

  final List<ClassroomBorrowRecord> records;
  final bool busy;
  final ClassroomRecordsFailure? error;
  final bool authFailure;
  final int cachedAt;
  final int queriedAt;
  final bool pageActive;

  static const _keep = Object();

  ClassroomRecordsState copyWith({
    List<ClassroomBorrowRecord>? records,
    bool? busy,
    Object? error = _keep,
    bool? authFailure,
    int? cachedAt,
    int? queriedAt,
    bool? pageActive,
  }) => ClassroomRecordsState(
    records: records ?? this.records,
    busy: busy ?? this.busy,
    error: identical(error, _keep)
        ? this.error
        : error as ClassroomRecordsFailure?,
    authFailure: authFailure ?? this.authFailure,
    cachedAt: cachedAt ?? this.cachedAt,
    queriedAt: queriedAt ?? this.queriedAt,
    pageActive: pageActive ?? this.pageActive,
  );
}
