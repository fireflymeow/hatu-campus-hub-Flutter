import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart';

/// 顶栏标题淡出与悬浮切换器收缩的联动滚动距离（dp）。
const double collapsingBarScrollExtent = 72.0;

/// 展开态悬浮切换器与顶栏底缘的间距（dp）。
const double collapsingBarExpandedTopGap = 4.0;

/// 展开态悬浮切换器的高度（dp），收拢后过渡到 [TonalButtonSize.bar] 高度。
const double collapsingBarExpandedHeight = 40.0;

/// 滚动内容需在 [BuildContextExtension.contentTopPadding] 之上额外预留的顶部高度，
/// 保证初滚几像素时首条内容仍不钻入展开态切换器的底缘。
const double collapsingBarExtraTopPadding =
    collapsingBarExpandedTopGap + collapsingBarExpandedHeight + 8.0;

const double _maxSwitcherTextScale = 1.34;
const double _titleFadeEnd = 0.55;
const double _titleLiftDistance = 8.0;
const double _segmentedInset = 3.0;
const Duration _segmentedSlideDuration = Duration(milliseconds: 250);

/// 计算 [PageScaffold] 右侧操作按钮与边缘留白占用的总宽度。
double collapsingBarTrailingWidth(
  BuildContext context, {
  int buttonCount = 3,
  int groupCount = 2,
}) {
  final isMobile = ViewScope.isMobileOf(context);
  final actionInset = appBarActionInset(
    context,
    isCompactBar(context, isMobile),
  );
  if (buttonCount <= 0) {
    return actionInset;
  }
  final gaps = math.max(0, groupCount - 1) * barButtonGap;
  return buttonCount * TonalButtonSize.bar.button + gaps + actionInset;
}

/// 根据滚动收拢进度计算顶栏标题与悬浮切换器的几何与视觉状态。
@immutable
class CollapsingBarMetrics {
  const CollapsingBarMetrics({
    required this.progress,
    required this.titleOpacity,
    required this.titleOffsetY,
    required this.shrinkProgress,
    required this.riseProgress,
    required this.start,
    required this.top,
    required this.width,
    required this.height,
    required this.expandedWidth,
    required this.collapsedWidth,
  });

  factory CollapsingBarMetrics.resolve({
    required double progress,
    required double pageWidth,
    required double safeTop,
    required double expandedMargin,
    required double collapsedStart,
    required double trailingReservedWidth,
    required double maxCollapsedWidth,
    double safeStart = 0,
    double safeEnd = 0,
  }) {
    final t = progress.clamp(0.0, 1.0);
    final titleOpacity = titleOpacityOf(t);
    final titleOffsetY = titleOffsetYOf(t);

    // 整段行程使用连续光滑曲线协同收窄与上浮，形成单段自然弧线并在进入顶栏按钮带前完成避让。
    final shrinkProgress = shrinkProgressOf(t);
    final riseProgress = riseProgressOf(t);
    final heightProgress = heightProgressOf(t);

    // 宽屏下外侧刘海/挖孔的安全区没有被清除，胶囊要同样避开。
    final sideMarginStart = math.max(expandedMargin, safeStart);
    final sideMarginEnd = math.max(expandedMargin, safeEnd);
    final start = math.max(collapsedStart, safeStart);
    final expandedWidth = math.max(
      0.0,
      pageWidth - sideMarginStart - sideMarginEnd,
    );
    final availableCollapsedWidth = math.max(
      0.0,
      pageWidth - start - (trailingReservedWidth + safeEnd) - barButtonGap,
    );
    final collapsedWidth = math.min(
      expandedWidth,
      math.min(maxCollapsedWidth, availableCollapsedWidth),
    );

    final expandedTop =
        safeTop + pageToolbarHeight + collapsingBarExpandedTopGap;
    final collapsedHeight = TonalButtonSize.bar.button;
    final collapsedTop = safeTop + (pageToolbarHeight - collapsedHeight) / 2;

    return CollapsingBarMetrics(
      progress: t,
      titleOpacity: titleOpacity,
      titleOffsetY: titleOffsetY,
      shrinkProgress: shrinkProgress,
      riseProgress: riseProgress,
      start: ui.lerpDouble(sideMarginStart, start, shrinkProgress)!,
      top: ui.lerpDouble(expandedTop, collapsedTop, riseProgress)!,
      width: ui.lerpDouble(expandedWidth, collapsedWidth, shrinkProgress)!,
      height: ui.lerpDouble(
        collapsingBarExpandedHeight,
        collapsedHeight,
        heightProgress,
      )!,
      expandedWidth: expandedWidth,
      collapsedWidth: collapsedWidth,
    );
  }

