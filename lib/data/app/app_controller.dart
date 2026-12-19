import 'dart:async';

import 'package:dio/dio.dart';

import '../core/feature_cache.dart';
import '../core/feature_response.dart';
import '../core/response_meta.dart';
import '../core/school_api.dart';
import '../core/school_endpoints.dart';
import '../core/school_errors.dart';
import '../core/school_parser.dart';
import '../core/school_session.dart';
import '../core/semester_importer.dart';
import '../core/student_profile.dart';
import '../core/week_date.dart';
import '../core/week_timetable.dart';
import '../login/school_browser_cleaner.dart';
import '../reminder/reminder_controller.dart';
import '../reminder/reminder_timetable_target.dart';
import '../security/credential_vault.dart';
import '../security/session_vault.dart';
import 'app_state.dart';
import 'app_store.dart';
import 'feature_reader.dart';
import 'automatic_refresh_policy.dart';

typedef _Scope = ({
  String account,
  int generation,
  int revision,
  CancelToken token,
});

typedef SchoolLogin = Future<SchoolSession> Function(
  String account,
  String password, {
  CancelToken? cancelToken,
});

typedef SchoolFeatureRead = Future<FeatureResponse> Function(
  String path,
  SchoolSession session, {
  Map<String, String> params,
  CancelToken? cancelToken,
});

typedef AccountAction = Future<void> Function(String account);

typedef SchoolBorrowSubmit = Future<FeatureResponse> Function(
  SchoolSession session,
  Map<String, String> payload, {
  CancelToken? cancelToken,
});

class AppController implements FeatureReader {
  AppController({
    required this._store,
    required this._sessions,
    required this._credentials,
    SchoolApi api = const SchoolApi(),
    SchoolDataSource? source,
    SemesterImporter? importer,
    SchoolLogin? login,
    SchoolFeatureRead? requestFeature,
    DateTime Function()? now,
    this.onSuccessfulSync,
    this.onRestoreAccount,
    this.onClearAccount,
    this.schoolBrowserCleaner,
    this.schoolBrowserOrigins = const [],
    this.hasPendingBorrow,
    this.reminders,
    this.schoolLoginEnabled = true,
    SchoolSession? resumedSession,
  }) : _session = resumedSession,
       _source = source ?? api,
       _importer = importer ?? SemesterImporter(source ?? api, now: now),
       _login = login ?? api.login,
       _readFeature = requestFeature ?? api.readFeature,
       _submitBorrow = api.submitBorrow,
       _now = now ?? DateTime.now;

  final AppStore _store;
  final SessionVault _sessions;
  final CredentialVault _credentials;
  final SchoolDataSource _source;
  final SemesterImporter _importer;
  final SchoolLogin _login;
  final SchoolFeatureRead _readFeature;
  final SchoolBorrowSubmit _submitBorrow;
  final DateTime Function() _now;
  final AccountAction? onSuccessfulSync;
  final AccountAction? onRestoreAccount;
  final AccountAction? onClearAccount;
  final SchoolBrowserOriginCleaner? schoolBrowserCleaner;
  final List<String> schoolBrowserOrigins;
  final Future<bool> Function(String account)? hasPendingBorrow;
  final ReminderController? reminders;

  final _changes = StreamController<AppState>.broadcast();
  final _restored = Completer<void>();
  AppState _state = const AppState();
  AppState get state => _state;
  Stream<AppState> get changes => _changes.stream;

  final bool schoolLoginEnabled;
  SchoolSession? _session;
  SchoolSession? get resumableSession => _session;
  CancelToken _generationToken = CancelToken();
  CancelToken? _profileToken;
  int _generation = 0;
  @override
  int get featureGeneration => _generation;
  bool get accountTransitioning => _transitioning;
  final _featureTokens = <CancelToken>[];
  int _revision = 0;
  int _credentialRevision = 0;
  int _timetableRevision = 0;
  int? _lastAutoLoginAttemptAt;
  bool _transitioning = false;
  bool _disposed = false;
  String? _pendingPassword;
  Set<int> _retryWeeks = const {};
  Future<void> _writes = Future.value();
  Future<void>? _startup;
  Future<bool>? _work;
  Future<bool>? _renewal;
  Future<void>? _profileWork;
  Future<void>? _transition;
  SchoolSession? _sessionProbeSession;
  Future<Exception>? _sessionProbe;

  _Scope get _scope => (
    account: state.account,
    generation: _generation,
    revision: _revision,
    token: _generationToken,
  );

  bool _sameGeneration(_Scope scope) =>
      !_disposed && scope.generation == _generation && !scope.token.isCancelled;

