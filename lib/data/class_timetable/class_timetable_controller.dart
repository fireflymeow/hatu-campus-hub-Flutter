import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../../l10n/generated/app_localizations.dart';
import '../app/feature_query.dart';
import '../app/feature_reader.dart';
import '../core/school_errors.dart';
import '../core/school_read_helpers.dart';
import '../lab_timetable/lab_timetable.dart';
import 'class_timetable.dart';

class ClassTimetableController extends ChangeNotifier {
  ClassTimetableController(this.reader)
    : _generation = reader.featureGeneration {
    unawaited(loadFilters());
  }

  final FeatureReader reader;
  final int _generation;

  bool _disposed = false;
  bool get _valid => !_disposed && reader.featureGeneration == _generation;

  CancelToken? _filtersCancel;
  CancelToken? _majorsCancel;
  CancelToken? _classesCancel;
  CancelToken? _queryCancel;

  ClassTimetableFilterMetadata? _filters;
  List<TeachingWeekOption> _weeks = const [];
  List<ClassFilterOption> _majors = const [];
  List<ClassFilterOption> _classes = const [];

  var _semesterId = '';
  var _timeModeId = '';
  var _academyId = '';
  var _gradeId = '';
  var _majorId = '';
  var _classId = '';
  var _week = '';

  var _filtersLoading = false;
  var _majorsLoading = false;
  var _classesLoading = false;
  var _queryLoading = false;

  ClassTimetableWeek? _result;
  var _timestamp = 0;
  var _fromCache = false;
  ReadIssue? _issue;
  Object? _cause;

  ClassTimetableFilterMetadata? get filters => _valid ? _filters : null;
  List<TeachingWeekOption> get weeks => _valid ? _weeks : const [];
  List<ClassFilterOption> get majors => _valid ? _majors : const [];
  List<ClassFilterOption> get classes => _valid ? _classes : const [];

  String get semesterId => _semesterId;
  String get timeModeId => _timeModeId;
  String get academyId => _academyId;
  String get gradeId => _gradeId;
  String get majorId => _majorId;
  String get classId => _classId;
  String get week => _week;

  bool get filtersLoading => _valid && _filtersLoading;
  bool get majorsLoading => _valid && _majorsLoading;
  bool get classesLoading => _valid && _classesLoading;
  bool get queryLoading => _valid && _queryLoading;
  bool get busy =>
      filtersLoading || majorsLoading || classesLoading || queryLoading;

  bool get canQuery =>
      _academyId.isNotEmpty &&
      _gradeId.isNotEmpty &&
      _majorId.isNotEmpty &&
      _classId.isNotEmpty &&
      !busy;

  ClassTimetableWeek? get result => _valid ? _result : null;
  int get timestamp => _valid ? _timestamp : 0;
  bool get fromCache => _valid && _fromCache;
  ReadIssue? get issue => _valid ? _issue : null;

  String? errorMessage(AppLocalizations strings) => switch (_issue) {
    ReadIssue.authentication => strings.schoolErrorSessionExpired,
    ReadIssue.cachedOnly => strings.coreSchoolErrorUnavailable,
    ReadIssue.refreshFailed => mapSchoolReadFailure(
      strings,
      _cause,
      fallback: strings.classTimetableReadFailed,
    ),
    null => null,
  };

  Future<void> loadFilters() async {
    if (!_valid) return;
    _filtersCancel?.cancel();
    final token = _filtersCancel = CancelToken();
    _filtersLoading = true;
    _issue = null;
    _cause = null;
    notifyListeners();
    try {
      final response = await reader.requestFeature(
        '/classcxtjList',
        const {},
        validate: parseClassTimetableFilters,
        cancelToken: token,
      );
      if (token.isCancelled || !_valid) return;
      final parsed = parseClassTimetableFilters(response.body);
      _filters = parsed;
      if (_timeModeId.isEmpty && parsed.defaultTimeModeId.isNotEmpty) {
        _timeModeId = parsed.defaultTimeModeId;
      }
      if (_semesterId.isEmpty && parsed.semesters.isNotEmpty) {
        _semesterId = parsed.semesters.first.id;
      }
      try {
        final weekResp = await reader.requestFeature(
          '/teachingWeek',
          const {'semester': ''},
          validate: parseTeachingWeeks,
          cancelToken: token,
        );
        if (!token.isCancelled && _valid) {
          _weeks = parseTeachingWeeks(weekResp.body);
        }
      } on Object {
        // 周次元数据失败时不阻断查询
      }
    } on DioException catch (e) {
      if (CancelToken.isCancel(e) || token.isCancelled || !_valid) return;
      _issue = ReadIssue.refreshFailed;
      _cause = e;
    } on SchoolAuthenticationException catch (e) {
      if (token.isCancelled || !_valid) return;
      _issue = ReadIssue.authentication;
      _cause = e;
    } on Object catch (e) {
      if (token.isCancelled || !_valid) return;
      _issue = ReadIssue.refreshFailed;
      _cause = e;
    } finally {
      if (!token.isCancelled && _valid) {
        _filtersLoading = false;
        notifyListeners();
      }
    }
  }

