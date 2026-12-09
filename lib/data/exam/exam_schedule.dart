import '../app/feature_rows.dart';
import '../core/feature_response.dart';
import '../core/school_read_helpers.dart';

typedef ExamArrangement = ({
  String courseName,
  String place,
  String time,
  String teacher,
});

/// 解析 `/student/examinationArrangement`（结构由前端 `/student/exam` 源码推断）。
List<ExamArrangement> parseExamArrangements(JsonObject body) {
  final rows = featureArray(body).map(requireRow);
  return List.unmodifiable([
    for (final row in rows)
      (
        courseName: readScalar(row, 'courseName').trim(),
        place: readScalar(row, 'examinationPlace').trim(),
        time: _resolveExamTime(row),
        teacher: readScalar(row, 'jsxm').trim(),
      ),
  ]);
}

String _resolveExamTime(JsonObject row) {
  final direct = readScalar(row, 'time').trim();
  if (direct.isNotEmpty) return direct;
  final parts = [
    readScalar(row, 'ksqssj').trim(),
    readScalar(row, 'zssj1').trim(),
    readScalar(row, 'zssj2').trim(),
  ].where((item) => item.isNotEmpty).toList();
  return parts.join(' ');
}

List<ExamArrangement> searchExamArrangements(
  List<ExamArrangement> items,
  String query,
) {
  final q = query.trim().toLowerCase();
  if (q.isEmpty) return items;
  return List.unmodifiable(
    items.where(
      (item) =>
          item.courseName.toLowerCase().contains(q) ||
          item.place.toLowerCase().contains(q) ||
          item.time.toLowerCase().contains(q) ||
          item.teacher.toLowerCase().contains(q),
    ),
  );
}