  bool _current(_Scope scope) =>
      _sameGeneration(scope) &&
      scope.revision == _revision &&
      scope.account == state.account;

  bool _active(_Scope scope, SchoolSession session) =>
      _current(scope) && identical(_session, session);

  void _check(bool current) {
    if (!current) throw const SchoolRequestCancelled();
  }

  void _emit(AppState next) {
    if (_disposed) return;
    _state = next;
    _changes.add(next);
    if (!next.restoring && !_restored.isCompleted) _restored.complete();
  }

  Future<T> _serialize<T>(Future<T> Function() write) {
    final result = _writes.then((_) => write());
    _writes = result.then<void>((_) {}, onError: (Object _, StackTrace _) {});
    return result;
  }

  Future<T> _request<T>(CancelToken token, Future<T> Function() call) async {
    _check(!token.isCancelled);
    return Future.any([
      call(),
      token.whenCancel.then<T>((_) => throw const SchoolRequestCancelled()),
    ]);
  }

  Future<void> initialize() => _startup ??= _restore();

  Future<void> _restore() async {
    final startup = _scope;
    try {
      await _serialize(() async {
        _check(_sameGeneration(startup));
        final account = schoolLoginEnabled ? await _store.activeAccount() : '';
        _check(_sameGeneration(startup));
        if (account.isNotEmpty) {
          final token = await _sessions.load(account);
          final (restored, revision) = await _loadAccount(account);
          _check(_sameGeneration(startup));
          _timetableRevision = revision;
          final resumed = _session?.account == account ? _session : null;
          _session =
              resumed ??
              (token == null
                  ? null
                  : SchoolSession(
                      account: account,
                      token: token,
                      profile:
                          restored.profile ?? StudentProfile(account: account),
                    ));
          _emit(
            restored.copyWith(
              restoring: false,
              authenticated: _session != null,
              requiresLogin: _session == null,
              sessionSaved: token != null && token == _session?.token,
            ),
          );
          await onRestoreAccount?.call(account);
          await reminders?.restoreAccount(account);
        } else {
          _session = null;
          _emit(const AppState(restoring: false));
          await reminders?.restoreAccount('');
        }
      });
    } on Object {
      if (_sameGeneration(startup)) {
        _emit(state.copyWith(restoring: false, issue: AppIssue.restoreFailed));
      }
    }
    if (!_sameGeneration(startup) || state.account.isEmpty) return;
    final renewed = await renewSession();
    if (_sameGeneration(startup)) await refresh(force: renewed);
  }

  Future<(AppState, int)> _loadAccount(String account) async {
    // 三项只读操作共享账号和串行边界。全部结束后仍按原顺序传播首个错误。
    Future<bool> readPending() async =>
        await hasPendingBorrow?.call(account) ?? false;
    final (snapshot, pending, success) =
        await (
          _store.timetable.snapshot(account),
          readPending(),
          _store.lastSuccess(account),
        ).wait.onError<ParallelWaitError>((error, stack) {
          final (timetable, borrow, sync) =
              error.errors as (AsyncError?, AsyncError?, AsyncError?);
          final first = timetable ?? borrow ?? sync;
          if (first == null) Error.throwWithStackTrace(error, stack);
          Error.throwWithStackTrace(first.error, first.stackTrace);
        });
    final tables = snapshot.data?.timetables ?? const <int, WeekTimetable>{};
    final current = _weekForToday(tables);
    final maximum = tables.isEmpty ? 0 : tables.values.first.maxWeek;
    final weeks =
        snapshot.data?.schoolWeeks ??
        List<int>.unmodifiable(List.generate(maximum, (i) => i + 1));
    final restored = AppState(
      account: account,
      restoring: false,
      profile: snapshot.data?.profile,
      semesterId: snapshot.data?.semesterId ?? '',
      timetables: tables,
      availableWeeks: weeks,
      currentWeek: current,
      selectedWeek: current ?? (tables.isEmpty ? 1 : tables.keys.first),
      lastSuccessAt: success,
      borrowSubmissionPending: pending,
    );
    return (restored, snapshot.revision);
  }

  int? _weekForToday(Map<int, WeekTimetable> tables) {
    final today = WeekDate.today(_now());
    for (final table in tables.values) {
      if (table.dates.contains(today)) return table.week;
    }
    return null;
  }

  void setBorrowSubmissionPending(bool pending) {
    if (_disposed || state.borrowSubmissionPending == pending) return;
    _emit(state.copyWith(borrowSubmissionPending: pending));
  }

