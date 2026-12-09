import '../core/feature_response.dart';
import '../core/school_read_helpers.dart';

typedef StudentRollInfo = ({
  String studentId,
  String name,
  String gender,
  String department,
  String major,
  String className,
  String ethnicity,
  String birthday,
  String idNumber,
});

/// 解析 `/student/xsXjxx_ck`。
StudentRollInfo? parseStudentRollInfo(JsonObject body) {
  final row = readFirstObjectData(body);
  if (row == null) return null;
  return (
    studentId: readScalar(row, 'xh').trim(),
    name: readScalar(row, 'xm').trim(),
    gender: readScalar(row, 'xb').trim(),
    department: readScalar(row, 'yx').trim(),
    major: readScalar(row, 'zymc').trim(),
    className: readScalar(row, 'bj').trim(),
    ethnicity: readScalar(row, 'mz').trim(),
    birthday: readScalar(row, 'csrq').trim(),
    idNumber: readScalar(row, 'sfzjh').trim(),
  );
}

/// 对身份证号等高敏感标识做默认掩码：长度 >= 8 时仅露出前 3 位与后 4 位。
String maskSensitiveIdentifier(String raw) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty) return '';
  final chars = trimmed.runes.toList();
  final len = chars.length;
  if (len <= 2) {
    return '*' * len;
  }
  if (len < 8) {
    return '${String.fromCharCode(chars.first)}'
        '${'*' * (len - 2)}'
        '${String.fromCharCode(chars.last)}';
  }
  final prefix = String.fromCharCodes(chars.sublist(0, 3));
  final suffix = String.fromCharCodes(chars.sublist(len - 4));
  return '$prefix${'*' * (len - 7)}$suffix';
}
