import 'package:android_intent_plus/android_intent.dart';
import 'package:android_intent_plus/flag.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';

import 'library_web_policy.dart';

const libraryOrigin = 'https://$libraryHost';
const _hostPrefix = '__Host-';
const _libraryParentDomain = '.libsp.cn';

/// 退出清理最多等 5 秒：超时按失败上报，不让 WebView 清理卡住退出流程（D13）。
const libraryBrowserClearTimeout = Duration(seconds: 5);

abstract interface class LibraryBrowserOriginCleaner {
  void markUsed();
  Future<void> clearLibraryOrigin();
  Future<void> clearIfUsed();
}

extension LibraryBrowserOriginCleanerLogout on LibraryBrowserOriginCleaner {
  /// 登出/切号强制按源清理，消除仅内存态 `_used` 在强杀重启后的清理盲区。
  Future<void> clearOnLogout({Duration timeout = libraryBrowserClearTimeout}) {
    final self = this;
    if (self is InAppWebViewLibraryBrowserCleaner) {
      return self.clearOnLogout();
    }
    return clearLibraryOrigin().timeout(timeout);
  }
}

typedef DeleteOriginStorage = Future<void> Function(String origin);
typedef ReadOriginCookies = Future<List<Cookie>> Function(WebUri url);
typedef ExpireCookie = Future<bool> Function({
  required WebUri url,
  required String name,
  required String path,
  String? domain,
});
typedef DeleteOriginCookies = Future<bool> Function({
  required WebUri url,
  required String path,
  String? domain,
});

/// 仅清理本馆可信源的 WebStorage 与 Cookie，禁止触碰教务、超星、传智等其他业务会话。
class InAppWebViewLibraryBrowserCleaner implements LibraryBrowserOriginCleaner {
  InAppWebViewLibraryBrowserCleaner({
    this._deleteOrigin,
    this._getCookies,
    this._expireCookie,
    this._deleteCookies,
    this.timeout = libraryBrowserClearTimeout,
  });

  final DeleteOriginStorage? _deleteOrigin;
  final ReadOriginCookies? _getCookies;
  final ExpireCookie? _expireCookie;
  final DeleteOriginCookies? _deleteCookies;
  final Duration timeout;
  var _used = false;
  var _generation = 0;

  @visibleForTesting
  bool get used => _used;

  @override
  void markUsed() {
    _used = true;
    _generation++;
  }

  @override
  Future<void> clearIfUsed() async {
    if (!_used) return;
    await clearLibraryOrigin().timeout(timeout);
  }

  /// 登出/切号强制执行带超时保护的按源清理，不依赖本次进程是否曾标记 `_used`。
  Future<void> clearOnLogout() => clearLibraryOrigin().timeout(timeout);

  @override
  Future<void> clearLibraryOrigin() async {
    _used = false;
    // 新会话进入（markUsed）会递增代际；看到代际变化的旧清理立即收手，不删新会话 Cookie。
    final generation = _generation;
    final originUri = WebUri(libraryOrigin);
    try {
      final deleteOrigin =
          _deleteOrigin ??
          (String origin) =>
              WebStorageManager.instance().deleteOrigin(origin: origin);
      await deleteOrigin(libraryOrigin);
    } on Object {
      // 设备缺少 WebView 或底层平台清理失败时，继续执行 Cookie 按源清理。
    }
    if (generation != _generation) return;
    try {
      final getCookies =
          _getCookies ??
          (WebUri url) => CookieManager.instance().getCookies(url: url);
      // 过期写入取代 deleteCookie：`__Host-` / `__Secure-` 前缀 Cookie 只有
      // 带 Secure 的过期 Set-Cookie 才删得掉。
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

      // Android 插件的 setCookie / deleteCookies 内部已同步 flush；
      // 严禁调用独立 flush()（1.2.0-beta.3 在 Android 上未回调 result.success）。
      final cookies = await getCookies(originUri);
      for (final cookie in cookies) {
        if (generation != _generation) return;
        final name = cookie.name.trim();
        if (name.isEmpty) continue;
        if (name.startsWith(_hostPrefix)) {
          // `__Host-` 前缀禁止带 Domain，path 必须为 '/'。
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
            domain: libraryHost,
          );
          await expireCookie(
            url: originUri,
            name: name,
            path: path,
            domain: '.$libraryHost',
          );
          await expireCookie(
            url: originUri,
            name: name,
            path: path,
            domain: _libraryParentDomain,
          );
        }
      }
      if (generation != _generation) return;
      await deleteCookies(url: originUri, path: '/');
    } on Object {
      // 不让页面卸载或账号清理因 WebView 平台异常崩溃。
    }
  }
}

Future<bool> openExternalLibraryUrl(String url) async {
  final uri = Uri.tryParse(url);
  if (uri == null ||
      (uri.scheme != 'https' && uri.scheme != 'http') ||
      uri.host.isEmpty) {
    return false;
  }
  try {
    await AndroidIntent(
      action: 'action_view',
      data: url,
      flags: const [Flag.FLAG_ACTIVITY_NEW_TASK],
    ).launch();
    return true;
  } on Object {
    return false;
  }
}