  /// code 0 且文案指向登录失效时清锁，并按只读请求的认证失败同样丢掉会话。
  Future<void> noteBorrowAuthenticationFailure() async {
    final scope = _scope;
    final session = _session;
    if (session == null) {
      if (_current(scope)) {
        _emit(state.copyWith(authenticated: false, requiresLogin: true));
      }
      return;
    }
    await _expire(scope, session, isCurrent: () => _current(scope));
  }

  Future<FeatureResponse> submitBorrow(
    Map<String, String> payload, {
    CancelToken? cancelToken,
  }) async {
    final scope = _scope;
    final session = _session;
    if (_disposed || session == null || session.account != state.account) {
      throw const SchoolAuthenticationException();
    }
    final token = cancelToken ?? CancelToken();
    _check(!_transitioning && !token.isCancelled);
    _featureTokens.add(token);
    bool active() => !token.isCancelled && _active(scope, session);
    try {
      final response = await _request(
        token,
        () => _submitBorrow(session, payload, cancelToken: token),
      );
      _check(active());
      return response;
    } on BorrowRejectedException {
      _check(active());
      rethrow;
    } finally {
      _featureTokens.remove(token);
    }
  }

  void selectWeek(int week) {
    if (state.availableWeeks.contains(week)) {
      _emit(state.copyWith(selectedWeek: week, reminderTarget: null));
    }
  }

  void today() {
    final current = _weekForToday(state.timetables) ?? state.currentWeek;
    _emit(
      state.copyWith(
        currentWeek: current,
        selectedWeek: current ?? state.selectedWeek,
        todayNavigationVersion: state.todayNavigationVersion + 1,
        reminderTarget: null,
      ),
    );
  }

  Future<bool> openReminderPayload(Map<Object?, Object?> payload) async {
    final target = ReminderTimetableTarget.parse(payload);
    if (target == null) return false;
    final generation = _generation;
    if (state.restoring) {
      unawaited(initialize());
      await _restored.future;
    }
    if (_disposed ||
        _transitioning ||
        generation != _generation ||
        state.semesterId != target.semesterId ||
        !state.availableWeeks.contains(target.week) ||
        !target.matches(
          state.account,
          state.timetables.values,
          keyFor: _store.reminders.courseAccountKey,
        )) {
      return false;
    }
    _emit(state.copyWith(selectedWeek: target.week, reminderTarget: target));
    return true;
  }

  void setWebLoginOpen(bool open) =>
      _emit(state.copyWith(webLoginOpen: open && schoolLoginEnabled));

  Future<bool> renewSession() {
    if (_renewal case final pending?) return pending;
    if (_disposed || _transitioning || _work != null || state.account.isEmpty) {
      return Future.value(false);
    }
    final scope = _scope;
    late final Future<bool> pending;
    pending = _renew(scope).whenComplete(() {
      if (identical(_renewal, pending)) _renewal = null;
    });
    return _renewal = pending;
  }

  Future<bool> _renew(_Scope scope) async {
    final credentials = _credentialRevision;
    bool current() => _current(scope) && credentials == _credentialRevision;
    _emit(state.copyWith(syncing: true, error: null, issue: null));
    var revision = scope.revision;
    try {
      final password = await _serialize(() async {
        _check(current());
        return _credentials.load(scope.account);
      });
      _check(current());
      if (password == null) {
        _emit(state.copyWith(credentialsSaved: false));
        return false;
      }
      _lastAutoLoginAttemptAt = _now().millisecondsSinceEpoch;
      _emit(state.copyWith(credentialsSaved: true));
      final next = await _request(scope.token, () {
        return _login(scope.account, password, cancelToken: scope.token);
      });
      _check(next.account == scope.account && current());
      await _serialize(() async {
        _check(current());
        final saved = await _sessions.save(next.account, next.token);
        _check(current());
        _session = next;
        revision = ++_revision;
        _emit(
          state.copyWith(
            authenticated: true,
            requiresLogin: false,
            sessionSaved: saved,
            issue: saved ? null : AppIssue.storageFailed,
          ),
        );
      });
      return true;
    } on SchoolRequestCancelled {
      return false;
    } on Object catch (error) {
      if (!current()) return false;
      // 登录信封返回业务失败码（SchoolLoginException）时与认证异常一并失效当前会话。
      if (error is SchoolAuthenticationException ||
          error is SchoolLoginException) {
        try {
          await _serialize(() async {
            _check(current());
            _session = null;
            _emit(
              state.copyWith(
                authenticated: false,
                requiresLogin: true,
                sessionSaved: false,
                credentialsSaved: false,
                issue: AppIssue.automaticLoginRejected,
              ),
            );
            await Future.wait([_credentials.clear(), _sessions.clear()]);
          });
        } on Object {
          if (_current(scope)) {
            _emit(state.copyWith(issue: AppIssue.storageFailed));
          }
        }
      } else {
        _emit(state.copyWith(issue: AppIssue.automaticLoginFailed));
      }
      return false;
    } finally {
      if (_current((
        account: scope.account,
        generation: scope.generation,
        revision: revision,
        token: scope.token,
      ))) {
        _emit(state.copyWith(syncing: false));
      }
    }
  }

