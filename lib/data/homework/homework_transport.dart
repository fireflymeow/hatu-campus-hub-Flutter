import 'dart:async';
import 'dart:math';

import 'package:dio/dio.dart';

class HomeworkAuthentication implements Exception {
  const HomeworkAuthentication();
}

void checkActive(CancelToken token) {
  if (token.cancelError case final error?) throw error;
}

/// 每个登录页独立持有。跳转只唤醒串行检查，不传递地址或登录数据。
class HomeworkLoginToken extends CancelToken {
  HomeworkLoginToken() {
    unawaited(whenCancel.then((_) => _reset()));
  }

  Completer<void>? _waiting;
  bool _pending = false;
  bool _early = false;
  Timer? _throttle;
  Timer? _fallback;
  bool _due = false;

  void _reset() {
    _fallback?.cancel();
    _fallback = null;
    _early = false;
    _due = false;
    _finishWait();
  }

  void pageReady() {
    if (isCancelled) return;
    _pending = true;
    _wake();
  }

  void _wake() {
    if (!_pending || _waiting == null || _throttle != null) return;
    _early = true;
    _finishWait();
  }

  void _finishWait() {
    _throttle?.cancel();
    _throttle = null;
    _pending = false;
    _waiting?.complete();
    _waiting = null;
  }

  Future<void> _wait(Duration interval) async {
    checkActive(this);
    // 提前检查不重置原截止点。校验期间到期则在本轮结束后立即补查一次。
    if (_due) {
      _due = false;
      _pending = false;
      return;
    }
    final ready = _waiting = Completer<void>();
    _fallback ??= Timer(interval, () {
      _fallback = null;
      _due = _waiting == null;
      _finishWait();
    });
    // 连续重定向最多合并成一次待检查信号，避免密集访问平台和验证接口。
    if (_early) {
      _early = false;
      _throttle = Timer(const Duration(milliseconds: 200), () {
        _throttle = null;
        _wake();
      });
    }
    _wake();
    await ready.future;
  }
}

/// 即使登录页未退出也清空本轮计时器，防止失败重试继承旧信号。
Future<String> runHomeworkLoginPoll(
  CancelToken token,
  Future<String> Function() poll,
) async {
  try {
    return await poll();
  } finally {
    if (token is HomeworkLoginToken) token._reset();
  }
}

Future<void> waitForHomeworkLoginPoll(CancelToken token) {
  const interval = Duration(milliseconds: 600);
  if (token is HomeworkLoginToken) return token._wait(interval);
  return Future.any<void>([
    Future<void>.delayed(interval),
    token.whenCancel.then<void>((_) {}),
  ]);
}

class HomeworkTransport {
  HomeworkTransport(this.dio, this.callTimeout);
  final Dio dio;
  final Duration callTimeout;

  Future<Response<String>> request(
    Uri uri,
    CancelToken owner, {
    Map<String, String>? headers,
    String? form,
  }) async {
    checkActive(owner);
    final call = CancelToken();
    final timer = Timer(callTimeout, () => call.cancel('timeout'));
    void cancel(DioException _) => call.cancel();
    // 每次请求结束后释放 owner 的回调。
    final subscription = owner.whenCancel.asStream().listen(cancel);
    try {
      final result = await dio.requestUri<String>(
        uri,
        data: form,
        cancelToken: call,
        options: Options(
          method: form == null ? 'GET' : 'POST',
          headers: headers,
          contentType: form == null
              ? null
              : 'application/x-www-form-urlencoded; charset=UTF-8',
          responseType: ResponseType.plain,
          followRedirects: false,
          validateStatus: (_) => true,
        ),
      );
      checkActive(owner);
      if (result.statusCode == 401 || result.statusCode == 403) {
        throw const HomeworkAuthentication();
      }
      return result;
    } on DioException {
      checkActive(owner);
      throw const FormatException('Homework request failed');
    } finally {
      timer.cancel();
      await subscription.cancel();
    }
  }
}

Future<List<R>> loadCourses<C, R>(
  List<C> courses,
  Future<R> Function(C, CancelToken) fetch,
  CancelToken token,
) async {
  checkActive(token);
  final group = CancelToken();
  final subscription = token.whenCancel.asStream().listen(
    (_) => group.cancel(),
  );
  var next = 0;
  final results = List<R?>.filled(courses.length, null);
  Future<void> worker() async {
    while (next < courses.length) {
      checkActive(token);
      checkActive(group);
      final index = next++;
      results[index] = await fetch(courses[index], group);
    }
  }

  try {
    await Future.wait(
      List.generate(min(4, courses.length), (_) => worker()),
      eagerError: true,
    );
    checkActive(token);
    return results.cast<R>();
  } finally {
    group.cancel();
    await subscription.cancel();
  }
}

const homeworkDesktopUa =
    'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36';

/// 网页宿主里的 Cookie；过期清理要按原 Cookie 的 path 与安全属性回写。
class HomeworkCookie {
  const HomeworkCookie(
    this.name, {
    this.value = '',
    this.path = '/',
    this.isSecure = false,
  });

  final String name;
  final String value;
  final String path;
  final bool isSecure;
}

/// 清理失败时登录页显示加载失败，不停在空白页。
class HomeworkCookieExpiryFailed implements Exception {
  const HomeworkCookieExpiryFailed();
}

abstract interface class HomeworkWebPort {
  Future<List<HomeworkCookie>> cookies(Uri origin);
  // 返回 false 表示原生层拒绝了这次删除。
  Future<bool> expire(Uri origin, HomeworkCookie cookie, {String? domain});
  // 宿主只放行 HTTPS、拒绝证书错误和混合内容，附件限用户主动选择；
  // 传入 allowedHttpsHosts 时二次跳转亦受该域名白名单限制。
  Future<void> openTask(
    Uri uri,
    String userAgent, {
    bool allowAttachments = false,
    Set<String>? allowedHttpsHosts,
  });
}
