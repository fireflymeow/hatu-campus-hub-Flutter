import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hatucampushub/data/widget/android_widget_platform.dart';
import 'package:hatucampushub/data/widget/widget_models.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('hatucampushub/widgets_test');
  late AndroidWidgetPlatform platform;
  late List<MethodCall> outgoing;
  late Future<Object?> Function(MethodCall call) handler;

  setUp(() {
    outgoing = [];
    handler = (_) async => null;
    platform = const AndroidWidgetPlatform(channel);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          outgoing.add(call);
          return handler(call);
        });
  });

  tearDown(() {
    platform.disconnect();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  Future<void> invokeInbound(String method, [Object? arguments]) async {
    final encoded = const StandardMethodCodec().encodeMethodCall(
      MethodCall(method, arguments),
    );
    await TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .handlePlatformMessage(channel.name, encoded, (_) {});
  }

  test('connect 注册回调后发送 ready 并能正常接收入站事件与推送快照', () async {
    final toggled = <(String, String, String?)>[];
    var refreshCount = 0;
    final opened = <(String, Map<Object?, Object?>)>[];

    await platform.connect(
      onToggleScheduleTask: (accountKey, taskId, dateText) async {
        toggled.add((accountKey, taskId, dateText));
      },
      onRefreshRequested: () async {
        refreshCount++;
      },
      onOpenTarget: (targetType, payload) async {
        opened.add((targetType, payload));
      },
    );

    expect(outgoing.map((c) => c.method), ['ready']);

    await platform.pushSnapshot('{"schemaVersion":1}');
    expect(outgoing.last.method, 'pushSnapshot');
    expect(outgoing.last.arguments, '{"schemaVersion":1}');

    await invokeInbound('toggleScheduleTask', {
      'accountKey': 'abc',
      'taskId': 'task-1',
      'dateText': '2026-09-28',
    });
    // 缺失必要字段时静默忽略
    await invokeInbound('toggleScheduleTask', {'accountKey': ''});

    await invokeInbound('refreshWidgets');

    await invokeInbound('openWidgetTarget', {
      'targetType': 'schedule',
      'payload': {'accountKey': 'abc', 'taskId': 'task-1'},
    });
    await invokeInbound('openWidgetTarget', {
      'targetType': 'configure_widget',
      'payload': {'appWidgetId': 42, 'widgetKind': 'today_hub', 'slotIndex': 1},
    });
    await invokeInbound('openWidgetTarget', {
      'targetType': 'shortcut',
      'payload': {'shortcutId': 'classroom'},
    });

    expect(toggled, [('abc', 'task-1', '2026-09-28')]);
    expect(refreshCount, 1);
    expect(opened, hasLength(3));
    expect(opened[0].$1, 'schedule');
    expect(opened[0].$2['taskId'], 'task-1');
    expect(opened[1].$1, 'configure_widget');
    expect(opened[1].$2['appWidgetId'], 42);
    expect(opened[1].$2['slotIndex'], 1);
    expect(opened[2].$1, 'shortcut');
    expect(opened[2].$2['shortcutId'], 'classroom');
  });

  test('二期配置读写、背景图、贴图预览与固定到桌面通道正确编解码', () async {
    final sampleMap = <String, Object?>{
      'appWidgetId': 15,
      'widgetKind': 'today_hub',
      'weekOffset': 0,
      'showWeekend': null,
      'backgroundMode': 'color',
      'customBackgroundColor': 0xFF102A43,
      'backgroundAlpha': 0.85,
      'backgroundImagePath': null,
      'scrimAlpha': 0.2,
      'cornerRadiusDp': 20.0,
      'fontScale': 1.1,
      'customTextColor': 0xFFFFFFFF,
      'artStyle': 'sticker',
      'shortcutSlot1': 'classroom',
      'shortcutSlot2': 'ai',
    };
    final pngBytes = Uint8List.fromList([0x89, 0x50, 0x4E, 0x47]);

    handler = (call) async {
      return switch (call.method) {
        'listWidgetInstances' => [sampleMap],
        'getWidgetConfig' => sampleMap,
        'saveWidgetConfig' => call.arguments,
        'pickWidgetBackgroundImage' => {
          ...sampleMap,
          'backgroundMode': 'image',
          'backgroundImagePath': '/mock/widget_15.jpg',
          'scrimAlpha': 0.28,
        },
        'clearWidgetBackgroundImage' => {
          ...sampleMap,
          'backgroundMode': 'theme',
          'backgroundImagePath': null,
          'scrimAlpha': 0.0,
        },
        'loadArtPreviewBytes' => pngBytes,
        'requestPinWidget' => true,
        _ => null,
      };
    };

    final instances = await platform.listWidgetInstances();
    expect(instances, hasLength(1));
    expect(instances.single.appWidgetId, 15);
    expect(instances.single.widgetKind, WidgetKind.todayHub);
    expect(instances.single.artStyle, WidgetArtStyle.sticker);
    expect(instances.single.shortcutSlot1, 'classroom');
    expect(instances.single.shortcutSlot2, 'ai');

    final loaded = await platform.getWidgetConfig(15);
    expect(loaded, instances.single);
    expect(outgoing.last.arguments, 15);

    final saved = await platform.saveWidgetConfig(
      loaded!.copyWith(artStyle: WidgetArtStyle.clay, shortcutSlot2: 'grades'),
    );
    expect(saved?.artStyle, WidgetArtStyle.clay);
    expect(saved?.shortcutSlot2, 'grades');

    final picked = await platform.pickWidgetBackgroundImage(15);
    expect(picked?.backgroundMode, WidgetBackgroundMode.image);
    expect(picked?.backgroundImagePath, '/mock/widget_15.jpg');

    final cleared = await platform.clearWidgetBackgroundImage(15);
    expect(cleared?.backgroundMode, WidgetBackgroundMode.theme);
    expect(cleared?.backgroundImagePath, isNull);

    final bytes = await platform.loadArtPreviewBytes(
      artStyle: WidgetArtStyle.sticker,
      artKey: 'morning',
    );
    expect(bytes, pngBytes);
    expect(outgoing.last.arguments, {
      'artStyle': 'sticker',
      'artKey': 'morning',
    });

    final pinned = await platform.requestPinWidget(WidgetKind.weekGrid);
    expect(pinned, isTrue);
    expect(outgoing.last.arguments, 'week_grid');
  });
}
