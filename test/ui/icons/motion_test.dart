import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hatucampushub/ui/icons/glyph_motion.dart';

import 'preview_support.dart';

const _paper = Color(0xffedf2f7);
const _surface = Color(0xffffffff);
const _ink = Color(0xff17273a);
const _fractions = [0.0, .25, .5, .75, 1.0];

void main() {
  for (final motion in GlyphMotion.values) {
    final fractions = switch (motion) {
      GlyphMotion.heartPulse => const [0.0, .12, .30, .54, 1.0],
      GlyphMotion.download => const [0.0, .15, .40, .66, 1.0],
      _ => _fractions,
    };
    testWidgets('${motion.name} changes the raster in both fill states', (
      tester,
    ) async {
      for (final filled in [false, true]) {
        final frames = <List<int>>[];
        for (final progress in fractions) {
          await tester.pumpWidget(
            _motionWidget(motion, filled: filled, progress: progress),
          );
          frames.add(await _pixels(tester));
        }
        expect(
          frames.skip(1).any((pixels) => _different(pixels, frames.first)),
          isTrue,
        );
      }
    });

    testWidgets('exports five ${motion.name} frames', skip: !exportPreviews, (
      tester,
    ) async {
      await tester.runAsync(loadPreviewFont);
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: Center(
            child: RepaintBoundary(
              child: ColoredBox(
                color: _paper,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        motion.name,
                        style: previewTextStyle.copyWith(
                          fontSize: 21,
                          color: _ink,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          for (final fraction in fractions)
                            Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  color: _surface,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: SizedBox(
                                  width: 116,
                                  height: 118,
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      SizedBox(
                                        height: 80,
                                        child: Center(
                                          child: MotionGlyph(
                                            glyph: motion.glyph,
                                            motion: motion,
                                            progress: fraction,
                                            size: 52,
                                            color: _ink,
                                          ),
                                        ),
                                      ),
                                      Text(
                                        '${(motion.duration.inMilliseconds * fraction).round()} ms',
                                        style: previewTextStyle.copyWith(
                                          fontSize: 13,
                                          color: _ink,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      final boundary = _boundary(tester);
      await tester.runAsync(() async {
        final image = await boundary.toImage();
        await savePreview(image, 'motion/${motion.name}');
        image.dispose();
      });
    });
  }

  testWidgets('a changed trigger replays, and reduced motion skips playback', (
    tester,
  ) async {
    const motion = GlyphMotion.bell;
    await tester.pumpWidget(_motionWidget(motion, trigger: 0));
    final resting = await _pixels(tester);

    for (final trigger in [1, 2]) {
      await tester.pumpWidget(_motionWidget(motion, trigger: trigger));
      await tester.pump(motion.duration * .25);
      expect(_different(await _pixels(tester), resting), isTrue);
      await tester.pump(motion.duration);
      expect(_different(await _pixels(tester), resting), isFalse);
    }

    await tester.pumpWidget(_motionWidget(motion, trigger: 3, reduced: true));
    await tester.pump(motion.duration * .25);
    expect(_different(await _pixels(tester), resting), isFalse);

    await tester.pumpWidget(_motionWidget(motion, trigger: 4));
    await tester.pump(motion.duration * .25);
    expect(_different(await _pixels(tester), resting), isTrue);
    await tester.pumpWidget(_motionWidget(motion, trigger: 4, reduced: true));
    expect(_different(await _pixels(tester), resting), isFalse);
  });

  testWidgets('motion and the selected fill run together', (tester) async {
    const motion = GlyphMotion.bell;
    await tester.pumpWidget(_motionWidget(motion, trigger: 0));
    final outline = await _pixels(tester);
    await tester.pumpWidget(_motionWidget(motion, trigger: 1, filled: true));
    await tester.pump(const Duration(milliseconds: 120));
    final moving = await _pixels(tester);
    await tester.pump(motion.duration + const Duration(milliseconds: 350));
    final filled = await _pixels(tester);
    expect(_different(outline, filled), isTrue);
    expect(_different(outline, moving), isTrue);
    expect(_different(filled, moving), isTrue);
    await tester.pumpWidget(_motionWidget(motion, filled: true, progress: 0));
    expect(_different(await _pixels(tester), filled), isFalse);
  });

  testWidgets('the arrow motion follows the reading direction', (tester) async {
    const motion = GlyphMotion.arrowRight;
    await tester.pumpWidget(_motionWidget(motion, progress: .25));
    final ltr = await _pixels(tester);
    await tester.pumpWidget(
      _motionWidget(motion, progress: .25, direction: TextDirection.rtl),
    );
    final rtl = await _pixels(tester);
    expect(_different(rtl, ltr), isTrue);
    const side = 116;
    var unequal = 0;
    for (var y = 0; y < side; y++) {
      for (var x = 0; x < side; x++) {
        final expected = ltr[(y * side + side - 1 - x) * 4 + 3];
        final actual = rtl[(y * side + x) * 4 + 3];
        if ((expected - actual).abs() > 32) unequal++;
      }
    }
    expect(unequal, lessThan(12));
  });
}

Widget _motionWidget(
  GlyphMotion motion, {
  double? progress,
  Object? trigger,
  bool filled = false,
  bool reduced = false,
  TextDirection direction = TextDirection.ltr,
}) => Directionality(
  textDirection: direction,
  child: MediaQuery(
    data: MediaQueryData(disableAnimations: reduced),
    child: Center(
      child: RepaintBoundary(
        child: SizedBox.square(
          dimension: 116,
          child: Center(
            child: MotionGlyph(
              glyph: motion.glyph,
              motion: motion,
              progress: progress,
              trigger: trigger,
              filled: filled,
              size: 56,
              color: _ink,
            ),
          ),
        ),
      ),
    ),
  ),
);

RenderRepaintBoundary _boundary(WidgetTester tester) => tester.renderObject(
  find
      .descendant(
        of: find.byType(Center).first,
        matching: find.byType(RepaintBoundary),
      )
      .first,
);

Future<List<int>> _pixels(WidgetTester tester) async {
  final boundary = _boundary(tester);
  return (await tester.runAsync(() async {
    final image = await boundary.toImage();
    final bytes = (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!;
    image.dispose();
    return bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes);
  }))!;
}

bool _different(List<int> first, List<int> second) {
  var changes = 0;
  for (var offset = 3; offset < first.length; offset += 4) {
    if ((first[offset] - second[offset]).abs() > 16 && ++changes > 12) {
      return true;
    }
  }
  return false;
}
