import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:dio/io.dart';

import 'borrow_submission_payload.dart';
import 'feature_response.dart';
import 'school_endpoints.dart';
import 'school_errors.dart';
import 'school_parser.dart';
import 'school_password_encoding.dart';
import 'school_session.dart';
import 'student_profile.dart';
import 'week_date.dart';
import 'week_timetable.dart';

abstract interface class SchoolDataSource {
  Future<StudentProfile> profile(
    SchoolSession session, {
    CancelToken? cancelToken,
  });

  Future<List<int>> weeks(SchoolSession session, {CancelToken? cancelToken});

  Future<WeekTimetable> timetable(
    SchoolSession session, {
    int? week,
    CancelToken? cancelToken,
  });
}

class SchoolApi implements SchoolDataSource {
  const SchoolApi({this.baseUrl = SchoolEndpoints.apiBase});

  final String baseUrl;

  Future<SchoolSession> login(
    String account,
    String password, {
    CancelToken? cancelToken,
  }) async {
    if (account.trim().isEmpty || password.isEmpty) {
      throw ArgumentError('Missing school login credentials');
    }
    final data = await _request(
      '/login',
      params: {
        'userNo': account,
        'pwd': encodeSchoolPassword(password),
        'encode': '1',
        'captchaData': '',
        'codeVal': '',
      },
      cancelToken: cancelToken,
      parse: _loginToken,
    );
    return SchoolSession(
      account: account,
      token: data,
      profile: StudentProfile(account: account),
    );
  }

  @override
  Future<StudentProfile> profile(
    SchoolSession session, {
    CancelToken? cancelToken,
  }) {
    final account = session.account;
    return _request(
      '/student/my',
      session: session,
      cancelToken: cancelToken,
      parse: (raw) => SchoolParser.profile(SchoolParser.envelope(raw), account),
    );
  }

  @override
  Future<List<int>> weeks(SchoolSession session, {CancelToken? cancelToken}) =>
      _request(
        '/teachingWeek',
        session: session,
        params: const {'semester': ''},
        cancelToken: cancelToken,
        parse: _parseWeeks,
      );

  @override
  Future<WeekTimetable> timetable(
    SchoolSession session, {
    int? week,
    CancelToken? cancelToken,
  }) {
    if (week != null && (week < 1 || week > 60)) {
      throw ArgumentError.value(week, 'week');
    }
    return _request(
      '/student/curriculum',
      session: session,
      params: {'week': week?.toString() ?? '', 'kbjcmsid': ''},
      cancelToken: cancelToken,
      parse: (raw) => SchoolParser.timetable(
        SchoolParser.envelope(raw),
        requestedWeek: week,
      ),
    );
  }

  Future<FeatureResponse> readFeature(
    String path,
    SchoolSession session, {
    Map<String, String> params = const {},
    CancelToken? cancelToken,
  }) {
    SchoolEndpoints.checkFeature(path, params);
    return _request(
      path,
      session: session,
      params: params,
      cancelToken: cancelToken,
      parse: _parseFeature,
    );
  }

  /// 只发一次。code 1 才是已接收，code 0 才是已知拒绝。
  /// 超时、断网、乱码、HTTP 401/403 和重定向都不能证明学校没写入，一律未确认。
  Future<FeatureResponse> submitBorrow(
    SchoolSession session,
    Map<String, String> payload, {
    CancelToken? cancelToken,
  }) async {
    validateBorrowSubmissionPayload(payload, WeekDate.today());
    try {
      return await _request(
        SchoolEndpoints.submitBorrow,
        session: session,
        payload: payload,
        cancelToken: cancelToken,
        parse: _parseBorrow,
      );
    } on BorrowRejectedException {
      rethrow;
    } on SchoolRequestCancelled {
      rethrow;
    } on Exception {
      throw const BorrowSubmissionUnknownException();
    }
  }

  static Dio? _sharedReadDio;
  static final _overrideReadDios = Expando<Dio>('schoolReadDio');