  final double progress;
  final double titleOpacity;
  final double titleOffsetY;
  final double shrinkProgress;
  final double riseProgress;
  final double start;
  final double top;
  final double width;
  final double height;
  final double expandedWidth;
  final double collapsedWidth;

  bool get isCompact => progress >= 0.45 || width < 180;

  static double shrinkProgressOf(double progress) {
    final t = progress.clamp(0.0, 1.0);
    final inv = 1.0 - t;
    final inv2 = inv * inv;
    return (1.0 - inv2 * inv2 * inv2).clamp(0.0, 1.0);
  }

  static double riseProgressOf(double progress) =>
      Curves.easeInOutCubic.transform(progress.clamp(0.0, 1.0));

  static double heightProgressOf(double progress) =>
      Curves.easeOutCubic.transform(progress.clamp(0.0, 1.0));

  static double titleOpacityOf(double progress) {
    final t = progress.clamp(0.0, 1.0);
    final phase = Curves.easeOutCubic.transform(
      (t / _titleFadeEnd).clamp(0.0, 1.0),
    );
    return (1.0 - phase).clamp(0.0, 1.0);
  }

  static double titleOffsetYOf(double progress) {
    final t = progress.clamp(0.0, 1.0);
    final phase = Curves.easeOutCubic.transform(
      (t / _titleFadeEnd).clamp(0.0, 1.0),
    );
    return -_titleLiftDistance * phase;
  }
}

/// 局部驱动顶栏收拢动画的滚动进度控制器，避免滚动期间触发整页重建。
class CollapsingBarController extends ValueNotifier<double> {
  CollapsingBarController({this.scrollExtent = collapsingBarScrollExtent})
    : super(0.0);

  final double scrollExtent;
  var _disposed = false;
  double? _deferredProgress;
  var _syncScheduled = false;

  double progressForOffset(double pixels) {
    if (scrollExtent <= 0 || !pixels.isFinite) {
      return 0.0;
    }
    return (pixels / scrollExtent).clamp(0.0, 1.0);
  }

  bool handleScrollNotification(ScrollNotification notification) {
    if (notification.depth != 0 || notification.metrics.axis != Axis.vertical) {
      return false;
    }
    _setProgress(progressForOffset(notification.metrics.pixels));
    return false;
  }

  bool handleScrollMetricsNotification(ScrollMetricsNotification notification) {
    if (notification.depth != 0 || notification.metrics.axis != Axis.vertical) {
      return false;
    }
    _setProgress(progressForOffset(notification.metrics.pixels));
    return false;
  }

  void syncFromController(ScrollController? controller) {
    final pixels = controller != null && controller.hasClients
        ? controller.position.pixels
        : 0.0;
    _setProgress(progressForOffset(pixels));
  }

