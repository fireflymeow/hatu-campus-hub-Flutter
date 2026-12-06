import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hatucampushub/app/ui_localizations.dart';
import 'package:hatucampushub/l10n/l10n.dart';
import 'package:hatucampushub/ui/icons/icons.dart';
import 'package:prism_ui/prism_ui.dart';

/// 系统「减少动画」下 prism_ui 共享组件的行为守卫：两种模式都跑一遍，正常模式的
/// 动效必须原样保留，减少动画时必须立即落到目标状态且不留 ticker 与重绘。

const _rootKey = ValueKey('prism-motion-root');
const _probeKey = ValueKey('prism-motion-probe');

Widget _app({required Widget home}) => RepaintBoundary(
  key: _rootKey,
  child: ViewScope(
    size: const Size(420, 900),
    isMobile: true,
    child: PrismApp(
      locale: const Locale('zh'),
      localizationsDelegates: const [
        ...AppLocalizations.localizationsDelegates,
        AppUiLocalizations.delegate,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      home: home,
    ),
  ),
);

Future<void> _pumpApp(
  WidgetTester tester,
  Widget home, {
  bool reducedMotion = false,
}) async {
  tester.view.physicalSize = const Size(420, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  tester.platformDispatcher.accessibilityFeaturesTestValue =
      FakeAccessibilityFeatures(disableAnimations: reducedMotion);
  addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
  await tester.pumpWidget(_app(home: home));
  await tester.pump();
}

RenderRepaintBoundary _boundary(WidgetTester tester, Key key) =>
    tester.renderObject<RenderRepaintBoundary>(find.byKey(key));

Future<Uint8List> _pixels(WidgetTester tester, [Key key = _rootKey]) async {
  final image = await tester.runAsync(() => _boundary(tester, key).toImage());
  final bytes = await tester.runAsync(() async {
    final data = (await image!.toByteData(format: ui.ImageByteFormat.rawRgba))!;
    return data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
  });
  image?.dispose();
  return bytes!;
}

bool _different(Uint8List first, Uint8List second) {
  if (first.length != second.length) {
    return true;
  }
  var changes = 0;
  for (var offset = 0; offset < first.length; offset++) {
    if ((first[offset] - second[offset]).abs() > 8 && ++changes > 24) {
      return true;
    }
  }
  return false;
}

/// 组件自己开的 ticker 数量；减少动画下一个都不该留下。
int _tickers(WidgetTester tester) => tester.binding.transientCallbackCount;

Widget _probe(Widget child) => RepaintBoundary(
  key: _probeKey,
  child: SizedBox.square(dimension: 96, child: Center(child: child)),
);

void main() {
  group('底栏与侧栏', () {
    testWidgets('减少动画：底栏选中立即到位且不留 ticker', (tester) async {
      await _pumpApp(tester, const _DockHost(), reducedMotion: true);
      final rest = await _pixels(tester);

      await tester.tap(find.text('成绩'));
      await tester.pump();

      expect(_tickers(tester), 0);
      final landed = await _pixels(tester);
      expect(_different(landed, rest), isTrue);
      await tester.pump(const Duration(milliseconds: 700));
      expect(_different(await _pixels(tester), landed), isFalse);
      expect(_tickers(tester), 0);
    });

    testWidgets('正常模式：底栏选中仍在弹簧上移动', (tester) async {
      await _pumpApp(tester, const _DockHost());
      final rest = await _pixels(tester);

      await tester.tap(find.text('成绩'));
      await tester.pump();

      expect(_tickers(tester), greaterThan(0));
      await tester.pump(const Duration(milliseconds: 120));
      final moving = await _pixels(tester);
      expect(_different(moving, rest), isTrue);
      await tester.pumpAndSettle();
      expect(_different(await _pixels(tester), moving), isTrue);
      expect(_tickers(tester), 0);
    });

    testWidgets('减少动画：侧栏选中与展开立即到位', (tester) async {
      await _pumpApp(tester, const _SidebarHost(), reducedMotion: true);
      final collapsed = await _pixels(tester);

      await tester.tap(find.text('展开'));
      await tester.pump();
      expect(_tickers(tester), 0);
      final expanded = await _pixels(tester);
      expect(_different(expanded, collapsed), isTrue);
      await tester.pump(const Duration(milliseconds: 400));
      expect(_different(await _pixels(tester), expanded), isFalse);

      await tester.tap(find.text('成绩'));
      await tester.pump();
      expect(_tickers(tester), 0);
      final selected = await _pixels(tester);
      await tester.pump(const Duration(milliseconds: 400));
      expect(_different(await _pixels(tester), selected), isFalse);
    });

    testWidgets('正常模式：侧栏展开仍有过渡', (tester) async {
      await _pumpApp(tester, const _SidebarHost());
      final collapsed = await _pixels(tester);

      await tester.tap(find.text('展开'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      final moving = await _pixels(tester);
      expect(_different(moving, collapsed), isTrue);
      await tester.pumpAndSettle();
      expect(_different(await _pixels(tester), moving), isTrue);
    });
  });

  group('导航显隐与图标', () {
    testWidgets('减少动画：显隐立即落位', (tester) async {
      await _pumpApp(tester, const _VisibilityHost(), reducedMotion: true);
      final host = find.byType(AnimatedVisibility);
      expect(tester.getSize(host).height, 60);

      await tester.tap(find.text('切换'));
      await tester.pump();
      expect(tester.getSize(host).height, 0);
      expect(_tickers(tester), 0);

      await tester.tap(find.text('切换'));
      await tester.pump();
      expect(tester.getSize(host).height, 60);
      expect(_tickers(tester), 0);
    });

    testWidgets('正常模式：显隐仍有过渡', (tester) async {
      await _pumpApp(tester, const _VisibilityHost());
      final host = find.byType(AnimatedVisibility);

      await tester.tap(find.text('切换'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 120));
      final height = tester.getSize(host).height;
      expect(height, greaterThan(0));
      expect(height, lessThan(60));
      expect(_tickers(tester), greaterThan(0));
      await tester.pumpAndSettle();
      expect(tester.getSize(host).height, 0);
    });

    testWidgets('减少动画：选中图标立即实心', (tester) async {
      await _pumpApp(tester, const _GlyphHost(), reducedMotion: true);
      final outline = await _pixels(tester, _probeKey);

      await tester.tap(find.text('切换'));
      await tester.pump();
      expect(_tickers(tester), 0);
      final filled = await _pixels(tester, _probeKey);
      expect(_different(filled, outline), isTrue);
      await tester.pump(const Duration(milliseconds: 500));
      expect(_different(await _pixels(tester, _probeKey), filled), isFalse);
    });

    testWidgets('正常模式：选中图标仍淡入实心', (tester) async {
      await _pumpApp(tester, const _GlyphHost());
      final outline = await _pixels(tester, _probeKey);

      await tester.tap(find.text('切换'));
      await tester.pump();
      expect(_tickers(tester), greaterThan(0));
      await tester.pump(const Duration(milliseconds: 120));
      final moving = await _pixels(tester, _probeKey);
      expect(_different(moving, outline), isTrue);
      await tester.pumpAndSettle();
      expect(_different(await _pixels(tester, _probeKey), moving), isTrue);
    });
  });

  group('加载动效', () {
    testWidgets('减少动画：指示器静止且不再重绘', (tester) async {
      await _pumpApp(
        tester,
        _probe(const ActivityIndicator(size: 28)),
        reducedMotion: true,
      );
      await tester.pump();
      final first = await _pixels(tester, _probeKey);
      expect(_tickers(tester), 0);
      await tester.pump(const Duration(milliseconds: 700));
      expect(_different(await _pixels(tester, _probeKey), first), isFalse);
      expect(_tickers(tester), 0);
    });

    testWidgets('正常模式：指示器一直在转', (tester) async {
      await _pumpApp(tester, _probe(const ActivityIndicator(size: 28)));
      await tester.pump();
      final first = await _pixels(tester, _probeKey);
      expect(_tickers(tester), greaterThan(0));
      await tester.pump(const Duration(milliseconds: 260));
      expect(_different(await _pixels(tester, _probeKey), first), isTrue);
    });

    testWidgets('减少动画：加载条静止且显隐即时', (tester) async {
      await _pumpApp(tester, const _LoadingBarHost(), reducedMotion: true);
      await tester.pump();
      final shown = await _pixels(tester, _probeKey);
      expect(_tickers(tester), 0);
      await tester.pump(const Duration(milliseconds: 600));
      expect(_different(await _pixels(tester, _probeKey), shown), isFalse);

      await tester.tap(find.text('停止'));
      await tester.pump();
      expect(_tickers(tester), 0);
      expect(find.byType(LoadingBar), findsOneWidget);
      expect(_different(await _pixels(tester, _probeKey), shown), isTrue);
    });

    testWidgets('正常模式：加载条一直在走', (tester) async {
      await _pumpApp(tester, const _LoadingBarHost());
      await tester.pump();
      final first = await _pixels(tester, _probeKey);
      expect(_tickers(tester), greaterThan(0));
      await tester.pump(const Duration(milliseconds: 300));
      expect(_different(await _pixels(tester, _probeKey), first), isTrue);
    });
  });

  group('路由、弹层与提示', () {
    testWidgets('减少动画：页面压栈与返回立即到位', (tester) async {
      await _pumpApp(tester, const _RouteHost(), reducedMotion: true);

      await tester.tap(find.text('打开'));
      await tester.pump();
      expect(find.text('第二页'), findsOneWidget);
      expect(_tickers(tester), 0);
      final landed = await _pixels(tester);
      await tester.pump(const Duration(milliseconds: 400));
      expect(_different(await _pixels(tester), landed), isFalse);

      await tester.binding.handlePopRoute();
      await tester.pump();
      expect(find.text('第二页'), findsNothing);
      expect(_tickers(tester), 0);
    });

    testWidgets('正常模式：页面压栈仍有过渡', (tester) async {
      await _pumpApp(tester, const _RouteHost());

      await tester.tap(find.text('打开'));
      await tester.pump();
      expect(_tickers(tester), greaterThan(0));
      final first = await _pixels(tester);
      await tester.pump(const Duration(milliseconds: 120));
      expect(_different(await _pixels(tester), first), isTrue);
      await tester.pumpAndSettle();
    });

    testWidgets('减少动画：对话框立即立起并可即时关闭', (tester) async {
      await _pumpApp(tester, const _DialogHost(), reducedMotion: true);

      await tester.tap(find.text('打开对话框'));
      await tester.pump();
      expect(find.byType(AlertDialog), findsOneWidget);
      expect(_tickers(tester), 0);
      final landed = await _pixels(tester);
      await tester.pump(const Duration(milliseconds: 600));
      expect(_different(await _pixels(tester), landed), isFalse);

      await tester.binding.handlePopRoute();
      await tester.pump();
      expect(find.byType(AlertDialog), findsNothing);
    });

    testWidgets('减少动画：对话框打开当帧关闭不留残影', (tester) async {
      await _pumpApp(tester, const _DialogHost(), reducedMotion: true);
      final context = tester.element(find.text('打开对话框'));

      unawaited(
        showFloatingDialog<void>(
          context: context,
          child: const AlertDialog(title: '确认标题'),
        ),
      );
      Navigator.of(context).pop();
      await tester.pump();

      expect(find.byType(AlertDialog), findsNothing);
      expect(tester.takeException(), isNull);
      expect(_tickers(tester), 0);
    });

    testWidgets('正常模式：对话框仍有弹入', (tester) async {
      await _pumpApp(tester, const _DialogHost());

      await tester.tap(find.text('打开对话框'));
      await tester.pump();
      expect(_tickers(tester), greaterThan(0));
      final first = await _pixels(tester);
      await tester.pump(const Duration(milliseconds: 120));
      expect(_different(await _pixels(tester), first), isTrue);
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsOneWidget);
    });

    testWidgets('减少动画：底部 Sheet 立即打开与关闭', (tester) async {
      await _pumpApp(tester, const _SheetHost(), reducedMotion: true);

      await tester.tap(find.text('打开面板'));
      await tester.pump();
      await tester.pump();
      expect(find.text('面板内容'), findsOneWidget);
      expect(_tickers(tester), 0);
      final opened = await _pixels(tester);
      await tester.pump(const Duration(milliseconds: 600));
      expect(_different(await _pixels(tester), opened), isFalse);

      await tester.binding.handlePopRoute();
      await tester.pump();
      await tester.pump();
      expect(find.text('面板内容'), findsNothing);
    });

    testWidgets('正常模式：底部 Sheet 仍从下方升起', (tester) async {
      await _pumpApp(tester, const _SheetHost());

      await tester.tap(find.text('打开面板'));
      await tester.pump();
      expect(_tickers(tester), greaterThan(0));
      final first = await _pixels(tester);
      await tester.pump(const Duration(milliseconds: 120));
      expect(_different(await _pixels(tester), first), isTrue);
      await tester.pumpAndSettle();
      expect(find.text('面板内容'), findsOneWidget);
    });

    testWidgets('减少动画：锚定菜单立即展开与收回', (tester) async {
      await _pumpApp(tester, const _PopupHost(), reducedMotion: true);

      await tester.tap(find.text('菜单'));
      await tester.pump();
      expect(find.byType(PopupMenu), findsOneWidget);
      expect(_tickers(tester), 0);
      final opened = await _pixels(tester);
      await tester.pump(const Duration(milliseconds: 600));
      expect(_different(await _pixels(tester), opened), isFalse);

      await tester.tapAt(const Offset(6, 6));
      await tester.pump();
      expect(find.byType(PopupMenu), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('减少动画：嵌套弹层逐层即时关闭', (tester) async {
      await _pumpApp(tester, const _NestedHost(), reducedMotion: true);

      await tester.tap(find.text('打开面板'));
      await tester.pump();
      await tester.pump();
      expect(find.text('面板里的按钮'), findsOneWidget);

      await tester.tap(find.text('面板里的按钮'));
      await tester.pump();
      expect(find.byType(AlertDialog), findsOneWidget);
      expect(_tickers(tester), 0);

      await tester.binding.handlePopRoute();
      await tester.pump();
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.text('面板里的按钮'), findsOneWidget);

      await tester.binding.handlePopRoute();
      await tester.pump();
      await tester.pump();
      expect(find.text('面板里的按钮'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('减少动画：带值的弹出文本即时换值', (tester) async {
      await _pumpApp(tester, const _PopupValueHost(), reducedMotion: true);
      expect(find.text('甲'), findsOneWidget);

      await tester.tap(find.text('换值'));
      await tester.pump();
      // 测试字体里字形等宽，只能断言文本已换（而非像素差）且动画已结束。
      expect(find.text('乙'), findsOneWidget);
      expect(find.text('甲'), findsNothing);
      expect(_tickers(tester), 0);
      final swapped = await _pixels(tester, _probeKey);
      await tester.pump(const Duration(milliseconds: 400));
      expect(_different(await _pixels(tester, _probeKey), swapped), isFalse);
      expect(tester.takeException(), isNull);
    });

    testWidgets('减少动画：横幅立即落下，驻留时间不变', (tester) async {
      await _pumpApp(tester, const _BannerTestHost(), reducedMotion: true);

      await tester.tap(find.text('提示'));
      await tester.pump();
      expect(find.text('已保存'), findsOneWidget);
      expect(_tickers(tester), 0);
      final landed = await _pixels(tester);
      await tester.pump(const Duration(milliseconds: 600));
      expect(_different(await _pixels(tester), landed), isFalse);

      // 驻留时间照旧：直接取 BannerLevel 的默认驻留，减少动画不改这段计时。
      await tester.pump(
        BannerLevel.info.duration - const Duration(milliseconds: 900),
      );
      expect(find.text('已保存'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump();
      await tester.pump();
      expect(find.text('已保存'), findsNothing);
      expect(_tickers(tester), 0);
    });

    testWidgets('正常模式：横幅仍从屏幕外落下', (tester) async {
      await _pumpApp(tester, const _BannerTestHost());

      await tester.tap(find.text('提示'));
      await tester.pump();
      expect(_tickers(tester), greaterThan(0));
      final first = await _pixels(tester);
      await tester.pump(const Duration(milliseconds: 100));
      expect(_different(await _pixels(tester), first), isTrue);
      await tester.pumpAndSettle();
      expect(find.text('已保存'), findsOneWidget);
    });
  });
}

class _DockHost extends StatefulWidget {
  const _DockHost();

  @override
  State<_DockHost> createState() => _DockHostState();
}

class _DockHostState extends State<_DockHost> {
  static const _destinations = [
    NavigationDockDestination(glyph: Glyphs.caretDown, label: '课表'),
    NavigationDockDestination(glyph: Glyphs.picker, label: '成绩'),
    NavigationDockDestination(glyph: Glyphs.close, label: '我的'),
  ];

  var _index = 0;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.bottomCenter,
      child: NavigationDock(
        destinations: _destinations,
        selectedIndex: _index,
        onSelected: (index) => setState(() => _index = index),
      ),
    );
  }
}

class _SidebarHost extends StatefulWidget {
  const _SidebarHost();

  @override
  State<_SidebarHost> createState() => _SidebarHostState();
}

class _SidebarHostState extends State<_SidebarHost> {
  static const _destinations = [
    SidebarDestination(glyph: Glyphs.caretDown, label: '课表'),
    SidebarDestination(glyph: Glyphs.picker, label: '成绩'),
    SidebarDestination(glyph: Glyphs.close, label: '我的'),
  ];

  var _index = 0;
  var _expanded = false;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        NavigationSidebar(
          destinations: _destinations,
          selectedIndex: _index,
          expanded: _expanded,
          onSelected: (index) => setState(() => _index = index),
          onToggle: () => setState(() => _expanded = !_expanded),
        ),
        Expanded(
          child: Center(
            child: TonalButton(
              label: '展开',
              onPressed: () => setState(() => _expanded = !_expanded),
            ),
          ),
        ),
      ],
    );
  }
}

class _VisibilityHost extends StatefulWidget {
  const _VisibilityHost();

  @override
  State<_VisibilityHost> createState() => _VisibilityHostState();
}

class _VisibilityHostState extends State<_VisibilityHost> {
  var _visible = true;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AnimatedVisibility.bottomNavigation(
            visible: _visible,
            child: const SizedBox(width: 200, height: 60),
          ),
          TonalButton(
            label: '切换',
            onPressed: () => setState(() => _visible = !_visible),
          ),
        ],
      ),
    );
  }
}

class _GlyphHost extends StatefulWidget {
  const _GlyphHost();

  @override
  State<_GlyphHost> createState() => _GlyphHostState();
}

class _GlyphHostState extends State<_GlyphHost> {
  var _filled = false;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _probe(AnimatedGlyph(glyph: Glyphs.caretDown, filled: _filled)),
          TonalButton(
            label: '切换',
            onPressed: () => setState(() => _filled = !_filled),
          ),
        ],
      ),
    );
  }
}

