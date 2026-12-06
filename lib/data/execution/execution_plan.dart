import '../app/feature_rows.dart';
import '../core/feature_response.dart';

typedef ExecutionCourse = ({
  String name,
  String credit,
  String hours,
  String evaluation,
  String examination,
  String attribute,
  String code,
  String department,
});
List<ExecutionCourse> executionCourses(JsonObject body) => List.unmodifiable(
  featureArray(body).map(requireRow).map((row) {
    String text(String key) => row[key]?.toString().trim() ?? '';
    return (
      name: text('COURSENAME'),
      credit: text('CREDIT'),
      hours: text('TOTALHOURS'),
      evaluation: text('EVALUATIONMODE'),
      examination: text('WHETHERTOTEST'),
      attribute: text('COURSEATTRIBUTE'),
      code: text('COURSECODE'),
      department: text('COURSEUNITS'),
    );
  }),
);
List<String> executionSemesters(JsonObject body) => List.unmodifiable(
  featureArray(body)
      .whereType<JsonObject>()
      .map((row) => row['semesterName']?.toString().trim() ?? '')
      .where((s) => s.isNotEmpty)
      .toSet(),
);
List<ExecutionCourse> searchExecution(
  List<ExecutionCourse> courses,
  String query,
) {
  final term = query.trim().toLowerCase();
  return term.isEmpty
      ? courses
      : List.unmodifiable(
          courses.where(
            (c) =>
                c.name.toLowerCase().contains(term) ||
                c.code.toLowerCase().contains(term),
          ),
        );
}