  void scheduleSyncFromController(ScrollController? Function() resolve) {
    if (_disposed || _syncScheduled) {
      return;
    }
    _syncScheduled = true;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      _syncScheduled = false;
      if (_disposed) {
        return;
      }
      syncFromController(resolve());
    });
  }

  void reset() => _setProgress(0.0);

  void _setProgress(double raw) {
    if (_disposed) {
      return;
    }
    final next = raw < 1e-3
        ? 0.0
        : raw > 1.0 - 1e-3
        ? 1.0
        : raw;
    if ((next - value).abs() < 1e-4) {
      return;
    }
    if (SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      final needsCallback = _deferredProgress == null;
      _deferredProgress = next;
      if (needsCallback) {
        SchedulerBinding.instance.addPostFrameCallback((_) {
          final pending = _deferredProgress;
          _deferredProgress = null;
          if (!_disposed &&
              pending != null &&
              (pending - value).abs() >= 1e-4) {
            value = pending;
          }
        });
      }
      return;
    }
    _deferredProgress = null;
    value = next;
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

/// 监听主垂直滚动容器并更新 [CollapsingBarController]，忽略横向与嵌套滚动，
/// 并在用户手势结束停留在半收拢区间时柔和吸附到展开态或收拢态。
class CollapsingBarScrollObserver extends StatefulWidget {
  const CollapsingBarScrollObserver({
    super.key,
    required this.controller,
    this.enabled = true,
    required this.child,
  });

  final CollapsingBarController controller;
  final bool enabled;
  final Widget child;

  @override
  State<CollapsingBarScrollObserver> createState() =>
      _CollapsingBarScrollObserverState();
}

class _CollapsingBarScrollObserverState
    extends State<CollapsingBarScrollObserver> {
  static const double _snapLowerThreshold = 0.05;
  static const double _snapUpperThreshold = 0.95;
  static const double _snapMidpoint = 0.45;
  static const Duration _snapDuration = Duration(milliseconds: 220);

  var _userScrolled = false;
  var _snapping = false;

  bool _handleScrollNotification(ScrollNotification notification) {
    if (!widget.enabled ||
        notification.depth != 0 ||
        notification.metrics.axis != Axis.vertical) {
      return false;
    }
    widget.controller.handleScrollNotification(notification);
    if (notification is ScrollStartNotification) {
      if (notification.dragDetails != null) {
        _userScrolled = true;
        _snapping = false;
      } else if (!_snapping) {
        _userScrolled = false;
      }
    } else if (notification is ScrollEndNotification) {
      final wasUserScrolled = _userScrolled;
      _userScrolled = false;
      if (wasUserScrolled && !_snapping) {
        _maybeSnap(notification);
      }
    }
    return false;
  }

  void _maybeSnap(ScrollEndNotification notification) {
    final progress = widget.controller.value;
    if (progress <= _snapLowerThreshold || progress >= _snapUpperThreshold) {
      return;
    }
    final scrollContext = notification.context;
    if (scrollContext == null || !scrollContext.mounted) {
      return;
    }
    final target = progress >= _snapMidpoint
        ? widget.controller.scrollExtent
        : 0.0;
    final metrics = notification.metrics;
    if (metrics.maxScrollExtent < target ||
        (metrics.pixels - target).abs() < 1.0) {
      return;
    }
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !scrollContext.mounted || !widget.enabled) {
        return;
      }
      final scrollable = Scrollable.maybeOf(scrollContext);
      if (scrollable == null) {
        return;
      }
      final position = scrollable.position;
      if (!position.hasPixels ||
          position.isScrollingNotifier.value ||
          position.maxScrollExtent < target ||
          (position.pixels - target).abs() < 1.0) {
        return;
      }
      final duration = context.motionDuration(_snapDuration);
      if (duration == Duration.zero) {
        position.jumpTo(target);
        return;
      }
      _snapping = true;
      unawaited(
        position
            .animateTo(target, duration: duration, curve: Curves.easeOutCubic)
            .whenComplete(() {
              _snapping = false;
            }),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return NotificationListener<ScrollNotification>(
      onNotification: _handleScrollNotification,
      child: NotificationListener<ScrollMetricsNotification>(
        onNotification: (notification) =>
            widget.enabled &&
            widget.controller.handleScrollMetricsNotification(notification),
        child: widget.child,
      ),
    );
  }
}

/// 随滚动进度平滑淡出并微幅上移的顶栏标题。
class CollapsingBarTitle extends StatelessWidget {
  const CollapsingBarTitle({
    super.key,
    required this.progress,
    required this.title,
    this.subtitle,
    this.enabled = true,
  });

  final ValueListenable<double> progress;
  final String title;
  final String? subtitle;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final trimmedSubtitle = subtitle?.trim();
    final content = trimmedSubtitle == null || trimmedSubtitle.isEmpty
        ? Text(title)
        : Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title),
              Text(
                trimmedSubtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyle.footnote
                    .of(context)
                    .copyWith(color: context.colorScheme.onSurfaceVariant),
              ),
            ],
          );
    if (!enabled) {
      return content;
    }
    return _CollapsingTitleHost(
      progress: progress,
      child: RepaintBoundary(child: content),
    );
  }
}

