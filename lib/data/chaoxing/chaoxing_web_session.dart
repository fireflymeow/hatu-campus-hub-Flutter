import 'package:dio/dio.dart';

import '../homework/homework_transport.dart';

/// 超星登录/SSO 跳转链路与任务详情页中受信任的域名后缀。
const chaoxingTrustedHttpHostSuffixes = <String>{
  'chaoxing.com',
  'xuexi365.com',
  'chaoxing.net',
  'superlib.net',
  'chaoxing.edu.cn',
};

const cxHosts = [
  'chaoxing.com',
  'i.chaoxing.com',
  'passport2.chaoxing.com',
  'mooc1.chaoxing.com',
  'mooc1-1.chaoxing.com',
  'mooc2-ans.chaoxing.com',
];
const cxSessionCookies = {'_uid', 'UID'};
const cxLoginUrl =
    'https://passport2.chaoxing.com/login?fid=&refer=https%3A%2F%2Fi.chaoxing.com';
const _cxCookieDomain = '.chaoxing.com';
const _cxPollInterval = Duration(milliseconds: 600);
bool trustedCx(Uri uri) =>
    uri.scheme == 'https' &&
    uri.port == 443 &&
    uri.userInfo.isEmpty &&
    cxHosts.contains(uri.host);

class ChaoxingWebSession {
  ChaoxingWebSession(this.port);
  final HomeworkWebPort port;
  Future<void> prepareLogin() async {
    var failed = false;
    for (final host in cxHosts) {
      final origin = Uri.https(host);
      for (final cookie in await port.cookies(origin)) {
        // __Host- 必须是无 domain、path 为 / 的 host-only Cookie，补发 domain 反而删不掉。
        final hostOnly = cookie.name.startsWith('__Host-');
        final target = HomeworkCookie(
          cookie.name,
          path: hostOnly ? '/' : cookie.path,
          isSecure:
              hostOnly ||
              cookie.isSecure ||
              cookie.name.startsWith('__Secure-'),
        );
        // 单条失败不能中断其余 Cookie 和其余域，全部尝试完再报错。
        for (final domain
            in hostOnly
                ? const <String?>[null]
                : const <String?>[null, _cxCookieDomain]) {
          try {
            if (!await port.expire(origin, target, domain: domain)) {
              failed = true;
            }
          } on Object {
            // 宿主可能抛 Error 类（如 StateError），不能因此中断其余清理。
            failed = true;
          }
        }
      }
    }
    if (failed) throw const HomeworkCookieExpiryFailed();
  }

  Future<String> waitForLogin(
    Uri? Function() address,
    CancelToken token,
  ) async {
    // 登录后可能跳到名单外的超星子域；地址只决定何时开始读固定域的 Cookie。
    var left = false;
    while (true) {
      checkActive(token);
      final uri = address();
      // 新建的 WebView 尚未加载时报 about:blank，不能算作已离开登录页。
      if (uri != null &&
          uri.scheme == 'https' &&
          uri.host.isNotEmpty &&
          !(uri.host == 'passport2.chaoxing.com' &&
              uri.path.startsWith('/login'))) {
        left = true;
      }
      if (left) {
        final values = <String, String>{};
        for (final host in cxHosts) {
          checkActive(token);
          for (final cookie in await port.cookies(Uri.https(host))) {
            values[cookie.name] = cookie.value;
          }
        }
        checkActive(token);
        if (cxSessionCookies.every(
          (n) => values[n]?.trim().isNotEmpty ?? false,
        )) {
          return values.entries.map((e) => '${e.key}=${e.value}').join('; ');
        }
      }
      // 与取消令牌竞速：关闭页面后立刻退出，不再多等一轮或再读 Cookie。
      await Future.any<void>([
        Future<void>.delayed(_cxPollInterval),
        token.whenCancel.then<void>((_) {}),
      ]);
    }
  }

  Future<void> openTask(
    Uri uri, {
    Set<String>? allowedHttpsHosts = chaoxingTrustedHttpHostSuffixes,
  }) {
    if (!trustedCx(uri)) throw const FormatException('Invalid task URL');
    return port.openTask(
      uri,
      homeworkDesktopUa,
      allowedHttpsHosts: allowedHttpsHosts,
    );
  }
}
