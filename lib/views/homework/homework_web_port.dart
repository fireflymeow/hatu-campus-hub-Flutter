import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:hatucampushub/data/homework/homework_transport.dart';

typedef OpenHomeworkPage = Future<void> Function(
  Uri uri,
  String userAgent, {
  required bool allowAttachments,
});

class InAppHomeworkWebPort implements HomeworkWebPort {
  InAppHomeworkWebPort(this._openPage);

  final OpenHomeworkPage _openPage;

  @override
  Future<List<HomeworkCookie>> cookies(Uri origin) async {
    // Android 原生 CookieManager 会读取 HttpOnly Cookie。
    final cookies = await CookieManager.instance().getCookies(
      url: WebUri.uri(origin),
    );
    return [
      for (final cookie in cookies)
        HomeworkCookie(
          cookie.name,
          value: '${cookie.value}',
          path: cookie.path ?? '/',
          isSecure: cookie.isSecure ?? false,
        ),
    ];
  }

  @override
  Future<bool> expire(
    Uri origin,
    HomeworkCookie cookie, {
    String? domain,
  }) async {
    // setCookie 含 Android 原生 flush，独立的 flush 不会回调 Dart。
    return CookieManager.instance().setCookie(
      url: WebUri.uri(origin),
      name: cookie.name,
      value: '',
      path: cookie.path,
      maxAge: 0,
      domain: domain,
      isSecure: cookie.isSecure,
    );
  }

  @override
  Future<void> openTask(
    Uri uri,
    String userAgent, {
    bool allowAttachments = false,
  }) => _openPage(uri, userAgent, allowAttachments: allowAttachments);
}