class _CollapsingTitleHost extends StatefulWidget {
  const _CollapsingTitleHost({required this.progress, required this.child});

  final ValueListenable<double> progress;
  final Widget child;

  @override
  State<_CollapsingTitleHost> createState() => _CollapsingTitleHostState();
}

class _CollapsingTitleHostState extends State<_CollapsingTitleHost> {
  late bool _ignoring;
  late bool _hidden;

  @override
  void initState() {
    super.initState();
    _syncDiscrete(notify: false);
    widget.progress.addListener(_syncDiscrete);
  }

  @override
  void didUpdateWidget(_CollapsingTitleHost oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.progress, widget.progress)) {
      oldWidget.progress.removeListener(_syncDiscrete);
      widget.progress.addListener(_syncDiscrete);
      _syncDiscrete(notify: false);
    }
  }

  @override
  void dispose() {
    widget.progress.removeListener(_syncDiscrete);
    super.dispose();
  }

  void _syncDiscrete({bool notify = true}) {
    final opacity = CollapsingBarMetrics.titleOpacityOf(widget.progress.value);
    final ignoring = opacity < 0.05;
    final hidden = opacity <= 0.0;
    if (!notify) {
      _ignoring = ignoring;
      _hidden = hidden;
      return;
    }
    if (ignoring != _ignoring || hidden != _hidden) {
      setState(() {
        _ignoring = ignoring;
        _hidden = hidden;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      ignoring: _ignoring,
      child: Opacity(
        opacity: _hidden ? 0.0 : 1.0,
        child: _CollapsingTitleMotion(
          progress: widget.progress,
          child: widget.child,
        ),
      ),
    );
  }
}

class _CollapsingTitleMotion extends SingleChildRenderObjectWidget {
  const _CollapsingTitleMotion({required this.progress, super.child});

  final ValueListenable<double> progress;

  @override
  _RenderCollapsingTitleMotion createRenderObject(BuildContext context) =>
      _RenderCollapsingTitleMotion(progress);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderCollapsingTitleMotion renderObject,
  ) {
    renderObject.progress = progress;
  }
}

class _RenderCollapsingTitleMotion extends RenderProxyBox {
  _RenderCollapsingTitleMotion(this._progress);

  final _transformLayer = LayerHandle<TransformLayer>();
  final _opacityLayer = LayerHandle<OpacityLayer>();

  ValueListenable<double> _progress;
  set progress(ValueListenable<double> value) {
    if (identical(value, _progress)) {
      return;
    }
    if (attached) {
      _progress.removeListener(markNeedsPaint);
      value.addListener(markNeedsPaint);
    }
    _progress = value;
    markNeedsPaint();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _progress.addListener(markNeedsPaint);
  }

  @override
  void detach() {
    _progress.removeListener(markNeedsPaint);
    super.detach();
  }

  @override
  void dispose() {
    _transformLayer.layer = null;
    _opacityLayer.layer = null;
    super.dispose();
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    final offsetY = CollapsingBarMetrics.titleOffsetYOf(_progress.value);
    if (offsetY != 0) {
      transform.translateByDouble(0, offsetY, 0, 1);
    }
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (child == null) {
      _transformLayer.layer = null;
      _opacityLayer.layer = null;
      return;
    }
    final t = _progress.value;
    final opacity = CollapsingBarMetrics.titleOpacityOf(t);
    final alpha = ui.Color.getAlphaFromOpacity(opacity);
    if (alpha == 0) {
      _transformLayer.layer = null;
      _opacityLayer.layer = null;
      return;
    }
    final offsetY = CollapsingBarMetrics.titleOffsetYOf(t);
    if (offsetY == 0 && alpha == 255) {
      _transformLayer.layer = null;
      _opacityLayer.layer = null;
      super.paint(context, offset);
      return;
    }
    void paintAlpha(PaintingContext context, Offset offset) {
      if (alpha == 255) {
        _opacityLayer.layer = null;
        super.paint(context, offset);
        return;
      }
      _opacityLayer.layer = context.pushOpacity(
        offset,
        alpha,
        super.paint,
        oldLayer: _opacityLayer.layer,
      );
    }

    if (offsetY == 0) {
      _transformLayer.layer = null;
      paintAlpha(context, offset);
      return;
    }
    _transformLayer.layer = context.pushTransform(
      needsCompositing,
      offset,
      Matrix4.translationValues(0, offsetY, 0),
      paintAlpha,
      oldLayer: _transformLayer.layer,
    );
  }
}

