import 'package:flutter/widgets.dart';
import 'package:flutter_math_fork/flutter_math.dart' as math;
import 'package:flutter_test/flutter_test.dart';
import 'package:hatucampushub/app/ui_localizations.dart';
import 'package:hatucampushub/l10n/l10n.dart';
import 'package:hatucampushub/ui/page/page_scaffold.dart';
import 'package:hatucampushub/views/ai/ai_markdown_view.dart';
import 'package:hatucampushub/views/ai/ai_mermaid_view.dart';
import 'package:prism_ui/prism_ui.dart';

void main() {
  testWidgets('流式正文按节奏显示，结束后快速追平', (tester) async {
    Widget view(
      String text, {
      bool streaming = true,
      bool reduceMotion = false,
    }) => PrismApp(
      locale: const Locale('zh'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: MediaQuery(
        data: MediaQueryData(disableAnimations: reduceMotion),
        child: AiMarkdownView(text: text, streaming: streaming),
      ),
    );

    await tester.pumpWidget(view('今天'));
    expect(find.byKey(const ValueKey('ai_stream_cursor')), findsOneWidget);
    expect(find.text('今天'), findsNothing);
    await tester.pump(const Duration(milliseconds: 72));
    await tester.pump(const Duration(milliseconds: 120));
    expect(find.text('今天'), findsOneWidget);

    const full = '今天有作业，也要记得看一下明天早上的课表。';
    await tester.pumpWidget(view(full));
    await tester.pump(const Duration(milliseconds: 36));
    expect(find.text(full), findsNothing);
    final animated = find.byType(TweenAnimationBuilder<double>);
    final paragraph = tester.widget<Text>(
      find.descendant(of: animated, matching: find.byType(Text)),
    );
    final spans = (paragraph.textSpan as TextSpan).children!.cast<TextSpan>();
    expect(spans.first.text, '今天');
    expect(spans.last.style?.color?.a, lessThan(1.0));

    await tester.pumpWidget(view(full, streaming: false));
    await tester.pump(const Duration(milliseconds: 150));
    expect(find.text(full), findsOneWidget);
    expect(find.byKey(const ValueKey('ai_stream_cursor')), findsNothing);
    await tester.pumpWidget(view('完整内容', reduceMotion: true));
    expect(animated, findsNothing);
    expect(find.text('完整内容'), findsOneWidget);
  });

  testWidgets('解析公式、引用链接和 Mermaid 图示入口', (tester) async {
    await tester.pumpWidget(
      const PrismApp(
        locale: Locale('zh'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: ViewScope(
          size: Size(400, 800),
          isMobile: true,
          child: SingleChildScrollView(
            child: SizedBox(
              width: 360,
              child: AiMarkdownView(
                text: r'''
[source][ref] · [archive](ftp://example.org) · $x^2$

[ref]: https://example.org

$$
\frac{1}{2}
$$

```mermaid
mindmap
  root
    branch
```

```mermaid
classDiagram
  class Student
```

```mermaid
gantt
  section Study
  Revision : 2026-12-01, 1d
```

```mermaid
sequenceDiagram
  Student->>App: Check schedule
```
''',
              ),
            ),
          ),
        ),
      ),
    );
    expect(find.textContaining('source'), findsOneWidget);
    expect(find.byType(SelectableRegion), findsOneWidget);
    final paragraph = tester.widget<Text>(find.textContaining('source'));
    final links = <String?>[];
    paragraph.textSpan!.visitChildren((span) {
      if (span is TextSpan && span.recognizer != null) links.add(span.text);
      return true;
    });
    expect(links, ['source']);
    expect(find.byType(math.Math), findsNWidgets(2));
    expect(find.byType(AiMermaidView), findsNWidgets(4));
    final canvases = tester.widgetList<PageScaffold>(
      find.descendant(
        of: find.byType(AiMermaidView),
        matching: find.byType(PageScaffold),
      ),
    );
    expect(canvases, hasLength(4));
    expect(
      canvases.every((canvas) => !canvas.showBar && !canvas.floatingBar),
      isTrue,
    );
    expect(find.text('图示'), findsNothing);
    expect(find.text('查看图示'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('内联图示能打开全屏页并从全屏返回', (tester) async {
    // 路由测试使用超限图示，避免创建 Android 平台视图。
    final diagram = 'mindmap\n  root\n    branch' * 6000;
    await tester.pumpWidget(
      PrismApp(
        locale: const Locale('zh'),
        localizationsDelegates: const [
          ...AppLocalizations.localizationsDelegates,
          AppUiLocalizations.delegate,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, child) => ViewScope(
          size: const Size(400, 800),
          isMobile: true,
          child: child!,
        ),
        home: Center(child: AiMermaidView(source: diagram)),
      ),
    );

    await tester.tap(
      find.byWidgetPredicate(
        (widget) => widget is IconButton && widget.tooltip == '全屏查看图示',
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    final fullScreen = find.byWidgetPredicate(
      (widget) => widget is AiMermaidView && widget.fullScreen,
    );
    expect(fullScreen, findsOneWidget);
    expect(tester.widget<AiMermaidView>(fullScreen).source, diagram);
    final page = tester.widget<PageScaffold>(
      find.descendant(of: fullScreen, matching: find.byType(PageScaffold)),
    );
    expect(page.iconActions.map((action) => action.tooltip), [
      '保存 PNG',
      '分享图片',
    ]);

    Navigator.of(tester.element(fullScreen)).pop();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(fullScreen, findsNothing);
    expect(find.byType(AiMermaidView), findsOneWidget);
  });

  testWidgets('窄屏原生渲染表格、任务列表和流式未闭合代码块', (tester) async {
    await tester.pumpWidget(
      const PrismApp(
        locale: Locale('zh'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Center(
          child: SizedBox(
            width: 300,
            child: AiMarkdownView(
              text:
                  '## Review\n\n'
                  '| Task | Status | Time |\n'
                  '| --- | :---: | ---: |\n'
                  '| Finish documentation | Pending | 20:00 |\n\n'
                  '- [x] Draft\n'
                  '- [ ] ~~Old plan~~ Update\n\n'
                  '```dart\nfinal value = 1;',
              compact: true,
            ),
          ),
        ),
      ),
    );
    expect(find.byType(Table), findsOneWidget);
    expect(find.text('Finish documentation'), findsOneWidget);
    expect(find.text('☑'), findsOneWidget);
    expect(find.text('☐'), findsOneWidget);
    expect(find.text('final value = 1;'), findsOneWidget);
    expect(
      tester
          .widgetList<SingleChildScrollView>(find.byType(SingleChildScrollView))
          .where((scroll) => scroll.scrollDirection == Axis.horizontal),
      hasLength(2),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('流式更新回报渲染耗时，非流式不回报', (tester) async {
    final reports = <Duration>[];
    Widget view(String text, {bool streaming = true}) => PrismApp(
      locale: const Locale('zh'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: AiMarkdownView(
        text: text,
        streaming: streaming,
        onRendered: streaming ? reports.add : null,
      ),
    );
    await tester.pumpWidget(view('| 课程 | 学分 |\n| --- | --- |'));
    expect(reports, isEmpty);
    await tester.pumpWidget(
      view('| 课程 | 学分 |\n| --- | --- |\n| 高数 | \$x^2\$ |'),
    );
    await tester.pump(const Duration(milliseconds: 72));
    expect(reports, isNotEmpty);
    final count = reports.length;
    await tester.pumpWidget(view('完成', streaming: false));
    await tester.pump(const Duration(milliseconds: 150));
    expect(reports, hasLength(count));
  });

  test('代码块按注释、字符串、数字和关键字着色', () {
    final colors = seededColorScheme(
      seedColor: const Color(0xFF3366FF),
      brightness: Brightness.light,
    );
    const code = 'final n = 42; // 注释\nprint("hi");';
    final span = highlightCode(code, 'dart', const TextStyle(), colors);
    final parts = {
      for (final child in span.children!.cast<TextSpan>())
        child.text!: child.style?.color,
    };
    expect(parts['final'], colors.primary);
    expect(parts['42'], colors.secondary);
    expect(parts['// 注释'], colors.onSurfaceVariant);
    expect(parts['"hi"'], colors.tertiary);
    expect(span.toPlainText(), code);
  });
}
