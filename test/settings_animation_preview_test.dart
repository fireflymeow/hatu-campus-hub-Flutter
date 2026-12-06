import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hatucampushub/l10n/l10n.dart';
import 'package:hatucampushub/views/settings/timetable_animation_preview.dart';
import 'package:prism_ui/prism_ui.dart';

Widget _previewApp({required bool reduced}) => PrismApp(
  locale: const Locale('zh'),
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  home: MediaQuery(
    data: MediaQueryData(disableAnimations: reduced),
    child: const Center(
      child: TimetableAnimationPreview(animationKey: 'sharedAxis'),
    ),
  ),
);

AnimationController _controller(WidgetTester tester) {
  final state = tester.state<State<TimetableAnimationPreview>>(
    find.byType(TimetableAnimationPreview),
  );
  return (state as dynamic).debugController as AnimationController;
}

void main() {
  testWidgets('课表动画缩略预览低速往返循环播放', (tester) async {
    await tester.pumpWidget(_previewApp(reduced: false));
    await tester.pump();
    final controller = _controller(tester);
    final statuses = <AnimationStatus>{};
    void record(AnimationStatus status) => statuses.add(status);
    controller.addStatusListener(record);
    addTearDown(() => controller.removeStatusListener(record));

    for (var i = 0; i < 32; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(controller.isAnimating, isTrue);
    expect(statuses, contains(AnimationStatus.forward));
    expect(statuses, contains(AnimationStatus.reverse));
  });

  testWidgets('减少动画时课表动画缩略预览保持静态关键帧', (tester) async {
    await tester.pumpWidget(_previewApp(reduced: true));
    await tester.pump();
    final controller = _controller(tester);
    expect(controller.isAnimating, isFalse);
    expect(controller.value, 0.68);
    await tester.pump(const Duration(milliseconds: 400));
    expect(controller.value, 0.68);
  });
}
