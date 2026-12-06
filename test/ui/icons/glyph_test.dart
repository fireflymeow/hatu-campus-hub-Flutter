import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prism_ui/icons/glyph.dart';
import 'package:prism_ui/icons/glyph_painter.dart';

import 'glyph_catalog.dart';
import 'preview_support.dart';

void main() {
  test('catalogue has 30 distinct geometries', () {
    expect(catalog.length, 30);
    expect(catalog.values.toSet().length, 30);
    expect(dock.values.toSet().length, 5);
  });

  for (final MapEntry(:key, value: glyph) in catalog.entries) {
    test(
      '$key paints distinct stroke and fill with bounded coverage',
      () async {
        final bodies = glyph.shapes.where(
          (shape) => shape.role == GlyphRole.body,
        );
        expect(
          glyph.shapes.any((shape) => shape.role != GlyphRole.detail),
          isTrue,
        );
        for (final shape in glyph.shapes) {
          final bounds = shape.path.getBounds();
          expect(bounds.isFinite, isTrue);
          expect(bounds.left, greaterThanOrEqualTo(0));
          expect(bounds.top, greaterThanOrEqualTo(0));
          expect(bounds.right, lessThanOrEqualTo(Glyph.size));
          expect(bounds.bottom, lessThanOrEqualTo(Glyph.size));
        }

        final outline = await _mask(glyph, 0);
        final midpoint = await _mask(glyph, .5);
        final filled = await _mask(glyph, 1);
        expect(outline.where((pixel) => pixel).length, greaterThan(50));
        expect(_different(outline, filled), greaterThan(10));
        final filledInk = filled.where((pixel) => pixel).length;
        expect(filledInk, lessThan(filled.length * .72));
        if (bodies.isNotEmpty) {
          final base = Glyph(
            glyph.shapes.where((s) => s.role != GlyphRole.detail).toList(),
          );
          final baseFilled = await _mask(base, 1);
          expect(_different(outline, midpoint), greaterThan(10));
          expect(
            filledInk,
            greaterThan(outline.where((pixel) => pixel).length),
          );
          if (base.shapes.length != glyph.shapes.length) {
            expect(_different(baseFilled, filled), greaterThan(10));
          }
          // Reject open contours whose implicit fill contributes no interior.
          for (final body in bodies) {
            final single = Glyph([body]);
            final edge = await _mask(single, 0);
            final area = await _mask(single, 1);
            expect(_different(edge, area), greaterThan(3));
          }
        }
      },
    );
  }

  test(
    'exports light, dark and dock previews',
    skip: !exportPreviews,
    () async {
      await loadPreviewFont();
      await _gallery(catalog, 'glyphs-light', 'Hatu glyphs', columns: 4);
      await _gallery(
        catalog,
        'glyphs-dark',
        'Hatu glyphs',
        columns: 4,
        dark: true,
      );
      await _gallery(dock, 'dock', 'Dock destinations', columns: 5);
    },
  );
}

const _sampleSide = 96;

Future<List<bool>> _mask(Glyph glyph, double fill) async {
  final recorder = ui.PictureRecorder();
  GlyphPainter(
    glyph: glyph,
    fill: fill,
    color: const Color(0xff000000),
  ).paint(Canvas(recorder), const Size.square(_sampleSide * 1.0));
  final picture = recorder.endRecording();
  final image = await picture.toImage(_sampleSide, _sampleSide);
  picture.dispose();
  final rgba = (await image.toByteData())!;
  image.dispose();
  return List.generate(
    _sampleSide * _sampleSide,
    (i) => rgba.getUint8(4 * i + 3) >= 128,
  );
}

int _different(List<bool> a, List<bool> b) {
  var count = 0;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) count++;
  }
  return count;
}

Future<void> _gallery(
  Map<String, Glyph> glyphs,
  String name,
  String title, {
  required int columns,
  bool dark = false,
}) async {
  const margin = 24.0;
  const gap = 12.0;
  const cell = 104.0;
  const cardWidth = cell * 3;
  const cardHeight = 124.0;
  const heading = 66.0;
  final rows = (glyphs.length / columns).ceil();
  final width = margin * 2 + cardWidth * columns + gap * (columns - 1);
  final height = heading + cardHeight * rows + gap * (rows - 1) + margin;
  final background = dark ? const Color(0xff10151d) : const Color(0xffedf2f7);
  final surface = dark ? const Color(0xff1b2330) : const Color(0xffffffff);
  final ink = dark ? const Color(0xffecf4ff) : const Color(0xff17273a);
  final muted = dark ? const Color(0xffa3b5ca) : const Color(0xff52677f);
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  canvas.drawColor(background, BlendMode.src);

  void label(String text, double x, double y, double size, Color color) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: previewTextStyle.copyWith(fontSize: size, color: color),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    painter.paint(canvas, Offset(x, y));
    painter.dispose();
  }

  label(title, margin, 18, 24, ink);
  label(
    '${glyphs.length} icons • fill progression',
    margin + 250,
    23,
    14,
    muted,
  );

  const states = [0.0, 0.5, 1.0];
  for (final (index, entry) in glyphs.entries.indexed) {
    final left = margin + index % columns * (cardWidth + gap);
    final top = heading + index ~/ columns * (cardHeight + gap);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(left, top, cardWidth, cardHeight),
        const Radius.circular(12),
      ),
      Paint()..color = surface,
    );
    label(entry.key, left + 12, top + 8, 15, ink);
    for (final (column, fill) in states.indexed) {
      final x = left + column * cell;
      canvas.save();
      canvas.translate(x + (cell - 64) / 2, top + 30);
      GlyphPainter(
        glyph: entry.value,
        fill: fill,
        color: ink,
      ).paint(canvas, const Size.square(64));
      canvas.restore();
      label('fill $fill', x + 30, top + 101, 12, muted);
    }
  }
  final picture = recorder.endRecording();
  final image = await picture.toImage(width.toInt(), height.toInt());
  picture.dispose();
  await savePreview(image, name);
  image.dispose();
}
