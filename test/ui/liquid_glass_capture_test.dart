import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prism_ui/prism_ui.dart';

// blur + rimBlur 为 -3 时令捕获外延恰好内缩 7dp，14dp 宽面板的捕获宽度归零。
const _zeroTexelsStyle = LiquidGlassStyle(
  tint: Color(0x66FFFFFF),
  blur: -4,
  rimBlur: 1,
);

const _normalStyle = LiquidGlassStyle(tint: Color(0x66FFFFFF), blur: 4);

void _useSurface(WidgetTester tester) {
  tester.view.physicalSize = const Size(400, 800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Widget _app(List<Widget> panes) => PrismApp(
  liquidGlass: LiquidGlassQuality.ultra,
  home: Stack(
    children: [
      const Positioned.fill(child: ColoredBox(color: Color(0xFF336699))),
      ...panes,
    ],
  ),
);

void main() {
  testWidgets('液态玻璃捕获尺寸归零时不抛无效图像尺寸异常', (tester) async {
    _useSurface(tester);
    await tester.pumpWidget(
      _app([
        const Positioned(
          left: 100,
          top: 100,
          width: 14,
          height: 48,
          child: LiquidGlass(style: _zeroTexelsStyle),
        ),
      ]),
    );

    expect(tester.takeException(), isNull);
  });

  testWidgets('液态玻璃跳过零尺寸成员但保留同层正常捕获', (tester) async {
    _useSurface(tester);
    LiquidGlassHost.debugLastCapture = null;
    await tester.pumpWidget(
      _app([
        const Positioned(
          left: 100,
          top: 100,
          width: 14,
          height: 48,
          child: LiquidGlass(style: _zeroTexelsStyle),
        ),
        const Positioned(
          left: 180,
          top: 100,
          width: 48,
          height: 48,
          child: LiquidGlass(style: _normalStyle),
        ),
      ]),
    );

    expect(tester.takeException(), isNull);
    expect(LiquidGlassHost.debugLastCapture?.panes, hasLength(1));
  });
}
