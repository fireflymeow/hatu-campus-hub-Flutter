part of 'list.dart';

/// Draws a row's bottom separator from where its title starts, and drops it
/// whenever this row or the one below is highlighted, as iOS grouped lists
/// do. The row below is found through the render tree, so a list only has to
/// stack its rows for them to see each other.
class _ListRowSeparator extends SingleChildRenderObjectWidget {
  final bool separated;
  final bool emphasized;
  final WidgetStatesController states;
  final double endIndent;

  const _ListRowSeparator({
    required this.separated,
    required this.emphasized,
    required this.states,
    required this.endIndent,
    required super.child,
  });

  Color _color(BuildContext context) => Divider.colorOf(context);

  @override
  _RenderListRowSeparator createRenderObject(BuildContext context) =>
      _RenderListRowSeparator(
        separated: separated,
        emphasized: emphasized,
        states: states,
        remote: RemoteFocusAdapter.isEnabledOf(context),
        endIndent: endIndent,
        color: _color(context),
        textDirection: Directionality.of(context),
        devicePixelRatio: MediaQuery.devicePixelRatioOf(context),
      );

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderListRowSeparator renderObject,
  ) {
    renderObject
      ..separated = separated
      ..emphasized = emphasized
      ..states = states
      ..remote = RemoteFocusAdapter.isEnabledOf(context)
      ..endIndent = endIndent
      ..color = _color(context)
      ..textDirection = Directionality.of(context)
      ..devicePixelRatio = MediaQuery.devicePixelRatioOf(context);
    // A reorder hands a row a new neighbour below without changing any of
    // its own properties.
    renderObject.checkNeighbourChanged();
  }
}

class _ListRowSeparatorStart extends SingleChildRenderObjectWidget {
  const _ListRowSeparatorStart({required super.child});

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderListRowSeparatorStart();
}

class _RenderListRowSeparatorStart extends RenderProxyBox {
  _RenderListRowSeparator? _row;

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    var node = parent;
    while (node != null && node is! _RenderListRowSeparator) {
      node = node.parent;
    }
    _row = node as _RenderListRowSeparator?;
    _row?._start = this;
  }

  @override
  void detach() {
    if (_row?._start == this) {
      _row!._start = null;
    }
    _row = null;
    super.detach();
  }
}

class _RenderListRowSeparator extends RenderProxyBox {
  _RenderListRowSeparator({
    required bool separated,
    required bool emphasized,
    required WidgetStatesController states,
    required bool remote,
    required double endIndent,
    required Color color,
    required TextDirection textDirection,
    required double devicePixelRatio,
  }) : _separated = separated,
       _emphasized = emphasized,
       _states = states,
       _remote = remote,
       _endIndent = endIndent,
       _color = color,
       _textDirection = textDirection,
       _devicePixelRatio = devicePixelRatio {
    _highlighted = _resolveHighlighted();
  }

  static const _maxSearchDepth = 32;

  _RenderListRowSeparatorStart? _start;
  late bool _highlighted;
  double? _paintedOverhang;
  double? _settlingOverhang;
  bool _realignRequested = false;
  _RenderListRowSeparator? _lastBelow;
  bool _lastBelowHighlighted = false;

  void checkNeighbourChanged() {
    if (!_separated || _highlighted || !attached) {
      return;
    }
    final below = _neighbour(below: true);
    final belowHighlighted = below?._highlighted ?? false;
    if (!identical(below, _lastBelow) ||
        belowHighlighted != _lastBelowHighlighted) {
      markNeedsPaint();
    }
  }

  bool _separated;

  set separated(bool value) {
    if (_separated == value) {
      return;
    }
    _separated = value;
    markNeedsPaint();
  }

  bool _emphasized;

  set emphasized(bool value) {
    if (_emphasized == value) {
      return;
    }
    _emphasized = value;
    _updateHighlighted();
  }

  WidgetStatesController _states;

  set states(WidgetStatesController value) {
    if (_states == value) {
      return;
    }
    if (attached) {
      _states.removeListener(_updateHighlighted);
      value.addListener(_updateHighlighted);
    }
    _states = value;
    _updateHighlighted();
  }

