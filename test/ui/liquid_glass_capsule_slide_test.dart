import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hatucampushub/app/ui_localizations.dart';
import 'package:hatucampushub/l10n/l10n.dart';
import 'package:hatucampushub/ui/page/collapsing_bar_switcher.dart';
import 'package:prism_ui/prism_ui.dart';

/// 通用液态玻璃胶囊滑动指示器的统一动效口径：250ms + `Curves.easeOutCubic`；
/// 系统「减少动画」下时长为零、同一帧落到目标分段。

const _segments = <(int, String)>[(0, 'Alpha'), (1, 'Beta')];

Widget _host(ValueNotifier<int> selected) => ViewScope(
  size: const Size(420, 200),
  isMobile: true,
  child: PrismApp(
    locale: const Locale('zh'),
    localizationsDelegates: const [
      ...AppLocalizations.localizationsDelegates,
      AppUiLocalizations.delegate,
    ],
    supportedLocales: AppLocalizations.supportedLocales,
    home: Center(
      child: SizedBox(
        width: 300,
        child: ValueListenableBuilder<int>(
          valueListenable: selected,
          builder: (context, value, _) => LiquidGlassSegmentedControl<int>(
            segments: _segments,
            value: value,
            onChanged: (next) => selected.value = next,
          ),
        ),
      ),
    ),
  ),
);

void main() {
  for (final reduced in [false, true]) {
    testWidgets('胶囊分段滑动的统一时长与曲线（减少动画 $reduced）', (tester) async {
      tester.view.physicalSize = const Size(420, 200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          FakeAccessibilityFeatures(disableAnimations: reduced);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );

      final selected = ValueNotifier(0);
      addTearDown(selected.dispose);
      await tester.pumpWidget(_host(selected));
      await tester.pump();

      final slide = find.byType(TweenAnimationBuilder<Rect?>);
      expect(slide, findsOneWidget);
      final animated = tester.widget<TweenAnimationBuilder<Rect?>>(slide);
      expect(
        animated.duration,
        reduced ? Duration.zero : const Duration(milliseconds: 250),
      );
      expect(animated.curve, Curves.easeOutCubic);

      final indicator = find.descendant(
        of: slide,
        matching: find.byType(DecoratedBox),
      );
      expect(indicator, findsOneWidget);
      final startX = tester.getCenter(indicator).dx;

      selected.value = 1;
      await tester.pump();
      final firstFrameX = tester.getCenter(indicator).dx;
      await tester.pump(const Duration(milliseconds: 100));
      final midX = tester.getCenter(indicator).dx;
      await tester.pump(const Duration(milliseconds: 200));
      final settledX = tester.getCenter(indicator).dx;

      expect(settledX, greaterThan(startX));
      if (reduced) {
        expect(firstFrameX, settledX);
        expect(midX, settledX);
      } else {
        // 正常模式：首帧仍停在起点，中途位于两端之间，250ms 后落到终点。
        expect(firstFrameX, startX);
        expect(midX, greaterThan(startX));
        expect(midX, lessThan(settledX));
      }
      expect(tester.takeException(), isNull);
    });
  }
}
