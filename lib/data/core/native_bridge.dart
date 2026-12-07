import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

const nativeBridgeChannel = MethodChannel('hatucampushub/native_bridge');

typedef PickedFontFile = ({String family, String path});
typedef SystemFontInfo = ({String family, String path});

/// 用户通过系统图片选择器选取的 AI 识图附件元信息。
@immutable
class PickedAiImage {
  const PickedAiImage({
    required this.path,
    required this.mimeType,
    required this.name,
    required this.sizeBytes,
  });

  final String path;
  final String mimeType;
  final String name;
  final int sizeBytes;

  String get effectiveMimeType {
    final trimmed = mimeType.trim();
    return trimmed.isEmpty ? 'image/jpeg' : trimmed;
  }

  static PickedAiImage? tryFromMap(Object? raw) {
    if (raw is! Map) return null;
    final path = (raw['path'] as String?)?.trim() ?? '';
    if (path.isEmpty) return null;
    final rawMime = (raw['mimeType'] as String?)?.trim() ?? '';
    final mimeType = rawMime.isEmpty ? 'image/jpeg' : rawMime;
    final rawName = (raw['name'] as String?)?.trim() ?? '';
    final fallbackName = path.split(RegExp(r'[/\\]')).last;
    final name = rawName.isNotEmpty ? rawName : fallbackName;
    final rawSize = raw['sizeBytes'];
    final sizeBytes = switch (rawSize) {
      final int value => value,
      final num value => value.toInt(),
      _ => int.tryParse('${rawSize ?? ''}') ?? 0,
    };
    return PickedAiImage(
      path: path,
      mimeType: mimeType,
      name: name,
      sizeBytes: sizeBytes,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is PickedAiImage &&
      other.path == path &&
      other.mimeType == mimeType &&
      other.name == name &&
      other.sizeBytes == sizeBytes;

  @override
  int get hashCode => Object.hash(path, mimeType, name, sizeBytes);

  @override
  String toString() =>
      'PickedAiImage(path: $path, mimeType: $mimeType, name: $name, sizeBytes: $sizeBytes)';
}

/// Android 系统分享传入并已复制到应用缓存的文件元信息。
@immutable
class SystemSharedFile {
  const SystemSharedFile({
    required this.path,
    required this.mimeType,
    required this.name,
    required this.sizeBytes,
  });

  final String path;
  final String mimeType;
  final String name;
  final int sizeBytes;

  bool get isImage => mimeType.trim().toLowerCase().startsWith('image/');

  static SystemSharedFile? tryFromMap(Object? raw) {
    if (raw is! Map) return null;
    final path = (raw['path'] as String?)?.trim() ?? '';
    if (path.isEmpty) return null;
    final rawSize = raw['sizeBytes'];
    final sizeBytes = switch (rawSize) {
      final int value => value,
      final num value => value.toInt(),
      _ => int.tryParse('${rawSize ?? ''}') ?? 0,
    };
    final fallbackName = path.split(RegExp(r'[/\\]')).last;
    final name = (raw['name'] as String?)?.trim() ?? '';
    return SystemSharedFile(
      path: path,
      mimeType: (raw['mimeType'] as String?)?.trim() ?? '',
      name: name.isEmpty ? fallbackName : name,
      sizeBytes: sizeBytes < 0 ? 0 : sizeBytes,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is SystemSharedFile &&
      other.path == path &&
      other.mimeType == mimeType &&
      other.name == name &&
      other.sizeBytes == sizeBytes;

  @override
  int get hashCode => Object.hash(path, mimeType, name, sizeBytes);
}

/// Android 系统分享菜单传入的一次性文本与文件载荷。
@immutable
class SystemSharePayload {
  const SystemSharePayload({
    required this.text,
    required this.files,
    this.failedCount = 0,
    this.tooLargeCount = 0,
    this.excessCount = 0,
  });

  final String text;
  final List<SystemSharedFile> files;
  final int failedCount;
  final int tooLargeCount;
  final int excessCount;

  bool get hasContent =>
      text.trim().isNotEmpty ||
      files.isNotEmpty ||
      failedCount > 0 ||
      tooLargeCount > 0 ||
      excessCount > 0;

  static SystemSharePayload? tryFromMap(Object? raw) {
    if (raw is! Map) return null;
    int countOf(String key) {
      final value = raw[key];
      return switch (value) {
        final int number => number,
        final num number => number.toInt(),
        _ => int.tryParse('${value ?? ''}') ?? 0,
      };
    }

    return SystemSharePayload(
      text: (raw['text'] as String?)?.trim() ?? '',
      files: List.unmodifiable([
        for (final item in raw['files'] as List? ?? const [])
          ?SystemSharedFile.tryFromMap(item),
      ]),
      failedCount: countOf('failedCount'),
      tooLargeCount: countOf('tooLargeCount'),
      excessCount: countOf('excessCount'),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is SystemSharePayload &&
      other.text == text &&
      listEquals(other.files, files) &&
      other.failedCount == failedCount &&
      other.tooLargeCount == tooLargeCount &&
      other.excessCount == excessCount;

  @override
  int get hashCode => Object.hash(
    text,
    Object.hashAll(files),
    failedCount,
    tooLargeCount,
    excessCount,
  );
}

/// Android 原生语音识别生命周期与流式识别事件类型。
enum AiSpeechEventKind {
  ready,
  rms,
  partial,
  finalResult,
  error;

  static AiSpeechEventKind? fromWire(String? value) => switch (value) {
    'ready' => AiSpeechEventKind.ready,
    'rms' => AiSpeechEventKind.rms,
    'partial' => AiSpeechEventKind.partial,
    'final' || 'finalResult' => AiSpeechEventKind.finalResult,
    'error' => AiSpeechEventKind.error,
    _ => null,
  };
}

/// Android 原生语音识别推送到 Dart 层的不可变事件载荷。
@immutable
class AiSpeechEvent {
  const AiSpeechEvent(this.kind, {this.text, this.rms, this.errorCode});

  const AiSpeechEvent.ready() : this(AiSpeechEventKind.ready);

  const AiSpeechEvent.rms(double rms) : this(AiSpeechEventKind.rms, rms: rms);

  const AiSpeechEvent.partial(String text)
    : this(AiSpeechEventKind.partial, text: text);

  const AiSpeechEvent.finalResult(String text)
    : this(AiSpeechEventKind.finalResult, text: text);

  const AiSpeechEvent.error(String errorCode)
    : this(AiSpeechEventKind.error, errorCode: errorCode);

  final AiSpeechEventKind kind;
  final String? text;
  final double? rms;
  final String? errorCode;

  static AiSpeechEvent? tryFromMap(Object? raw) {
    if (raw is! Map) return null;
    final kind = AiSpeechEventKind.fromWire(raw['kind'] as String?);
    if (kind == null) return null;
    final text = raw['text'] as String?;
    final rms = (raw['rms'] as num?)?.toDouble();
    final errorCode = raw['errorCode'] as String?;
    return AiSpeechEvent(kind, text: text, rms: rms, errorCode: errorCode);
  }

  @override
  bool operator ==(Object other) =>
      other is AiSpeechEvent &&
      other.kind == kind &&
      other.text == text &&
      other.rms == rms &&
      other.errorCode == errorCode;

  @override
  int get hashCode => Object.hash(kind, text, rms, errorCode);

  @override
  String toString() =>
      'AiSpeechEvent(kind: $kind, text: $text, rms: $rms, errorCode: $errorCode)';
}

/// 封装 Android 原生安全文件/图片选择、语音识别、系统字体枚举与应用包启动能力。
/// SOUL 文档导入见 [NativeBridge.pickSoulFile]。
abstract final class NativeBridge {
  // 进程级单次初始化的广播流，随应用生命周期长期持有，不需要手动关闭。
  // ignore: close_sinks
  static final StreamController<AiSpeechEvent> _speechController =
      StreamController<AiSpeechEvent>.broadcast();
  // 进程级单次初始化的广播流，随应用生命周期长期持有，不需要手动关闭。
  // ignore: close_sinks
  static final StreamController<SystemSharePayload> _shareController =
      StreamController<SystemSharePayload>.broadcast();

  static bool _platformEventHandlerInitialized = false;

  @visibleForTesting
  static Future<PickedAiImage?> Function()? pickAiImageOverride;

  @visibleForTesting
  static Future<String?> Function()? pickSoulFileOverride;

  @visibleForTesting
  static Future<String?> Function()? pickMemoryBackupFileOverride;

  @visibleForTesting
  static Future<String?> Function()? pickAssistantAvatarOverride;

  @visibleForTesting
  static Future<String?> Function()? readClipboardAvatarOverride;

  @visibleForTesting
  static Future<bool> Function()? requestMicrophonePermissionOverride;

  @visibleForTesting
  static Future<bool> Function(String locale)? startSpeechRecognitionOverride;

  @visibleForTesting
  static Future<void> Function()? stopSpeechRecognitionOverride;

  @visibleForTesting
  static Future<void> Function()? cancelSpeechRecognitionOverride;

  @visibleForTesting
  static Stream<AiSpeechEvent>? speechEventsOverride;

  @visibleForTesting
  static Stream<SystemSharePayload>? systemShareEventsOverride;

  @visibleForTesting
  static void resetTestOverrides() {
    pickAiImageOverride = null;
    pickSoulFileOverride = null;
    pickMemoryBackupFileOverride = null;
    pickAssistantAvatarOverride = null;
    readClipboardAvatarOverride = null;
    requestMicrophonePermissionOverride = null;
    startSpeechRecognitionOverride = null;
    stopSpeechRecognitionOverride = null;
    cancelSpeechRecognitionOverride = null;
    speechEventsOverride = null;
    systemShareEventsOverride = null;
  }

  static void _ensurePlatformEventHandler() {
    if (_platformEventHandlerInitialized) return;
    _platformEventHandlerInitialized = true;
    nativeBridgeChannel.setMethodCallHandler(_handleMethodCall);
  }

  static Future<Object?> _handleMethodCall(MethodCall call) async {
    if (call.method == 'onSpeechEvent') {
      final event = AiSpeechEvent.tryFromMap(call.arguments);
      if (event != null && !_speechController.isClosed) {
        _speechController.add(event);
      }
      return null;
    }
    if (call.method == 'onSystemShare') {
      final payload = SystemSharePayload.tryFromMap(call.arguments);
      if (payload != null && payload.hasContent && !_shareController.isClosed) {
        _shareController.add(payload);
      }
      return null;
    }
    throw MissingPluginException(call.method);
  }

  static Stream<AiSpeechEvent> get speechEvents {
    final override = speechEventsOverride;
    if (override != null) return override;
    _ensurePlatformEventHandler();
    return _speechController.stream;
  }

  static Stream<SystemSharePayload> get systemShareEvents {
    final override = systemShareEventsOverride;
    if (override != null) return override;
    _ensurePlatformEventHandler();
    return _shareController.stream;
  }

  static Future<void> markSystemShareReady() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    _ensurePlatformEventHandler();
    try {
      await nativeBridgeChannel.invokeMethod<void>('shareReady');
    } on MissingPluginException {
      // 非 Android 宿主或测试环境没有原生分享桥。
    }
  }

  static Future<String?> pickAvatarImage() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return null;
    try {
      return await nativeBridgeChannel.invokeMethod<String>('pickAvatarImage');
    } on MissingPluginException {
      return null;
    }
  }

  static Future<List<({String path, String name, int sizeBytes})>>
  pickAiFiles() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return [];
    final raw = await nativeBridgeChannel
        .invokeListMethod<Map<Object?, Object?>>('pickAiFiles');
    return [
      for (final file in raw ?? const [])
        (
          path: file['path']! as String,
          name: file['name']! as String,
          sizeBytes: file['sizeBytes']! as int,
        ),
    ];
  }

  static Future<PickedAiImage?> pickAiImage() async {
    final override = pickAiImageOverride;
    if (override != null) return override();
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return null;
    try {
      final raw = await nativeBridgeChannel.invokeMapMethod<Object?, Object?>(
        'pickAiImage',
      );
      return PickedAiImage.tryFromMap(raw);
    } on MissingPluginException {
      return null;
    }
  }

  static Future<String?> pickAssistantAvatar() async {
    final override = pickAssistantAvatarOverride;
    if (override != null) return override();
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return null;
    try {
      return await nativeBridgeChannel.invokeMethod<String>(
        'pickAssistantAvatar',
      );
    } on MissingPluginException {
      return null;
    }
  }

  /// 读取系统剪贴板里的照片；非 Android、无图片或不支持的内容返回 `null`。
  static Future<String?> readClipboardAvatar() async {
    final override = readClipboardAvatarOverride;
    if (override != null) return override();
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return null;
    try {
      return await nativeBridgeChannel.invokeMethod<String>(
        'readClipboardAvatar',
      );
    } on MissingPluginException {
      return null;
    }
  }

  static Future<bool> requestMicrophonePermission() async {
    final override = requestMicrophonePermissionOverride;
    if (override != null) return override();
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return false;
    }
    try {
      final granted = await nativeBridgeChannel.invokeMethod<bool>(
        'requestMicrophonePermission',
      );
      return granted == true;
    } on MissingPluginException {
      return false;
    }
  }

  static Future<bool> startSpeechRecognition({String locale = 'zh-CN'}) async {
    final override = startSpeechRecognitionOverride;
    if (override != null) return override(locale);
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return false;
    }
    _ensurePlatformEventHandler();
    try {
      final started = await nativeBridgeChannel.invokeMethod<bool>(
        'startSpeechRecognition',
        {'locale': locale},
      );
      return started == true;
    } on MissingPluginException {
      return false;
    }
  }

  static Future<void> stopSpeechRecognition() async {
    final override = stopSpeechRecognitionOverride;
    if (override != null) return override();
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    try {
      await nativeBridgeChannel.invokeMethod<void>('stopSpeechRecognition');
    } on MissingPluginException {
      // 忽略当前平台未实现原生语音桥接通道的情况。
    }
  }

  static Future<void> cancelSpeechRecognition() async {
    final override = cancelSpeechRecognitionOverride;
    if (override != null) return override();
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    try {
      await nativeBridgeChannel.invokeMethod<void>('cancelSpeechRecognition');
    } on MissingPluginException {
      // 忽略当前平台未实现原生语音桥接通道的情况。
    }
  }

  static Future<List<SystemFontInfo>> listSystemFonts() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return const [];
    }
    try {
      final raw = await nativeBridgeChannel.invokeListMethod<Object?>(
        'listSystemFonts',
      );
      if (raw == null) return const [];
      final result = <SystemFontInfo>[];
      for (final item in raw) {
        if (item is Map) {
          final family = item['family'];
          final path = item['path'];
          if (family is String &&
              family.trim().isNotEmpty &&
              path is String &&
              path.trim().isNotEmpty) {
            result.add((family: family.trim(), path: path.trim()));
          }
        }
      }
      return result;
    } on MissingPluginException {
      return const [];
    }
  }

  /// 按 Android 优先顺序返回设备支持的 ABI；通道缺失或异常时安全回退为空列表。
  static Future<List<String>> listSupportedAbis() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return const <String>[];
    }
    try {
      final raw = await nativeBridgeChannel.invokeListMethod<Object?>(
        'listSupportedAbis',
      );
      if (raw == null) return const <String>[];
      return List<String>.unmodifiable([
        for (final item in raw)
          if (item is String && item.trim().isNotEmpty) item.trim(),
      ]);
    } on Object {
      return const <String>[];
    }
  }

  /// 读取脱敏诊断允许的白名单设备基础信息；非 Android、通道缺失或异常时返回空表。
  static Future<Map<String, Object?>> getDeviceDiagnostics() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return const <String, Object?>{};
    }
    try {
      final raw = await nativeBridgeChannel.invokeMapMethod<Object?, Object?>(
        'getDeviceDiagnostics',
      );
      if (raw == null) return const <String, Object?>{};
      final result = <String, Object?>{};
      for (final key in const ['manufacturer', 'brand', 'model', 'release']) {
        final value = raw[key];
        if (value is String && value.trim().isNotEmpty) {
          result[key] = value.trim();
        }
      }
      final sdkInt = raw['sdkInt'];
      if (sdkInt is int) {
        result['sdkInt'] = sdkInt;
      } else if (sdkInt is num) {
        result['sdkInt'] = sdkInt.toInt();
      }
      final abis = raw['supportedAbis'];
      if (abis is List) {
        result['supportedAbis'] = List<String>.unmodifiable([
          for (final abi in abis)
            if (abi is String && abi.trim().isNotEmpty) abi.trim(),
        ]);
      }
      return Map<String, Object?>.unmodifiable(result);
    } on Object {
      return const <String, Object?>{};
    }
  }

  static Future<PickedFontFile?> pickFontFile() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return null;
    try {
      final raw = await nativeBridgeChannel.invokeMapMethod<Object?, Object?>(
        'pickFontFile',
      );
      if (raw == null) return null;
      final family = raw['family'];
      final path = raw['path'];
      if (family is String &&
          family.trim().isNotEmpty &&
          path is String &&
          path.trim().isNotEmpty) {
        return (family: family.trim(), path: path.trim());
      }
      return null;
    } on MissingPluginException {
      return null;
    }
  }

  static Future<bool> launchAndroidPackage(String packageName) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return false;
    }
    try {
      final launched = await nativeBridgeChannel.invokeMethod<bool>(
        'launchPackage',
        packageName,
      );
      return launched == true;
    } on MissingPluginException {
      return false;
    }
  }

  static Future<String?> pickPluginFile() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return null;
    try {
      return await nativeBridgeChannel.invokeMethod<String>('pickPluginFile');
    } on MissingPluginException {
      return null;
    }
  }

  /// 通过系统文档选择器导入 Markdown SOUL 文档，返回其 UTF-8 正文；用户取消返回 `null`。
  ///
  /// 原生侧只接受真实文件名后缀为 `.md` / `.markdown` 的文件，且正文硬上限 64 KiB、
  /// 必须为严格合法 UTF-8；这类无效文件以 `PlatformException`
  /// （`not_markdown` / `file_too_large` / `invalid_encoding` / `read_failed`）抛出，
  /// 调用方据此与「取消」区分。正文只在内存中返回，不落临时文件。
  static Future<String?> pickSoulFile() async {
    final override = pickSoulFileOverride;
    if (override != null) return override();
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return null;
    try {
      return await nativeBridgeChannel.invokeMethod<String>('pickSoulFile');
    } on MissingPluginException {
      return null;
    }
  }

  /// 通过系统文档选择器读取加密备份文本（`.hatubackup` / `.json`，上限 8 MiB）。
  static Future<String?> pickMemoryBackupFile() async {
    final override = pickMemoryBackupFileOverride;
    if (override != null) return override();
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return null;
    try {
      return await nativeBridgeChannel.invokeMethod<String>(
        'pickMemoryBackupFile',
      );
    } on MissingPluginException {
      return null;
    }
  }

  static Future<bool> savePngFile({
    required String fileName,
    required Uint8List bytes,
  }) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return false;
    try {
      return await nativeBridgeChannel.invokeMethod<bool>('savePngFile', {
            'fileName': fileName,
            'bytes': bytes,
          }) ??
          false;
    } on MissingPluginException {
      return false;
    }
  }

  /// 以不追加 `.txt` 的二进制 MIME 保存加密备份文件。
  static Future<bool> saveMemoryBackupFile({
    required String fileName,
    required String content,
  }) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return false;
    }
    try {
      final saved = await nativeBridgeChannel.invokeMethod<bool>(
        'saveBackupFile',
        {'fileName': fileName, 'content': content},
      );
      return saved == true;
    } on MissingPluginException {
      return false;
    }
  }

  static Future<bool> saveTextFile({
    required String fileName,
    required String content,
  }) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return false;
    }
    try {
      final saved = await nativeBridgeChannel.invokeMethod<bool>(
        'saveTextFile',
        {'fileName': fileName, 'content': content},
      );
      return saved == true;
    } on MissingPluginException {
      return false;
    }
  }
}

