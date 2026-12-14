/// 诊断导出前的隐私脱敏与 fail-closed 校验。
///
/// 该模块宁可误伤并拒绝导出，也不把疑似凭据、个人身份或本机路径带出设备。
library;

const _redacted = '<redacted>';
const _redactedToken = '<redacted-token>';
const _redactedEmail = '<redacted-email>';
const _redactedPhone = '<redacted-phone>';
const _redactedIdCard = '<redacted-id-card>';
const _redactedStudentId = '<redacted-student-id>';
const _redactedPath = '<redacted-path>';
const _redactedUrl = '<redacted-url>';

const _sensitiveKeyAlternation =
    'access[-_]?token|refresh[-_]?token|id[-_]?token|auth[-_]?token|'
    'x-api-key|api[-_]?key|client[-_]?secret|session[-_]?id|'
    'password|passwd|token|secret|session|cookie|key|pwd';

const _sensitiveStructuredKeyAlternation =
    'authorization|proxy-authorization|$_sensitiveKeyAlternation';

final _sensitiveKeyNamePattern = RegExp(
  '^(?:$_sensitiveStructuredKeyAlternation)\$',
  caseSensitive: false,
);

final _userInfoUrlPattern = RegExp(
  r'\b[a-zA-Z][a-zA-Z0-9+.-]*://[^\s/@]+@[^\s]+',
);

final _authorizationHeaderPattern = RegExp(
  r'\b(proxy-authorization|authorization)(\s*:\s*)(bearer|basic)\s+([^\s,;\r\n]+)',
  caseSensitive: false,
);

final _rawAuthorizationHeaderPattern = RegExp(
  r'\b(proxy-authorization|authorization)([ \t]*:[ \t]*)(?![ \t]*(?:bearer|basic)\s+)([^\r\n]+)',
  caseSensitive: false,
);

final _bearerTokenPattern = RegExp(
  r'\b(bearer)(\s+)([A-Za-z0-9._~+/=-]+)',
  caseSensitive: false,
);

final _cookieHeaderPattern = RegExp(
  r'\b(set-cookie|cookie)(\s*:\s*)([^\r\n]+)',
  caseSensitive: false,
);

final _sensitiveJsonValuePattern = RegExp(
  '("(?:$_sensitiveStructuredKeyAlternation)"\\s*:\\s*")'
  '((?:\\\\.|[^"\\\\\\r\\n])*)'
  '(")',
  caseSensitive: false,
);

final _sensitiveJsonUnquotedValuePattern = RegExp(
  '("(?:$_sensitiveStructuredKeyAlternation)"\\s*:\\s*)'
  "([^\\s\"',\\{\\}\\[\\]\\r\\n]+)",
  caseSensitive: false,
);

final _sensitiveKeyValuePattern = RegExp(
  "(?<![A-Za-z0-9])([A-Za-z0-9_-]*(?:$_sensitiveKeyAlternation))(\\s*[:=]\\s*)([\"']?)([^\\s&;,\"'\\r\\n]+)",
  caseSensitive: false,
);

final _secretTokenPatterns = <RegExp>[
  RegExp(r'\bsk-[A-Za-z0-9_-]+\b', caseSensitive: false),
  RegExp(r'\bgithub_pat_[A-Za-z0-9_]+\b', caseSensitive: false),
  RegExp(r'\bghp_[A-Za-z0-9]+\b', caseSensitive: false),
  RegExp(r'\bAIza[0-9A-Za-z_-]+\b'),
  RegExp(r'\bya29\.[0-9A-Za-z_-]+\b'),
  RegExp(r'\beyJ[A-Za-z0-9_-]*\.[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+\b'),
];

final _emailPattern = RegExp(
  r'\b[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}\b',
);
final _idCardPattern = RegExp(r'(?<![A-Za-z0-9])\d{17}[\dXx](?![A-Za-z0-9])');
final _chinaMobilePattern = RegExp(
  r'(?<![A-Za-z0-9])1[3-9]\d{9}(?![A-Za-z0-9])',
);
final _studentIdPattern = RegExp(r'(?<![A-Za-z0-9])\d{8,14}(?![A-Za-z0-9])');

final _windowsUserPathPattern = RegExp(
  r'\b[A-Za-z]:[\\/]+Users[\\/][^\s"<>|]+',
  caseSensitive: false,
);
final _unixUserPathPattern = RegExp(
  r'/(?:Users|home)/[^/\s"<>|]+(?:/[^\s"<>|]+)?',
);
final _androidUserPathPattern = RegExp(
  r'(?:/(?:data/user|storage/emulated)/\d+|/data/data/[^/\s"<>|]+|/sdcard)(?:/[^\s"<>|]+)?',
);

/// 诊断报告中检测到残留敏感模式时抛出的 fail-closed 异常。
///
/// 异常文案刻意不携带命中内容，避免错误链路二次泄露隐私。
class DiagnosticRedactionException implements Exception {
  const DiagnosticRedactionException();

  @override
  String toString() => 'Diagnostic payload contains sensitive data';
}

