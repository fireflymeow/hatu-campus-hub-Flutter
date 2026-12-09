import 'dart:async';

import 'package:dio/dio.dart';

import '../../l10n/generated/app_localizations.dart';
import '../app/feature_query.dart';
import '../app/feature_reader.dart';
import '../core/feature_response.dart';
import '../core/school_read_helpers.dart';
import '../grade/grades.dart';
import 'textbook.dart';

class TextbookController
    extends FeatureQuery<TextbookQuery, List<TextbookItem>, GradeSemester> {
  TextbookController(
    FeatureReader reader, {
    TextbookQuery initialQuery = (semester: '', courseName: ''),
  }) : super(reader, initialQuery) {
    initialize();
  }

  List<String> _courses = const [];
  bool _coursesLoading = false;
  String _coursesSemester = '';
  CancelToken? _coursesCancel;

  List<String> get courses => _courses;
  bool get coursesLoading => _coursesLoading;

  @override
  String failureMessage(AppLocalizations strings) => mapSchoolReadFailure(
    strings,
    cause,
    fallback: strings.textbookReadFailed,
  );

  @override
  String get path => '/student/teachingMaterial';

  @override
  Map<String, String> parameters(TextbookQuery selection) => {
    'semester': selection.semester,
    'nameOrAuthor': '',
    'courseName': selection.courseName,
  };

  @override
  List<TextbookItem> parse(JsonObject body) => parseTextbooks(body);

  @override
  List<GradeSemester> Function(JsonObject) get parseSemesters => gradeSemesters;

  void selectSemester(String semester) {
    select((semester: semester, courseName: ''));
    if (semester.isEmpty) {
      _coursesCancel?.cancel();
      _coursesSemester = '';
      _courses = const [];
      _coursesLoading = false;
      notifyListeners();
      return;
    }
    unawaited(_loadCoursesForSemester(semester));
  }

  void selectCourse(String courseName) {
    select((semester: query.semester, courseName: courseName));
  }

  Future<void> _loadCoursesForSemester(String semester) async {
    if (_coursesSemester == semester && _courses.isNotEmpty) return;
    _coursesCancel?.cancel();
    final token = CancelToken();
    _coursesCancel = token;
    _coursesSemester = semester;
    _courses = const [];
    _coursesLoading = true;
    notifyListeners();
    try {
      final response = await reader.requestFeature(
        '/student/teachingCourse',
        {'semester': semester},
        validate: parseTeachingCourseNames,
        cancelToken: token,
      );
      if (token.isCancelled || _coursesSemester != semester) return;
      _courses = parseTeachingCourseNames(response.body);
    } on Object {
      if (token.isCancelled || _coursesSemester != semester) return;
      _courses = const [];
    } finally {
      if (!token.isCancelled && _coursesSemester == semester) {
        _coursesLoading = false;
        notifyListeners();
      }
    }
  }

  @override
  void dispose() {
    _coursesCancel?.cancel();
    super.dispose();
  }
}
