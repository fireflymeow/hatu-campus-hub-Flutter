import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'widget_models.dart';

typedef WidgetToggleScheduleHandler = Future<void> Function(
  String accountKey,
  String taskId,
  String? dateText,
);

typedef WidgetRefreshHandler = Future<void> Function();

typedef WidgetOpenTargetHandler = Future<void> Function(
  String targetType,
  Map<Object?, Object?> payload,
);

/// 桌面小组件平台端口抽象。
abstract interface class WidgetPlatform {
  Future<void> ready();
  Future<void> pushSnapshot(String jsonPayload);
  Future<List<WidgetInstanceConfig>> listWidgetInstances();
  Future<WidgetInstanceConfig?> getWidgetConfig(int appWidgetId);
  Future<WidgetInstanceConfig?> saveWidgetConfig(WidgetInstanceConfig config);
  Future<WidgetInstanceConfig?> pickWidgetBackgroundImage(int appWidgetId);
  Future<WidgetInstanceConfig?> clearWidgetBackgroundImage(int appWidgetId);
  Future<Uint8List?> loadArtPreviewBytes({
    required WidgetArtStyle artStyle,
    required String artKey,
  });
  Future<bool> requestPinWidget(WidgetKind kind);
}

class NoopWidgetPlatform implements WidgetPlatform {
  const NoopWidgetPlatform();

  @override
  Future<void> ready() async {}

  @override
  Future<void> pushSnapshot(String jsonPayload) async {}

  @override
  Future<List<WidgetInstanceConfig>> listWidgetInstances() async => const [];

  @override
  Future<WidgetInstanceConfig?> getWidgetConfig(int appWidgetId) async => null;

  @override
  Future<WidgetInstanceConfig?> saveWidgetConfig(
    WidgetInstanceConfig config,
  ) async => config;

  @override
  Future<WidgetInstanceConfig?> pickWidgetBackgroundImage(
    int appWidgetId,
  ) async => null;

  @override
  Future<WidgetInstanceConfig?> clearWidgetBackgroundImage(
    int appWidgetId,
  ) async => null;

  @override
  Future<Uint8List?> loadArtPreviewBytes({
    required WidgetArtStyle artStyle,
    required String artKey,
  }) async => null;

  @override
  Future<bool> requestPinWidget(WidgetKind kind) async => false;
}

/// Android 原生桌面小组件通道实现（`hatucampushub/widgets`）。
class AndroidWidgetPlatform implements WidgetPlatform {
  const AndroidWidgetPlatform([
    this._channel = const MethodChannel('hatucampushub/widgets'),
  ]);

  final MethodChannel _channel;

  Future<void> connect({
    required WidgetToggleScheduleHandler onToggleScheduleTask,
    required WidgetRefreshHandler onRefreshRequested,
    required WidgetOpenTargetHandler onOpenTarget,
  }) async {
    _channel.setMethodCallHandler((call) async {
      switch (call.method) {
        case 'toggleScheduleTask':
          final args = call.arguments;
          if (args is! Map<Object?, Object?>) return;
          final accountKey = args['accountKey'];
          final taskId = args['taskId'];
          final dateText = args['dateText'];
          if (accountKey is! String ||
              accountKey.isEmpty ||
              taskId is! String ||
              taskId.isEmpty) {
            return;
          }
          await onToggleScheduleTask(
            accountKey,
            taskId,
            dateText is String && dateText.isNotEmpty ? dateText : null,
          );
        case 'refreshWidgets':
          await onRefreshRequested();
        case 'openWidgetTarget':
          final args = call.arguments;
          if (args is! Map<Object?, Object?>) return;
          final targetType = args['targetType'];
          if (targetType is! String || targetType.isEmpty) return;
          final rawPayload = args['payload'];
          final payload = rawPayload is Map<Object?, Object?>
              ? rawPayload
              : const <Object?, Object?>{};
          await onOpenTarget(targetType, payload);
        default:
          throw MissingPluginException(call.method);
      }
    });
    await ready();
  }

  void disconnect() {
    _channel.setMethodCallHandler(null);
  }

  @override
  Future<void> ready() => _channel.invokeMethod<void>('ready');

  @override
  Future<void> pushSnapshot(String jsonPayload) =>
      _channel.invokeMethod<void>('pushSnapshot', jsonPayload);

  @override
  Future<List<WidgetInstanceConfig>> listWidgetInstances() async {
    final raw = await _channel.invokeMethod<List<Object?>>(
      'listWidgetInstances',
    );
    if (raw == null || raw.isEmpty) return const [];
    return List.unmodifiable([
      for (final item in raw)
        if (item is Map<Object?, Object?>) WidgetInstanceConfig.fromMap(item),
    ]);
  }

  @override
  Future<WidgetInstanceConfig?> getWidgetConfig(int appWidgetId) async {
    final raw = await _channel.invokeMethod<Map<Object?, Object?>>(
      'getWidgetConfig',
      appWidgetId,
    );
    return raw == null ? null : WidgetInstanceConfig.fromMap(raw);
  }

  @override
  Future<WidgetInstanceConfig?> saveWidgetConfig(
    WidgetInstanceConfig config,
  ) async {
    final raw = await _channel.invokeMethod<Map<Object?, Object?>>(
      'saveWidgetConfig',
      config.toMap(),
    );
    return raw == null ? null : WidgetInstanceConfig.fromMap(raw);
  }

  @override
  Future<WidgetInstanceConfig?> pickWidgetBackgroundImage(
    int appWidgetId,
  ) async {
    final raw = await _channel.invokeMethod<Map<Object?, Object?>>(
      'pickWidgetBackgroundImage',
      appWidgetId,
    );
    return raw == null ? null : WidgetInstanceConfig.fromMap(raw);
  }

  @override
  Future<WidgetInstanceConfig?> clearWidgetBackgroundImage(
    int appWidgetId,
  ) async {
    final raw = await _channel.invokeMethod<Map<Object?, Object?>>(
      'clearWidgetBackgroundImage',
      appWidgetId,
    );
    return raw == null ? null : WidgetInstanceConfig.fromMap(raw);
  }

  @override
  Future<Uint8List?> loadArtPreviewBytes({
    required WidgetArtStyle artStyle,
    required String artKey,
  }) => _channel.invokeMethod<Uint8List>('loadArtPreviewBytes', {
    'artStyle': artStyle.wireValue,
    'artKey': artKey,
  });

  @override
  Future<bool> requestPinWidget(WidgetKind kind) async {
    final result = await _channel.invokeMethod<bool>(
      'requestPinWidget',
      kind.wireValue,
    );
    return result ?? false;
  }
}

final widgetPlatformProvider = Provider<WidgetPlatform>(
  (ref) => !kIsWeb && Platform.isAndroid
      ? const AndroidWidgetPlatform()
      : const NoopWidgetPlatform(),
);