typedef CollapsingSwitcherBuilder = Widget Function(
  BuildContext context,
  CollapsingBarMetrics metrics,
);

/// 在 [PageScaffold] 之上绘制悬浮切换器，使其在展开与收拢入栏时都位于顶栏模糊层之上。
class CollapsingBarOverlay extends StatelessWidget {
  const CollapsingBarOverlay({
    super.key,
    required this.controller,
    required this.trailingReservedWidth,
    required this.maxCollapsedWidth,
    this.switcherBuilder,
    required this.child,
  });

  final ValueListenable<double> controller;
  final double trailingReservedWidth;
  final double maxCollapsedWidth;
  final CollapsingSwitcherBuilder? switcherBuilder;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final builder = switcherBuilder;
    final padding = MediaQuery.paddingOf(context);
    final textDirection = Directionality.of(context);
    final safe = EdgeInsetsDirectional.fromSTEB(
      padding.left,
      0,
      padding.right,
      0,
    ).resolve(textDirection);
    final safeTop = padding.top;
    final expandedMargin = context.listInsets.margin;
    final isMobile = ViewScope.isMobileOf(context);
    final collapsedStart = math.max(
      appBarActionInset(context, isCompactBar(context, isMobile)),
      safe.left,
    );

    // 始终保持相同的外层骨架，避免切换器显隐时重建 PageScaffold 与滚动状态。
    return Stack(
      fit: StackFit.expand,
      children: [
        child,
        if (builder != null)
          Positioned.fill(
            child: RepaintBoundary(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final pageWidth = constraints.maxWidth;
                  return CustomSingleChildLayout(
                    delegate: _CollapsingSwitcherLayout(
                      controller: controller,
                      pageWidth: pageWidth,
                      safeTop: safeTop,
                      safeStart: safe.left,
                      safeEnd: safe.right,
                      expandedMargin: expandedMargin,
                      collapsedStart: collapsedStart,
                      trailingReservedWidth: trailingReservedWidth,
                      maxCollapsedWidth: maxCollapsedWidth,
                      textDirection: textDirection,
                    ),
                    child: MediaQuery.withClampedTextScaling(
                      maxScaleFactor: _maxSwitcherTextScale,
                      child: _DiscreteSwitcherHost(
                        controller: controller,
                        pageWidth: pageWidth,
                        safeTop: safeTop,
                        safeStart: safe.left,
                        safeEnd: safe.right,
                        expandedMargin: expandedMargin,
                        collapsedStart: collapsedStart,
                        trailingReservedWidth: trailingReservedWidth,
                        maxCollapsedWidth: maxCollapsedWidth,
                        builder: builder,
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
      ],
    );
  }
}

class _CollapsingSwitcherLayout extends SingleChildLayoutDelegate {
  _CollapsingSwitcherLayout({
    required this.controller,
    required this.pageWidth,
    required this.safeTop,
    required this.safeStart,
    required this.safeEnd,
    required this.expandedMargin,
    required this.collapsedStart,
    required this.trailingReservedWidth,
    required this.maxCollapsedWidth,
    required this.textDirection,
  }) : super(relayout: controller);

  final ValueListenable<double> controller;
  final double pageWidth;
  final double safeTop;
  final double safeStart;
  final double safeEnd;
  final double expandedMargin;
  final double collapsedStart;
  final double trailingReservedWidth;
  final double maxCollapsedWidth;
  final TextDirection textDirection;

  CollapsingBarMetrics _resolve() => CollapsingBarMetrics.resolve(
    progress: controller.value,
    pageWidth: pageWidth,
    safeTop: safeTop,
    safeStart: safeStart,
    safeEnd: safeEnd,
    expandedMargin: expandedMargin,
    collapsedStart: collapsedStart,
    trailingReservedWidth: trailingReservedWidth,
    maxCollapsedWidth: maxCollapsedWidth,
  );

  @override
  Size getSize(BoxConstraints constraints) => constraints.biggest;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) {
    final metrics = _resolve();
    return BoxConstraints.tightFor(
      width: metrics.width,
      height: metrics.height,
    );
  }

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    final metrics = _resolve();
    final x = textDirection == TextDirection.ltr
        ? metrics.start
        : size.width - metrics.start - childSize.width;
    return Offset(x, metrics.top);
  }

  @override
  bool shouldRelayout(_CollapsingSwitcherLayout oldDelegate) =>
      !identical(oldDelegate.controller, controller) ||
      oldDelegate.pageWidth != pageWidth ||
      oldDelegate.safeTop != safeTop ||
      oldDelegate.safeStart != safeStart ||
      oldDelegate.safeEnd != safeEnd ||
      oldDelegate.expandedMargin != expandedMargin ||
      oldDelegate.collapsedStart != collapsedStart ||
      oldDelegate.trailingReservedWidth != trailingReservedWidth ||
      oldDelegate.maxCollapsedWidth != maxCollapsedWidth ||
      oldDelegate.textDirection != textDirection;
}

class _DiscreteSwitcherHost extends StatefulWidget {
  const _DiscreteSwitcherHost({
    required this.controller,
    required this.pageWidth,
    required this.safeTop,
    required this.safeStart,
    required this.safeEnd,
    required this.expandedMargin,
    required this.collapsedStart,
    required this.trailingReservedWidth,
    required this.maxCollapsedWidth,
    required this.builder,
  });

  final ValueListenable<double> controller;
  final double pageWidth;
  final double safeTop;
  final double safeStart;
  final double safeEnd;
  final double expandedMargin;
  final double collapsedStart;
  final double trailingReservedWidth;
  final double maxCollapsedWidth;
  final CollapsingSwitcherBuilder builder;

  @override
  State<_DiscreteSwitcherHost> createState() => _DiscreteSwitcherHostState();
}

class _DiscreteSwitcherHostState extends State<_DiscreteSwitcherHost> {
  static const double _tightWidthThreshold = 168.0;

  late CollapsingBarMetrics _metrics;
  late (bool, bool, bool, bool) _bucket;

  CollapsingBarMetrics _resolve() => CollapsingBarMetrics.resolve(
    progress: widget.controller.value,
    pageWidth: widget.pageWidth,
    safeTop: widget.safeTop,
    safeStart: widget.safeStart,
    safeEnd: widget.safeEnd,
    expandedMargin: widget.expandedMargin,
    collapsedStart: widget.collapsedStart,
    trailingReservedWidth: widget.trailingReservedWidth,
    maxCollapsedWidth: widget.maxCollapsedWidth,
  );

  static (bool, bool, bool, bool) _bucketOf(CollapsingBarMetrics metrics) => (
    metrics.isCompact,
    metrics.width < _tightWidthThreshold,
    metrics.progress == 0.0,
    metrics.progress == 1.0,
  );

  @override
  void initState() {
    super.initState();
    _metrics = _resolve();
    _bucket = _bucketOf(_metrics);
    widget.controller.addListener(_onScroll);
  }

  @override
  void didUpdateWidget(_DiscreteSwitcherHost oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.controller, widget.controller)) {
      oldWidget.controller.removeListener(_onScroll);
      widget.controller.addListener(_onScroll);
    }
    _metrics = _resolve();
    _bucket = _bucketOf(_metrics);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onScroll);
    super.dispose();
  }

  void _onScroll() {
    final next = _resolve();
    final bucket = _bucketOf(next);
    if (bucket != _bucket) {
      setState(() {
        _metrics = next;
        _bucket = bucket;
      });
    }
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _metrics);
}

