import '../app/feature_rows.dart';
import '../core/feature_response.dart';
import '../core/school_read_helpers.dart';

class CultivateOverview {
  const CultivateOverview({
    required this.targetText,
    required this.explainText,
  });

  final String targetText;
  final String explainText;
}

class CultivateHourEntry {
  const CultivateHourEntry({required this.name, required this.classHour});

  final String name;
  final String classHour;
}

class CultivateCourseItem {
  const CultivateCourseItem({
    required this.courseName,
    required this.courseCode,
    required this.credit,
    required this.totalHours,
    required this.courseAttribute,
    required this.evaluationMode,
    required this.whetherTest,
    required this.openSemester,
    required this.courseUnits,
    required this.hourBreakdown,
  });

  final String courseName;
  final String courseCode;
  final String credit;
  final String totalHours;
  final String courseAttribute;
  final String evaluationMode;
  final String whetherTest;
  final String openSemester;
  final String courseUnits;
  final List<CultivateHourEntry> hourBreakdown;

  bool matchesQuery(String keyword) {
    final normalized = keyword.trim().toLowerCase();
    if (normalized.isEmpty) return true;
    return courseName.toLowerCase().contains(normalized) ||
        courseCode.toLowerCase().contains(normalized) ||
        courseUnits.toLowerCase().contains(normalized) ||
        courseAttribute.toLowerCase().contains(normalized);
  }
}

CultivateOverview? parseCultivateOverview(JsonObject body) {
  final row = readFirstObjectData(body);
  if (row == null) return null;
  return CultivateOverview(
    targetText: stripHtmlText(readScalar(row, 'target')),
    explainText: stripHtmlText(readScalar(row, 'explain')),
  );
}

List<CultivateCourseItem> parseCultivateCourses(JsonObject body) => [
  for (final item in featureArray(body)) _parseCultivateCourse(item),
];

CultivateCourseItem _parseCultivateCourse(Object? item) {
  final row = requireRow(item);
  final rawHours = row['classHourClassification'];
  final hourBreakdown = <CultivateHourEntry>[];
  if (rawHours is List<Object?>) {
    for (final entry in rawHours) {
      if (entry is! JsonObject) continue;
      final name = readScalar(entry, 'name').trim();
      final hours = readScalar(entry, 'classHour').trim();
      if (name.isEmpty && hours.isEmpty) continue;
      hourBreakdown.add(CultivateHourEntry(name: name, classHour: hours));
    }
  }
  return CultivateCourseItem(
    courseName: readScalar(row, 'courseName').trim(),
    courseCode: readScalar(row, 'courseCode').trim(),
    credit: readScalar(row, 'credit').trim(),
    totalHours: readScalar(row, 'totalHours').trim(),
    courseAttribute: readScalar(row, 'courseAttribute').trim(),
    evaluationMode: readScalar(row, 'evaluationMode').trim(),
    whetherTest: readScalar(row, 'whetherTest').trim(),
    openSemester: readScalar(row, 'openSemester').trim(),
    courseUnits: readScalar(row, 'courseUnits').trim(),
    hourBreakdown: List.unmodifiable(hourBreakdown),
  );
}
