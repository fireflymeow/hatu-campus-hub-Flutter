import '../plugins/plugin_package.dart';

const webLoginDefaultUrl = 'https://mjwxt.hatu.edu.cn/sjd/';

final _schemePrefix = RegExp(r'^[a-zA-Z][a-zA-Z0-9+.-]*:');
final _hostAndPort = RegExp(
  r'^(?:[^:/?#\\]+\.[^:/?#\\]+|localhost):\d+(?:[/?#\\]|$)',
  caseSensitive: false,
);
final _rawControl = RegExp(r'[\x00-\x1f\x7f]');
final _control = RegExp(r'[\x00-\x20\x7f]');

Uri? normalizeWebLoginAddress(String? address) {
  if (address == null || _rawControl.hasMatch(address)) return null;
  final text = address.trim();
  if (text.isEmpty) return null;
  return httpsWebLoginUrl(
    _schemePrefix.hasMatch(text) && !_hostAndPort.hasMatch(text)
        ? text
        : 'https://$text',
  );
}

Uri? httpsWebLoginUrl(String? url) {
  if (url == null || _rawControl.hasMatch(url)) return null;
  final text = url.trim();
  if (!text.toLowerCase().startsWith('https://') || _control.hasMatch(text)) {
    return null;
  }
  final suffix = text.indexOf(RegExp(r'[?#]'));
  // Chromium treats a backslash before the query/fragment as a slash.
  final limit = suffix < 0 ? text.length : suffix;
  final normalized =
      text.substring(0, limit).replaceAll(r'\', '/') + text.substring(limit);
  final authorityEnd = normalized.indexOf(RegExp(r'[/?#]'), 8);
  final authority = authorityEnd < 0
      ? normalized.substring(8)
      : normalized.substring(8, authorityEnd);
  if (authority.contains('@')) return null;
  try {
    final uri = Uri.parse(normalized);
    if (!uri.hasAuthority ||
        uri.host.isEmpty ||
        uri.userInfo.isNotEmpty ||
        uri.port > 65535) {
      return null;
    }
    return uri;
  } on FormatException {
    return null;
  }
}

bool isSchoolUrl(String? url, {bool isMainFrame = true}) => isAllowedSchoolUrl(
  url,
  allowedHosts: const ['hatu.edu.cn'],
  isMainFrame: isMainFrame,
);

/// 校验目标 HTTPS URL 是否命中指定白名单域名（支持精确域名与 `*.domain` 子域匹配）。
bool isAllowedSchoolUrl(
  String? url, {
  List<String> allowedHosts = const ['hatu.edu.cn'],
  bool isMainFrame = true,
}) {
  if (!isMainFrame) return false;
  final host = httpsWebLoginUrl(url)?.host.toLowerCase();
  if (host == null || host.isEmpty) return false;
  for (final rawAllowed in allowedHosts) {
    final pattern = rawAllowed.trim().toLowerCase();
    if (pattern.isEmpty) continue;
    final base = pattern.startsWith('*.') ? pattern.substring(2) : pattern;
    if (base.isEmpty) continue;
    if (host == base || host.endsWith('.$base')) {
      return true;
    }
  }
  return false;
}

/// 按当前激活套组定制的登录与域名校验策略。
class SchoolOriginPolicy {
  const SchoolOriginPolicy({
    this.defaultLoginUrl = webLoginDefaultUrl,
    this.allowedHosts = const ['hatu.edu.cn'],
  });

  factory SchoolOriginPolicy.fromSuite(HatuPluginSuite? suite) {
    final tt = suite?.contributes.timetable;
    if (suite == null || tt == null) {
      return const SchoolOriginPolicy();
    }
    final hosts = suite.effectiveAllowedHosts;
    return SchoolOriginPolicy(
      defaultLoginUrl: tt.webLoginUrl.isNotEmpty
          ? tt.webLoginUrl
          : webLoginDefaultUrl,
      allowedHosts: hosts.isNotEmpty ? hosts : const ['hatu.edu.cn'],
    );
  }

  final String defaultLoginUrl;
  final List<String> allowedHosts;

  bool allowsUrl(String? url, {bool isMainFrame = true}) => isAllowedSchoolUrl(
    url,
    allowedHosts: allowedHosts,
    isMainFrame: isMainFrame,
  );
}
