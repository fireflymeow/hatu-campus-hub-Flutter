import 'package:flutter/widgets.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:hatucampushub/data/homework/homework_transport.dart';
import 'package:prism_ui/prism_ui.dart';

import 'homework_web_view.dart';

typedef OpenHomeworkPage = Future<void> Function(
  Uri uri,
  String userAgent, {
  required bool allowAttachments,
});

typedef OpenHomeworkTaskPage = Future<void> Function(
  Uri uri,
  String userAgent, {
  required bool allowAttachments,
  Set<String>? allowedHttpsHosts,
});

class InAppHomeworkWebPort implements HomeworkWebPort {
  factory InAppHomeworkWebPort(OpenHomeworkPage openPage) =>
      InAppHomeworkWebPort.withAllowedHosts(
        (uri, userAgent, {required allowAttachments, allowedHttpsHosts}) =>
            openPage(uri, userAgent, allowAttachments: allowAttachments),
      );

  InAppHomeworkWebPort.withAllowedHosts(this._openTask);

  factory InAppHomeworkWebPort.push(
    BuildContext context, {
    required String title,
    Set<String> allowedHttpHostSuffixes = const {},
  }) => InAppHomeworkWebPort.withAllowedHosts((
    uri,
    userAgent, {
    required allowAttachments,
    allowedHttpsHosts,
  }) async {
    await BaseNavigator.push<String>(
      context,
      HomeworkWebView(
        title: title,
        uri: uri,
        userAgent: userAgent,
        allowAttachments: allowAttachments,
        allowedHttpHostSuffixes: allowedHttpHostSuffixes,
        allowedHttpsHosts: allowedHttpsHosts,
      ),
    );
  });

  final OpenHomeworkTaskPage _openTask;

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
    Set<String>? allowedHttpsHosts,
  }) => _openTask(
    uri,
    userAgent,
    allowAttachments: allowAttachments,
    allowedHttpsHosts: allowedHttpsHosts,
  );
}
