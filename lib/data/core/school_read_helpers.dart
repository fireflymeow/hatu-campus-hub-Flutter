import '../../l10n/generated/app_localizations.dart';
import '../app/feature_rows.dart';
import 'feature_response.dart';
import 'school_errors.dart';
import 'school_parser.dart';

/// 从 JSON 对象读取标量字段并归一为字符串，缺省返回空串。
String readScalar(JsonObject row, String field) => switch (row[field]) {
  null => '',
  String value => value,
  num value => value.toString(),
  bool value => value ? 'true' : 'false',
  _ => throw const SchoolResponseException.incomplete(),
};

/// 校验响应成功码并读取 `data` 数组；当学校无数据时仅允许 `data` 为 `null` 或空白字符串。
List<Object?> readOptionalArray(JsonObject body) {
  _ensureSuccess(body);
  final raw = body['data'];
  if (raw == null || (raw is String && raw.trim().isEmpty)) return const [];
  return requireArray(raw);
}

/// 校验响应成功码并要求 `data` 为对象。
JsonObject readObjectData(JsonObject body) {
  _ensureSuccess(body);
  return requireRow(body['data']);
}

/// 校验响应成功码并提取首个对象（支持 `data` 为单元素数组、空数组或对象）。
JsonObject? readFirstObjectData(JsonObject body) {
  _ensureSuccess(body);
  final raw = body['data'];
  if (raw == null) return null;
  if (raw is JsonObject) return raw;
  if (raw is List<Object?>) {
    if (raw.isEmpty) return null;
    return requireRow(raw.first);
  }
  throw const SchoolResponseException.incomplete();
}

/// 校验响应成功码并读取顶层指定数组字段（用于非 `data` 包装的强智响应）。
List<Object?> readNamedArray(JsonObject body, String field) {
  _ensureSuccess(body);
  final raw = body[field];
  if (raw == null) return const [];
  return requireArray(raw);
}

void _ensureSuccess(JsonObject response) {
  if (!SchoolParser.isSuccess(response)) {
    final detail = SchoolParser.message(response);
    if (SchoolParser.isDirectAuthenticationMessage(detail)) {
      throw const SchoolAuthenticationException();
    }
    if (SchoolParser.isUnauthorizedMessage(detail)) {
      throw const SchoolAuthenticationException(requiresSessionProbe: true);
    }
    throw const SchoolResponseException.unavailable();
  }
}

final _htmlBlockBreak = RegExp(
  r'<(?:br\s*/?|/p|/div|/li|/tr|/h[1-6])>',
  caseSensitive: false,
);
final _htmlTag = RegExp(r'<[^>]+>');
final _multiBlankLines = RegExp(r'\n{3,}');

/// 将强智接口返回的简易 HTML 片段转为可读纯文本。
String stripHtmlText(String raw) {
  if (raw.trim().isEmpty) return '';
  final withBreaks = raw
      .replaceAll('\r\n', '\n')
      .replaceAll(_htmlBlockBreak, '\n')
      .replaceAll(_htmlTag, '');
  final decoded = withBreaks
      .replaceAll('&nbsp;', ' ')
      .replaceAll('&amp;', '&')
      .replaceAll('&lt;', '<')
      .replaceAll('&gt;', '>')
      .replaceAll('&quot;', '"')
      .replaceAll('&#39;', "'");
  final lines = [for (final line in decoded.split('\n')) line.trimRight()];
  return lines.join('\n').replaceAll(_multiBlankLines, '\n\n').trim();
}

/// 统一把教务读取异常映射为本地化错误提示。
String mapSchoolReadFailure(
  AppLocalizations strings,
  Object? reason, {
  required String fallback,
}) => switch (reason) {
  SchoolAuthenticationException() => strings.schoolErrorSessionExpired,
  SchoolNetworkException() => strings.schoolErrorNetwork,
  SchoolRateLimitException() => strings.schoolErrorRateLimited,
  SchoolLoginException(:final needsCaptcha) =>
    needsCaptcha
        ? strings.schoolErrorLoginCaptcha
        : strings.schoolErrorLoginFailed,
  SchoolResponseException(:final problem) => switch (problem) {
    SchoolResponseProblem.incomplete => strings.coreSchoolErrorIncomplete,
    SchoolResponseProblem.unavailable => strings.coreSchoolErrorUnavailable,
    SchoolResponseProblem.profileMismatch =>
      strings.coreSchoolErrorProfileMismatch,
    SchoolResponseProblem.missingLoginSession =>
      strings.coreSchoolErrorLoginNoSession,
    SchoolResponseProblem.studentsOnly => strings.coreSchoolErrorStudentsOnly,
  },
  _ => fallback,
};
