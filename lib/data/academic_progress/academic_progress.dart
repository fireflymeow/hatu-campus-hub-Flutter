import '../core/feature_response.dart';
import '../core/school_read_helpers.dart';

enum AcademicScoreTone { normal, pending, passed, failed }

class AcademicProgressCategory {
  const AcademicProgressCategory({
    required this.code,
    required this.name,
    required this.earnedCredits,
    required this.inProgressCredits,
  });

  final String code;
  final String name;
  final String earnedCredits;
  final String inProgressCredits;
}

class AcademicProgressCourse {
  const AcademicProgressCourse({
    required this.courseCode,
    required this.courseName,
    required this.scoreDisplay,
    required this.rawScore,
    required this.credit,
    required this.categoryName,
    required this.natureName,
  });

  final String courseCode;
  final String courseName;
  final String scoreDisplay;
  final String rawScore;
  final String credit;
  final String categoryName;
  final String natureName;

  AcademicScoreTone get scoreTone {
    final raw = rawScore.trim();
    if (raw == '-1') return AcademicScoreTone.pending;
    if (raw == '-3') return AcademicScoreTone.passed;
    final parsed = double.tryParse(raw);
    if (parsed != null && parsed >= 0 && parsed < 60) {
      return AcademicScoreTone.failed;
    }
    return AcademicScoreTone.normal;
  }

  bool matchesCategory(String category) =>
      category.isEmpty || categoryName == category || natureName == category;

  bool matchesQuery(String keyword) {
    final normalized = keyword.trim().toLowerCase();
    if (normalized.isEmpty) return true;
    return courseName.toLowerCase().contains(normalized) ||
        courseCode.toLowerCase().contains(normalized) ||
        categoryName.toLowerCase().contains(normalized) ||
        natureName.toLowerCase().contains(normalized);
  }
}

class AcademicProgressReport {
  const AcademicProgressReport({
    required this.studentName,
    required this.studentId,
    required this.className,
    required this.totalEarnedCredits,
    required this.totalInProgressCredits,
    required this.categories,
    required this.courses,
  });

  final String studentName;
  final String studentId;
  final String className;
  final String totalEarnedCredits;
  final String totalInProgressCredits;
  final List<AcademicProgressCategory> categories;
  final List<AcademicProgressCourse> courses;
}

AcademicProgressReport parseAcademicProgress(JsonObject body) {
  final data = readObjectData(body);
  final studentInfo = data['studentInfo'] is JsonObject
      ? data['studentInfo']! as JsonObject
      : const <String, Object?>{};
  final summary = data['completeSun'] is JsonObject
      ? data['completeSun']! as JsonObject
      : const <String, Object?>{};
  final rawCategories = data['complete'] is List<Object?>
      ? data['complete']! as List<Object?>
      : const <Object?>[];
  final rawDetail = data['detail'] is List<Object?>
      ? data['detail']! as List<Object?>
      : const <Object?>[];

  final categories = [
    for (final entry in rawCategories)
      if (entry is JsonObject)
        AcademicProgressCategory(
          code: readScalar(entry, 'dm').trim(),
          name: readScalar(entry, 'dmmc').trim(),
          earnedCredits: readScalar(entry, 'yxzxf').trim(),
          inProgressCredits: readScalar(entry, 'zxdkcxf').trim(),
        ),
  ];
  final courses = [
    for (final entry in rawDetail)
      if (entry is JsonObject)
        AcademicProgressCourse(
          courseCode: readScalar(entry, 'kcbh').trim(),
          courseName: readScalar(entry, 'kcmc').trim(),
          scoreDisplay: readScalar(entry, 'cjxs').trim(),
          rawScore: readScalar(entry, 'zcj').trim(),
          credit: readScalar(entry, 'xf').trim(),
          categoryName: readScalar(entry, 'kclbmc').trim(),
          natureName: readScalar(entry, 'kcxzmc').trim(),
        ),
  ];
  return AcademicProgressReport(
    studentName: readScalar(studentInfo, 'xm').trim(),
    studentId: readScalar(studentInfo, 'xh').trim(),
    className: readScalar(studentInfo, 'bjmc').trim(),
    totalEarnedCredits: readScalar(summary, 'sumYxzxf').trim(),
    totalInProgressCredits: readScalar(summary, 'sumZxdkcxf').trim(),
    categories: List.unmodifiable(categories),
    courses: List.unmodifiable(courses),
  );
}