/// 对任意文本执行不可逆脱敏，返回可安全写入诊断事件的文本。
String redactText(String text) {
  if (text.isEmpty) return text;
  var redacted = text;

  redacted = redacted.replaceAllMapped(
    _userInfoUrlPattern,
    (_) => _redactedUrl,
  );
  redacted = redacted.replaceAllMapped(
    _authorizationHeaderPattern,
    (match) => '${match.group(1)}${match.group(2)}${match.group(3)} $_redacted',
  );
  redacted = redacted.replaceAllMapped(
    _rawAuthorizationHeaderPattern,
    (match) => '${match.group(1)}${match.group(2)}$_redacted',
  );
  redacted = redacted.replaceAllMapped(
    _bearerTokenPattern,
    (match) => '${match.group(1)}${match.group(2)}$_redacted',
  );
  redacted = redacted.replaceAllMapped(
    _cookieHeaderPattern,
    (match) => '${match.group(1)}${match.group(2)}$_redacted',
  );
  redacted = redacted.replaceAllMapped(
    _sensitiveJsonValuePattern,
    (match) => '${match.group(1)}$_redacted${match.group(3)}',
  );
  redacted = redacted.replaceAllMapped(
    _sensitiveJsonUnquotedValuePattern,
    (match) => '${match.group(1)}"$_redacted"',
  );
  redacted = redacted.replaceAllMapped(
    _sensitiveKeyValuePattern,
    (match) => '${match.group(1)}${match.group(2)}$_redacted',
  );

  for (final pattern in _secretTokenPatterns) {
    redacted = redacted.replaceAll(pattern, _redactedToken);
  }
  redacted = redacted.replaceAll(_emailPattern, _redactedEmail);
  redacted = redacted.replaceAll(_idCardPattern, _redactedIdCard);
  redacted = redacted.replaceAll(_chinaMobilePattern, _redactedPhone);
  redacted = redacted.replaceAll(_studentIdPattern, _redactedStudentId);

  redacted = redacted.replaceAll(_windowsUserPathPattern, _redactedPath);
  redacted = redacted.replaceAll(_unixUserPathPattern, _redactedPath);
  redacted = redacted.replaceAll(_androidUserPathPattern, _redactedPath);
  return redacted;
}

/// 递归校验待导出 JSON 没有残留敏感内容；命中即 fail-closed 抛错。
///
/// 仅允许 JSON 标量、List 与 String-key Map。其他对象同样视为不可导出，
/// 防止调用方误把未脱敏对象序列化进报告。
void assertNoSensitivePayload(Object? jsonValue) {
  void visit(Object? value) {
    if (value == null || value is bool) return;
    if (value is String) {
      if (_containsSensitiveText(value)) {
        throw const DiagnosticRedactionException();
      }
      return;
    }
    if (value is num) {
      if (_containsSensitiveNumber(value)) {
        throw const DiagnosticRedactionException();
      }
      return;
    }
    if (value is Map) {
      for (final entry in value.entries) {
        final key = entry.key;
        if (key is! String ||
            _sensitiveKeyNamePattern.hasMatch(key) ||
            _containsSensitiveText(key)) {
          throw const DiagnosticRedactionException();
        }
        visit(entry.value);
      }
      return;
    }
    if (value is Iterable) {
      for (final item in value) {
        visit(item);
      }
      return;
    }
    throw const DiagnosticRedactionException();
  }

  visit(jsonValue);
}

bool _isRedactedPlaceholder(String? value) => value == _redacted;

bool _containsSensitiveText(String text) {
  if (_userInfoUrlPattern.hasMatch(text)) return true;

  for (final match in _authorizationHeaderPattern.allMatches(text)) {
    if (!_isRedactedPlaceholder(match.group(4))) return true;
  }
  for (final match in _rawAuthorizationHeaderPattern.allMatches(text)) {
    if (!_isRedactedPlaceholder(match.group(3)?.trim())) return true;
  }
  for (final match in _bearerTokenPattern.allMatches(text)) {
    if (!_isRedactedPlaceholder(match.group(3))) return true;
  }
  for (final match in _cookieHeaderPattern.allMatches(text)) {
    if (!_isRedactedPlaceholder(match.group(3)?.trim())) return true;
  }
  for (final match in _sensitiveJsonValuePattern.allMatches(text)) {
    if (!_isRedactedPlaceholder(match.group(2))) return true;
  }
  for (final match in _sensitiveJsonUnquotedValuePattern.allMatches(text)) {
    if (!_isRedactedPlaceholder(match.group(2))) return true;
  }
  for (final match in _sensitiveKeyValuePattern.allMatches(text)) {
    if (!_isRedactedPlaceholder(match.group(4))) return true;
  }

  for (final pattern in _secretTokenPatterns) {
    if (pattern.hasMatch(text)) return true;
  }
  if (_emailPattern.hasMatch(text) ||
      _idCardPattern.hasMatch(text) ||
      _chinaMobilePattern.hasMatch(text) ||
      _studentIdPattern.hasMatch(text) ||
      _windowsUserPathPattern.hasMatch(text) ||
      _unixUserPathPattern.hasMatch(text) ||
      _androidUserPathPattern.hasMatch(text)) {
    return true;
  }
  return false;
}

bool _containsSensitiveNumber(num value) {
  if (!value.isFinite) return true;
  final integral = value is int || value == value.roundToDouble();
  if (!integral) return false;
  final digits = value.abs().round().toString().length;
  return digits >= 8 && digits <= 14;
}