  static Dio _createReadDio() =>
      Dio(
          BaseOptions(
            connectTimeout: const Duration(seconds: 3),
            receiveTimeout: const Duration(seconds: 4),
            followRedirects: false,
            persistentConnection: true,
            validateStatus: (_) => true,
          ),
        )
        ..httpClientAdapter = IOHttpClientAdapter(
          createHttpClient: () {
            final client = HttpClient()
              ..idleTimeout = const Duration(seconds: 15);
            try {
              client.maxConnectionsPerHost = 6;
            } on NoSuchMethodError {
              // 测试替身只转发必要的 HttpClient 成员。
            }
            return client;
          },
        );

  static Dio _readDio() {
    final override = HttpOverrides.current;
    if (override == null) return _sharedReadDio ??= _createReadDio();
    return _overrideReadDios[override] ??= _createReadDio();
  }

  static Dio _createIsolatedDio() => Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 3),
      receiveTimeout: const Duration(seconds: 4),
      followRedirects: false,
      persistentConnection: false,
      validateStatus: (_) => true,
    ),
  )..httpClientAdapter = IOHttpClientAdapter();

  Future<T> _request<T>(
    String path, {
    SchoolSession? session,
    Map<String, String> params = const {},
    Map<String, String>? payload,
    CancelToken? cancelToken,
    required T Function(String) parse,
  }) async {
    if (cancelToken?.isCancelled ?? false) throw const SchoolRequestCancelled();
    // 只读非登录请求复用长连接池；写请求和登录保持独占连接，避免复用旧连接。
    final shared = payload == null && path != '/login';
    final dio = shared ? _readDio() : _createIsolatedDio();
    final requestToken = CancelToken();
    StreamSubscription<Uint8List>? activeSub;
    Completer<void>? streamDone;
    ResponseBody? responseBody;
    var streamConsumed = false;
    var aborted = false;
    void abort() {
      aborted = true;
      if (!requestToken.isCancelled) requestToken.cancel();
      unawaited(activeSub?.cancel());
      activeSub = null;
      final done = streamDone;
      if (done != null && !done.isCompleted) {
        done.completeError(const HttpException('School call aborted'));
      }
      if (!shared) dio.close(force: true);
    }

    final cancelSub = cancelToken?.whenCancel.asStream().listen((_) => abort());
    final deadline = Timer(const Duration(seconds: 5), abort);
    final uri = Uri.parse('$baseUrl$path')
        .replace(queryParameters: params.isEmpty ? null : params);
    final bytes = BytesBuilder();
    try {
      final response = await dio.postUri<ResponseBody>(
        uri,
        data: payload == null ? '' : jsonEncode(payload),
        cancelToken: requestToken,
        options: Options(
          responseType: ResponseType.stream,
          contentType: payload == null
              ? Headers.formUrlEncodedContentType
              : 'application/json; charset=utf-8',
          headers: {
            'User-Agent': SchoolEndpoints.userAgent,
            'Accept': 'application/json',
            if (payload == null) 'Cache-Control': 'no-cache',
            if (session != null) 'token': session.token,
          },
        ),
      );
      responseBody = response.data;
      _checkStatus(response, uri);
      final body = responseBody;
      if (body == null) throw const SchoolResponseException.incomplete();
      if (aborted || requestToken.isCancelled) {
        throw const HttpException('School call aborted');
      }
      streamConsumed = true;
      final done = streamDone = Completer<void>();
      activeSub = body.stream.listen(
        (chunk) {
          bytes.add(chunk);
          chunk.fillRange(0, chunk.length, 0);
        },
        onError: (Object error, StackTrace stackTrace) {
          if (!done.isCompleted) done.completeError(error, stackTrace);
        },
        onDone: () {
          if (!done.isCompleted) done.complete();
        },
        cancelOnError: true,
      );
      if (aborted || requestToken.isCancelled) {
        unawaited(activeSub?.cancel());
        activeSub = null;
        if (!done.isCompleted) {
          done.completeError(const HttpException('School call aborted'));
        }
      }
      await done.future;
      activeSub = null;
      if (aborted || requestToken.isCancelled) {
        throw const HttpException('School call aborted');
      }
      deadline.cancel();
      final result = await _parseInBackground(
        bytes.takeBytes(),
        parse,
        allowMalformed: payload == null,
      );
      if (cancelToken?.isCancelled ?? false) {
        throw const SchoolRequestCancelled();
      }
      return result;
    } on Object catch (error) {
      if (cancelToken?.isCancelled ?? false) {
        throw const SchoolRequestCancelled();
      }
      if (error is DioException ||
          error is IOException ||
          error is TimeoutException) {
        if (payload != null) throw const BorrowSubmissionUnknownException();
        throw const SchoolNetworkException();
      }
      if (payload != null &&
          error is SchoolResponseException &&
          error.problem == SchoolResponseProblem.incomplete) {
        throw const BorrowSubmissionUnknownException();
      }
      rethrow;
    } finally {
      deadline.cancel();
      await cancelSub?.cancel();
      await activeSub?.cancel();
      activeSub = null;
      if (responseBody != null && !streamConsumed) {
        unawaited(responseBody.stream.listen((_) {}).cancel());
      }
      final remaining = bytes.takeBytes();
      remaining.fillRange(0, remaining.length, 0);
      if (!shared) dio.close(force: true);
    }
  }
}

