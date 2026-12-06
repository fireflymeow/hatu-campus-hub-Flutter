import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../core/feature_error.dart';
import '../core/feature_response.dart';
import '../core/school_errors.dart';
import '../core/week_date.dart';
import 'classroom_messages.dart';
import 'classroom_models.dart';
import 'classroom_parser.dart';
import 'classroom_query.dart';
import 'classroom_repository.dart';

typedef ClassroomRequest = Future<FeatureResponse> Function(
  String path,
  Map<String, String> params, {
  CancelToken? cancelToken,
});

class ClassroomQueryState {
  const ClassroomQueryState({
    required this.date,
    this.endDate,
    this.nodes = const [],
    this.start = 1,
    this.end = 1,
    this.startPicked = false,
    this.endPicked = false,
    this.quickMode,
    this.campuses = const [],
    this.buildings = const [],
    this.roomTypes = const [],
    this.roomType = ClassroomChoice.all,
    this.typeError = false,
    this.campus = ClassroomChoice.all,
    this.building = ClassroomChoice.all,
    this.rooms = const [],
    this.applied,
    this.queriedAt = 0,
    this.cachedAt = 0,
    this.searched = false,
    this.pageActive = true,
    this.initialQueryStarted = false,
    this.filtersReady = false,
    this.buildingsReady = false,
    this.busy = true,
    this.buildingBusy = false,
    this.error,
    this.filterError,
    this.buildingError,
    this.authFailure = false,
  });

  final WeekDate date;
  final WeekDate? endDate;
  final List<int> nodes;
  final int start;
  final int end;
  final bool startPicked;
  final bool endPicked;
  final String? quickMode;
  final List<ClassroomChoice> campuses;
  final List<ClassroomChoice> buildings;
  final List<ClassroomChoice> roomTypes;
  final ClassroomChoice roomType;
  final bool typeError;
  final ClassroomChoice campus;
  final ClassroomChoice building;
  final List<AvailableClassroom> rooms;
  final ClassroomQuerySnapshot? applied;
  final int queriedAt;
  final int cachedAt;
  final bool searched;
  final bool pageActive;
  final bool initialQueryStarted;
  final bool filtersReady;
  final bool buildingsReady;
  final bool busy;
  final bool buildingBusy;
  final ClassroomQueryFailure? error;
  final FeatureError? filterError;
  final FeatureError? buildingError;
  final bool authFailure;

  ClassroomQuerySnapshot get draft => ClassroomQuerySnapshot(
    date: date,
    start: start,
    end: end,
    campus: campus,
    building: building,
    roomType: roomType,
    quickMode: quickMode,
  );

  bool get dateValid => endDate == null || date.compareTo(endDate!) <= 0;

  bool get canQuery =>
      dateValid &&
      !busy &&
      !buildingBusy &&
      filtersReady &&
      buildingsReady &&
      filterError == null &&
      buildingError == null &&
      nodes.isNotEmpty &&
      pageActive;

  static const _keep = Object();

  ClassroomQueryState copyWith({
    WeekDate? date,
    Object? endDate = _keep,
    List<int>? nodes,
    int? start,
    int? end,
    bool? startPicked,
    bool? endPicked,
    Object? quickMode = _keep,
    List<ClassroomChoice>? campuses,
    List<ClassroomChoice>? buildings,
    List<ClassroomChoice>? roomTypes,
    ClassroomChoice? roomType,
    bool? typeError,
    ClassroomChoice? campus,
    ClassroomChoice? building,
    List<AvailableClassroom>? rooms,
    Object? applied = _keep,
    int? queriedAt,
    int? cachedAt,
    bool? searched,
    bool? pageActive,
    bool? initialQueryStarted,
    bool? filtersReady,
    bool? buildingsReady,
    bool? busy,
    bool? buildingBusy,
    Object? error = _keep,
    Object? filterError = _keep,
    Object? buildingError = _keep,
    bool? authFailure,
  }) => ClassroomQueryState(
    date: date ?? this.date,
    endDate: identical(endDate, _keep) ? this.endDate : endDate as WeekDate?,
    nodes: nodes ?? this.nodes,
    start: start ?? this.start,
    end: end ?? this.end,
    startPicked: startPicked ?? this.startPicked,
    endPicked: endPicked ?? this.endPicked,
    quickMode: identical(quickMode, _keep)
        ? this.quickMode
        : quickMode as String?,
    campuses: campuses ?? this.campuses,
    buildings: buildings ?? this.buildings,
    roomTypes: roomTypes ?? this.roomTypes,
    roomType: roomType ?? this.roomType,
    typeError: typeError ?? this.typeError,
    campus: campus ?? this.campus,
    building: building ?? this.building,
    rooms: rooms ?? this.rooms,
    applied: identical(applied, _keep)
        ? this.applied
        : applied as ClassroomQuerySnapshot?,
    queriedAt: queriedAt ?? this.queriedAt,
    cachedAt: cachedAt ?? this.cachedAt,
    searched: searched ?? this.searched,
    pageActive: pageActive ?? this.pageActive,
    initialQueryStarted: initialQueryStarted ?? this.initialQueryStarted,
    filtersReady: filtersReady ?? this.filtersReady,
    buildingsReady: buildingsReady ?? this.buildingsReady,
    busy: busy ?? this.busy,
    buildingBusy: buildingBusy ?? this.buildingBusy,
    error: identical(error, _keep)
        ? this.error
        : error as ClassroomQueryFailure?,
    filterError: identical(filterError, _keep)
        ? this.filterError
        : filterError as FeatureError?,
    buildingError: identical(buildingError, _keep)
        ? this.buildingError
        : buildingError as FeatureError?,
    authFailure: authFailure ?? this.authFailure,
  );
}

