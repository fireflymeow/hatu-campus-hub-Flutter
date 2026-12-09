import '../app/feature_rows.dart';
import '../core/feature_response.dart';
import '../core/school_read_helpers.dart';

typedef LevelExamScore = ({
  String courseName,
  String gradeName,
  String date,
  String overallResult,
  String writtenScore,
  String practiceScore,
  String ticketNumber,
});

typedef LevelExamApplication = ({
  String examinationType,
  String examinationGrade,
  String deadline,
  String examTime,
  String status,
});

/// 解析 `/student/socialTestScores`（结构由前端 `/student/grades_score` 源码推断）。
List<LevelExamScore> parseLevelExamScores(JsonObject body) {
  final rows = featureArray(body).map(requireRow);
  return List.unmodifiable([
    for (final row in rows)
      (
        courseName: readScalar(row, 'courseName').trim(),
        gradeName: readScalar(row, 'socialExaminationGradeName').trim(),
        date: readScalar(row, 'date').trim(),
        overallResult: readScalar(row, 'overallResult').trim(),
        writtenScore: readScalar(row, 'writtenTestScore').trim(),
        practiceScore: readScalar(row, 'practiceScore').trim(),
        ticketNumber: readScalar(row, 'admissionTicketNumber').trim(),
      ),
  ]);
}

/// 解析 `/student/myExamination`（结构由前端 `/student/myExam` 源码推断）。
List<LevelExamApplication> parseLevelExamApplications(JsonObject body) {
  final rows = featureArray(body).map(requireRow);
  return List.unmodifiable([
    for (final row in rows)
      (
        examinationType: readScalar(row, 'examinationType').trim(),
        examinationGrade: readScalar(row, 'examinationGrade').trim(),
        deadline: readScalar(row, 'deadline').trim(),
        examTime: readScalar(row, 'time').trim(),
        status: readScalar(row, 'status').trim(),
      ),
  ]);
}

bool isLevelExamApplicationApproved(LevelExamApplication app) =>
    app.status.contains('通过');

List<LevelExamScore> searchLevelExamScores(
  List<LevelExamScore> items,
  String query,
) {
  final q = query.trim().toLowerCase();
  if (q.isEmpty) return items;
  return List.unmodifiable(
    items.where(
      (item) =>
          item.courseName.toLowerCase().contains(q) ||
          item.gradeName.toLowerCase().contains(q) ||
          item.date.toLowerCase().contains(q) ||
          item.ticketNumber.toLowerCase().contains(q),
    ),
  );
}