/// 与顶栏 [TonalButtonGroup] 质感一致的液态玻璃胶囊，关闭玻璃时自动回落为浮动柔和表面。
class LiquidGlassCapsule extends StatefulWidget {
  const LiquidGlassCapsule({super.key, required this.child});

  final Widget child;

  @override
  State<LiquidGlassCapsule> createState() => _LiquidGlassCapsuleState();
}

class _LiquidGlassCapsuleState extends State<LiquidGlassCapsule> {
  final _pointer = ValueNotifier<int?>(null);

  @override
  void dispose() {
    _pointer.dispose();
    super.dispose();
  }

  void _handlePointerDown(PointerDownEvent event) {
    if (_pointer.value == null && event.buttons & kPrimaryButton != 0) {
      _pointer.value = event.pointer;
    }
  }

  void _handlePointerEnd(PointerEvent event) {
    if (event.pointer == _pointer.value) {
      _pointer.value = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final glass = LiquidGlassScope.of(context);
    final content = TonalButtonTheme(
      grouped: true,
      glass: glass,
      size: TonalButtonSize.bar,
      child: widget.child,
    );
    return ElasticPress(
      child: glass
          ? Listener(
              onPointerDown: _handlePointerDown,
              onPointerUp: _handlePointerEnd,
              onPointerCancel: _handlePointerEnd,
              child: ValueListenableBuilder<int?>(
                valueListenable: _pointer,
                builder: (_, pointer, child) => LiquidGlass(
                  style: LiquidGlassStyle.regular(colorScheme),
                  pressed: pointer != null,
                  child: child,
                ),
                child: content,
              ),
            )
          : DecoratedBox(
              decoration: ShapeDecoration(
                color: context.raisedSurfaceLevel.colorOf(colorScheme),
                shape: AppShape.full,
              ),
              child: content,
            ),
    );
  }
}

/// 适配液态玻璃胶囊外壳的分段切换器，保持与 [SegmentedControl] 一致的滑动高亮动效。
class LiquidGlassSegmentedControl<T> extends StatelessWidget {
  const LiquidGlassSegmentedControl({
    super.key,
    required this.segments,
    required this.value,
    required this.onChanged,
    this.compact = false,
  });