/// 空闲教室只认当次查询。新的查询作废还没回来的结果；离开页面也丢弃。
class ClassroomQueryController extends ChangeNotifier {
  ClassroomQueryController(
    this._request, {
    WeekDate? today,
    DateTime Function()? now,
    this._isCurrent,
  }) : _now = now ?? DateTime.now,
       _initialState = ClassroomQueryState(
         date: today ?? WeekDate.today(now?.call()),
       ) {
    _state = _initialState;
    _loadFilters();
    _loadTypes();
    _loadBuildings();
  }

  final ClassroomRequest _request;
  final DateTime Function() _now;
  final bool Function()? _isCurrent;
  final ClassroomQueryState _initialState;
  late ClassroomQueryState _state;
  ClassroomQueryState get state => _valid ? _state : _initialState;
  bool get _valid => !_disposed && (_isCurrent?.call() ?? true);
  final _ready = Completer<void>();
  Future<void> get ready => _ready.future;

  int _appliedRevision = 0;
  int _requestedRevision = 0;
  bool _filtersBusy = false;
  CancelToken? _filterToken;
  CancelToken? _typeToken;
  CancelToken? _buildingToken;
  CancelToken? _queryToken;
  bool _disposed = false;

  void setPageActive(bool active) {
    if (!_valid || state.pageActive == active) return;
    if (!active) {
      _queryToken?.cancel();
      _queryToken = null;
      _publish(state.copyWith(pageActive: false));
      return;
    }
    _publish(state.copyWith(pageActive: true));
    _resumeQuery();
  }

  void selectCampus(ClassroomChoice choice) {
    if (state.campus == choice) return;
    _publish(state.copyWith(campus: choice));
    _loadBuildings();
  }

  void selectBuilding(ClassroomChoice choice) {
    _publish(state.copyWith(building: choice));
  }

  void selectRoomType(ClassroomChoice choice) {
    _publish(state.copyWith(roomType: choice, quickMode: null));
  }

  void selectDate(WeekDate day) {
    var next = state.copyWith(date: day);
    if (!next.dateValid) {
      next = next.copyWith(error: const ClassroomDateOutOfRange());
    } else if (next.error is ClassroomDateOutOfRange) {
      next = next.copyWith(error: null);
    }
    _publish(next);
  }

  void applyQuickMode(String mode, (int, int) range) {
    final available = state.nodes
        .where((node) => node >= range.$1 && node <= range.$2)
        .toList();
    if (available.isEmpty) return;
    _publish(
      state.copyWith(
        start: available.first,
        end: available.last,
        quickMode: mode,
      ),
    );
  }

  void selectStart(int node, bool clearQuickMode) {
    _publish(
      state.copyWith(
        start: node,
        startPicked: true,
        end: state.end < node ? node : state.end,
        quickMode: clearQuickMode ? null : state.quickMode,
      ),
    );
  }

  void selectEnd(int node, bool clearQuickMode) {
    _publish(
      state.copyWith(
        end: node,
        endPicked: true,
        quickMode: clearQuickMode ? null : state.quickMode,
      ),
    );
  }

  void reloadFilters() => _loadFilters();

  void reloadTypes() => _loadTypes();

  void reloadBuildings() => _loadBuildings();

