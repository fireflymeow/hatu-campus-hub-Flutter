import 'dart:async';
import 'dart:math';

import 'package:dio/dio.dart';

class HomeworkAuthentication implements Exception {
  const HomeworkAuthentication();
}

void checkActive(CancelToken token) {
  if (token.cancelError case final error?) throw error;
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