const _backgroundParseThreshold = 16 * 1024;
final _retryAfterPattern = RegExp(r'^[+-]?[0-9]+$');

Future<T> _parseInBackground<T>(
  Uint8List bytes,
  T Function(String) parse, {
  required bool allowMalformed,
}) async {
  try {
    if (bytes.length < _backgroundParseThreshold) {
      return parse(utf8.decode(bytes, allowMalformed: allowMalformed));
    }
    final transferable = TransferableTypedData.fromList([bytes]);
    bytes.fillRange(0, bytes.length, 0);
    return await Isolate.run(() {
      final copy = transferable.materialize().asUint8List();
      try {
        return parse(utf8.decode(copy, allowMalformed: allowMalformed));
      } finally {
        copy.fillRange(0, copy.length, 0);
      }
    });
  } finally {
    bytes.fillRange(0, bytes.length, 0);
  }
}

void _checkStatus(Response<ResponseBody> response, Uri uri) {
  final code = response.statusCode ?? 0;
  if (code == 401 || code == 403) throw const SchoolAuthenticationException();
  if (code >= 300 && code <= 399) {
    final location = response.headers.value('location');
    final target = location == null ? null : Uri.tryParse(location);
    if (target != null) {
      final resolved = uri.resolveUri(target);
      if (resolved.host == uri.host && resolved.path.endsWith('/login')) {
        throw const SchoolAuthenticationException();
      }
    }
    throw const SchoolNetworkException();
  }
  if (code == 429 || code == 503) {
    final text = response.headers.value('retry-after') ?? '';
    final seconds = _retryAfterPattern.hasMatch(text)
        ? int.tryParse(text)
        : null;
    final delay = switch (seconds ?? 1) {
      <= 0 => 100,
      1 => 1000,
      _ => 2000,
    };
    throw SchoolRateLimitException(delay);
  }
  if (code >= 500 && code <= 599) throw const SchoolNetworkException();
  if (code < 200 || code >= 300) {
    throw const SchoolResponseException.unavailable();
  }
}

String _loginToken(String raw) {
  final data = SchoolParser.envelope(raw, login: true)['data'];
  if (data is! JsonObject) {
    throw const SchoolResponseException(
      SchoolResponseProblem.missingLoginSession,
    );
  }
  final token = SchoolParser.text(data, 'token');
  if (token.trim().isEmpty || token == 'null') {
    throw const SchoolLoginException();
  }
  if (SchoolParser.text(data, 'userType') != '2') {
    throw const SchoolResponseException(SchoolResponseProblem.studentsOnly);
  }
  return token;
}

List<int> _parseWeeks(String raw) =>
    SchoolParser.weeks(SchoolParser.envelope(raw));

FeatureResponse _parseFeature(String raw) =>
    FeatureResponse(SchoolParser.envelope(raw));

FeatureResponse _parseBorrow(String raw) {
  final body = SchoolParser.jsonObject(raw);
  switch (SchoolParser.text(body, 'code')) {
    case '1':
      return FeatureResponse(body);
    case '0':
      final message = SchoolParser.message(body).trim();
      final reason = message.isEmpty || message == 'null' ? null : message;
      throw BorrowRejectedException(
        authentication: SchoolParser.isAuthenticationMessage(
          message,
          submission: true,
        ),
        reason: reason,
      );
    default:
      throw const BorrowSubmissionUnknownException();
  }
}
