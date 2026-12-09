import 'dart:async';

import 'package:dio/dio.dart';

import '../../l10n/generated/app_localizations.dart';
import '../app/feature_query.dart';
import '../app/feature_reader.dart';
import '../core/feature_response.dart';
import '../core/school_read_helpers.dart';
import '../grade/grades.dart';
import 'lab_timetable.dart';

class LabTimetableController
    extends FeatureQuery<LabTimetableQuery, LabTimetableWeek?, GradeSemester> {
  LabTimetableController(
    FeatureReader reader, {
    LabTimetableQuery initialQuery = (semester: '', week: '', timeModeId: ''),
  }) : super(reader, initialQuery) {
    initialize();
    unawaited(_loadMetadata());
  }

  List<TeachingWeekOption> _weeks = const [];
  List<TimeModeOption> _timeModes = const [];
  CancelToken? _metaCancel;

  List<TeachingWeekOption> get weeks => _weeks;
  List<TimeModeOption> get timeModes => _timeModes;

  @override
  String failureMessage(AppLocalizations strings) => mapSchoolReadFailure(
    strings,
    cause,
    fallback: strings.labTimetableReadFailed,
  );

  @override
  String get path => '/student/getSycurriculum';

  @override
  Map<String, String> parameters(LabTimetableQuery selection) => {
    'week': selection.week,
    'kbjcmsid': selection.timeModeId,
    'xnxqid': selection.semester,
  };

  @override
  LabTimetableWeek? parse(JsonObject body) => parseLabTimetableWeek(body);

  @override
  List<GradeSemester> Function(JsonObject) get parseSemesters => gradeSemesters;

  void selectSemester(String semester) {
    select((
      semester: semester,
      week: query.week,
      timeModeId: query.timeModeId,
    ));
  }

  void selectWeek(String week) {
    select((
      semester: query.semester,
      week: week,
      timeModeId: query.timeModeId,
    ));
  }

  void selectTimeMode(String timeModeId) {
    select((
      semester: query.semester,
      week: query.week,
      timeModeId: timeModeId,
    ));
  }

  @override
  void refresh() {
    unawaited(_loadMetadata());
    super.refresh();
  }

  Future<void> _loadMetadata() async {
    _metaCancel?.cancel();
    final token = _metaCancel = CancelToken();
    try {
      final results = await Future.wait([
        reader.requestFeature(
          '/teachingWeek',
          const {'semester': ''},
          validate: parseTeachingWeeks,
          cancelToken: token,
        ),
        reader.requestFeature(
          '/Get_sjkbms',
          const {},
          validate: parseTimeModes,
          cancelToken: token,
        ),
      ]);
      if (token.isCancelled) return;
      _weeks = parseTeachingWeeks(results[0].body);
      _timeModes = parseTimeModes(results[1].body);
      notifyListeners();
    } on Object {
      // 辅助筛选元数据读取失败时不阻断主课表展示
    }
  }

  @override
  void dispose() {
    _metaCancel?.cancel();
    super.dispose();
  }
}
