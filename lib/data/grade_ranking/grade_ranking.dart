import '../app/feature_rows.dart';
import '../core/feature_response.dart';
import '../core/school_read_helpers.dart';
import '../grade/grades.dart';

typedef GradeRankingItem = ({
  String courseName,
  String courseCode,
  String nature,
  String credit,
  String firstScore,
  String participates,
  String exempt,
  String groupName,
  String effectiveScore,
  String remark,
});

typedef AdditionalPointItem = ({String semester, String points, String remark});

/// 解析 `/student/ScoreRanking`（结构由前端 `/student/gradeRules` 源码推断）。
List<GradeRankingItem> parseGradeRankings(JsonObject body) {
  final rows = readOptionalArray(body).map(requireRow);
  return List.unmodifiable([
    for (final row in rows)
      (
        courseName: readScalar(row, 'kcmc').trim(),
        courseCode: readScalar(row, 'kch').trim(),
        nature: readScalar(row, 'kcxzm').trim(),
        credit: readScalar(row, 'xf').trim(),
        firstScore: readScalar(row, 'dyccj').trim(),
        participates: readScalar(row, 'sfcyjs').trim(),
        exempt: readScalar(row, 'mx').trim(),
        groupName: readScalar(row, 'zm').trim(),
        effectiveScore: readScalar(row, 'cyjscj').trim(),
        remark: readScalar(row, 'bz').trim(),
      ),
  ]);
}

/// 解析 `/student/additionalPoints`（结构由前端 `/student/gradeRules` 源码推断）。
List<AdditionalPointItem> parseAdditionalPoints(JsonObject body) {
  final rows = readOptionalArray(body).map(requireRow);
  return List.unmodifiable([
    for (final row in rows)
      (
        semester: readScalar(row, 'xnxqid').trim(),
        points: readScalar(row, 'fjf').trim(),
        remark: readScalar(row, 'bz').trim(),
      ),
  ]);
}

List<GradeSemester> parseRankingSemesters(JsonObject body) =>
    gradeSemesters(body);

bool isRankingParticipant(GradeRankingItem item) => item.participates == '参与';

List<GradeRankingItem> searchGradeRankings(
  List<GradeRankingItem> items,
  String query,
) {
  final q = query.trim().toLowerCase();
  if (q.isEmpty) return items;
  return List.unmodifiable(
    items.where(
      (item) =>
          item.courseName.toLowerCase().contains(q) ||
          item.courseCode.toLowerCase().contains(q) ||
          item.nature.toLowerCase().contains(q),
    ),
  );
}
