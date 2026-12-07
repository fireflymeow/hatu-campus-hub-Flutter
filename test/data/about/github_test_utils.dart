import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';

typedef GithubTestResponder = FutureOr<ResponseBody> Function(
  RequestOptions options,
);

class GithubFakeAdapter implements HttpClientAdapter {
  GithubFakeAdapter(this.respond);

  final GithubTestResponder respond;
  final requests = <RequestOptions>[];
  final cancellations = <String>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) {
    requests.add(options);
    final completer = Completer<ResponseBody>();
    final responseFuture = Future<ResponseBody>.sync(() => respond(options));
    responseFuture.then(
      (response) {
        if (!completer.isCompleted) completer.complete(response);
      },
      onError: (Object error, StackTrace stackTrace) {
        if (!completer.isCompleted) {
          completer.completeError(error, stackTrace);
        }
      },
    );
    cancelFuture?.then((_) {
      cancellations.add(options.uri.toString());
      if (!completer.isCompleted) {
        completer.completeError(
          DioException(
            requestOptions: options,
            type: DioExceptionType.cancel,
            error: 'cancelled by test adapter',
          ),
        );
      }
    });
    return completer.future;
  }

  @override
  void close({bool force = false}) {}
}

ResponseBody githubJsonResponse(Object? data, [int statusCode = 200]) =>
    ResponseBody.fromString(
      jsonEncode(data),
      statusCode,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );

ResponseBody githubTextResponse(
  String body, {
  int statusCode = 200,
  String contentType = 'text/plain',
}) => ResponseBody.fromString(
  body,
  statusCode,
  headers: {
    Headers.contentTypeHeader: [contentType],
  },
);

Dio githubTestClient(GithubFakeAdapter adapter) =>
    Dio()..httpClientAdapter = adapter;