  Future<void> refresh({bool force = false}) async {
    if (!schoolLoginEnabled || _disposed || state.restoring || _transitioning) {
      return;
    }
    final scope = _scope;
    if (_work case final pending?) {
      final ran = await pending;
      if (force && !ran && _current(scope)) await refresh(force: true);
      return;
    }
    if (_renewal != null) return;
    final session = _session;
    if (session == null) {
      if (force) {
        _emit(state.copyWith(webLoginOpen: true, requiresLogin: true));
      } else if (state.credentialsSaved &&
          (_lastAutoLoginAttemptAt == null ||
              _now().millisecondsSinceEpoch - _lastAutoLoginAttemptAt! >=
                  120000)) {
        if (await renewSession()) await refresh(force: true);
      }
      return;
    }
    late final Future<bool> pending;
    pending = _refresh(scope, session, force).whenComplete(() {
      if (identical(_work, pending)) _work = null;
    });
    _work = pending;
    await pending;
  }

  Future<bool> _refresh(_Scope scope, SchoolSession session, bool force) async {
    var ran = false;
    try {
      final admitted = await _serialize(() async {
        _check(_active(scope, session));
        final last = await _store.lastAttempt(scope.account);
        _check(_active(scope, session));
        final now = _now().millisecondsSinceEpoch;
        if (!force) {
          final intervalMinutes = await _store.timetableSyncIntervalMinutes();
          _check(_active(scope, session));
          if (!AutomaticRefreshPolicy.isDue(
            now,
            last,
            intervalMinutes: intervalMinutes,
          )) {
            return false;
          }
        }
        await _store.recordAttempt(scope.account, now);
        return true;
      });
      if (admitted && _active(scope, session)) {
        ran = true;
        _emit(
          state.copyWith(
            syncing: true,
            error: null,
            issue: null,
            progress: null,
          ),
        );
        await _sync(scope, session);
      }
    } on SchoolRequestCancelled {
      // 换号和退出由新代负责发布状态。
    } on SchoolAuthenticationException catch (error) {
      if (_active(scope, session)) {
        await _expire(scope, session, syncError: error);
      }
    } on Object catch (error) {
      if (_current(scope)) _emit(state.copyWith(error: error));
    } finally {
      if (_current(scope) && state.syncing) {
        _emit(state.copyWith(syncing: false));
      }
    }
    return ran;
  }

