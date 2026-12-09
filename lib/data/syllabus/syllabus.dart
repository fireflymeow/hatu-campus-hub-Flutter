import '../app/feature_rows.dart';
import '../core/feature_response.dart';
import '../core/school_errors.dart';
import '../core/school_parser.dart';
import '../core/school_read_helpers.dart';

class SyllabusWeekItem {
  const SyllabusWeekItem({
    required this.weekNumber,
    required this.progressName,
  });

  final int weekNumber;
  final String progressName;
}

List<SyllabusWeekItem> parseSyllabusWeeks(JsonObject body) {
  if (!SchoolParser.isSuccess(body)) {
    if (SchoolParser.isAuthenticationMessage(SchoolParser.message(body))) {
      throw const SchoolAuthenticationException();
    }
    throw const SchoolResponseException.unavailable();
  }
  final rawData = body['data'];
  // 实测 /student/teachingProgress 无教学进度时返回字符串 "[]"。
  if (rawData is String && rawData.trim() == '[]') {
    return const [];
  }
  final raw = readOptionalArray(body);
  return [
    for (var i = 0; i < raw.length; i++)
      SyllabusWeekItem(
        weekNumber: i + 1,
        progressName: readScalar(requireRow(raw[i]), 'ProgressName').trim(),
      ),
  ];
}
