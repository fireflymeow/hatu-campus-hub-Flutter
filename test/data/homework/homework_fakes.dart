import 'dart:async';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:hatucampushub/data/security/password_protection.dart';
import 'package:hatucampushub/data/security/secure_secret_store.dart';
import 'package:hatucampushub/data/homework/homework_transport.dart';

class MemorySecrets implements SecretStorage {
  final values = <SecretPurpose, String>{};
  @override
  Future<String?> read(SecretPurpose purpose) async => values[purpose];
  @override
  Future<void> write(SecretPurpose purpose, String value) async {
    values[purpose] = value;
  }

  @override
  Future<void> delete(SecretPurpose purpose) async {
    values.remove(purpose);
  }
}

class MemoryWeb implements HomeworkWebPort {
  final values = <Uri, Map<String, String>>{};
  final extraCookies = <Uri, List<HomeworkCookie>>{};
  final expired = <(Uri, HomeworkCookie, String?)>[];

  /// 按 Cookie 名模拟原生层拒绝或抛异常。
  final refused = <String>{};
  final failing = <String>{};
  Uri? opened;
  Set<String>? openedAllowedHttpsHosts;
  @override
  Future<List<HomeworkCookie>> cookies(Uri origin) async => [
    for (final entry in (values[origin] ?? const {}).entries)
      HomeworkCookie(entry.key, value: entry.value),
    ...?extraCookies[origin],
  ];
  @override
  Future<bool> expire(
    Uri origin,
    HomeworkCookie cookie, {
    String? domain,
  }) async {
    expired.add((origin, cookie, domain));
    if (failing.contains(cookie.name)) throw StateError('expire failed');
    final accepted = !refused.contains(cookie.name);
    if (accepted) values[origin]?.remove(cookie.name);
    return accepted;
  }

  @override
  Future<void> openTask(
    Uri uri,
    String userAgent, {
    bool allowAttachments = false,
    Set<String>? allowedHttpsHosts,
  }) async {
    opened = uri;
    openedAllowedHttpsHosts = allowedHttpsHosts;
  }
}

class Hardware implements KeySecurityLevelProbe {
  @override
  Future<KeySecurityLevel> levelFor(
    SecretPurpose purpose, {
    required bool create,
  }) async => KeySecurityLevel.tee;
}

class FixtureAdapter implements HttpClientAdapter {
  FixtureAdapter(this.respond);
  final FutureOr<ResponseBody> Function(RequestOptions) respond;
  final requests = <RequestOptions>[];
  Dio client() => Dio()..httpClientAdapter = this;
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    return respond(options);
  }

  @override
  void close({bool force = false}) {}
}

ResponseBody body(
  String data, {
  int status = 200,
  Map<String, List<String>> headers = const {},
}) => ResponseBody.fromString(data, status, headers: headers);