class _LoadingBarHost extends StatefulWidget {
  const _LoadingBarHost();

  @override
  State<_LoadingBarHost> createState() => _LoadingBarHostState();
}

class _LoadingBarHostState extends State<_LoadingBarHost> {
  var _active = true;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          RepaintBoundary(
            key: _probeKey,
            child: SizedBox(
              width: 240,
              height: 3,
              child: LoadingBar(active: _active),
            ),
          ),
          TonalButton(
            label: '停止',
            onPressed: () => setState(() => _active = false),
          ),
        ],
      ),
    );
  }
}

class _RouteHost extends StatelessWidget {
  const _RouteHost();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: TonalButton(
        label: '打开',
        onPressed: () =>
            BaseNavigator.push(context, const Center(child: Text('第二页'))),
      ),
    );
  }
}

class _DialogHost extends StatelessWidget {
  const _DialogHost();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: TonalButton(
        label: '打开对话框',
        onPressed: () => showFloatingDialog<void>(
          context: context,
          child: const AlertDialog(title: '确认标题', child: Text('内容')),
        ),
      ),
    );
  }
}

class _SheetHost extends StatelessWidget {
  const _SheetHost();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: TonalButton(
        label: '打开面板',
        onPressed: () => showSnapSheet<void>(
          context,
          builder: (context, controller) =>
              const SizedBox(height: 240, child: Center(child: Text('面板内容'))),
        ),
      ),
    );
  }
}

