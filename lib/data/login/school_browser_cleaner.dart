import 'package:flutter_inappwebview/flutter_inappwebview.dart';

import 'school_origin.dart';

const schoolDefaultOrigin = 'https://mjwxt.hatu.edu.cn';
const _hostPrefix = '__Host-';

/// 登出/切号清理教务 WebView 源超时上限，避免底层阻塞退出流程。
const schoolBrowserClearTimeout = Duration(seconds: 5);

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

abstract interface class SchoolBrowserOriginCleaner {
  Future<void> clearSchoolOrigins({Iterable<String> extraOrigins = const []});
}

typedef DeleteSchoolOriginStorage = Future<void> Function(String origin);
typedef ReadSchoolOriginCookies = Future<List<Cookie>> Function(WebUri url);
typedef ExpireSchoolCookie = Future<bool> Function({
  required WebUri url,
  required String name,
  required String path,
  String? domain,
});
typedef DeleteSchoolOriginCookies = Future<bool> Function({
  required WebUri url,
  required String path,
  String? domain,
});

/// 规范化待清理的教务源列表：始终包含默认教务源，并合并活跃教务套组的 `webLoginUrl` Origin。
List<String> resolveSchoolClearOrigins({
  Iterable<String> extraOrigins = const [],
}) {
  final resolved = <String>{schoolDefaultOrigin};
  for (final raw in extraOrigins) {
    final uri = httpsWebLoginUrl(raw);
    if (uri != null) {
      resolved.add(uri.origin);
    }
  }
  return List<String>.unmodifiable(resolved);
}

String? _parentCookieDomain(String host) {
  final lower = host.toLowerCase();
  final parts = lower.split('.');
  if (parts.length < 3) return null;
  final parent = parts.sublist(1).join('.');
  if (_multiPartPublicSuffixes.contains(parent)) return null;
  return '.$parent';
}

/// 仅按源清理教务 WebView 的 WebStorage 与 Cookie，不触碰无关业务会话。
class InAppWebViewSchoolBrowserCleaner implements SchoolBrowserOriginCleaner {
  InAppWebViewSchoolBrowserCleaner({
    this._deleteOrigin,
    this._getCookies,
    this._expireCookie,
    this._deleteCookies,
    this.timeout = schoolBrowserClearTimeout,
  });

  final DeleteSchoolOriginStorage? _deleteOrigin;
  final ReadSchoolOriginCookies? _getCookies;
  final ExpireSchoolCookie? _expireCookie;
  final DeleteSchoolOriginCookies? _deleteCookies;
  final Duration timeout;

  @override
  Future<void> clearSchoolOrigins({Iterable<String> extraOrigins = const []}) =>
      _clearOrigins(resolveSchoolClearOrigins(extraOrigins: extraOrigins))
          .timeout(timeout);

  Future<void> _clearOrigins(List<String> origins) async {
    for (final origin in origins) {
      await _clearSingleOrigin(origin);
    }
  }

  Future<void> _clearSingleOrigin(String origin) async {
    final originUri = WebUri(origin);
    final host = Uri.parse(origin).host.toLowerCase();
    final parentDomain = _parentCookieDomain(host);
    try {
      final deleteOrigin =
          _deleteOrigin ??
          (String value) =>
              WebStorageManager.instance().deleteOrigin(origin: value);
      await deleteOrigin(origin);
    } on Object {
      // 设备缺少 WebView 或测试环境未初始化平台通道时，继续尝试 Cookie 清理。
    }

    try {
      final getCookies =
          _getCookies ??
          (WebUri url) => CookieManager.instance().getCookies(url: url);
      // 过期写入取代直接删名：`__Host-` / `__Secure-` 前缀 Cookie 需要带 Secure 过期覆盖。
      final expireCookie =
          _expireCookie ??
          ({
            required WebUri url,
            required String name,
            required String path,
            String? domain,
          }) => CookieManager.instance().setCookie(
            url: url,
            name: name,
            value: '',
            path: path,
            domain: domain,
            maxAge: 0,
            isSecure: true,
          );
      final deleteCookies =
          _deleteCookies ??
          ({required WebUri url, required String path, String? domain}) =>
              CookieManager.instance().deleteCookies(
                url: url,
                path: path,
                domain: domain,
              );

      // Android 插件的 setCookie / deleteCookies 内部已同步落盘；严禁单独调用底层 flush。
      final cookies = await getCookies(originUri);
      for (final cookie in cookies) {
        final name = cookie.name.trim();
        if (name.isEmpty) continue;
        if (name.startsWith(_hostPrefix)) {
          // `__Host-` 前缀禁止带 Domain，且 path 必须为 '/'。
          await expireCookie(url: originUri, name: name, path: '/');
          continue;
        }
        final path = (cookie.path?.isNotEmpty == true) ? cookie.path! : '/';
        final domain = cookie.domain?.trim();
        if (domain != null && domain.isNotEmpty) {
          await expireCookie(
            url: originUri,
            name: name,
            path: path,
            domain: domain,
          );
        } else {
          await expireCookie(url: originUri, name: name, path: path);
          await expireCookie(
            url: originUri,
            name: name,
            path: path,
            domain: host,
          );
          await expireCookie(
            url: originUri,
            name: name,
            path: path,
            domain: '.$host',
          );
          if (parentDomain != null) {
            await expireCookie(
              url: originUri,
              name: name,
              path: path,
              domain: parentDomain,
            );
          }
        }
      }
      await deleteCookies(url: originUri, path: '/');
    } on Object {
      // 不让账号清理因 WebView 平台不可用而崩溃。
    }
  }
}