  final List<(T, String)> segments;
  final T value;
  final ValueChanged<T> onChanged;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final count = segments.length;
    final index = segments.indexWhere((segment) => segment.$1 == value);
    final labelStyle = compact
        ? AppTextStyle.footnote
        : AppTextStyle.subheadline;
    final slideDuration = context.motionDuration(_segmentedSlideDuration);

    return LiquidGlassCapsule(
      child: Padding(
        padding: const EdgeInsets.all(_segmentedInset),
        child: Stack(
          children: [
            if (index >= 0 && count > 0)
              TweenAnimationBuilder<Rect?>(
                tween: RectTween(
                  end: Rect.fromLTWH(index / count, 0, 1 / count, 1),
                ),
                duration: slideDuration,
                curve: Curves.easeOutCubic,
                builder: (context, span, child) => Align(
                  alignment: AlignmentDirectional(
                    span!.width < 1 ? 2 * span.left / (1 - span.width) - 1 : 0,
                    0,
                  ),
                  child: FractionallySizedBox(
                    widthFactor: span.width,
                    heightFactor: 1,
                    child: child,
                  ),
                ),
                child: DecoratedBox(
                  decoration: ShapeDecoration(
                    color: colorScheme.primary,
                    shape: AppShape.full,
                  ),
                ),
              ),
            Row(
              children: [
                for (final (option, label) in segments)
                  Expanded(
                    child: PressSurface(
                      fill: Colors.transparent,
                      shape: AppShape.full,
                      look: option == value ? PressLook.none : PressLook.ink,
                      ringStandsOff: option == value,
                      selected: option == value,
                      childFills: true,
                      onPressed: option == value
                          ? () {}
                          : () => onChanged(option),
                      child: Center(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                          child: AnimatedDefaultTextStyle(
                            duration: slideDuration,
                            style: labelStyle
                                .of(context, emphasized: option == value)
                                .toTabular
                                .copyWith(
                                  color: option == value
                                      ? colorScheme.onPrimary
                                      : colorScheme.onSurfaceVariant,
                                ),
                            child: Text(
                              label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
