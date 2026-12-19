import 'package:dio/dio.dart';

import '../homework/homework_transport.dart';
import 'ityxb_repository.dart';

/// 传智登录链路与任务详情页中受信任的域名后缀。
const ityxbTrustedHttpHostSuffixes = <String>{
  'ityxb.com',
  'boxuegu.com',
  'itcast.cn',
};

const _ityxbCookieDomain = '.${ItyxbRepository.host}';

/// 服务端确认候选会话是否已生效；验证失败或异常都不会关闭登录页。
typedef ItyxbSessionValidator = Future<bool> Function(
  String cookie,
  CancelToken token,
);

class ItyxbWebSession {
  ItyxbWebSession(this.port);
  final HomeworkWebPort port;
  static final loginUri = Uri.https(
    ItyxbRepository.host,
    '/Classroom/course/learning',
  );

  Future<void> prepareLogin() async {
    var failed = false;
    final origin = Uri.https(ItyxbRepository.host);
    for (final cookie in await port.cookies(origin)) {
      final hostOnly = cookie.name.startsWith('__Host-');
      final target = HomeworkCookie(
        cookie.name,
        path: hostOnly ? '/' : cookie.path,
        isSecure:
            hostOnly || cookie.isSecure || cookie.name.startsWith('__Secure-'),
      );
      for (final domain
          in hostOnly
              ? const <String?>[null]
              : <String?>[null, _ityxbCookieDomain]) {
        try {
          if (!await port.expire(origin, target, domain: domain)) {
            failed = true;
          }
        } on Object {
          failed = true;
        }
      }
    }
    if (failed) throw const HomeworkCookieExpiryFailed();
  }

  Future<List<String>> captureCandidates() async {
    final candidates = <String>[];
    final seen = <String>{};
    for (final cookie in await port.cookies(Uri.https(ItyxbRepository.host))) {
      if (cookie.name != 'ityxb_sss' || cookie.value.isEmpty) continue;
      final raw = 'ityxb_sss=${cookie.value}';
      if (seen.add(raw)) candidates.add(raw);
    }
    return candidates;
  }

  Future<String?> capture() async {
    final candidates = await captureCandidates();
    return candidates.firstOrNull;
  }

  Future<String> waitForLogin(
    Uri? Function() address,
    CancelToken token, {
    required ItyxbSessionValidator validateSession,
  }) => runHomeworkLoginPoll(token, () => _poll(token, validateSession));

  Future<String> _poll(
    CancelToken token,
    ItyxbSessionValidator validateSession,
  ) async {
    while (true) {
      checkActive(token);
      // 扫码重定向链会先发中间态 Cookie；服务端确认登录信息后才允许关页。
      final candidates = await captureCandidates();
      checkActive(token);
      for (final raw in candidates) {
        if (!ItyxbRepository.cookiePattern.hasMatch(raw)) continue;
        var valid = false;
        try {
          valid = await validateSession(raw, token);
        } on Object {
          checkActive(token);
        }
        checkActive(token);
        if (valid) return raw;
      }
      // 与取消令牌竞速：关闭页面后立刻退出，不再多等一轮或再读 Cookie。
      await waitForHomeworkLoginPoll(token);
    }
  }

  Future<void> openTask(
    ItyxbTask task, {
    Set<String>? allowedHttpsHosts = ityxbTrustedHttpHostSuffixes,
  }) => port.openTask(
    task.webUrl,
    homeworkDesktopUa,
    allowAttachments: true,
    allowedHttpsHosts: allowedHttpsHosts,
  );
}
