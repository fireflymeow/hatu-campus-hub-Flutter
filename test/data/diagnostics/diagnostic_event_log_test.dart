import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hatucampushub/data/diagnostics/diagnostic_event_log.dart';

void main() {
  group('DiagnosticEventLog', () {
    test('按容量保留最近事件并递增序号', () {
      var tick = 0;
      final log = DiagnosticEventLog(
        capacity: 3,
        clock: () => DateTime.utc(2026, 1, 1).add(Duration(seconds: tick++)),
      );

      for (var i = 1; i <= 5; i++) {
        log.record(category: 'test', code: 'event_$i');
      }

      expect(log.events, hasLength(3));
      expect([for (final event in log.events) event.seq], [3, 4, 5]);
      expect(
        [for (final event in log.events) event.code],
        ['event_3', 'event_4', 'event_5'],
      );
      expect(log.events.first.timestamp, startsWith('2026-01-01T00:00:02'));
    });

    test('上下文只保留白名单标量且写入前预脱敏', () {
      final log = DiagnosticEventLog(clock: () => DateTime.utc(2026));
      log.record(
        category: 'network Bearer abc123',
        code: 'sync failure',
        context: {
          'type': 'badResponse',
          'statusCode': 503,
          'code': 'E bearer abc123',
          'runtimeType': 'DioException',
          'message': 'raw secret message',
          'nested': {'unsafe': true},
          'nonFinite': double.nan,
          'empty': '',
        },
      );

      final event = log.events.single;
      expect(event.category, 'network Bearer <redacted>');
      expect(event.context, {
        'type': 'badResponse',
        'statusCode': 503,
        'code': 'E bearer <redacted>',
        'runtimeType': 'DioException',
      });
      expect(event.toJson().toString(), isNot(contains('abc123')));
      expect(event.toJson().toString(), isNot(contains('raw secret')));
    });

    test('reset 清空事件并重新开始序号', () {
      final log = DiagnosticEventLog();
      log.record(category: 'test', code: 'one');
      log.reset();
      log.record(category: 'test', code: 'two');

      expect(log.events, hasLength(1));
      expect(log.events.single.seq, 1);
      expect(log.events.single.code, 'two');
    });
  });

  group('summarizeDiagnosticError', () {
    test('DioException 只保留 type 与 statusCode', () {
      final requestOptions = RequestOptions(path: '/private?token=secret');
      final error = DioException(
        requestOptions: requestOptions,
        response: Response(requestOptions: requestOptions, statusCode: 403),
        type: DioExceptionType.badResponse,
        message: 'sensitive response message',
      );

      final summary = summarizeDiagnosticError(error);

      expect(summary.code, 'dio_badResponse');
      expect(summary.context, {'type': 'badResponse', 'statusCode': 403});
      expect(summary.context.toString(), isNot(contains('sensitive')));
      expect(summary.context.toString(), isNot(contains('/private')));
    });

    test('PlatformException 只保留 code，一般异常只保留 runtimeType', () {
      final platform = summarizeDiagnosticError(
        PlatformException(code: 'channel_missing', message: 'secret detail'),
      );
      expect(platform.code, 'channel_missing');
      expect(platform.context, {'code': 'channel_missing'});
      expect(platform.context.toString(), isNot(contains('secret detail')));

      final general = summarizeDiagnosticError(StateError('secret detail'));
      expect(general.code, 'StateError');
      expect(general.context, {'runtimeType': 'StateError'});
      expect(general.context.toString(), isNot(contains('secret detail')));
    });
  });

  group('DiagnosticErrorHooks', () {
    test('安装后记录错误并保留原有处理链，reset 后恢复原 hooks', () {
      final log = DiagnosticEventLog();
      final originalFlutterHandler = FlutterError.onError;
      final originalPlatformHandler = PlatformDispatcher.instance.onError;
      var flutterChainCalls = 0;
      var platformChainCalls = 0;
      void flutterPrevious(FlutterErrorDetails details) {
        flutterChainCalls += 1;
      }

      bool platformPrevious(Object error, StackTrace stackTrace) {
        platformChainCalls += 1;
        return true;
      }

      FlutterError.onError = flutterPrevious;
      PlatformDispatcher.instance.onError = platformPrevious;
      addTearDown(() {
        DiagnosticErrorHooks.resetForTest();
        FlutterError.onError = originalFlutterHandler;
        PlatformDispatcher.instance.onError = originalPlatformHandler;
      });

      DiagnosticErrorHooks.install(log);
      FlutterError.onError!(
        FlutterErrorDetails(exception: StateError('flutter secret')),
      );
      final handled = PlatformDispatcher.instance.onError!(
        StateError('platform secret'),
        StackTrace.empty,
      );

      expect(handled, isTrue);
      expect(flutterChainCalls, 1);
      expect(platformChainCalls, 1);
      expect(log.events, hasLength(2));
      expect(log.events[0].category, 'flutter_error');
      expect(log.events[1].category, 'platform_error');
      expect(log.events[0].code, 'StateError');
      expect(log.events[1].code, 'StateError');

      DiagnosticErrorHooks.resetForTest();
      expect(identical(FlutterError.onError, flutterPrevious), isTrue);
      expect(
        identical(PlatformDispatcher.instance.onError, platformPrevious),
        isTrue,
      );
      expect(log.events, hasLength(2));
    });
  });
}
