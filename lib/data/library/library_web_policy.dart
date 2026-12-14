const libraryHost = 'mfindhatu.libsp.cn';
const libraryHome = 'https://$libraryHost/#/Home';

// 先匹配原始 authority，避免 URI 规范化抹去空 userinfo 或路径中的点段。
final _trusted = RegExp(r'^https://mfindhatu\.libsp\.cn(?::443)?(?:[/?#]|$)');
final _login = RegExp(r'^https://mfindhatu\.libsp\.cn(?::443)?/?#/login$');
final _rawControlChars = RegExp(r'[\x00-\x1f\x7f]');
final _disallowedUrlChars = RegExp(r'[\x00-\x20\x7f]');
final _ipv4Pattern = RegExp(r'^\d{1,3}(?:\.\d{1,3}){3}$');

const _multiPartPublicSuffixes = <String>{
  'com.cn',
  'edu.cn',
  'org.cn',
  'gov.cn',
  'net.cn',
  'ac.cn',
  'co.uk',
  'org.uk',
  'ac.uk',
  'com.hk',
  'edu.hk',
  'com.tw',
  'edu.tw',
};

const _sensitiveDatabaseQueryKeys = <String>{
  'loginname',
  'loginpwd',
  'username',
  'password',
  'pwd',
  'passwd',
  'token',
  'secret',
};

bool trustedLibraryPage(String? url) =>
    url != null && _trusted.hasMatch(url) && Uri.tryParse(url) != null;

/// 个人图书馆只放行本馆源的子框架。Android 侧以 `Matcher.matches()` 全串匹配该正则，
/// 命中即取消该子框架加载，因此写成否定前瞻的整串匹配。
const librarySubFrameCancelPattern =
    r'^(?!https://mfindhatu\.libsp\.cn(?::443)?(?:[/?#]|$)).*$';

bool canFillLibraryPage(
  String? url, {
  required bool mainFrame,
  required bool pageLoaded,
}) => mainFrame && pageLoaded && url != null && _login.hasMatch(url);

bool _hasAuthorityAtSign(String text) {
  final afterScheme = text.indexOf('://');
  if (afterScheme < 0) return false;
  final end = text.indexOf(RegExp(r'[/?#]'), afterScheme + 3);
  final authority = end < 0
      ? text.substring(afterScheme + 3)
      : text.substring(afterScheme + 3, end);
  return authority.contains('@');
}

String _registrableDomain(String host) {
  final normalized = host.trim().toLowerCase();
  if (normalized.isEmpty ||
      normalized == 'localhost' ||
      normalized.contains(':') ||
      _ipv4Pattern.hasMatch(normalized)) {
    return normalized;
  }
  final parts = normalized.split('.');
  if (parts.length <= 2) return normalized;
  final lastTwo = '${parts[parts.length - 2]}.${parts[parts.length - 1]}';
  if (_multiPartPublicSuffixes.contains(lastTwo)) {
    return parts.length >= 3
        ? '${parts[parts.length - 3]}.$lastTwo'
        : normalized;
  }
  return lastTwo;
}

/// 根据外部数据库初始 HTTPS 地址派生可信主机后缀集合（主域及同主域子域）。
Set<String> databaseAllowedHostSuffixesForUrl(String? initialUrl) {
  if (initialUrl == null || _rawControlChars.hasMatch(initialUrl)) {
    return const {};
  }
  final text = initialUrl.trim();
  if (text.isEmpty ||
      _disallowedUrlChars.hasMatch(text) ||
      _hasAuthorityAtSign(text)) {
    return const {};
  }
  final uri = Uri.tryParse(text);
  if (uri == null ||
      uri.scheme != 'https' ||
      !uri.hasAuthority ||
      uri.host.isEmpty ||
      uri.userInfo.isNotEmpty) {
    return const {};
  }
  final domain = _registrableDomain(uri.host);
  return domain.isEmpty ? const {} : {domain};
}

bool isAllowedDatabaseHost(String host, Iterable<String> allowedHostSuffixes) {
  final normalizedHost = host.trim().toLowerCase();
  if (normalizedHost.isEmpty) return false;
  for (final rawSuffix in allowedHostSuffixes) {
    var suffix = rawSuffix.trim().toLowerCase();
    if (suffix.startsWith('*.')) {
      suffix = suffix.substring(2);
    } else if (suffix.startsWith('.')) {
      suffix = suffix.substring(1);
    }
    if (suffix.isEmpty) continue;
    if (normalizedHost == suffix || normalizedHost.endsWith('.$suffix')) {
      return true;
    }
  }
  return false;
}

/// 剥离外部数据库链接中的敏感查询参数（如内置机构账号 `loginName` / `loginPwd`），
/// 避免外部浏览器按钮状态或外跳 Intent 泄露明文账密。
String? sanitizeDatabaseExternalUrl(String? raw) {
  if (raw == null || _rawControlChars.hasMatch(raw)) return null;
  final text = raw.trim();
  if (text.isEmpty ||
      _disallowedUrlChars.hasMatch(text) ||
      _hasAuthorityAtSign(text)) {
    return null;
  }
  final uri = Uri.tryParse(text);
  if (uri == null ||
      !uri.hasScheme ||
      (uri.scheme != 'https' && uri.scheme != 'http') ||
      uri.host.isEmpty ||
      uri.userInfo.isNotEmpty) {
    return null;
  }
  if (!uri.hasQuery) return text;
  final filtered = <String, List<String>>{};
  var removed = false;
  uri.queryParametersAll.forEach((key, values) {
    if (_sensitiveDatabaseQueryKeys.contains(key.toLowerCase())) {
      removed = true;
    } else {
      filtered[key] = values;
    }
  });
  if (!removed) return text;
  if (filtered.isEmpty) {
    return Uri(
      scheme: uri.scheme,
      host: uri.host,
      port: uri.hasPort ? uri.port : null,
      path: uri.path,
      fragment: uri.hasFragment ? uri.fragment : null,
    ).toString();
  }
  return uri.replace(queryParameters: filtered).toString();
}

enum LibraryNavigation { load, openExternally, block }

LibraryNavigation libraryNavigation(
  String url, {
  required bool mainFrame,
  required bool database,
  Iterable<String>? allowedDatabaseHostSuffixes,
}) {
  if (_rawControlChars.hasMatch(url)) return LibraryNavigation.block;
  final text = url.trim();
  if (text.isEmpty ||
      _disallowedUrlChars.hasMatch(text) ||
      _hasAuthorityAtSign(text)) {
    return LibraryNavigation.block;
  }
  final uri = Uri.tryParse(text);
  if (uri == null ||
      !uri.hasScheme ||
      uri.userInfo.isNotEmpty ||
      uri.port > 65535) {
    return LibraryNavigation.block;
  }
  if (uri.scheme == 'https' && uri.host.isNotEmpty) {
    if (database) {
      if (allowedDatabaseHostSuffixes != null &&
          isAllowedDatabaseHost(uri.host, allowedDatabaseHostSuffixes)) {
        return LibraryNavigation.load;
      }
      return mainFrame
          ? LibraryNavigation.openExternally
          : LibraryNavigation.block;
    }
    if (trustedLibraryPage(text)) return LibraryNavigation.load;
    return mainFrame
        ? LibraryNavigation.openExternally
        : LibraryNavigation.block;
  }
  if (mainFrame && database && uri.scheme == 'http' && uri.host.isNotEmpty) {
    return LibraryNavigation.openExternally;
  }
  return LibraryNavigation.block;
}