  bool _remote;

  set remote(bool value) {
    if (_remote == value) {
      return;
    }
    _remote = value;
    _updateHighlighted();
  }

  double _endIndent;

  set endIndent(double value) {
    if (_endIndent == value) {
      return;
    }
    _endIndent = value;
    markNeedsPaint();
  }

  Color _color;

  set color(Color value) {
    if (_color == value) {
      return;
    }
    _color = value;
    markNeedsPaint();
  }

  TextDirection _textDirection;

  set textDirection(TextDirection value) {
    if (_textDirection == value) {
      return;
    }
    _textDirection = value;
    markNeedsPaint();
  }

  double _devicePixelRatio;

  set devicePixelRatio(double value) {
    if (_devicePixelRatio == value) {
      return;
    }
    _devicePixelRatio = value;
    markNeedsPaint();
  }

  double get _thickness {
    final pixels = (_devicePixelRatio * 0.75).round();
    return (pixels < 1 ? 1 : pixels) / _devicePixelRatio;
  }

  bool _resolveHighlighted() {
    if (_emphasized) {
      return true;
    }
    final states = _states.value;
    return states.contains(WidgetState.pressed) ||
        (states.contains(WidgetState.focused) &&
            (_remote || FocusMovedByKey.instance.value));
  }

  void _updateHighlighted() {
    final highlighted = _resolveHighlighted();
    if (_highlighted == highlighted) {
      return;
    }
    _highlighted = highlighted;
    markNeedsPaint();
    _neighbour(below: false)?.markNeedsPaint();
  }

  _RenderListRowSeparator? _neighbour({required bool below}) {
    RenderObject node = this;
    for (
      var depth = 0;
      node.parentData is! ContainerParentDataMixin<RenderObject>;
      depth++
    ) {
      final parent = node.parent;
      if (parent == null || depth == _maxSearchDepth) {
        return null;
      }
      node = parent;
    }
    final siblings = node.parentData! as ContainerParentDataMixin<RenderObject>;
    RenderObject? candidate = below
        ? siblings.nextSibling
        : siblings.previousSibling;
    for (var depth = 0; candidate != null; depth++) {
      if (candidate is _RenderListRowSeparator) {
        return candidate;
      }
      if (depth == _maxSearchDepth) {
        return null;
      }
      RenderObject? onlyChild;
      var childCount = 0;
      candidate.visitChildren((child) {
        onlyChild = child;
        childCount++;
      });
      candidate = childCount == 1 ? onlyChild : null;
    }
    return null;
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _states.addListener(_updateHighlighted);
    FocusMovedByKey.instance.addListener(_updateHighlighted);
    _highlighted = _resolveHighlighted();
  }

  @override
  void detach() {
    if (_paintedOverhang != null) {
      _PixelRealignment.unwatch(this);
      _paintedOverhang = null;
    }
    _lastBelow = null;
    _lastBelowHighlighted = false;
    _states.removeListener(_updateHighlighted);
    FocusMovedByKey.instance.removeListener(_updateHighlighted);
    super.detach();
  }

  /// Null while an ancestor has stopped painting the row, such as a sliver
  /// that moved it into its keep-alive bucket: its paint transform is then
  /// all zeros, which [localToGlobal] turns into NaN.
  double? _pixelOverhang([Matrix4? globalTransform]) {
    final double deviceBottom;
    if (globalTransform != null) {
      final point = MatrixUtils.transformPoint(
        globalTransform,
        Offset(0, size.height),
      );
      deviceBottom = point.dy * _devicePixelRatio;
    } else {
      deviceBottom =
          localToGlobal(Offset(0, size.height)).dy * _devicePixelRatio;
    }
    if (!deviceBottom.isFinite) {
      return null;
    }
    return deviceBottom - (deviceBottom + 1e-3).floorToDouble();
  }