  Future<void> _sync(_Scope scope, SchoolSession session) async {
    _profileToken?.cancel();
    final cached = await _serialize(() async {
      _check(_active(scope, session));
      final snapshot = await _store.timetable.snapshot(scope.account);
      _check(_active(scope, session));
      _timetableRevision = snapshot.revision;
      return snapshot.data;
    });
    final profileToken = _profileToken = CancelToken();
    _profileWork = _refreshProfile(scope, session, profileToken);
    final batch = <WeekTimetable>[];
    final retrieved = <int>{};
    var first = true;
    var knownWeeks = state.availableWeeks;
    final priority = knownWeeks.toList()
      ..sort((a, b) {
        int rank(int week) => !state.timetables.containsKey(week)
            ? 0
            : _retryWeeks.contains(week)
            ? 1
            : 2;
        final comparison = rank(a).compareTo(rank(b));
        if (comparison != 0) return comparison;
        final byAge = (state.timetables[a]?.syncedAt ?? 0).compareTo(
          state.timetables[b]?.syncedAt ?? 0,
        );
        return byAge == 0 ? a.compareTo(b) : byAge;
      });

    Future<void> flush() async {
      if (batch.isEmpty) return _writes;
      final writing = batch.toList();
      batch.clear();
      await _serialize(() async {
        final snapshot = await _store.commitTimetable(
          scope.account,
          _timetableRevision,
          () => _active(scope, session),
          _store.timetable.batchUpdate(writing),
        );
        _check(_active(scope, session));
        _timetableRevision = snapshot.revision;
        final tables = snapshot.data!;
        final latest = writing.last;
        _emit(
          state.copyWith(
            semesterId: tables.semesterId,
            timetables: tables.timetables,
            currentWeek: latest.currentWeek,
            selectedWeek: first && state.timetables.isEmpty
                ? latest.week
                : state.selectedWeek,
          ),
        );
      });
    }

    try {
      final result = await _importer.import(
        session,
        cancelToken: scope.token,
        selectedWeek: () => state.selectedWeek,
        priorityWeeks: priority,
        cachedWeeks: switch (cached?.schoolWeeks) {
          final weeks? => (semesterId: cached!.semesterId, weeks: weeks),
          null => null,
        },
        onTable: (table) async {
          _check(_active(scope, session));
          retrieved.add(table.week);
          batch.add(table);
          if (first || batch.length == 4) await flush();
          first = false;
        },
        onWeeks: (weeks) {
          _check(_active(scope, session));
          knownWeeks = weeks;
          _emit(
            state.copyWith(
              availableWeeks: weeks,
              selectedWeek: weeks.contains(state.selectedWeek)
                  ? state.selectedWeek
                  : weeks.first,
            ),
          );
        },
        onSchoolWeeks: (semester, weeks) => _serialize(() async {
          final snapshot = await _store.commitTimetable(
            scope.account,
            _timetableRevision,
            () => _active(scope, session),
            _store.timetable.schoolWeeksUpdate(semester, weeks),
          );
          _check(_active(scope, session));
          _timetableRevision = snapshot.revision;
          final tables = snapshot.data!.timetables;
          if (tables.length != state.timetables.length) {
            _emit(state.copyWith(timetables: tables));
          }
        }),
        onProgress: (progress) {
          _check(_active(scope, session));
          _emit(state.copyWith(progress: progress));
        },
        flush: flush,
      );
      await _serialize(() async {
        _check(_active(scope, session));
        final now = _now().millisecondsSinceEpoch;
        await _store.recordSuccess(
          scope.account,
          now,
          _timetableRevision,
          () => _active(scope, session),
        );
        _check(_active(scope, session));
        _emit(state.copyWith(lastSuccessAt: now, progress: result));
        await onSuccessfulSync?.call(scope.account);
        await reminders?.onSuccessfulSync(scope.account);
      });
    } on SchoolAuthenticationException {
      // 保留认证失败前已经拿到的合法尾批，退出或换号时写入门会拒绝提交。
      if (_active(scope, session)) await flush();
      rethrow;
    } finally {
      if (_current(scope)) {
        _retryWeeks = knownWeeks.toSet().difference(retrieved);
      }
    }
  }

  Future<void> _refreshProfile(
    _Scope scope,
    SchoolSession session,
    CancelToken token,
  ) async {
    bool current() => !token.isCancelled && _active(scope, session);
    try {
      final profile = await _request(
        token,
        () => _source.profile(session, cancelToken: token),
      );
      await _serialize(() async {
        _check(current());
        final snapshot = await _store.commitTimetable(
          scope.account,
          _timetableRevision,
          current,
          _store.timetable.profileUpdate(scope.account, profile),
        );
        _check(current());
        _timetableRevision = snapshot.revision;
        _emit(state.copyWith(profile: snapshot.data?.profile));
      });
    } on Object {
      // 资料更新独立于课表，失败时保留上次资料。
    }
  }

  Future<void> _expire(
    _Scope scope,
    SchoolSession session, {
    Object? syncError,
    bool Function()? isCurrent,
  }) async {
    try {
      await _serialize(() async {
        if (!_active(scope, session) || !(isCurrent?.call() ?? true)) return;
        _session = null;
        _sessionProbe = null;
        _sessionProbeSession = null;
        _profileToken?.cancel();
        _pendingPassword = null;
        _emit(
          state.copyWith(
            authenticated: false,
            requiresLogin: true,
            sessionSaved: false,
            saveCredentialPrompt: false,
            error: syncError ?? state.error,
          ),
        );
        await _sessions.clear();
      });
    } on Object {
      if (_current(scope)) _emit(state.copyWith(issue: AppIssue.storageFailed));
    }
  }