  void selectSemester(String value) {
    if (value == _semesterId) return;
    _semesterId = value;
    notifyListeners();
  }

  void selectTimeMode(String value) {
    if (value == _timeModeId) return;
    _timeModeId = value;
    notifyListeners();
  }

  void selectAcademy(String value) {
    if (value == _academyId) return;
    _academyId = value;
    _majorId = '';
    _classId = '';
    _majors = const [];
    _classes = const [];
    _classesCancel?.cancel();
    notifyListeners();
    if (_academyId.isNotEmpty && _gradeId.isNotEmpty) {
      unawaited(_loadMajors());
    }
  }

  void selectGrade(String value) {
    if (value == _gradeId) return;
    _gradeId = value;
    _majorId = '';
    _classId = '';
    _majors = const [];
    _classes = const [];
    _classesCancel?.cancel();
    notifyListeners();
    if (_academyId.isNotEmpty && _gradeId.isNotEmpty) {
      unawaited(_loadMajors());
    }
  }

  void selectMajor(String value) {
    if (value == _majorId) return;
    _majorId = value;
    _classId = '';
    _classes = const [];
    notifyListeners();
    if (_academyId.isNotEmpty && _gradeId.isNotEmpty && _majorId.isNotEmpty) {
      unawaited(_loadClasses());
    }
  }

  void selectClass(String value) {
    if (value == _classId) return;
    _classId = value;
    notifyListeners();
  }

  void selectWeek(String value) {
    if (value == _week) return;
    _week = value;
    notifyListeners();
    if (_result != null && canQuery) {
      unawaited(queryTimetable());
    }
  }

  Future<void> _loadMajors() async {
    _majorsCancel?.cancel();
    final token = _majorsCancel = CancelToken();
    _majorsLoading = true;
    notifyListeners();
    try {
      final response = await reader.requestFeature(
        '/annualMajorList',
        {'academyId': _academyId, 'grade': _gradeId},
        validate: parseAnnualMajors,
        cancelToken: token,
      );
      if (token.isCancelled || !_valid) return;
      _majors = parseAnnualMajors(response.body);
    } on Object {
      if (token.isCancelled || !_valid) return;
      _majors = const [];
    } finally {
      if (!token.isCancelled && _valid) {
        _majorsLoading = false;
        notifyListeners();
      }
    }
  }

  Future<void> _loadClasses() async {
    _classesCancel?.cancel();
    final token = _classesCancel = CancelToken();
    _classesLoading = true;
    notifyListeners();
    try {
      final response = await reader.requestFeature(
        '/classList',
        {'academyId': _academyId, 'gradeId': _gradeId, 'majorId': _majorId},
        validate: parseSchoolClasses,
        cancelToken: token,
      );
      if (token.isCancelled || !_valid) return;
      _classes = parseSchoolClasses(response.body);
    } on Object {
      if (token.isCancelled || !_valid) return;
      _classes = const [];
    } finally {
      if (!token.isCancelled && _valid) {
        _classesLoading = false;
        notifyListeners();
      }
    }
  }

  Future<void> queryTimetable() async {
    if (!_valid ||
        _academyId.isEmpty ||
        _gradeId.isEmpty ||
        _majorId.isEmpty ||
        _classId.isEmpty) {
      return;
    }
    _queryCancel?.cancel();
    final token = _queryCancel = CancelToken();
    _queryLoading = true;
    _issue = null;
    _cause = null;
    notifyListeners();
    try {
      final response = await reader.requestFeature(
        '/classtimetable',
        {
          'week': _week,
          'kbjcmsid': _timeModeId,
          'semesterid': _semesterId,
          'classid': _classId,
        },
        validate: parseClassTimetableWeek,
        cancelToken: token,
      );
      if (token.isCancelled || !_valid) return;
      _result = parseClassTimetableWeek(response.body);
      _fromCache = response.meta.cachedAt > 0;
      _timestamp = _fromCache
          ? response.meta.cachedAt
          : DateTime.now().millisecondsSinceEpoch;
      if (_week.isEmpty && _result != null && _result!.week.isNotEmpty) {
        _week = _result!.week;
      }
    } on DioException catch (e) {
      if (CancelToken.isCancel(e) || token.isCancelled || !_valid) return;
      _issue = ReadIssue.refreshFailed;
      _cause = e;
    } on SchoolAuthenticationException catch (e) {
      if (token.isCancelled || !_valid) return;
      _issue = ReadIssue.authentication;
      _cause = e;
    } on Object catch (e) {
      if (token.isCancelled || !_valid) return;
      _issue = ReadIssue.refreshFailed;
      _cause = e;
    } finally {
      if (!token.isCancelled && _valid) {
        _queryLoading = false;
        notifyListeners();
      }
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _filtersCancel?.cancel();
    _majorsCancel?.cancel();
    _classesCancel?.cancel();
    _queryCancel?.cancel();
    super.dispose();
  }
}
