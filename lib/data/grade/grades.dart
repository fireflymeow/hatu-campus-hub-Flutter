import 'dart:convert';

import 'package:pointycastle/digests/sha256.dart';

import '../app/feature_rows.dart';
import '../core/feature_response.dart';
import '../core/school_errors.dart';

enum GradeMode {
  best('1'),
  all(''),
  first('0');

  const GradeMode(this.type);
  final String type;
}

typedef GradeQuery = ({String semester, GradeMode mode});

extension GradeParameters on GradeQuery {
  Map<String, String> get params => {'semester': semester, 'type': mode.type};
  String get cacheKey => '${semester.length}:$semester:${mode.type}';
}

typedef GradeSemester = ({String id, String name});
typedef GradeCourse = ({
  String key,
  String id,
  String name,
  String code,
  String score,
  String credit,
  String semester,
  String attribute,
  String nature,
  String examination,
});
typedef GradeResult = ({List<GradeCourse> courses, String? averageGpa});

String _scalar(JsonObject row, String field) => switch (row[field]) {
  null => '',
  String value => value,
  num value => value.toString(),
  _ => throw const SchoolResponseException.incomplete(),
};

GradeResult parseGrades(JsonObject body) {
  final data = featureArray(body);
  if (data.length != 1) throw const SchoolResponseException.incomplete();
  final summary = requireRow(data.single);
  final rows = requireArray(summary['achievement']).map(requireRow).toList();
  final counts = <String, int>{};
  for (final row in rows) {
    counts.update(_scalar(row, 'cj0708id'), (n) => n + 1, ifAbsent: () => 1);
  }
  final occurrences = <String, int>{};
  GradeCourse course(JsonObject row) {
    final fields = [
      for (final key in const [
        'cj0708id',
        'courseName',
        'kcbh',
        'fraction',
        'credit',
        'curSemesterName',
        'curriculumAttributes',
        'courseNature',
        'examinationNature',
      ])
        _scalar(row, key),
    ];
    final [
      id,
      name,
      code,
      score,
      credit,
      semester,
      attribute,
      nature,
      examination,
    ] = fields;
    late final String base;
    if (id.trim().isNotEmpty && counts[id] == 1) {
      base = 'id:$id';
    } else {
      final canonical = fields.map((s) => '${s.length}:$s').join();
      final digest = SHA256Digest().process(utf8.encode(canonical));
      base =
          'row:${digest.map((b) => b.toRadixString(16).padLeft(2, '0')).join()}';
    }
    final occurrence = occurrences[base] ?? 0;
    occurrences[base] = occurrence + 1;
    return (
      key: '$base:$occurrence',
      id: id,
      name: name,
      code: code,
      score: score,
      credit: credit,
      semester: semester,
      attribute: attribute,
      nature: nature,
      examination: examination,
    );
  }

  final average = _scalar(summary, 'pjxfjd');
  return (
    courses: List.unmodifiable(rows.map(course)),
    averageGpa: average.trim().isEmpty ? null : average,
  );
}

List<GradeSemester> gradeSemesters(JsonObject body) {
  final semesters = <String, GradeSemester>{};
  for (final row in featureArray(body).map(requireRow)) {
    final id = _scalar(row, 'semesterId');
    if (id.trim().isEmpty) throw const SchoolResponseException.incomplete();
    final name = _scalar(row, 'semesterName');
    semesters.putIfAbsent(
      id,
      () => (id: id, name: name.trim().isEmpty ? id : name),
    );
  }
  return List.unmodifiable(semesters.values);
}

String? currentGradeTerm(JsonObject body) {
  final rows = featureArray(body);
  if (rows.isEmpty) return null;
  final id = _scalar(requireRow(rows.first), 'semesterId');
  return id.trim().isEmpty ? null : id;
}

GradeResult searchGrades(GradeResult result, String query) {
  final q = query.trim().toLowerCase();
  if (q.isEmpty) return result;
  return (
    courses: List.unmodifiable(
      result.courses.where(
        (c) =>
            c.name.toLowerCase().contains(q) ||
            c.code.toLowerCase().contains(q),
      ),
    ),
    averageGpa: result.averageGpa,
  );
}

final _standardTerm = RegExp(r'^(\d{4})-(\d{4})-(\d+)$');
int _newestFirst(String a, String b) {
  if (a.isEmpty || b.isEmpty) return a.isEmpty ? (b.isEmpty ? 0 : 1) : -1;
  final left = _standardTerm.firstMatch(a), right = _standardTerm.firstMatch(b);
  if (left != null && right != null) {
    for (var i = 1; i <= 3; i++) {
      final comparison = BigInt.parse(right[i]!)
          .compareTo(BigInt.parse(left[i]!));
      if (comparison != 0) return comparison;
    }
  }
  return b.compareTo(a);
}

int compareGradeTerms(
  String left,
  String right, {
  required String leftId,
  required String rightId,
}) {
  final a = _standardTerm.firstMatch(leftId) ?? _standardTerm.firstMatch(left);
  final b =
      _standardTerm.firstMatch(rightId) ?? _standardTerm.firstMatch(right);
  if (a == null || b == null) {
    if (a != null) return -1;
    if (b != null) return 1;
    return leftId.compareTo(rightId);
  }
  for (var i = 1; i <= 3; i++) {
    final result = BigInt.parse(a[i]!).compareTo(BigInt.parse(b[i]!));
    if (result != 0) return result;
  }
  return leftId.compareTo(rightId);
}

Map<String, List<GradeCourse>> groupGrades(List<GradeCourse> courses) {
  final groups = <String, List<GradeCourse>>{};
  for (final c in courses) {
    (groups[c.semester.trim()] ??= []).add(c);
  }
  return {
    for (final s in groups.keys.toList()..sort(_newestFirst))
      s: List.unmodifiable(groups[s]!),
  };
}