  Future<void> importFromWeb(String rawAccount, String password) {
    final account = rawAccount.trim();
    if (!schoolLoginEnabled || account.isEmpty || password.isEmpty) {
      return Future.value();
    }
    return _changeAccount((scope) async {
      final next = await _request(scope.token, () {
        return _login(account, password, cancelToken: scope.token);
      });
      _check(next.account == account && _sameGeneration(scope));
      await _serialize(() async {
        _check(_sameGeneration(scope));
        final previous = await _store.activeAccount();
        _check(_sameGeneration(scope));
        final switching = previous.isNotEmpty && previous != account;
        final (restored, revision) = await _loadAccount(account);
        final saved = !switching && await _sessions.load(account) != null;
        final credentialsSaved =
            !switching && await _credentials.load(account) != null;
        _check(_sameGeneration(scope));
        await _store.setActiveAccount(account);
        // 后续换号会等待本次交接，活动账号落库后先让内存跟随。
        final sameAccount = state.account == account;
        _session = next;
        _revision++;
        _timetableRevision = revision;
        if (_sameGeneration(scope)) _pendingPassword = password;
        _emit(
          restored.copyWith(
            authenticated: true,
            syncing: true,
            profile: restored.profile ?? next.profile,
            sessionSaved: saved,
            credentialsSaved: credentialsSaved,
            selectedWeek: sameAccount
                ? state.selectedWeek
                : restored.selectedWeek,
          ),
        );
        if (switching) {
          try {
            await _clearAccount(previous);
          } on Object catch (error) {
            if (_sameGeneration(scope)) {
              _emit(
                state.copyWith(error: error, issue: AppIssue.storageFailed),
              );
            }
          }
        }
        await onRestoreAccount?.call(account);
        await reminders?.restoreAccount(account);
      });
      _check(_sameGeneration(scope));
      final current = _scope;
      try {
        // Web 登录完成后的首轮同步直接导入课表，后续刷新再记录尝试时间戳。
        await _sync(current, next);
      } on SchoolAuthenticationException catch (error) {
        await _expire(current, next, syncError: error);
      } finally {
        if (_active(current, next) && _pendingPassword != null) {
          _emit(state.copyWith(saveCredentialPrompt: true));
        }
      }
    });
  }

  Future<void> logout() => _changeAccount((scope) async {
    await _serialize(() async {
      _check(_sameGeneration(scope));
      _session = null;
      _emit(
        state.copyWith(
          authenticated: false,
          requiresLogin: state.account.isNotEmpty,
          sessionSaved: false,
          credentialsSaved: false,
        ),
      );
      final account = await _store.activeAccount();
      await _clearAccount(account);
      await _store.setActiveAccount('');
      _emit(const AppState(restoring: false, syncing: true));
      // 活动账号已空或与 owner 失配时，上面的按账号清理碰不到残留闹钟。
      await reminders?.restoreAccount('');
    });
  }, logout: true);

  Future<void> _clearAccount(String account) async {
    Future<void> ignoreFailure(Future<void> Function() action) async {
      try {
        await action();
      } on Object {
        // WebView 等外部清理超时或异常不得中断登出与切号后的状态重置。
      }
    }

    await Future.wait([
      _sessions.clear(),
      _credentials.clear(),
      if (account.isNotEmpty) _store.clearAccount(account),
      if (account.isNotEmpty && onClearAccount != null)
        ignoreFailure(() => onClearAccount!(account)),
      if (schoolBrowserCleaner != null)
        ignoreFailure(
          () => schoolBrowserCleaner!.clearSchoolOrigins(
            extraOrigins: schoolBrowserOrigins,
          ),
        ),
      if (account.isNotEmpty && reminders != null)
        reminders!.clearAccount(account),
    ]);
  }

  Future<void> _changeAccount(
    Future<void> Function(_Scope scope) change, {
    bool logout = false,
  }) {
    if (_disposed) return Future.value();
    final previous = [
      _transition,
      _work,
      _profileWork,
      _renewal,
    ].nonNulls.toList();
    _generation++;
    _generationToken.cancel();
    for (final token in _featureTokens) {
      token.cancel();
    }
    _featureTokens.clear();
    _generationToken = CancelToken();
    _profileToken?.cancel();
    _work = null;
    _profileWork = null;
    _renewal = null;
    _sessionProbe = null;
    _sessionProbeSession = null;
    _retryWeeks = const {};
    _lastAutoLoginAttemptAt = null;
    _pendingPassword = null;
    _transitioning = true;
    final scope = _scope;
    _emit(
      state.copyWith(
        restoring: false,
        syncing: true,
        webLoginOpen: false,
        saveCredentialPrompt: false,
        progress: null,
        error: null,
        issue: null,
      ),
    );
    Future<void> run() async {
      try {
        await Future.wait(previous);
        _check(_sameGeneration(scope));
        await change(scope);
      } on SchoolRequestCancelled {
        // 更新后的代负责继续处理。
      } on Object catch (error) {
        if (_sameGeneration(scope)) {
          _emit(
            state.copyWith(
              error: error,
              issue: logout ? AppIssue.storageFailed : null,
            ),
          );
        }
      } finally {
        if (_sameGeneration(scope)) {
          _transitioning = false;
          _transition = null;
          _emit(state.copyWith(syncing: false));
        }
      }
    }

    return _transition = run();
  }

