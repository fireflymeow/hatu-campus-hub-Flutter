import '../app/feature_rows.dart';
import '../core/feature_response.dart';
import '../core/school_read_helpers.dart';

typedef RelearnCourse = ({
  String courseName,
  String semester,
  String openSemester,
  String hours,
  String credit,
  String bestScore,
  String enrolled,
  String paid,
  String selectedCourse,
});

/// 解析 `/student/getRelearn`（结构由前端 `/student/searchRetest` 源码推断）。
List<RelearnCourse> parseRelearnCourses(JsonObject body) {
  final rows = featureArray(body).map(requireRow);
  return List.unmodifiable([
    for (final row in rows)
      (
        courseName: readScalar(row, 'kcmc').trim(),
        semester: readScalar(row, 'xnxq').trim(),
        openSemester: readScalar(row, 'kkxq').trim(),
        hours: readScalar(row, 'xs').trim(),
        credit: readScalar(row, 'xf').trim(),
        bestScore: readScalar(row, 'zhcj').trim(),
        enrolled: readScalar(row, 'sfbm').trim(),
        paid: readScalar(row, 'sfjf').trim(),
        selectedCourse: readScalar(row, 'sfxk').trim(),
      ),
  ]);
}
