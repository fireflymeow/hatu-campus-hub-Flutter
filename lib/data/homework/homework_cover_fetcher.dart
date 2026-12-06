import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:dio/dio.dart';

import 'homework_plugin.dart';
import 'homework_transport.dart';

typedef _CoverKey = (String url, int? targetWidth);

class _CoverWaiter {
  _CoverWaiter(this.token, this.completer);

  final CancelToken token;
  final Completer<ui.Image?> completer;
}

class _InFlightCover {
  _InFlightCover(this.cancelToken);

  final CancelToken cancelToken;
  final waiters = <_CoverWaiter>[];
}

int? _normalizedDimension(int? value) {
  if (value == null) return null;
  return value.clamp(1, 2048);
}

void _disposeImageQuietly(ui.Image? image) {
  try {
    image?.dispose();
  } on Object {
    // 解码兜底路径绝不能因重复释放再次抛出。
  }
}

void _disposeCodecQuietly(ui.Codec? codec) {
  try {
    codec?.dispose();
  } on Object {
    // 解码兜底路径绝不能因释放失败再次抛出。
  }
}

/// 按目标尺寸解码封面；任何非法输入或坏数据都按无封面处理。
Future<ui.Image?> decodeHomeworkCoverImage(
  Uint8List bytes, {
  int? targetWidth,
  int? targetHeight,
}) async {
  if (bytes.isEmpty) return null;
  if ((targetWidth != null && targetWidth <= 0) ||
      (targetHeight != null && targetHeight <= 0)) {
    return null;
  }
  ui.Codec? codec;
  ui.Image? image;
  try {
    codec = await ui.instantiateImageCodec(
      bytes,
      targetWidth: _normalizedDimension(targetWidth),
      targetHeight: _normalizedDimension(targetHeight),
    );
    final frame = await codec.getNextFrame();
    image = frame.image;
    if (image.width <= 0 || image.height <= 0) {
      _disposeImageQuietly(image);
      return null;
    }
    final result = image;
    image = null;
    return result;
  } on Object {
    _disposeImageQuietly(image);
    return null;
  } finally {
    _disposeCodecQuietly(codec);
  }
}

/// 跨平台共享的课程封面抓取器：负责安全重定向、防盗链请求头、并发合并、
/// 目标尺寸降采样与有界 LRU 缓存。
class HomeworkCoverFetcher implements HomeworkCoverProvider {
  HomeworkCoverFetcher({
    required this.transport,
    required this.referer,
    this.maxCacheEntries = 48,
  });

  final HomeworkTransport transport;
  final Uri referer;
  final int maxCacheEntries;
  final _covers = <_CoverKey, ui.Image>{};
  final _inFlightCovers = <_CoverKey, _InFlightCover>{};

  bool _validDimensions(int? targetWidth) =>
      targetWidth == null || targetWidth > 0;

  Uri? _coverUri(String url) {
    final parsed = Uri.tryParse(url.trim());
    if (parsed == null || parsed.host.isEmpty || parsed.userInfo.isNotEmpty) {
      return null;
    }
    if (parsed.scheme == 'https') return parsed;
    if (parsed.scheme == 'http') {
      return parsed.replace(scheme: 'https');
    }
    return null;
  }

  @override
  ui.Image? peekCover(String url, {int? targetWidth}) {
    if (!_validDimensions(targetWidth)) return null;
    final key = (url, _normalizedDimension(targetWidth));
    final cached = _covers.remove(key);
    if (cached == null) return null;
    _covers[key] = cached;
    return cached.clone();
  }

  /// 返回调用方持有的图像句柄，使用完后需 dispose。
  @override
  Future<ui.Image?> cover(
    String url,
    CancelToken token, {
    int? targetWidth,
  }) async {
    checkActive(token);
    if (!_validDimensions(targetWidth)) return null;
    final width = _normalizedDimension(targetWidth);
    final key = (url, width);
    final cached = _covers.remove(key);
    if (cached != null) {
      _covers[key] = cached;
      return cached.clone();
    }
    final uri = _coverUri(url);
    if (uri == null) return null;
    var flight = _inFlightCovers[key];
    final start = flight == null;
    if (flight == null) {
      flight = _InFlightCover(CancelToken());
      _inFlightCovers[key] = flight;
    }
    final completer = Completer<ui.Image?>();
    final waiter = _CoverWaiter(token, completer);
    flight.waiters.add(waiter);
    final subscription = token.whenCancel.asStream().listen((_) {
      flight!.waiters.remove(waiter);
      if (!completer.isCompleted) {
        completer.completeError(token.cancelError!);
      }
      if (flight.waiters.isEmpty && !flight.cancelToken.isCancelled) {
        flight.cancelToken.cancel();
      }
    });
    if (start) {
      unawaited(_fetchCover(key, uri, width, flight));
    }
    try {
      return await completer.future;
    } finally {
      await subscription.cancel();
    }
  }

  Future<Uint8List?> _download(Uri initial, CancelToken token) async {
    var uri = initial;
    for (var hops = 0; hops <= 5; hops++) {
      final response = await transport.dio.getUri<List<int>>(
        uri,
        cancelToken: token,
        options: Options(
          responseType: ResponseType.bytes,
          followRedirects: false,
          validateStatus: (_) => true,
          headers: {
            'Accept': 'image/avif,image/webp,image/apng,image/*,*/*;q=0.8',
            'Referer': referer.toString(),
            'User-Agent': homeworkDesktopUa,
          },
        ),
      );
      final status = response.statusCode ?? 0;
      if (const {300, 301, 302, 303, 307, 308}.contains(status)) {
        if (hops == 5) return null;
        final location = response.headers.value('location');
        if (location == null || location.trim().isEmpty) return null;
        final next = _coverUri(uri.resolve(location).toString());
        if (next == null) return null;
        uri = next;
        continue;
      }
      if (status < 200 || status >= 300) return null;
      final bytes = response.data;
      if (bytes == null || bytes.isEmpty) return null;
      return Uint8List.fromList(bytes);
    }
    return null;
  }

  Future<void> _fetchCover(
    _CoverKey key,
    Uri uri,
    int? targetWidth,
    _InFlightCover flight,
  ) async {
    final timer = Timer(transport.callTimeout, flight.cancelToken.cancel);
    ui.Image? decoded;
    try {
      final bytes = await _download(uri, flight.cancelToken);
      if (bytes != null) {
        decoded = await decodeHomeworkCoverImage(
          bytes,
          targetWidth: targetWidth,
        );
      }
    } on Object {
      _disposeImageQuietly(decoded);
      decoded = null;
    } finally {
      timer.cancel();
      if (identical(_inFlightCovers[key], flight)) {
        _inFlightCovers.remove(key);
      }
    }

    final waiters = List<_CoverWaiter>.of(flight.waiters);
    flight.waiters.clear();
    final active = [
      for (final waiter in waiters)
        if (!waiter.token.isCancelled && !waiter.completer.isCompleted) waiter,
    ];
    if (decoded == null) {
      for (final waiter in active) {
        waiter.completer.complete(null);
      }
      return;
    }
    if (active.isEmpty) {
      decoded.dispose();
      return;
    }
    _covers.remove(key)?.dispose();
    _covers[key] = decoded;
    while (_covers.length > maxCacheEntries) {
      _covers.remove(_covers.keys.first)?.dispose();
    }
    for (final waiter in active) {
      waiter.completer.complete(decoded.clone());
    }
  }
}
