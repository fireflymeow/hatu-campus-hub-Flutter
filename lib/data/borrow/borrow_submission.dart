import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../core/borrow_submission_payload.dart';
import '../core/feature_response.dart';
import '../core/school_errors.dart';
import '../core/week_date.dart';
import 'borrow_journal.dart';
import 'borrow_protocol.dart';
import 'borrow_repository.dart';

typedef BorrowSubmit = Future<FeatureResponse> Function(
  Map<String, String> payload, {
  CancelToken? cancelToken,
});

/// 一次提交只写一次。code 1 接受，code 0 拒绝；其余都是未确认并保持锁。
/// 解锁分两步，且只存在内存里：先允许，再确认。进程重启后要从第一步重来。
class BorrowSubmission extends ChangeNotifier {
  BorrowSubmission({
    required this._repository,
    required this._journal,
    required this._submit,
    required this._onPending,
    required this._onAuthenticationFailure,
    required this._invalidateRecords,
    required this._generation,
    required this._currentAccount,
    DateTime Function()? now,
    WeekDate Function()? today,
  }) : _now = now ?? DateTime.now,
       _today = today ?? WeekDate.today;

  final BorrowRepository _repository;
  final BorrowJournal _journal;
  final BorrowSubmit _submit;
  final void Function(bool pending) _onPending;
  final Future<void> Function() _onAuthenticationFailure;
  final Future<void> Function() _invalidateRecords;
  final int Function() _generation;
  final String Function() _currentAccount;
  final DateTime Function() _now;
  final WeekDate Function() _today;

  String? _account;
  int? _accountGeneration;
  int? _revision;
  int _bindGeneration = 0;
  bool _armed = false;
  CancelToken? _submitToken;
  bool _disposed = false;
  BorrowConfirmation? _confirmation;
  BorrowDraft? _draft;
  String? _lastRejectionReason;

  String? get account => _account;
  bool get busy => _submitToken != null;
  bool get armed => _armed;
  bool get pending => _revision != null;
  BorrowConfirmation? get confirmation => _confirmation;
  BorrowDraft? get draft => _draft;
  String? get lastRejectionReason => _lastRejectionReason;

  Future<void> bindAccount(String account) async {
    final generation = _generation();
    if (_disposed ||
        (_account == account && _accountGeneration == generation)) {
      return;
    }
    final bind = ++_bindGeneration;
    _submitToken?.cancel();
    _submitToken = null;
    _account = account;
    _accountGeneration = generation;
    _armed = false;
    _confirmation = null;
    _draft = null;
    _revision = null;
    _lastRejectionReason = null;
    _notify();
    if (account.isEmpty) return;
    final revision = await _journal.revision(account);
    if (bind != _bindGeneration || !_live(generation, account)) return;
    _revision = revision;
    _notify();
  }

  Future<BorrowSetup> prepare(String roomId, {CancelToken? cancelToken}) {
    return _repository.loadSetup(roomId, token: cancelToken ?? CancelToken());
  }

  void editDraft(BorrowDraft draft) {
    _draft = draft;
    _confirmation = null;
    _notify();
  }

  void clearConfirmation() {
    if (_confirmation == null) return;
    _confirmation = null;
    _notify();
  }

  BorrowConfirmation confirmDraft(
    BorrowDraft draft,
    List<BorrowReviewer> reviewers,
  ) {
    final confirmation = BorrowConfirmation.create(
      draft,
      reviewers,
      today: _today(),
    );
    _draft = confirmation.draft;
    _confirmation = confirmation;
    _notify();
    return confirmation;
  }

  void armUnlock() {
    if (_revision == null || _armed) return;
    _armed = true;
    _notify();
  }

  Future<bool> confirmUnlock() async {
    final account = _account;
    final revision = _revision;
    if (!_armed || account == null || revision == null) return false;
    final generation = _generation();
    bool live() => _live(generation, account);
    if (!live()) return false;
    final bool cleared;
    try {
      cleared = await _journal.clear(account, revision, isCurrent: live);
    } on Object {
      // 落盘异常按未清除处理，但下面仍要按磁盘事实复查，免得内存锁卡死。
      return _settleUnlock(account, revision, live, cleared: false);
    }
    return _settleUnlock(account, revision, live, cleared: cleared);
  }