/// 将用户本地导入的字体文件按需注册到 Flutter 字体引擎，避免重复加载。
abstract final class CustomFontRegistry {
  static final Set<String> _loadedKeys = <String>{};

  /// 为不同路径生成唯一字体家族名，确保替换同名字体文件后也能立刻生效。
  static String runtimeFamilyFor(String family, String path) =>
      'hatu_custom_${path.hashCode.toUnsigned(32).toRadixString(16)}_$family';

  static Future<String?> ensureLoaded({
    required String? family,
    required String? path,
  }) async {
    if (family == null ||
        family.trim().isEmpty ||
        path == null ||
        path.trim().isEmpty) {
      return null;
    }
    final runtimeFamily = runtimeFamilyFor(family.trim(), path.trim());
    if (_loadedKeys.contains(runtimeFamily)) {
      return runtimeFamily;
    }
    try {
      final file = File(path);
      if (!await file.exists()) return null;
      final bytes = await file.readAsBytes();
      if (bytes.isEmpty) return null;
      final loader = FontLoader(runtimeFamily);
      loader.addFont(Future.value(ByteData.sublistView(bytes)));
      await loader.load();
      _loadedKeys.add(runtimeFamily);
      return runtimeFamily;
    } on Object {
      return null;
    }
  }
}
