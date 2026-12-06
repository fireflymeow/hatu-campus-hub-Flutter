import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hatucampushub/app/ui_localizations.dart';
import 'package:hatucampushub/data/app/app_providers.dart';
import 'package:hatucampushub/data/app/app_state.dart';
import 'package:hatucampushub/data/core/feature_cache.dart';
import 'package:hatucampushub/data/app/feature_reader.dart';
import 'package:hatucampushub/data/core/feature_response.dart';
import 'package:hatucampushub/data/core/response_meta.dart';
import 'package:hatucampushub/data/notice/notice_controller.dart';
import 'package:hatucampushub/data/notice/notice_provider.dart';
import 'package:hatucampushub/data/notice/notices.dart';
import 'package:hatucampushub/data/schedule/schedule_models.dart';
import 'package:hatucampushub/data/timetable/timetable_week.dart';
import 'package:hatucampushub/l10n/l10n.dart';
import 'package:hatucampushub/ui/feedback/app_message.dart';
import 'package:hatucampushub/ui/motion/reducible_animated_size.dart';
import 'package:hatucampushub/views/features/notice_view.dart';
import 'package:hatucampushub/views/library/library_image_viewer.dart';
import 'package:hatucampushub/views/library/library_seat_view.dart';
import 'package:hatucampushub/views/schedule/schedule_calendar_view.dart';
import 'package:hatucampushub/views/settings/color_palette.dart';
import 'package:prism_ui/prism_ui.dart';

final _l10n = lookupAppLocalizations(const Locale('zh'));

const _toastText = '已保存';

const _noticeTitle = '探针通知';
const _noticeBody = '探针通知正文';

final _sampleImage = MemoryImage(
  Uint8List.fromList(
    base64Decode(
      'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8'
      'z8DwHwAFAAH/q842iQAAAABJRU5ErkJggg==',
    ),
  ),
);

Widget _host(Widget home) => ViewScope(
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
        BannerHost(stacked: false, topInset: 0, child: child!),
    home: home,
  ),
);

void _setReduceMotion(WidgetTester tester, bool reduced) {
  tester.binding.platformDispatcher.accessibilityFeaturesTestValue =
      FakeAccessibilityFeatures(disableAnimations: reduced);
  addTearDown(
    tester.binding.platformDispatcher.clearAccessibilityFeaturesTestValue,
  );
}

/// 淡入淡出的当前值，用于区分「立即呈现终态」与「正在过渡」。
double _opacityOf(WidgetTester tester, Finder content) => tester
    .widget<FadeTransition>(
      find.ancestor(of: content, matching: find.byType(FadeTransition)).first,
    )
    .opacity
    .value;

Widget _toastHost() => _host(
  Builder(
    builder: (context) => GestureDetector(
      key: const ValueKey('toast-trigger'),
      behavior: HitTestBehavior.opaque,
      onTap: () => showAppToast(context, _toastText),
      child: const SizedBox(width: 200, height: 200),
    ),
  ),
);

Widget _viewerHost() => _host(
  Builder(
    builder: (context) => GestureDetector(
      key: const ValueKey('viewer-trigger'),
      behavior: HitTestBehavior.opaque,
      onTap: () =>
          openLibraryImageViewer(context, title: '示例图片', image: _sampleImage),
      child: const SizedBox(width: 200, height: 200),
    ),
  ),
);

Finder get _calendarGrid => find.ancestor(
  of: find.byWidgetPredicate(
    (widget) =>
        widget is Column &&
        widget.key is ValueKey<String> &&
        (widget.key! as ValueKey<String>).value.startsWith('cal-grid:'),
  ),
  matching: find.byType(ReducibleAnimatedSize),
);