class _PopupHost extends StatelessWidget {
  const _PopupHost();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: PopupAnchor(
        targetBuilder: (open) => TonalButton(label: '菜单', onPressed: open),
        popupBuilder: (context) => const PopupMenu(
          items: [
            PopupMenuItem(label: '甲'),
            PopupMenuItem(label: '乙'),
          ],
        ),
      ),
    );
  }
}

class _NestedHost extends StatelessWidget {
  const _NestedHost();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: TonalButton(
        label: '打开面板',
        onPressed: () => showSnapSheet<void>(
          context,
          builder: (sheetContext, controller) => Center(
            child: TonalButton(
              label: '面板里的按钮',
              onPressed: () => showFloatingDialog<void>(
                context: sheetContext,
                child: const AlertDialog(title: '确认标题'),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PopupValueHost extends StatefulWidget {
  const _PopupValueHost();

  @override
  State<_PopupValueHost> createState() => _PopupValueHostState();
}

class _PopupValueHostState extends State<_PopupValueHost> {
  var _value = '甲';

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          RepaintBoundary(
            key: _probeKey,
            child: SizedBox(
              width: 120,
              height: 40,
              child: Center(
                child: PopupValueText(_value, alignment: Alignment.center),
              ),
            ),
          ),
          TonalButton(
            label: '换值',
            onPressed: () => setState(() => _value = _value == '甲' ? '乙' : '甲'),
          ),
        ],
      ),
    );
  }
}

class _BannerTestHost extends StatelessWidget {
  const _BannerTestHost();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: TonalButton(
        label: '提示',
        onPressed: () =>
            BannerHost.maybeOf(context)?.show('已保存', level: BannerLevel.info),
      ),
    );
  }
}