  void runQuery() => query(state.draft);

  void query(ClassroomQuerySnapshot snapshot) {
    final limit = state.endDate;
    if (limit != null && snapshot.date.compareTo(limit) > 0) {
      _publish(state.copyWith(error: const ClassroomDateOutOfRange()));
      return;
    }
    if (!_canSend(snapshot)) return;
    _beginQuery(snapshot);
  }

  /// 筛选还没好时先记住，等筛选完成后再查。
  void applyQueryRevision(int revision) {
    if (!_valid || revision <= _requestedRevision) return;
    _requestedRevision = revision;
    _resumeQuery();
  }

  void _resumeQuery() {
    if (!_valid || !state.pageActive || state.busy || state.buildingBusy) {
      return;
    }
    final revision = _requestedRevision;
    if (revision <= _appliedRevision) {
      if (state.canQuery && !state.initialQueryStarted) {
        _beginQuery(state.draft, initial: true);
      }
      return;
    }
    _appliedRevision = revision;
    final snapshot = state.applied;
    if (snapshot != null) {
      query(snapshot);
      return;
    }
    if (state.canQuery) {
      _beginQuery(state.draft, initial: true);
      return;
    }
    _publish(state.copyWith(initialQueryStarted: false));
    _loadFilters();
    _loadBuildings();
  }

  @override
  void dispose() {
    _disposed = true;
    _filterToken?.cancel();
    _typeToken?.cancel();
    _buildingToken?.cancel();
    _queryToken?.cancel();
    if (!_ready.isCompleted) _ready.complete();
    super.dispose();
  }

  bool _canSend(ClassroomQuerySnapshot snapshot) {
    if (!_valid || !state.pageActive) return false;
    final ready =
        state.dateValid &&
        state.filtersReady &&
        state.buildingsReady &&
        state.filterError == null &&
        state.buildingError == null &&
        state.nodes.isNotEmpty &&
        !state.buildingBusy;
    if (state.busy) return ready;
    return ready || snapshot == state.applied;
  }

  void _loadFilters() {
    if (!_valid) return;
    _filterToken?.cancel();
    final token = _filterToken = CancelToken();
    _filtersBusy = true;
    _publish(state.copyWith(filterError: null, filtersReady: false));
    unawaited(_fetchFilters(token));
  }

  Future<void> _fetchFilters(CancelToken token) async {
    if (!_live(token)) return;
    try {
      final loaded = await Future.wait([
        _request(ClassroomRepository.nodesPath, const {}, cancelToken: token),
        _request(
          ClassroomRepository.campusesPath,
          const {},
          cancelToken: token,
        ),
        _request(ClassroomRepository.datesPath, const {}, cancelToken: token),
      ]);
      if (!_live(token)) return;
      final nodes = ClassroomParser.nodes(loaded[0].body);
      if (nodes.nodes.isEmpty) {
        throw const ClassroomTextException('classroomNoValidNodes');
      }
      final campuses = ClassroomParser.choices(
        loaded[1].body,
        'campusId',
        'campusName',
      );
      final endDate = ClassroomParser.endDate(loaded[2].body);
      final start = nodes.nodes.contains(1) ? 1 : nodes.nodes.first;
      var next = state.copyWith(
        nodes: nodes.nodes,
        campuses: campuses,
        endDate: endDate,
        start: start,
        end: start,
        startPicked: false,
        endPicked: false,
        filtersReady: true,
        filterError: null,
      );
      next = _withDateError(next);
      _publish(next);
    } on SchoolRequestCancelled {
      return;
    } catch (error) {
      if (!_live(token)) return;
      _publish(
        state.copyWith(
          filterError: classroomFeatureError(error),
          authFailure: classroomAuthFailure(error),
          filtersReady: false,
        ),
      );
    } finally {
      if (identical(_filterToken, token) && _valid) {
        _filtersBusy = false;
        _publish(state);
        _resumeQuery();
      }
    }
  }

  void _loadTypes() {
    if (!_valid) return;
    _typeToken?.cancel();
    final token = _typeToken = CancelToken();
    _publish(state.copyWith(typeError: false));
    unawaited(_fetchTypes(token));
  }

  Future<void> _fetchTypes(CancelToken token) async {
    if (!_live(token)) return;
    try {
      final response = await _request(ClassroomRepository.typesPath, const {
        'table': 'zzdjslx',
      }, cancelToken: token);
      if (!_live(token)) return;
      _publish(
        state.copyWith(
          roomTypes: ClassroomParser.choices(response.body, 'dm', 'dmmc'),
          typeError: false,
        ),
      );
    } on SchoolRequestCancelled {
      return;
    } catch (_) {
      if (!_live(token)) return;
      _publish(state.copyWith(typeError: true));
    }
  }

