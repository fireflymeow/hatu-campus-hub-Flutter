import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hatucampushub/l10n/l10n.dart';
import 'package:hatucampushub/ui/page/web_view_open_in_browser.dart';
import 'package:prism_ui/prism_ui.dart';

final _l10n = lookupAppLocalizations(const Locale('zh'));

Future<void> _pumpButton(
  WidgetTester tester, {
  required ValueNotifier<String?> currentUrl,
  required WebViewUrlReader readUrl,
  required WebViewExternalLauncher launcher,
}) {
  return tester.pumpWidget(
    PrismApp(
      locale: const Locale('zh'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Center(
        child: WebViewOpenInBrowserButton(
          currentUrl: currentUrl,
          readUrl: readUrl,
          launcher: launcher,
        ),
      ),
    ),
  );
}

void main() {
  testWidgets('用浏览器打开按钮跟随地址启用，点击时使用实时地址', (tester) async {
    final currentUrl = ValueNotifier<String?>('https://school.example.cn/home');
    addTearDown(currentUrl.dispose);
    final opened = <String>[];
    await _pumpButton(
      tester,
      currentUrl: currentUrl,
      readUrl: () async => 'https://school.example.cn/current?page=2',
      launcher: (url) async => opened.add(url),
    );

    expect(find.byTooltip(_l10n.webViewOpenInBrowser), findsOneWidget);
    final enabledButton = find.byKey(
      const ValueKey(('webViewOpenInBrowser', true)),
    );
    expect(tester.widget<IconButton>(enabledButton).onPressed, isNotNull);
    await tester.tap(enabledButton);
    await tester.pump();
    expect(opened, ['https://school.example.cn/current?page=2']);

    currentUrl.value = 'about:blank';
    await tester.pump();
    final disabledButton = find.byKey(
      const ValueKey(('webViewOpenInBrowser', false)),
    );
    expect(tester.widget<IconButton>(disabledButton).onPressed, isNull);

    currentUrl.value = 'http://school.example.cn/intranet';
    await tester.pump();
    expect(tester.widget<IconButton>(enabledButton).onPressed, isNotNull);
  });

  testWidgets('实时地址为空才回退跟踪地址，非 http 实时地址不打开', (tester) async {
    final currentUrl = ValueNotifier<String?>('https://school.example.cn/home');
    addTearDown(currentUrl.dispose);
    final opened = <String>[];
    String? liveUrl;
    await _pumpButton(
      tester,
      currentUrl: currentUrl,
      readUrl: () async => liveUrl,
      launcher: (url) async => opened.add(url),
    );

    final button = find.byTooltip(_l10n.webViewOpenInBrowser);
    await tester.tap(button);
    await tester.pump();
    expect(opened, ['https://school.example.cn/home']);

    liveUrl = 'about:blank';
    await tester.tap(button);
    await tester.pump();
    expect(opened, ['https://school.example.cn/home']);

    liveUrl = 'ftp://school.example.cn/file';
    await tester.tap(button);
    await tester.pump();
    expect(opened, ['https://school.example.cn/home']);
  });
}