Widget _calendarHost(ValueNotifier<ScheduleCalendarMode> mode) => _host(
  ValueListenableBuilder<ScheduleCalendarMode>(
    valueListenable: mode,
    builder: (context, value, _) => SizedBox(
      height: 800,
      child: ScheduleCalendarView(
        data: ScheduleData(),
        today: DateTime(2024, 3, 6),
        mode: value,
        anchor: DateTime(2024, 3, 6),
        selectedDay: DateTime(2024, 3, 6),
        onModeChanged: (next) => mode.value = next,
        onSelectedDayChanged: (_) {},
        onJumpToday: () {},
        onToggleDone: (_, _) {},
        onEditTask: (_) {},
        onDeleteTask: (_) {},
      ),
    ),
  ),
);

Widget _paletteHost(ValueNotifier<Color> color) => _host(
  SingleChildScrollView(
    child: SizedBox(width: 360, child: ColorPalette(controller: color)),
  ),
);

Widget _swatchesHost(ValueNotifier<int?> selected) => _host(
  ValueListenableBuilder<int?>(
    valueListenable: selected,
    builder: (context, value, _) => ThemeColorSwatches(
      colors: const [null, 0xFF007AFF, 0xFF34C759],
      selected: value,
      defaultColor: const Color(0xFF007AFF),
      onSelect: (next) => selected.value = next,
      onEdit: (_) {},
      onDelete: (_) {},
      onAdd: () {},
    ),
  ),
);

Finder _scaleOf(WidgetTester tester, int index) => find.descendant(
  of: find.byType(AnimatedScale).at(index),
  matching: find.byType(ScaleTransition),
);

/// 只看 [ReducibleAnimatedSize] 自身在两种模式下的分支结果。
Finder get _animatedSizeUnderReducible => find.descendant(
  of: find.byType(ReducibleAnimatedSize),
  matching: find.byType(AnimatedSize),
);

class _SingleNoticeReader implements FeatureReader {
  @override
  int get featureGeneration => 1;

  @override
  Future<FeatureResponse?> cachedFeature(
    String path,
    Map<String, String> params, {
    required ValidateFeature validate,
  }) async => null;

  @override
  Future<FeatureResponse> requestFeature(
    String path,
    Map<String, String> params, {
    required ValidateFeature validate,
    bool allowFallback = true,
    CancelToken? cancelToken,
  }) async {
    final response = FeatureResponse({
      'code': '1',
      'data': [
        {
          'msgId': 'probe-1',
          'msgTitle': _noticeTitle,
          'msgDes': '<p>$_noticeBody</p>',
          'msgTime': '2026-10-14 09:00',
        },
      ],
    }, meta: const ResponseMeta(cachedAt: 1700000000000));
    validate(response.body);
    return response;
  }
}

Widget _seatGuideHost() => ProviderScope(child: _host(const LibrarySeatView()));

/// 单条通知放在「已读」分段，避开未读角标的写盘副作用。
Widget _noticeHost() => ProviderScope(
  overrides: [
    appStateProvider.overrideWith(
      (ref) =>
          Stream.value(const AppState(restoring: false, authenticated: true)),
    ),
    timetableWeekProvider.overrideWithValue(null),
    noticeControllerProvider.overrideWith((ref) async {
      final controller = NoticeController(
        _SingleNoticeReader(),
        initialQuery: NoticeCategory.read,
      );
      ref.onDispose(controller.dispose);
      return controller;
    }),
  ],
  child: _host(const NoticeView()),
);