  void _loadBuildings() {
    if (!_valid) return;
    _buildingToken?.cancel();
    final token = _buildingToken = CancelToken();
    final campusId = state.campus.id;
    _publish(
      state.copyWith(
        building: ClassroomChoice.all,
        buildings: const [],
        buildingBusy: true,
        buildingError: null,
        buildingsReady: false,
      ),
    );
    unawaited(_fetchBuildings(campusId, token));
  }

  Future<void> _fetchBuildings(String campusId, CancelToken token) async {
    if (!_live(token)) return;
    try {
      final response = await _request(ClassroomRepository.buildingsPath, {
        'xqid': campusId,
      }, cancelToken: token);
      if (!_live(token)) return;
      _publish(
        state.copyWith(
          buildings: ClassroomParser.choices(
            response.body,
            'buildingId',
            'buildingName',
          ),
          buildingsReady: true,
          buildingError: null,
        ),
      );
    } on SchoolRequestCancelled {
      return;
    } catch (error) {
      if (!_live(token)) return;
      _publish(
        state.copyWith(
          buildingError: classroomFeatureError(error),
          authFailure: classroomAuthFailure(error),
        ),
      );
    } finally {
      if (identical(_buildingToken, token) && _valid) {
        if (state.buildingBusy) _publish(state.copyWith(buildingBusy: false));
        _resumeQuery();
      }
    }
  }

  void _beginQuery(ClassroomQuerySnapshot snapshot, {bool initial = false}) {
    _queryToken?.cancel();
    final token = CancelToken();
    _queryToken = token;
    _publish(
      state.copyWith(
        error: null,
        authFailure: false,
        initialQueryStarted: initial || state.initialQueryStarted,
      ),
    );
    unawaited(_runQuery(snapshot, token));
  }

  Future<void> _runQuery(
    ClassroomQuerySnapshot snapshot,
    CancelToken token,
  ) async {
    if (!_live(token)) return;
    try {
      final response = await _request(
        ClassroomRepository.idlePath,
        snapshot.parameters(),
        cancelToken: token,
      );
      if (!_live(token)) return;
      final meta = response.meta;
      if (meta.authenticationFailed) {
        throw const SchoolAuthenticationException();
      }
      if (meta.cachedAt > 0 || meta.refreshFailed) {
        throw const SchoolResponseException.unavailable();
      }
      final rooms = ClassroomParser.rooms(response.body);
      if (!state.pageActive) return;
      _publish(
        state.copyWith(
          rooms: rooms,
          cachedAt: meta.cachedAt,
          queriedAt: _now().millisecondsSinceEpoch,
          applied: snapshot,
          searched: true,
          error: null,
          authFailure: false,
        ),
      );
    } on SchoolRequestCancelled {
      return;
    } catch (error) {
      if (_live(token) && state.pageActive) {
        _publish(
          state.copyWith(
            error: ClassroomSyncFailure(classroomFeatureError(error)),
            authFailure: classroomAuthFailure(error),
          ),
        );
      }
    } finally {
      if (identical(_queryToken, token) && _valid) {
        _queryToken = null;
        _publish(state);
        _resumeQuery();
      }
    }
  }

  bool _live(CancelToken token) => _valid && !token.isCancelled;

  ClassroomQueryState _withDateError(ClassroomQueryState next) {
    if (!next.dateValid) {
      return next.copyWith(error: const ClassroomDateOutOfRange());
    }
    if (next.error is ClassroomDateOutOfRange) {
      return next.copyWith(error: null);
    }
    return next;
  }

  void _publish(ClassroomQueryState next) {
    if (!_valid) return;
    final busy = _filtersBusy || _queryToken != null;
    _state = next.busy == busy ? next : next.copyWith(busy: busy);
    notifyListeners();
    if (_ready.isCompleted || state.busy || state.buildingBusy) return;
    if (state.pageActive && _requestedRevision > _appliedRevision) return;
    final filtersSettled = state.filtersReady || state.filterError != null;
    final buildingsSettled =
        state.buildingsReady || state.buildingError != null;
    if (!filtersSettled || !buildingsSettled) return;
    final waitingForInitial =
        state.pageActive && state.canQuery && !state.initialQueryStarted;
    if (waitingForInitial) return;
    _ready.complete();
  }
}