  Future<void> resolveSaveCredentials(bool save) async {
    if (!state.saveCredentialPrompt) return;
    final session = _session;
    final password = _pendingPassword;
    final scope = _scope;
    dismissCredentialPrompt();
    if (session == null || password == null) return;
    if (!save) return disableAutoUpdate();
    try {
      await _serialize(() async {
        _check(_active(scope, session) && !_transitioning);
        final saved = await _credentials.save(scope.account, password);
        if (!_active(scope, session)) return;
        final tokenSaved = await _sessions.save(scope.account, session.token);
        if (!_active(scope, session)) return;
        _emit(
          state.copyWith(
            credentialsSaved: saved,
            sessionSaved: tokenSaved,
            issue: !saved
                ? AppIssue.passwordSaveFailed
                : !tokenSaved
                ? AppIssue.storageFailed
                : null,
          ),
        );
      });
    } on SchoolRequestCancelled {
      // 作答失效，不更新下一代。
    }
  }

  void dismissCredentialPrompt() {
    _pendingPassword = null;
    _emit(state.copyWith(saveCredentialPrompt: false, issue: null));
  }

  Future<bool> saveCredentials(String password) async {
    if (_transitioning || _disposed) return false;
    final account = state.account.trim();
    if (account.isEmpty || password.isEmpty) return false;
    final scope = _scope;
    final session = _session;
    _credentialRevision++;
    try {
      return await _serialize(() async {
        _check(_current(scope) && !_transitioning);
        final saved = await _credentials.save(account, password);
        if (!_current(scope)) return false;
        var tokenSaved = state.sessionSaved;
        if (saved && session != null && identical(_session, session)) {
          tokenSaved = await _sessions.save(account, session.token);
          if (!_current(scope)) return false;
        }
        _emit(
          state.copyWith(
            credentialsSaved: saved,
            sessionSaved: tokenSaved,
            issue: !saved
                ? AppIssue.passwordSaveFailed
                : !tokenSaved && session != null
                ? AppIssue.storageFailed
                : null,
          ),
        );
        return saved;
      });
    } on SchoolRequestCancelled {
      return false;
    } on Object {
      if (_current(scope)) {
        _emit(state.copyWith(issue: AppIssue.passwordSaveFailed));
      }
      return false;
    }
  }

  Future<void> disableAutoUpdate() async {
    if (_transitioning || _disposed) return;
    final scope = _scope;
    _credentialRevision++;
    try {
      await _serialize(() async {
        _check(_current(scope));
        await Future.wait([_credentials.clear(), _sessions.clear()]);
        if (_current(scope)) {
          _emit(state.copyWith(credentialsSaved: false, sessionSaved: false));
        }
      });
    } on SchoolRequestCancelled {
      // 作答失效，不更新下一代。
    } on Object {
      if (_current(scope)) _emit(state.copyWith(issue: AppIssue.storageFailed));
    }
  }

  @override
  Future<FeatureResponse?> cachedFeature(
    String path,
    Map<String, String> params, {
    required ValidateFeature validate,
  }) async {
    final scope = _scope;
    _check(!_transitioning && _current(scope));
    if (scope.account.isEmpty) return null;
    final key = FeatureCacheKey(scope.account, path, params);
    final response = await _store.features.load(key, validate: validate);
    _check(_current(scope));
    return response;
  }