  Future<bool> _settleUnlock(
    String account,
    int revision,
    bool Function() live, {
    required bool cleared,
  }) async {
    if (!live() || _revision != revision) return false;
    _armed = false;
    if (!cleared) {
      // clear 说没清掉时磁盘上可能已经没有这把锁（例如重复清理）；跟着磁盘
      // 事实放开内存锁，防止极端换号竞态把内存锁永久卡住。
      final empty = await _journalEmpty(account);
      if (!empty || !live() || _revision != revision) {
        _notify();
        return false;
      }
    }
    _revision = null;
    _onPending(false);
    _notify();
    return true;
  }

  Future<bool> _journalEmpty(String account) async {
    try {
      return await _journal.revision(account) == null;
    } on Object {
      return false;
    }
  }

  Future<BorrowOutcome> submit() async {
    if (busy) throw const BorrowException(BorrowProblem.busy);
    final confirmation = _confirmation;
    final account = _account;
    if (confirmation == null) {
      throw const BorrowValidationException(BorrowInputProblem.invalidFields);
    }
    final generation = _generation();
    if (account == null || account.isEmpty || !_live(generation, account)) {
      throw const SchoolAuthenticationException();
    }
    if (_revision != null) throw const BorrowException(BorrowProblem.pending);
    final token = _submitToken = CancelToken();
    _lastRejectionReason = null;
    bool live() => !token.isCancelled && _live(generation, account);
    _notify();
    try {
      await _repository.verify(confirmation, token: token, isCurrent: live);
      if (!live()) throw const SchoolRequestCancelled();
      final revision = await _begin(account, live);
      if (!live()) throw const SchoolRequestCancelled();
      _revision = revision;
      _armed = false;
      _onPending(true);
      if (!live()) throw const SchoolRequestCancelled();
      try {
        await _submit(confirmation.payload, cancelToken: token);
        return await _accept(account, revision, live);
      } on BorrowRejectedException catch (error) {
        if (!live()) return BorrowOutcome.unconfirmed;
        if (!await _clearKnown(account, revision, live) || !live()) {
          return BorrowOutcome.unconfirmed;
        }
        if (error.authentication) {
          await _onAuthenticationFailure();
          return BorrowOutcome.authenticationRejected;
        }
        final reason = error.reason?.trim();
        _lastRejectionReason = reason == null || reason.isEmpty ? null : reason;
        return BorrowOutcome.rejected;
      } on SchoolRequestCancelled {
        return BorrowOutcome.unconfirmed;
      } on Exception {
        return BorrowOutcome.unconfirmed;
      }
    } finally {
      if (identical(_submitToken, token)) {
        _submitToken = null;
        if (live()) {
          if (identical(_confirmation, confirmation)) _confirmation = null;
          _notify();
        }
      }
    }
  }

  Future<BorrowOutcome> _accept(
    String account,
    int revision,
    bool Function() live,
  ) async {
    if (!live()) return BorrowOutcome.unconfirmed;
    try {
      await _invalidateRecords();
    } on Object {
      // 缓存没清掉也不能把已经知道的结果留在锁里。
    }
    if (!live()) return BorrowOutcome.unconfirmed;
    if (!await _clearKnown(account, revision, live) || !live()) {
      return BorrowOutcome.unconfirmed;
    }
    return BorrowOutcome.accepted;
  }

  Future<int> _begin(String account, bool Function() live) async {
    try {
      final revision = await _journal.begin(
        account,
        _now().millisecondsSinceEpoch,
        isCurrent: live,
      );
      if (revision != null) return revision;
    } on SchoolRequestCancelled {
      rethrow;
    } on Exception {
      throw const BorrowException(BorrowProblem.storage);
    }
    final existing = await _journal.revision(account);
    if (existing != null && live()) {
      _revision = existing;
      _onPending(true);
      throw const BorrowException(BorrowProblem.pending);
    }
    throw const SchoolRequestCancelled();
  }

  Future<bool> _clearKnown(
    String account,
    int revision,
    bool Function() live,
  ) async {
    final bool cleared;
    try {
      cleared = await _journal.clear(account, revision, isCurrent: live);
    } on Object {
      // 清锁失败时存储里仍留着锁，按未确认处理。
      return false;
    }
    if (!cleared || !live() || _revision != revision) return false;
    _revision = null;
    _onPending(false);
    return true;
  }

  bool _live(int generation, String account) =>
      !_disposed &&
      _accountGeneration == generation &&
      _generation() == generation &&
      _account == account &&
      _currentAccount() == account;

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _submitToken?.cancel();
    super.dispose();
  }
}
