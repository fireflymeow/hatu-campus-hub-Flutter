import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hatucampushub/ui/page/touch_target_scope.dart';
import 'package:prism_ui/prism_ui.dart';

void main() {
  testWidgets('紧凑热区补足 48dp，原控件优先且禁用控件不响应', (tester) async {
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    var compact = 0;
    var adjacent = 0;
    var disabled = 0;
    await tester.pumpWidget(
      PrismApp(
        onGenerateRoute: (settings) => HomeRoute(
          settings: settings,
          builder: (_) => TouchTargetScope(
            child: SingleChildScrollView(
              controller: scroll,
              child: SizedBox(
                height: 1400,
                child: Stack(
                  children: [
                    Positioned(
                      left: 100,
                      top: 100,
                      width: 32,
                      height: 32,
                      child: Card(
                        padding: EdgeInsets.zero,
                        onPressed: () => compact++,
                        child: const SizedBox.expand(),
                      ),
                    ),
                    Positioned(
                      left: 134,
                      top: 100,
                      width: 32,
                      height: 32,
                      child: Card(
                        padding: EdgeInsets.zero,
                        onPressed: () => adjacent++,
                        child: const SizedBox.expand(),
                      ),
                    ),
                    Positioned(
                      left: 200,
                      top: 100,
                      width: 32,
                      height: 32,
                      child: IgnorePointer(
                        child: Card(
                          padding: EdgeInsets.zero,
                          onPressed: () => disabled++,
                          child: const SizedBox.expand(),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(94, 116));
    await tester.pumpAndSettle();
    expect(compact, 1);
    await tester.tapAt(const Offset(138, 116));
    await tester.pumpAndSettle();
    expect(adjacent, 1);
    expect(compact, 1);
    await tester.tapAt(const Offset(90, 116));
    await tester.tapAt(const Offset(194, 116));
    await tester.pumpAndSettle();
    expect(compact, 1);
    expect(disabled, 0);
    await tester.dragFrom(const Offset(94, 116), const Offset(0, -100));
    await tester.pumpAndSettle();
    expect(scroll.offset, greaterThan(0));
    expect(compact, 1);
  });
}
