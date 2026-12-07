import 'dart:collection';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'diagnostic_redactor.dart';

/// 事件上下文允许保留的严格白名单键；其他键与非标量值会被直接丢弃。
const diagnosticEventContextKeys = <String>{
  'type',
  'statusCode',
  'code',
  'runtimeType',
};

const _maxLabelLength = 96;
const _maxContextStringLength = 160;

final diagnosticEventLogProvider = Provider<DiagnosticEventLog>(
  (_) => DiagnosticEventLog(),
);

/// 已预脱敏的结构化诊断事件。
class DiagnosticEvent {
  DiagnosticEvent({
    required this.seq,
    required this.timestamp,
    required this.category,
    required this.code,
    Map<String, Object?> context = const {},
  }) : context = Map<String, Object?>.unmodifiable(context);

  final int seq;
  final String timestamp;
  final String category;
  final String code;
  final Map<String, Object?> context;

  Map<String, Object?> toJson() => {
    'seq': seq,
    'timestamp': timestamp,
    'category': category,
    'code': code,
    'context': context,
  };
}

/// 小型内存环形事件缓冲；只保存最近 [capacity] 条预脱敏结构化事件。
class DiagnosticEventLog {
  DiagnosticEventLog({this.capacity = 50, DateTime Function()? clock})
    : _clock = clock ?? DateTime.now {
    if (capacity < 1) {
      throw ArgumentError.value(capacity, 'capacity', 'must be positive');
    }
  }

  final int capacity;
  final DateTime Function() _clock;
  final ListQueue<DiagnosticEvent> _events = ListQueue<DiagnosticEvent>();
  int _nextSeq = 1;

  List<DiagnosticEvent> get events =>
      List<DiagnosticEvent>.unmodifiable(_events);

  void record({
    required String category,
    required String code,
    Map<String, Object?> context = const {},
  }) {
    final event = DiagnosticEvent(
      seq: _nextSeq++,
      timestamp: _clock().toUtc().toIso8601String(),
      category: _safeLabel(category, fallback: 'general'),
      code: _safeLabel(code, fallback: 'unknown'),
      context: _sanitizeContext(context),
    );
    _events.addLast(event);
    while (_events.length > capacity) {
      _events.removeFirst();
    }
  }

  void recordError(Object error, {required String category}) {
    final summary = summarizeDiagnosticError(error);
    record(category: category, code: summary.code, context: summary.context);
  }

  void reset() {
    _events.clear();
    _nextSeq = 1;
  }

  static String _safeLabel(String raw, {required String fallback}) {
    final redacted = redactText(raw).trim();
    if (redacted.isEmpty) return fallback;
    return redacted.length <= _maxLabelLength
        ? redacted
        : redacted.substring(0, _maxLabelLength);
  }

  static bool _looksLikeSensitiveNumber(num value) {
    final integral = value is int || value == value.roundToDouble();
    if (!integral) return false;
    final digits = value.abs().round().toString().length;
    return digits >= 8 && digits <= 14;
  }

  static Map<String, Object?> _sanitizeContext(Map<String, Object?> context) {
    final result = <String, Object?>{};
    for (final entry in context.entries) {
      if (!diagnosticEventContextKeys.contains(entry.key)) continue;
      final value = entry.value;
      if (value == null || value is bool) {
        result[entry.key] = value;
      } else if (value is num) {
        if (value.isFinite && !_looksLikeSensitiveNumber(value)) {
          result[entry.key] = value;
        }
      } else if (value is String) {
        final redacted = redactText(value).trim();
        if (redacted.isNotEmpty) {
          result[entry.key] = redacted.length <= _maxContextStringLength
              ? redacted
              : redacted.substring(0, _maxContextStringLength);
        }
      }
    }
    return result;
  }
}

/// 从异常对象提取的结构化摘要；绝不保留原始 message、URL 或响应体。
class DiagnosticErrorSummary {
  const DiagnosticErrorSummary({required this.code, required this.context});

  final String code;
  final Map<String, Object?> context;
}

/// 按异常类型生成最小化机器可读摘要。
DiagnosticErrorSummary summarizeDiagnosticError(Object error) {
  if (error is DioException) {
    final statusCode = error.response?.statusCode;
    return DiagnosticErrorSummary(
      code: 'dio_${error.type.name}',
      context: {'type': error.type.name, 'statusCode': ?statusCode},
    );
  }
  if (error is PlatformException) {
    final code = error.code.trim();
    return DiagnosticErrorSummary(
      code: code.isEmpty ? 'platform_exception' : code,
      context: {'code': code.isEmpty ? 'platform_exception' : code},
    );
  }
  final runtimeType = error.runtimeType.toString();
  return DiagnosticErrorSummary(
    code: runtimeType,
    context: {'runtimeType': runtimeType},
  );
}

/// 轻量全局错误 hooks 安装器，显式保留调用前已有处理链。
abstract final class DiagnosticErrorHooks {
  static DiagnosticEventLog? _log;
  static FlutterExceptionHandler? _previousFlutterError;
  static bool Function(Object error, StackTrace stackTrace)?
  _previousPlatformError;
  static var _installed = false;

  static void install(DiagnosticEventLog log) {
    if (_installed) {
      _log = log;
      return;
    }
    _log = log;
    _previousFlutterError = FlutterError.onError;
    FlutterError.onError = (details) {
      _recordSafely(details.exception, category: 'flutter_error');
      final previous = _previousFlutterError;
      if (previous != null) {
        previous(details);
      } else {
        FlutterError.presentError(details);
      }
    };
    _previousPlatformError = PlatformDispatcher.instance.onError;
    PlatformDispatcher.instance.onError = (error, stackTrace) {
      _recordSafely(error, category: 'platform_error');
      final previous = _previousPlatformError;
      if (previous != null) return previous(error, stackTrace);
      return false;
    };
    _installed = true;
  }

  @visibleForTesting
  static void resetForTest() {
    if (_installed) {
      FlutterError.onError = _previousFlutterError;
      PlatformDispatcher.instance.onError = _previousPlatformError;
    }
    _log = null;
    _previousFlutterError = null;
    _previousPlatformError = null;
    _installed = false;
  }

  static void _recordSafely(Object error, {required String category}) {
    try {
      _log?.recordError(error, category: category);
    } on Object {
      // 诊断记录永远不能覆盖或阻断原始错误处理链。
    }
  }
}
