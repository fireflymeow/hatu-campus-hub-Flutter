import '../../l10n/generated/app_localizations.dart';
import '../app/feature_query.dart';
import '../app/feature_reader.dart';
import '../core/feature_response.dart';
import 'grades.dart';

/// 成绩可用性状态；当前上游接口无独立未发布信号，空列表映射为 empty。
enum GradeAvailability {
  pending,
  available,
  empty,
  unpublished,
  failed,
  requiresLogin,
}

class GradesController
    extends FeatureQuery<GradeQuery, GradeResult, GradeSemester> {
  GradesController(
    FeatureReader reader, {
    GradeQuery initialQuery = (semester: '', mode: GradeMode.best),
    int initialReloadVersion = 0,
  }) : super(reader, initialQuery, initialReloadVersion) {
    initialize();
  }
  GradeAvailability get availability {
    if (issue == ReadIssue.authentication) {
      return GradeAvailability.requiresLogin;
    }
    if (issue != null) return GradeAvailability.failed;
    if (result == null) return GradeAvailability.pending;
    return result!.courses.isEmpty
        ? GradeAvailability.empty
        : GradeAvailability.available;
  }

  @override
  String failureMessage(AppLocalizations strings) => strings.gradeReadFailed;
  @override
  String get path => '/student/termGPA';
  @override
  Map<String, String> parameters(GradeQuery selection) => selection.params;
  @override
  GradeResult parse(JsonObject body) => parseGrades(body);
  @override
  List<GradeSemester> Function(JsonObject) get parseSemesters => gradeSemesters;
  @override
  bool get gradeSnapshot => true;
}