  /// Returns whether the row needs another frame, either to see it stop
  /// moving or to repaint: this runs after the frame has painted, when a
  /// [markNeedsPaint] no longer schedules one.
  bool _realign(Matrix4? globalTransform) {
    final painted = _paintedOverhang;
    if (painted == null || !hasSize) {
      return false;
    }
    final overhang = _pixelOverhang(globalTransform);
    if (overhang == null) {
      return false;
    }
    bool same(double? other) =>
        other != null && (overhang - other).abs() < 0.01;
    if (same(painted)) {
      _settlingOverhang = null;
      return false;
    }
    if (!same(_settlingOverhang)) {
      _settlingOverhang = overhang;
      return true;
    }
    if (_realignRequested) {
      return false;
    }
    _realignRequested = true;
    markNeedsPaint();
    return true;
  }

  @override
  void performLayout() {
    super.performLayout();
    // A lazily built row arrives below a row that has already painted.
    if (_highlighted) {
      _neighbour(below: false)?.markNeedsPaint();
    }
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    super.paint(context, offset);
    if (_paintedOverhang != null) {
      _PixelRealignment.unwatch(this);
      _paintedOverhang = null;
    }
    _realignRequested = false;
    if (!_separated || _highlighted) {
      _lastBelow = null;
      _lastBelowHighlighted = false;
      return;
    }
    final below = _neighbour(below: true);
    final belowHighlighted = below?._highlighted ?? false;
    _lastBelow = below;
    _lastBelowHighlighted = belowHighlighted;
    if (belowHighlighted) {
      return;
    }
    final start = _start;
    final title = start != null && start.hasSize
        ? MatrixUtils.transformRect(
            start.getTransformTo(this),
            Offset.zero & start.size,
          )
        : null;
    final (left, right) = switch (_textDirection) {
      TextDirection.ltr => (title?.left ?? 0.0, size.width - _endIndent),
      TextDirection.rtl => (_endIndent, title?.right ?? size.width),
    };
    // Layout is not snapped to device pixels, and a line straddling pixel rows
    // renders with faint, blurred edges.
    final overhang = _pixelOverhang() ?? 0;
    _paintedOverhang = overhang;
    _PixelRealignment.watch(this);
    final bottom = size.height - overhang / _devicePixelRatio;
    context.canvas.drawRect(
      Rect.fromLTRB(left, bottom - _thickness, right, bottom).shift(offset),
      Paint()..color = _color,
    );
  }
}

/// Scrolling, sheets and transitions move a painted row without repainting
/// it, which can leave its line between device pixels. Once nothing is moving
/// any more, a row whose line drifted off the pixel grid paints again.
abstract final class _PixelRealignment {
  static final _rows = <_RenderListRowSeparator>{};
  static final _scratch = Matrix4.identity();
  static var _listening = false;

  static void watch(_RenderListRowSeparator row) {
    _rows.add(row);
    if (!_listening) {
      _listening = true;
      SchedulerBinding.instance.addPersistentFrameCallback(_check);
    }
  }

  static void unwatch(_RenderListRowSeparator row) => _rows.remove(row);

  static void _check(Duration _) {
    if (_rows.isEmpty || SchedulerBinding.instance.hasScheduledFrame) {
      return;
    }
    final transforms = <RenderObject, Matrix4>{};
    Matrix4 transformOf(RenderObject node) {
      final cached = transforms[node];
      if (cached != null) {
        return cached;
      }
      final parent = node.parent;
      final matrix = parent == null
          ? Matrix4.identity()
          : (transformOf(parent).clone()
              ..let((m) => parent.applyPaintTransform(node, m)));
      transforms[node] = matrix;
      return matrix;
    }

    var needsFrame = false;
    for (final row in _rows) {
      if (!row.attached || !row.hasSize) {
        continue;
      }
      final parent = row.parent;
      if (parent == null) {
        needsFrame = row._realign(null) || needsFrame;
      } else {
        _scratch.setFrom(transformOf(parent));
        parent.applyPaintTransform(row, _scratch);
        needsFrame = row._realign(_scratch) || needsFrame;
      }
    }
    if (needsFrame) {
      SchedulerBinding.instance.scheduleFrame();
    }
  }
}

extension on Matrix4 {
  void let(void Function(Matrix4) fn) => fn(this);
}