void _setTallSurface(WidgetTester tester) {
  tester.view.physicalSize = const Size(400, 1200);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

void main() {
  testWidgets('减少动画时 Toast 立即呈现终态且自动驻留时长不变', (tester) async {
    _setReduceMotion(tester, true);
    await tester.pumpWidget(_toastHost());

    await tester.tap(find.byKey(const ValueKey('toast-trigger')));
    await tester.pump();

    expect(find.text(_toastText), findsOneWidget);
    expect(_opacityOf(tester, find.text(_toastText)), 1);

    // 驻留时长不因减少动画而清零：默认 info 级别 2200ms。
    await tester.pump(const Duration(milliseconds: 2100));
    expect(find.text(_toastText), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump();
    expect(find.text(_toastText), findsNothing);
  });

  testWidgets('正常动画下 Toast 仍然淡入淡出并按时驻留', (tester) async {
    _setReduceMotion(tester, false);
    await tester.pumpWidget(_toastHost());

    await tester.tap(find.byKey(const ValueKey('toast-trigger')));
    await tester.pump();

    expect(find.text(_toastText), findsOneWidget);
    expect(_opacityOf(tester, find.text(_toastText)), lessThan(1));

    await tester.pump(const Duration(milliseconds: 200));
    expect(_opacityOf(tester, find.text(_toastText)), 1);

    await tester.pump(const Duration(milliseconds: 1900));
    expect(find.text(_toastText), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pump();
    expect(find.text(_toastText), findsNothing);
  });

  testWidgets('减少动画时图片查看器直接呈现终态', (tester) async {
    _setReduceMotion(tester, true);
    await tester.pumpWidget(_viewerHost());

    await tester.tap(find.byKey(const ValueKey('viewer-trigger')));
    await tester.pump();

    expect(find.byType(LibraryImageViewer), findsOneWidget);
    expect(_opacityOf(tester, find.byType(LibraryImageViewer)), 1);
  });

  testWidgets('正常动画下图片查看器保留 200ms 淡入过渡', (tester) async {
    _setReduceMotion(tester, false);
    await tester.pumpWidget(_viewerHost());

    await tester.tap(find.byKey(const ValueKey('viewer-trigger')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1));

    expect(find.byType(LibraryImageViewer), findsOneWidget);
    expect(_opacityOf(tester, find.byType(LibraryImageViewer)), lessThan(1));

    await tester.pump(const Duration(milliseconds: 100));
    expect(
      _opacityOf(tester, find.byType(LibraryImageViewer)),
      inExclusiveRange(0, 1),
    );

    await tester.pump(const Duration(milliseconds: 150));
    expect(_opacityOf(tester, find.byType(LibraryImageViewer)), 1);
  });

  for (final reduced in [false, true]) {
    testWidgets('周历展开月历的网格尺寸过渡（减少动画 $reduced）', (tester) async {
      _setReduceMotion(tester, reduced);
      final mode = ValueNotifier(ScheduleCalendarMode.week);
      addTearDown(mode.dispose);
      await tester.pumpWidget(_calendarHost(mode));
      await tester.pump();

      final weekHeight = tester.getSize(_calendarGrid).height;

      mode.value = ScheduleCalendarMode.month;
      await tester.pump();
      final immediateHeight = tester.getSize(_calendarGrid).height;
      await tester.pump(const Duration(milliseconds: 400));
      final settledHeight = tester.getSize(_calendarGrid).height;

      expect(settledHeight, greaterThan(weekHeight));
      // 展开折叠统一走 midDuration 200ms + easeOutCubic；减少动画时不经过
      // AnimatedSize，同帧呈现目标尺寸。
      for (final reducible in tester.widgetList<ReducibleAnimatedSize>(
        find.byType(ReducibleAnimatedSize),
      )) {
        expect(reducible.duration, midDuration);
        expect(reducible.curve, Curves.easeOutCubic);
      }
      if (reduced) {
        expect(_animatedSizeUnderReducible, findsNothing);
        expect(immediateHeight, settledHeight);
      } else {
        expect(_animatedSizeUnderReducible, findsWidgets);
        expect(immediateHeight, lessThan(settledHeight));
      }
      expect(tester.takeException(), isNull);
    });
  }

  for (final reduced in [false, true]) {
    testWidgets('主色调色盘切换版式（减少动画 $reduced）', (tester) async {
      _setReduceMotion(tester, reduced);
      final color = ValueNotifier(const Color(0xFF007AFF));
      addTearDown(color.dispose);
      await tester.pumpWidget(_paletteHost(color));
      await tester.pump();

      final reducible = tester.widget<ReducibleAnimatedSize>(
        find.byType(ReducibleAnimatedSize),
      );
      expect(reducible.duration, midDuration);
      expect(reducible.curve, Curves.easeOutCubic);
      expect(
        find.byType(AnimatedSize),
        reduced ? findsNothing : findsOneWidget,
      );
    });
  }

  for (final reduced in [false, true]) {
    testWidgets('图书馆座位指南展开的尺寸过渡（减少动画 $reduced）', (tester) async {
      _setReduceMotion(tester, reduced);
      _setTallSurface(tester);
      await tester.pumpWidget(_seatGuideHost());
      await tester.pump();

      final expandable = find.byType(ReducibleAnimatedSize);
      expect(expandable, findsOneWidget);
      expect(tester.getSize(expandable).height, 0);

      await tester.tap(find.text(_l10n.librarySeatHowToTitle));
      await tester.pump();
      final immediateHeight = tester.getSize(expandable).height;
      await tester.pump(const Duration(milliseconds: 300));
      final settledHeight = tester.getSize(expandable).height;

      expect(find.text(_l10n.librarySeatHowToBody), findsOneWidget);
      expect(settledHeight, greaterThan(0));
      if (reduced) {
        // 减少动画：不经过 AnimatedSize，尺寸在同一帧内直接到位。
        expect(_animatedSizeUnderReducible, findsNothing);
        expect(immediateHeight, settledHeight);
      } else {
        expect(_animatedSizeUnderReducible, findsOneWidget);
        expect(immediateHeight, lessThan(settledHeight));
        final animated = tester.widget<AnimatedSize>(
          _animatedSizeUnderReducible,
        );
        expect(animated.duration, const Duration(milliseconds: 200));
        expect(animated.curve, Curves.easeOutCubic);
      }
      expect(tester.takeException(), isNull);
    });
  }

  for (final reduced in [false, true]) {
    testWidgets('通知展开正文的尺寸过渡（减少动画 $reduced）', (tester) async {
      _setReduceMotion(tester, reduced);
      _setTallSurface(tester);
      await tester.pumpWidget(_noticeHost());
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      final expandable = find.byType(ReducibleAnimatedSize);
      expect(expandable, findsOneWidget);
      expect(find.text(_noticeTitle), findsOneWidget);
      expect(tester.getSize(expandable).height, 0);

      await tester.tap(find.text(_noticeTitle));
      await tester.pump();
      final immediateHeight = tester.getSize(expandable).height;
      await tester.pump(const Duration(milliseconds: 300));
      final settledHeight = tester.getSize(expandable).height;

      expect(find.text(_noticeBody), findsOneWidget);
      expect(settledHeight, greaterThan(0));
      if (reduced) {
        expect(_animatedSizeUnderReducible, findsNothing);
        expect(immediateHeight, settledHeight);
      } else {
        expect(_animatedSizeUnderReducible, findsOneWidget);
        expect(immediateHeight, lessThan(settledHeight));
        final animated = tester.widget<AnimatedSize>(
          _animatedSizeUnderReducible,
        );
        expect(animated.duration, const Duration(milliseconds: 200));
        expect(animated.curve, Curves.easeOutCubic);
      }
      expect(tester.takeException(), isNull);
    });
  }

  for (final reduced in [false, true]) {
    testWidgets('主题色选中态的勾选动画（减少动画 $reduced）', (tester) async {
      _setReduceMotion(tester, reduced);
      final selected = ValueNotifier<int?>(null);
      addTearDown(selected.dispose);
      await tester.pumpWidget(_swatchesHost(selected));
      await tester.pump();

      selected.value = 0xFF007AFF;
      await tester.pump();

      if (reduced) {
        expect(
          tester.widget<ScaleTransition>(_scaleOf(tester, 1)).scale.value,
          1,
        );
      } else {
        // 正常动画下勾选图标从 0 起步，而不是直接呈现终态。
        expect(
          tester.widget<ScaleTransition>(_scaleOf(tester, 1)).scale.value,
          0,
        );
        await tester.pump(const Duration(milliseconds: 100));
        expect(
          tester.widget<ScaleTransition>(_scaleOf(tester, 1)).scale.value,
          greaterThan(0),
        );
      }
    });
  }
}