  @override
  Future<FeatureResponse> requestFeature(
    String path,
    Map<String, String> params, {
    required ValidateFeature validate,
    CancelToken? cancelToken,
    bool allowFallback = true,
  }) async {
    final scope = _scope;
    _check(!_transitioning && _current(scope));
    final session = _session;
    if (session == null) throw const SchoolAuthenticationException();
    final key = FeatureCacheKey(scope.account, path, params);
    final token = cancelToken ?? CancelToken();
    _featureTokens.add(token);
    bool active() => !token.isCancelled && _active(scope, session);
    try {
      FeatureCacheVersion? version;
      try {
        version = await _store.features.version(key);
      } on Object {
        // 读不到版本时仍可在线查询，但无法安全更新缓存。
      }
      _check(active());
      try {
        final response = await _request(token, () {
          if (path == SchoolEndpoints.accountProfile) {
            return _readAccountProfile(session, token);
          }
          return _readFeature(
            path,
            session,
            params: key.params,
            cancelToken: token,
          );
        });
        _check(active());
        validate(response.body);
        final expectedVersion = version;
        if (expectedVersion != null &&
            response.meta.cachedAt == 0 &&
            !response.meta.refreshFailed) {
          try {
            await _serialize(
              () => _store.features.save(
                key,
                response,
                validate: validate,
                expectedVersion: expectedVersion,
                isCurrent: active,
              ),
            );
          } on Object {
            // 保留在线结果及先前缓存。
          }
        }
        _check(active());
        return response;
      } on Exception catch (error) {
        _check(!token.isCancelled && _current(scope));
        var resolvedError = error;
        if (error is SchoolAuthenticationException &&
            error.requiresSessionProbe &&
            path != SchoolEndpoints.sessionProbePath) {
          resolvedError = await _verifySessionAfterUnauthorized(
            scope,
            session,
            token,
          );
          _check(!token.isCancelled && _current(scope));
        }
        if (resolvedError is SchoolAuthenticationException) {
          await _expire(scope, session, isCurrent: () => !token.isCancelled);
        }
        _check(!token.isCancelled && _current(scope));
        if (allowFallback &&
            path != '/student/termGPA' &&
            (resolvedError is SchoolAuthenticationException ||
                resolvedError is SchoolRateLimitException ||
                resolvedError is SchoolNetworkException)) {
          final cached = await _store.features.load(key, validate: validate);
          _check(!token.isCancelled && _current(scope));
          if (cached != null) {
            return FeatureResponse(
              cached.body,
              meta: ResponseMeta(
                cachedAt: cached.meta.cachedAt,
                authenticationFailed:
                    resolvedError is SchoolAuthenticationException,
                refreshFailed: true,
              ),
            );
          }
        }
        throw resolvedError;
      }
    } finally {
      _featureTokens.remove(token);
    }
  }

  Future<Exception> _verifySessionAfterUnauthorized(
    _Scope scope,
    SchoolSession session,
    CancelToken token,
  ) async {
    if (!_active(scope, session)) {
      if (_current(scope) && _session == null) {
        return const SchoolAuthenticationException();
      }
      throw const SchoolRequestCancelled();
    }
    Future<Exception> probe;
    if (_sessionProbe != null && identical(_sessionProbeSession, session)) {
      probe = _sessionProbe!;
    } else {
      late final Future<Exception> created;
      created = _runSessionProbe(scope, session).whenComplete(() {
        if (identical(_sessionProbe, created)) {
          _sessionProbe = null;
          _sessionProbeSession = null;
        }
      });
      _sessionProbeSession = session;
      _sessionProbe = created;
      probe = created;
    }
    final resolved = await _request(token, () => probe);
    if (!_active(scope, session)) {
      if (_current(scope) && !identical(_session, session)) {
        return const SchoolAuthenticationException();
      }
      throw const SchoolRequestCancelled();
    }
    return resolved;
  }

  Future<Exception> _runSessionProbe(
    _Scope scope,
    SchoolSession session,
  ) async {
    try {
      // 直接调用底层 _readFeature，禁止再经 requestFeature 递归触发探测。
      final response = await _request(
        scope.token,
        () => _readFeature(
          SchoolEndpoints.sessionProbePath,
          session,
          params: const {},
          cancelToken: scope.token,
        ),
      );
      if (!SchoolParser.isSuccess(response.body)) {
        final detail = SchoolParser.message(response.body);
        if (SchoolParser.isAuthenticationMessage(detail)) {
          return const SchoolAuthenticationException();
        }
      }
      return const SchoolResponseException.unavailable();
    } on SchoolAuthenticationException {
      return const SchoolAuthenticationException();
    } on SchoolRequestCancelled {
      return const SchoolRequestCancelled();
    } on Exception catch (error) {
      return error;
    }
  }

  Future<FeatureResponse> _readAccountProfile(
    SchoolSession session,
    CancelToken token,
  ) async {
    final profile = await _source.profile(session, cancelToken: token);
    if (profile.account != session.account) {
      throw const SchoolResponseException(
        SchoolResponseProblem.profileMismatch,
      );
    }
    return FeatureResponse({
      'code': '1',
      'data': {
        'studentID': profile.account,
        'name': profile.name,
        'school': profile.school,
        'academy': profile.department,
        'majorName': profile.major,
        'className': profile.className,
        'inGrade': profile.enrollmentYear,
      },
    });
  }

  Future<void> dispose() async {
    _emit(const AppState(restoring: false));
    _disposed = true;
    _generation++;
    if (!_restored.isCompleted) _restored.complete();
    _generationToken.cancel();
    for (final token in _featureTokens) {
      token.cancel();
    }
    _featureTokens.clear();
    _sessionProbe = null;
    _sessionProbeSession = null;
    _profileToken?.cancel();
    await Future.wait(
      [_transition, _work, _profileWork, _renewal, _startup].nonNulls,
    );
    await _writes;
    await _changes.close();
  }
}
