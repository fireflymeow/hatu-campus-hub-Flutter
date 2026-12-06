import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

const exportPreviews = bool.fromEnvironment('EXPORT_PREVIEWS');
const previewTextStyle = TextStyle(fontFamily: 'Preview Roboto');

Future<void>? _fontLoaded;

Future<void> loadPreviewFont() => _fontLoaded ??= _loadPreviewFont();

Future<void> _loadPreviewFont() async {
  final sdk =
      Platform.environment['FLUTTER_ROOT'] ??
      (throw StateError('FLUTTER_ROOT is required'));
  final font = File(
    '$sdk/bin/cache/artifacts/material_fonts/roboto-regular.ttf',
  );
  await (FontLoader(
    'Preview Roboto',
  )..addFont(font.readAsBytes().then(ByteData.sublistView))).load();
}

Future<void> savePreview(ui.Image image, String name) async {
  final file = File('output/preview/$name.png');
  await file.parent.create(recursive: true);
  final png = (await image.toByteData(format: ui.ImageByteFormat.png))!;
  await file.writeAsBytes(
    png.buffer.asUint8List(png.offsetInBytes, png.lengthInBytes),
  );
}
