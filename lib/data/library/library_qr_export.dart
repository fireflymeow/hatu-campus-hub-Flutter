import 'dart:io';

import 'package:flutter/services.dart';

const libraryQrAsset = 'assets/library/public_account_qr.png';
const libraryQrGalleryChannel = MethodChannel(
  'hatucampushub/library_qr_gallery',
);

enum LibraryQrSaveResult { saved, permissionDenied, failed }

Future<Uint8List> loadLibraryQr() async {
  final data = await rootBundle.load(libraryQrAsset);
  return Uint8List.sublistView(data);
}

abstract interface class PendingQr {
  Future<void> write(Uint8List bytes);
  Future<void> close();
  Future<void> publish();
  Future<void> remove();
}

Future<void> exportLibraryQr(
  PendingQr target, {
  Future<Uint8List> Function() load = loadLibraryQr,
}) async {
  try {
    try {
      final bytes = await load();
      if (bytes.isEmpty) throw const FormatException('Empty QR image');
      await target.write(bytes);
    } finally {
      await target.close();
    }
    await target.publish();
  } on Object {
    await target.remove();
    rethrow;
  }
}

// 调用方提供目标目录；在同一文件系统暂存，关闭后原子发布。
Future<File> saveLibraryQr(Directory directory) async {
  final staging = await directory.createTemp('.library-qr-');
  final temporary = File('${staging.path}/public_account_qr.png');
  final suffix = staging.uri.pathSegments.where((s) => s.isNotEmpty).last;
  final destination = File('${directory.path}/public_account_qr$suffix.png');
  try {
    await exportLibraryQr(_FileQr(temporary, destination));
    return destination;
  } finally {
    await staging.delete();
  }
}

class _FileQr implements PendingQr {
  _FileQr(this.temporary, this.destination);
  final File temporary;
  final File destination;
  RandomAccessFile? output;

  @override
  Future<void> write(Uint8List bytes) async {
    output = await temporary.open(mode: FileMode.write);
    await output!.writeFrom(bytes);
    await output!.flush();
  }

  @override
  Future<void> close() async {
    await output?.close();
  }

  @override
  Future<void> publish() async {
    await temporary.rename(destination.path);
  }

  @override
  Future<void> remove() async {
    if (await temporary.exists()) await temporary.delete();
  }
}

Future<LibraryQrSaveResult> saveLibraryQrToGallery({
  MethodChannel channel = libraryQrGalleryChannel,
  Future<Uint8List> Function() load = loadLibraryQr,
}) async {
  try {
    final granted = await channel.invokeMethod<bool>(
      'requestStoragePermission',
    );
    if (granted != true) return LibraryQrSaveResult.permissionDenied;
    await exportLibraryQr(_GalleryPendingQr(channel), load: load);
    return LibraryQrSaveResult.saved;
  } on PlatformException catch (error) {
    if (error.code == 'permission_denied') {
      return LibraryQrSaveResult.permissionDenied;
    }
    return LibraryQrSaveResult.failed;
  } on Object {
    return LibraryQrSaveResult.failed;
  }
}

class _GalleryPendingQr implements PendingQr {
  _GalleryPendingQr(this._channel);

  final MethodChannel _channel;
  String? _token;

  @override
  Future<void> write(Uint8List bytes) async {
    final token = await _channel.invokeMethod<String>('stageQr', bytes);
    if (token == null || token.isEmpty) {
      throw StateError('Missing staged gallery token');
    }
    _token = token;
  }

  @override
  Future<void> close() async {}

  @override
  Future<void> publish() async {
    final token = _token;
    if (token == null) throw StateError('No staged QR image to publish');
    final published = await _channel.invokeMethod<bool>('publishQr', token);
    if (published != true) throw StateError('Gallery publish failed');
    _token = null;
  }

  @override
  Future<void> remove() async {
    final token = _token;
    _token = null;
    if (token == null) return;
    try {
      await _channel.invokeMethod<bool>('removeQr', token);
    } on Object {
      // 保留原始失败语义，不让回滚异常掩盖主错误。
    }
  }
}
