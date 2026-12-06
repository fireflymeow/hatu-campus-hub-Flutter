import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hatucampushub/app/ui_localizations.dart';
import 'package:hatucampushub/l10n/l10n.dart';
import 'package:hatucampushub/ui/feedback/app_message.dart';
import 'package:prism_ui/prism_ui.dart';

// 轻量反馈驻留口径：普通/成功 2200ms、警告 2800ms、错误 3200ms。
// App Toast（showAppToast）与 prism_ui 横幅（BannerHost → BannerLevel.duration）
// 共用同一组默认值，调用侧显式传入 duration 时以传入值为准。
const _expectedDurations = <BannerLevel, Duration>{
  BannerLevel.info: Duration(milliseconds: 2200),
  BannerLevel.success: Duration(milliseconds: 2200),
  BannerLevel.warning: Duration(milliseconds: 2800),
  BannerLevel.error: Duration(milliseconds: 3200),
};

const _probeText = '驻留探针';

Widget _host(Widget home, {GlobalKey<BannerHostState>? bannerKey}) => ViewScope(
  size: const Size(400, 900),
  isMobile: true,
  child: PrismApp(
    locale: const Locale('zh'),
    supportedLocales: AppLocalizations.supportedLocales,
    localizationsDelegates: const [
      ...AppLocalizations.localizationsDelegates,
      AppUiLocalizations.delegate,
    ],
    builder: (context, child) =>
        BannerHost(key: bannerKey, stacked: false, topInset: 0, child: child!),
    home: home,
  ),
);

Widget _toastTrigger({required BannerLevel level, Duration? duration}) => _host(
  Builder(
    builder: (context) => GestureDetector(
      key: const ValueKey('toast-trigger'),
      behavior: HitTestBehavior.opaque,
      onTap: () =>
          showAppToast(context, _probeText, level: level, duration: duration),
      child: const SizedBox(width: 200, height: 200),
    ),
  ),
);

void main() {
  test('BannerLevel 默认驻留为 2200/2800/3200ms', () {
    expect(_expectedDurations.keys, unorderedEquals(BannerLevel.values));
    for (final entry in _expectedDurations.entries) {
      expect(entry.key.duration, entry.value, reason: entry.key.name);
    }
  });

  for (final entry in _expectedDurations.entries) {
    final level = entry.key;
    final duration = entry.value;

    testWidgets(
      'BannerHost 按 ${level.name} 默认驻留 ${duration.inMilliseconds}ms',
      (tester) async {
        final bannerKey = GlobalKey<BannerHostState>();
        await tester.pumpWidget(
          _host(const SizedBox.expand(), bannerKey: bannerKey),
        );

        bannerKey.currentState!.show(_probeText, level: level);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.text(_probeText), findsOneWidget);

        // 距驻留结束还剩 100ms 时仍在，越过后开始退场并移除。
        await tester.pump(duration - const Duration(milliseconds: 400));
        expect(find.text(_probeText), findsOneWidget);

        await tester.pump(const Duration(milliseconds: 250));
        await tester.pump(const Duration(milliseconds: 200));
        await tester.pump();
        expect(find.text(_probeText), findsNothing);
      },
    );

    testWidgets(
      'showAppToast 按 ${level.name} 默认驻留 ${duration.inMilliseconds}ms',
      (tester) async {
        await tester.pumpWidget(_toastTrigger(level: level));

        await tester.tap(find.byKey(const ValueKey('toast-trigger')));
        await tester.pump();
        expect(find.text(_probeText), findsOneWidget);

        await tester.pump(duration - const Duration(milliseconds: 100));
        expect(find.text(_probeText), findsOneWidget);

        // 越过驻留时刻后进入 160ms 退场，完成后移除。
        await tester.pump(const Duration(milliseconds: 250));
        await tester.pump(const Duration(milliseconds: 200));
        await tester.pump();
        expect(find.text(_probeText), findsNothing);
      },
    );
  }

  testWidgets('showAppToast 显式 duration 覆盖默认驻留', (tester) async {
    await tester.pumpWidget(
      _toastTrigger(
        level: BannerLevel.error,
        duration: const Duration(milliseconds: 600),
      ),
    );

    await tester.tap(find.byKey(const ValueKey('toast-trigger')));
    await tester.pump();
    expect(find.text(_probeText), findsOneWidget);

    // 远早于 error 默认 3200ms 即退场：600ms 驻留 + 160ms 退场动画。
    await tester.pump(const Duration(milliseconds: 700));
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pump();
    expect(find.text(_probeText), findsNothing);
  });

  testWidgets('showAppToast 自定义 duration 可长于默认驻留', (tester) async {
    await tester.pumpWidget(
      _toastTrigger(
        level: BannerLevel.success,
        duration: const Duration(milliseconds: 3600),
      ),
    );

    await tester.tap(find.byKey(const ValueKey('toast-trigger')));
    await tester.pump();

    // 超过 success 默认 2200ms 后仍在，直到自定义 3600ms 结束。
    await tester.pump(const Duration(milliseconds: 3000));
    expect(find.text(_probeText), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 700));
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pump();
    expect(find.text(_probeText), findsNothing);
  });
}
