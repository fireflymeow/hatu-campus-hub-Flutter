part of 'liquid_glass.dart';

// A capture shrinks while a sigma of its frost still spans two of its own
// pixels; at one, where g1455 records its regular finish, text under dark glass
// shows blocks. g1455 measured no divisor past _maxDivisor.
const double _captureFrost = 2;
const int _maxDivisor = 8;
const double _maxCaptureSide = 2048;
// The blur of a downscaled capture read linearly, in its own pixels.
const double _captureSoftness = 0.5;
// How far content may paint past the bounds its layer was recorded for.
const double _overflow = 64;
// Impeller keeps the targets of layers and of their blurs by size for a few
// frames: a layer resized as content moves would miss them every frame.
const double _atlasStep = 32;
// Past this many sigmas of its frost a pane takes under 1% of what it reads, so
// one painted there does not raise it a level.
const double _levelReach = 2.5;
const double _heldFrostShare = 0.9;
// Offsets into a pane's mapping, in the order of the shader's uniforms.
const _hazeSample = 10;
const _hazeShare = 18;
const _veilColor = 19;
const _noHaze = <double>[0, 0, 1, 1, 0, 0, 0, 0];

typedef LiquidGlassCapture = ({
  int snapshots,
  int keptBands,
  List<
    ({
      Rect pane,
      Rect slot,
      Rect place,
      double scale,
      int level,
      ui.Image atlas,
    })
  >
  panes,
});

/// Draws the panes below from one capture of what lies behind them, taken as
/// the frame is composited, in place of each pane reading the backdrop
/// (.agents/architecture.md). Only one may enclose a pane.
class LiquidGlassHost extends StatelessWidget {
  const LiquidGlassHost({
    super.key,
    required this.enabled,
    required this.child,
  });

  final bool enabled;
  final Widget child;

  @visibleForTesting
  static LiquidGlassCapture? debugLastCapture;

  @visibleForTesting
  static int debugCaptures = 0;

  @visibleForTesting
  static bool? debugCarryBandsOverride;

  @visibleForTesting
  static bool? debugSkipRimOverride;

  /// How many panes hold a capture, under a host or not.
  @visibleForTesting
  static int get debugHeldCaptures => _LiquidGlassLayer._capturesHeld;

  @override
  Widget build(BuildContext context) {
    return _LiquidGlassHostBox(
      enabled: enabled,
      devicePixelRatio: MediaQuery.devicePixelRatioOf(context),
      quality: LiquidGlassScope.qualityOf(context),
      child: child,
    );
  }
}

/// Fades [child] as [FadeTransition] does, but as Core Animation fades a layer:
/// the panes within still bend what lies behind it, and fade with the rest.
class LiquidGlassFade extends SingleChildRenderObjectWidget {
  const LiquidGlassFade({super.key, required this.opacity, super.child});

  final Animation<double> opacity;

  /// [PaintingContext.pushOpacity] for a render object, fading as this does.
  static void push(
    PaintingContext context,
    Offset offset,
    int alpha,
    PaintingContextCallback painter,
  ) {
    context.pushLayer(
      _LiquidGlassFadeLayer()
        ..alpha = alpha
        ..offset = offset,
      painter,
      Offset.zero,
    );
  }

  @override
  RenderObject createRenderObject(BuildContext context) {
    return _RenderLiquidGlassFade(opacity);
  }

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) {
    (renderObject as _RenderLiquidGlassFade).opacity = opacity;
  }
}

class _RenderLiquidGlassFade extends RenderProxyBox {
  _RenderLiquidGlassFade(this._opacity);

  final _layer = LayerHandle<_LiquidGlassFadeLayer>();

  Animation<double> _opacity;
  set opacity(Animation<double> value) {
    if (value == _opacity) {
      return;
    }
    if (attached) {
      _opacity.removeListener(_handleOpacity);
      value.addListener(_handleOpacity);
    }
    _opacity = value;
    _handleOpacity();
  }

  int get _alpha =>
      ui.Color.getAlphaFromOpacity(_opacity.value.clamp(0.0, 1.0));

  late bool _visible = _alpha != 0;

  void _handleOpacity() {
    markNeedsPaint();
    final visible = _alpha != 0;
    if (visible != _visible) {
      _visible = visible;
      markNeedsSemanticsUpdate();
    }
  }

  @override
  bool get alwaysNeedsCompositing => child != null;

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _opacity.addListener(_handleOpacity);
    _handleOpacity();
  }

  @override
  void detach() {
    _opacity.removeListener(_handleOpacity);
    super.detach();
  }

  @override
  void dispose() {
    _layer.layer = null;
    super.dispose();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final alpha = _alpha;
    if (child == null || alpha == 0) {
      _layer.layer = null;
      return;
    }
    final layer = _layer.layer ??= _LiquidGlassFadeLayer();
    layer
      ..alpha = alpha
      ..offset = offset;
    context.pushLayer(layer, super.paint, Offset.zero);
  }

  @override
  void visitChildrenForSemantics(RenderObjectVisitor visitor) {
    if (_visible) {
      super.visitChildrenForSemantics(visitor);
    }
  }
}

class _LiquidGlassFadeLayer extends OpacityLayer {}

/// Dims what it covers by [color], under [child], as a modal barrier does. An
/// even scrim blurs to itself, so a pane above takes it from the shader rather
/// than its capture, and a scrim fading renews none.
class LiquidGlassVeil extends SingleChildRenderObjectWidget {
  const LiquidGlassVeil({super.key, required this.color, super.child});

  final Animation<Color?> color;

  @override
  RenderObject createRenderObject(BuildContext context) {
    return _RenderLiquidGlassVeil(color);
  }

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) {
    (renderObject as _RenderLiquidGlassVeil).color = color;
  }
}

class _RenderLiquidGlassVeil extends RenderProxyBox {
  _RenderLiquidGlassVeil(this._color);

  final _layer = LayerHandle<_LiquidGlassVeilLayer>();

  Animation<Color?> _color;
  set color(Animation<Color?> value) {
    if (value == _color) {
      return;
    }
    if (attached) {
      _color.removeListener(markNeedsPaint);
      value.addListener(markNeedsPaint);
    }
    _color = value;
    markNeedsPaint();
  }

  @override
  bool get alwaysNeedsCompositing => true;

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _color.addListener(markNeedsPaint);
  }

  @override
  void detach() {
    _color.removeListener(markNeedsPaint);
    super.detach();
  }

  @override
  void dispose() {
    _layer.layer = null;
    super.dispose();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final color = _color.value;
    if (color == null || color.a == 0) {
      _layer.layer = null;
    } else {
      final layer = _layer.layer ??= _LiquidGlassVeilLayer();
      layer
        ..color = color
        ..rect = offset & size;
      context.pushLayer(
        layer,
        (context, _) =>
            context.canvas.drawRect(layer.rect, Paint()..color = color),
        Offset.zero,
      );
    }
    super.paint(context, offset);
  }
}

class _LiquidGlassVeilLayer extends ContainerLayer {
  Color color = const Color(0x00000000);
  Rect rect = Rect.zero;
}

class _LiquidGlassHostBox extends SingleChildRenderObjectWidget {
  const _LiquidGlassHostBox({
    required this.enabled,
    required this.devicePixelRatio,
    required this.quality,
    super.child,
  });

  final bool enabled;
  final double devicePixelRatio;
  final LiquidGlassQuality quality;

  @override
  _RenderLiquidGlassHost createRenderObject(BuildContext context) {
    return _RenderLiquidGlassHost(
      enabled: enabled,
      devicePixelRatio: devicePixelRatio,
      quality: quality,
    );
  }

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderLiquidGlassHost renderObject,
  ) {
    renderObject
      ..enabled = enabled
      ..devicePixelRatio = devicePixelRatio
      ..quality = quality;
  }
}

class _RenderLiquidGlassHost extends RenderProxyBox {
  _RenderLiquidGlassHost({
    required bool enabled,
    required double devicePixelRatio,
    required LiquidGlassQuality quality,
  }) : _enabled = enabled,
       _devicePixelRatio = devicePixelRatio,
       _quality = quality;

  final _layer = LayerHandle<_LiquidGlassHostLayer>();

  bool _enabled;
  set enabled(bool value) {
    if (value == _enabled) {
      return;
    }
    _enabled = value;
    markNeedsCompositingBitsUpdate();
    markNeedsPaint();
  }

  double _devicePixelRatio;
  set devicePixelRatio(double value) {
    if (value == _devicePixelRatio) {
      return;
    }
    _devicePixelRatio = value;
    markNeedsPaint();
  }

  LiquidGlassQuality _quality;
  set quality(LiquidGlassQuality value) {
    if (value == _quality) {
      return;
    }
    _quality = value;
    markNeedsPaint();
  }

  @override
  bool get alwaysNeedsCompositing => _enabled;

  @override
  void paint(PaintingContext context, Offset offset) {
    if (!_enabled) {
      _release();
      super.paint(context, offset);
      return;
    }
    final layer = _layer.layer ??= _LiquidGlassHostLayer();
    layer
      ..devicePixelRatio = _devicePixelRatio
      ..quality = _quality
      ..bounds = offset & size;
    context.pushLayer(layer, super.paint, offset);
  }

  // A pane captured on a pass still current would keep drawing from it.
  void _release() {
    if (_layer.layer != null) {
      _layer.layer = null;
      _LiquidGlassHostLayer._pass++;
    }
  }

  @override
  void dispose() {
    _release();
    super.dispose();
  }
}

class _LiquidGlassHostLayer extends ContainerLayer {
  static int _pass = 0;

  double devicePixelRatio = 1;
  LiquidGlassQuality quality = LiquidGlassQuality.ultra;
  Rect bounds = Rect.zero;

  final _atlases = <({ui.Image image, List<_Band> bands})>[];

  // A pane that leaves the tree but lives on, as under a route that covers it,
  // would hold the atlas it last drew from until it painted again.
  var _panes = <_LiquidGlassLayer>{};
  var _nextPanes = <_LiquidGlassLayer>{};
  final _gatherStack = _TransformStack();
  final _replayStack = _TransformStack();

  @override
  void addToScene(ui.SceneBuilder builder) {
    if (!_hasHostAbove) {
      _capture();
    }
    super.addToScene(builder);
  }

  bool get _hasHostAbove {
    for (Layer? above = parent; above != null; above = above.parent) {
      if (above is _LiquidGlassHostLayer) {
        return true;
      }
    }
    return false;
  }

  @override
  void dispose() {
    for (final pane in _panes) {
      pane._dropCaptured();
    }
    _panes.clear();
    _nextPanes.clear();
    for (final atlas in _atlases) {
      atlas.image.dispose();
    }
    _atlases.clear();
    super.dispose();
  }

  /// A pane over one painted before it in the same root, but for one of its
  /// own group, sits a level above it, and reads a capture with that one drawn
  /// as glass.
  void _capture() {
    _pass++;
    final found = <_Behind>[];
    final identity = Matrix4.identity();
    _gatherStack.reset(identity);
    _gather(this, this, identity, [], found);
    _nextPanes.clear();
    for (final entry in found) {
      _nextPanes.add(entry.pane);
    }
    for (final pane in _panes) {
      if (!_nextPanes.contains(pane)) {
        pane._dropCaptured();
      }
    }
    final previousPanes = _panes;
    _panes = _nextPanes;
    _nextPanes = previousPanes..clear();
    final placed = <_Behind>[];
    for (final entry in found) {
      if (_place(entry)) {
        placed.add(entry);
        if (entry.style.haze > 0) {
          final haze = _Behind.hazeOf(entry);
          if (_place(haze)) {
            entry.haze = haze;
          }
        }
      } else {
        entry.pane._captureNothing(_pass);
      }
    }
    var levels = 0;
    for (final (index, entry) in placed.indexed) {
      final group = entry.pane.group;
      for (final before in placed.take(index)) {
        if ((identical(entry.root, this) ||
                before.ancestors.contains(entry.root)) &&
            (group == null || !identical(before.pane.group, group)) &&
            before.device.overlaps(entry.reach)) {
          entry.level = math.max(entry.level, before.level + 1);
        }
      }
      levels = math.max(levels, entry.level + 1);
    }
    var snapshots = 0;
    var keptBands = 0;
    for (var level = 0; level < levels; level++) {
      final members = [
        for (final entry in placed)
          if (entry.level == level) entry,
      ];
      final (:atlas, :taken, :kept) = _snapshot(level, [
        for (final entry in members) ...[entry, ?entry.haze],
      ]);
      if (taken) {
        snapshots++;
        keptBands += kept;
      }
      for (final entry in members) {
        if (atlas == null) {
          entry.pane._captureNothing(_pass);
        } else {
          entry.atlas = atlas;
          _publish(entry, atlas);
        }
      }
    }
    while (_atlases.length > levels) {
      _atlases.removeLast().image.dispose();
    }
    assert(() {
      LiquidGlassHost.debugCaptures++;
      LiquidGlassHost.debugLastCapture = (
        snapshots: snapshots,
        keptBands: keptBands,
        panes: [
          for (final entry in placed)
            if (entry.atlas case final atlas?)
              (
                pane: entry.device,
                slot: entry.slot,
                place: entry.place,
                scale: entry.texelsPerDp,
                level: entry.level,
                atlas: atlas,
              ),
        ],
      );
      return true;
    }());
  }

  void _gather(
    ContainerLayer layer,
    ContainerLayer root,
    Matrix4 rootToHost,
    List<ContainerLayer> chain,
    List<_Behind> found,
  ) {
    chain.add(layer);
    for (Layer? child = layer.firstChild; child != null;) {
      switch (child) {
        case final _LiquidGlassLayer pane:
          final toHost = _gatherStack.current.clone();
          final style = switch (quality) {
            LiquidGlassQuality.standard => pane.style._standard,
            LiquidGlassQuality.ultra => pane.style,
          };
          final storage = toHost.storage;
          final stretch = math.max(storage[0].abs(), storage[5].abs());
          found.add(
            _Behind(
              pane,
              pane.steadyFrost && stretch > 0
                  ? style.copyWith(
                      blur: style.blur / stretch,
                      hazeBlur: style.hazeBlur / stretch,
                    )
                  : style,
              toHost,
              root,
              rootToHost,
              chain.toSet(),
            ),
          );
        case final ContainerLayer container:
          final offscreen = _drawsOffscreen(container);
          final nextRoot = offscreen ? container : root;
          final nextRootToHost = offscreen
              ? _gatherStack.current.clone()
              : rootToHost;
          _gatherStack.push(container);
          _gather(container, nextRoot, nextRootToHost, chain, found);
          _gatherStack.pop();
      }
      child = child.nextSibling;
    }
    chain.removeLast();
  }

  /// Snaps the slot to the capture's pixels, so that content holding still
  /// lands on the same ones while the pane moves. A pane with a hold keeps
  /// its slot while it fits inside at no more frost, nor much less, as a
  /// spring settling past its card would need, rather than glass fading.
  bool _place(_Behind entry) {
    final pane = entry.pane;
    final style = entry.style;
    final hazed = entry.hazed;
    final blur = hazed ? style.hazeBlur : style.blur;
    final storage = entry.toHost.storage;
    final stretch = math.max(storage[0].abs(), storage[5].abs());
    final device = entry.device;
    if (stretch == 0 || device.isEmpty || !device.overlaps(bounds)) {
      pane
        .._held = null
        .._heldHaze = null;
      return false;
    }
    final hold = pane.hold;
    final sweep = hold == null
        ? device
        : device.expandToInclude(MatrixUtils.transformRect(entry.toHost, hold));
    final bend = math.max(0.0, -style.refraction) + style.dispersion;
    final reach = (3 * (blur + style.rimBlur) + bend + 2) * stretch;
    entry.reach = sweep.inflate(
      (_levelReach * (blur + style.rimBlur) + bend) * stretch,
    );
    final needed = device.inflate(reach).intersect(bounds);
    final covered = sweep.inflate(reach).intersect(bounds);
    final longest = math.max(covered.width, covered.height) * devicePixelRatio;
    final captured = !hazed && hold != null && pane.program != null
        ? math.min(blur, pane.holdFrost ?? blur)
        : blur;
    final divisor = math.max(
      math.min(
        _maxDivisor,
        math.max(
          1,
          (captured * stretch * devicePixelRatio / _captureFrost).floor(),
        ),
      ),
      (longest / _maxCaptureSide).ceil(),
    );
    final scale = devicePixelRatio / divisor;
    final frost = captured * stretch * scale;
    final softness = divisor > 1 ? _captureSoftness : 0.0;
    final blurSigma = frost > softness
        ? math.sqrt(frost * frost - softness * softness)
        : 0.0;
    final held = hazed ? pane._heldHaze : pane._held;
    final _Placement placement;
    if (hold != null &&
        held != null &&
        held.texelsPerDp == scale &&
        held.blurSigma >= blurSigma &&
        blurSigma >= held.blurSigma * _heldFrostShare &&
        _encloses(held.slot, needed)) {
      placement = held;
    } else {
      final left = (covered.left * scale).floorToDouble();
      final top = (covered.top * scale).floorToDouble();
      final right = (covered.right * scale).ceilToDouble();
      final bottom = (covered.bottom * scale).ceilToDouble();
      placement = (
        slot: Rect.fromLTRB(
          left / scale,
          top / scale,
          right / scale,
          bottom / scale,
        ),
        texels: Size(right - left, bottom - top),
        texelsPerDp: scale,
        heldFrost: math.max(frost, softness),
        blurSigma: blurSigma,
      );
    }
    if (placement.texels.width <= 0 || placement.texels.height <= 0) {
      pane
        .._held = null
        .._heldHaze = null;
      return false;
    }
    if (hazed) {
      pane._heldHaze = hold == null ? null : placement;
    } else {
      pane._held = hold == null ? null : placement;
    }
    entry
      ..texelsPerDp = placement.texelsPerDp
      ..heldFrost = placement.heldFrost
      ..blurSigma = placement.blurSigma
      ..slot = placement.slot
      ..texels = placement.texels;
    return true;
  }

  ({ui.Image? atlas, bool taken, int kept}) _snapshot(
    int level,
    List<_Behind> members,
  ) {
    // Slots that blur alike lie together, under one layer that blurs them;
    // one that does not blur lies alone, so it is kept or drawn on its own.
    final classes = <Object, List<_Behind>>{};
    for (final entry in members) {
      (classes[entry.blurSigma == 0 ? entry : entry.blurSigma] ??= []).add(
        entry,
      );
    }
    double step(double extent) => (extent / _atlasStep).ceil() * _atlasStep;
    final bands = <_Band>[];
    final bandPlans =
        <({List<_Behind> entries, List<List<_ReplayOp>> entryOps})>[];
    var top = 0.0;
    for (final entries in classes.values) {
      var bottom = 0.0;
      var width = 0.0;
      for (final entry in entries) {
        entry.place = Offset(0, top + bottom) & entry.texels;
        bottom += entry.texels.height;
        width = math.max(width, entry.texels.width);
      }
      final rect = Rect.fromLTWH(0, top, step(width), step(bottom));
      final sigma = entries.first.blurSigma;
      final drawn = <Object?>[sigma, rect.size];
      final entryOps = <List<_ReplayOp>>[];
      for (final entry in entries) {
        final place = entry.place.shift(-rect.topLeft);
        drawn
          ..add(place)
          ..add(entry.slot)
          ..addAll(entry.rootToHost.storage);
        final ops = <_ReplayOp>[];
        entry.veil = _ReplayPlan(drawn, ops, entry, _replayStack).run();
        entryOps.add(ops);
      }
      bands.add((rect: rect, sigma: sigma, drawn: drawn));
      bandPlans.add((entries: entries, entryOps: entryOps));
      top = rect.bottom;
    }
    final size = Size(
      bands.fold(0.0, (width, band) => math.max(width, band.rect.width)),
      top,
    );
    final previous = level < _atlases.length ? _atlases[level] : null;
    final last = previous?.bands ?? const <_Band>[];
    if (bands.isEmpty || size.width <= 0 || size.height <= 0) {
      return (atlas: previous?.image, taken: false, kept: 0);
    }
    if (previous != null &&
        previous.image.width == size.width &&
        previous.image.height == size.height &&
        last.length == bands.length &&
        bands.indexed.every(
          (band) =>
              band.$2.rect == last[band.$1].rect &&
              listEquals(band.$2.drawn, last[band.$1].drawn),
        )) {
      return (atlas: previous.image, taken: false, kept: 0);
    }
    // Skia keeps what an image was drawn from for as long as the image lives,
    // so a capture copied from the last would hold every one before it.
    final carry =
        LiquidGlassHost.debugCarryBandsOverride ??
        ui.ImageFilter.isShaderFilterSupported;
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    var kept = 0;
    for (final (index, band) in bands.indexed) {
      final old = carry
          ? last.where((old) => listEquals(old.drawn, band.drawn)).firstOrNull
          : null;
      if (old != null) {
        canvas.drawImageRect(
          previous!.image,
          old.rect,
          band.rect,
          Paint()
            ..filterQuality = FilterQuality.none
            ..blendMode = BlendMode.src,
        );
        kept++;
      } else {
        final plan = bandPlans[index];
        final bandRecorder = ui.PictureRecorder();
        // Impeller scales a wide blur to what its layer covers (architecture.md).
        final bandCanvas = Canvas(bandRecorder)
          ..drawRect(
            Offset.zero & band.rect.size,
            Paint()
              ..color = Colors.transparent
              ..blendMode = BlendMode.src,
          );
        for (var i = 0; i < plan.entries.length; i++) {
          final entry = plan.entries[i];
          final place = entry.place.shift(-band.rect.topLeft);
          bandCanvas
            ..save()
            ..clipRect(place)
            ..translate(place.left, place.top)
            ..scale(entry.texelsPerDp)
            ..translate(-entry.slot.left, -entry.slot.top)
            ..transform(entry.rootToHost.storage);
          _playReplayOps(bandCanvas, plan.entryOps[i]);
          bandCanvas.restore();
        }
        final picture = bandRecorder.endRecording();
        final sigma = band.sigma;
        canvas
          ..save()
          ..clipRect(band.rect);
        if (sigma > 0) {
          canvas.saveLayer(
            band.rect,
            Paint()..imageFilter = _cachedBlurFilter(sigma, sigma),
          );
        }
        // Impeller filters a layer under the transform current at its
        // restore (flutter-upgrade.md).
        canvas
          ..save()
          ..translate(band.rect.left, band.rect.top)
          ..drawPicture(picture)
          ..restore();
        if (sigma > 0) {
          canvas.restore();
        }
        canvas.restore();
        picture.dispose();
      }
    }
    final picture = recorder.endRecording();
    final image = picture.toImageSync(size.width.toInt(), size.height.toInt());
    picture.dispose();
    if (previous == null) {
      _atlases.add((image: image, bands: bands));
    } else {
      previous.image.dispose();
      _atlases[level] = (image: image, bands: bands);
    }
    return (atlas: image, taken: true, kept: kept);
  }

  void _publish(_Behind entry, ui.Image atlas) {
    entry.pane._captureFrom(
      _pass,
      atlas,
      entry,
      devicePixelRatio,
      identical(entry.root, this) ? BlendMode.srcOver : BlendMode.src,
    );
  }

  static List<double> _mappingOf(_Behind entry, double devicePixelRatio) {
    final storage = entry.toHost.storage;
    final haze = entry.haze;
    return [
      ..._sampling(entry),
      1 / (devicePixelRatio * math.max(storage[0].abs(), storage[5].abs())),
      entry.heldFrost,
      ...haze == null ? _noHaze : _sampling(haze),
      if (haze == null) 0 else entry.style.haze,
      entry.veil.r,
      entry.veil.g,
      entry.veil.b,
      entry.veil.a,
    ];
  }

  static List<double> _sampling(_Behind slot) {
    final pane = slot.pane;
    final storage = slot.toHost.storage;
    final place = slot.place;
    final scale = slot.texelsPerDp;
    final texelsPerPaneX = storage[0] * scale;
    final texelsPerPaneY = storage[5] * scale;
    final originX =
        place.left +
        (storage[0] * pane.rect.left + storage[12] - slot.slot.left) * scale;
    final originY =
        place.top +
        (storage[5] * pane.rect.top + storage[13] - slot.slot.top) * scale;
    return [
      -originX / texelsPerPaneX,
      -originY / texelsPerPaneY,
      1 / texelsPerPaneX,
      1 / texelsPerPaneY,
      place.left + 0.5,
      place.top + 0.5,
      place.right - 0.5,
      place.bottom - 0.5,
    ];
  }
}

typedef _Placement = ({
  Rect slot,
  Size texels,
  double texelsPerDp,
  double heldFrost,
  double blurSigma,
});

typedef _Band = ({Rect rect, double sigma, List<Object?> drawn});

bool _encloses(Rect outer, Rect inner) =>
    outer.left <= inner.left &&
    outer.top <= inner.top &&
    outer.right >= inner.right &&
    outer.bottom >= inner.bottom;

class _Behind {
  _Behind(
    this.pane,
    this.style,
    this.toHost,
    this.root,
    this.rootToHost,
    this.ancestors,
  ) : hazed = false;

  _Behind.hazeOf(_Behind owner)
    : pane = owner.pane,
      style = owner.style,
      toHost = owner.toHost,
      root = owner.root,
      rootToHost = owner.rootToHost,
      ancestors = owner.ancestors,
      hazed = true;

  final _LiquidGlassLayer pane;
  final LiquidGlassStyle style;
  final Matrix4 toHost;

  /// The host, or below it the nearest layer that draws offscreen: a backdrop
  /// filter there would read only that layer's texture.
  final ContainerLayer root;
  final Matrix4 rootToHost;
  final Set<ContainerLayer> ancestors;

  /// Captures the backdrop again for the pane's [LiquidGlassStyle.haze].
  final bool hazed;

  late final Rect device = MatrixUtils.transformRect(toHost, pane.rect);

  /// Where a pane painted before this one would show in what it reads.
  Rect reach = Rect.zero;
  Rect slot = Rect.zero;
  double texelsPerDp = 1;
  double heldFrost = 0;
  double blurSigma = 0;
  Size texels = Size.zero;
  Rect place = Rect.zero;
  int level = 0;
  ui.Image? atlas;
  _Behind? haze;
  Color veil = const Color(0x00000000);
}

final _blurFilterCache = <(int, int, TileMode), ui.ImageFilter>{};

ui.ImageFilter _cachedBlurFilter(
  double sigmaX,
  double sigmaY, {
  TileMode tileMode = TileMode.clamp,
}) {
  final key = ((sigmaX * 1000).round(), (sigmaY * 1000).round(), tileMode);
  final cached = _blurFilterCache[key];
  if (cached != null) {
    return cached;
  }
  if (_blurFilterCache.length >= 32) {
    _blurFilterCache.remove(_blurFilterCache.keys.first);
  }
  final filter = ui.ImageFilter.blur(
    sigmaX: sigmaX,
    sigmaY: sigmaY,
    tileMode: tileMode,
  );
  _blurFilterCache[key] = filter;
  return filter;
}

void _multiplyTranslationInPlace(Matrix4 dst, double dx, double dy) {
  final m = dst.storage;
  m[12] = m[0] * dx + m[4] * dy + m[12];
  m[13] = m[1] * dx + m[5] * dy + m[13];
  m[14] = m[2] * dx + m[6] * dy + m[14];
  m[15] = m[3] * dx + m[7] * dy + m[15];
}

/// Pre-allocated transform stack avoiding per-node [Matrix4] clones during
/// layer tree walks, with a pure-translation fast path for [OffsetLayer].
class _TransformStack {
  final _stack = <Matrix4>[Matrix4.identity()];
  final _scratch = Matrix4.identity();
  int _depth = 0;

  Matrix4 get current => _stack[_depth];

  Matrix4 at(int depth) => _stack[depth];

  void reset(Matrix4 root) {
    _depth = 0;
    _stack[0].setFrom(root);
  }

  Matrix4 _nextSlot() {
    final next = _depth + 1;
    if (next >= _stack.length) {
      _stack.add(Matrix4.identity());
    }
    _depth = next;
    return _stack[next];
  }

  /// Pushes the transform [layer] gives its children, from what it holds now:
  /// [Layer.applyTransform] may answer from the frame before.
  (Offset?, Matrix4?) push(ContainerLayer layer, {bool recordLocal = false}) {
    final parent = _stack[_depth];
    final dst = _nextSlot();
    switch (layer) {
      case TransformLayer(:final transform?, :final offset):
        dst.setFrom(parent);
        if (offset != Offset.zero) {
          _multiplyTranslationInPlace(dst, offset.dx, offset.dy);
        }
        dst.multiply(transform);
        if (!recordLocal) {
          return (null, null);
        }
        final local = offset == Offset.zero
            ? transform
            : (Matrix4.translationValues(offset.dx, offset.dy, 0)
                ..multiply(transform));
        return (null, local);
      case OffsetLayer(:final offset) || LeaderLayer(:final offset):
        dst.setFrom(parent);
        if (offset == Offset.zero) {
          return (null, null);
        }
        _multiplyTranslationInPlace(dst, offset.dx, offset.dy);
        return (offset, null);
      case FollowerLayer(:final firstChild?):
        _scratch.setIdentity();
        layer.applyTransform(firstChild, _scratch);
        dst.setFrom(parent);
        dst.multiply(_scratch);
        return (null, recordLocal ? _scratch.clone() : null);
      default:
        dst.setFrom(parent);
        return (null, null);
    }
  }

  void pop() {
    _depth--;
  }
}

bool _drawsOffscreen(Layer layer) {
  return switch (layer) {
    _LiquidGlassFadeLayer() => false,
    ClipRectLayer(:final clipBehavior) ||
    ClipRRectLayer(:final clipBehavior) ||
    ClipRSuperellipseLayer(:final clipBehavior) ||
    ClipPathLayer(
      :final clipBehavior,
    ) => clipBehavior == Clip.antiAliasWithSaveLayer,
    OpacityLayer(:final alpha) => alpha != null && alpha < 255,
    ColorFilterLayer() ||
    ImageFilterLayer() ||
    ShaderMaskLayer() ||
    BackdropFilterLayer() => true,
    _ => false,
  };
}

sealed class _ReplayOp {
  const _ReplayOp();
}

final class _OpDrawVeil extends _ReplayOp {
  const _OpDrawVeil(this.color);
  final Color color;
}

final class _OpSaveTranslate extends _ReplayOp {
  const _OpSaveTranslate(this.dx, this.dy);
  final double dx;
  final double dy;
}

final class _OpSaveTransform extends _ReplayOp {
  const _OpSaveTransform(this.matrix);
  final Matrix4 matrix;
}

final class _OpSaveLayer extends _ReplayOp {
  const _OpSaveLayer(this.paint);
  final Paint paint;
}

final class _OpClipRect extends _ReplayOp {
  const _OpClipRect(this.rect, this.doAntiAlias);
  final Rect rect;
  final bool doAntiAlias;
}

final class _OpClipRSuperellipse extends _ReplayOp {
  const _OpClipRSuperellipse(this.rse, this.doAntiAlias);
  final RSuperellipse rse;
  final bool doAntiAlias;
}

final class _OpClipPath extends _ReplayOp {
  const _OpClipPath(this.path, this.doAntiAlias);
  final Path path;
  final bool doAntiAlias;
}

final class _OpDrawPicture extends _ReplayOp {
  const _OpDrawPicture(this.picture, this.dx, this.dy);
  final ui.Picture picture;
  final double dx;
  final double dy;
}

final class _OpShaderMask extends _ReplayOp {
  const _OpShaderMask(this.shader, this.maskRect, this.blendMode);
  final ui.Shader shader;
  final Rect maskRect;
  final BlendMode blendMode;
}

final class _OpRestore extends _ReplayOp {
  const _OpRestore(this.count);
  final int count;
}

void _playReplayOps(Canvas canvas, List<_ReplayOp> ops) {
  for (final op in ops) {
    switch (op) {
      case _OpDrawVeil(:final color):
        canvas.drawPaint(Paint()..color = color);
      case _OpSaveTranslate(:final dx, :final dy):
        canvas
          ..save()
          ..translate(dx, dy);
      case _OpSaveTransform(:final matrix):
        canvas
          ..save()
          ..transform(matrix.storage);
      case _OpSaveLayer(:final paint):
        canvas.saveLayer(null, paint);
      case _OpClipRect(:final rect, :final doAntiAlias):
        canvas
          ..save()
          ..clipRect(rect, doAntiAlias: doAntiAlias);
      case _OpClipRSuperellipse(:final rse, :final doAntiAlias):
        canvas
          ..save()
          ..clipRSuperellipse(rse, doAntiAlias: doAntiAlias);
      case _OpClipPath(:final path, :final doAntiAlias):
        canvas
          ..save()
          ..clipPath(path, doAntiAlias: doAntiAlias);
      case _OpDrawPicture(:final picture, :final dx, :final dy):
        if (dx == 0 && dy == 0) {
          canvas.drawPicture(picture);
        } else {
          canvas
            ..save()
            ..translate(dx, dy)
            ..drawPicture(picture)
            ..restore();
        }
      case _OpShaderMask(:final shader, :final maskRect, :final blendMode):
        canvas
          ..translate(maskRect.left, maskRect.top)
          ..drawRect(
            Offset.zero & maskRect.size,
            Paint()
              ..shader = shader
              ..blendMode = blendMode,
          );
      case _OpRestore(:final count):
        for (var index = 0; index < count; index++) {
          canvas.restore();
        }
    }
  }
}

/// Collects the signature and draw commands for what a pane's root holds below
/// the pane without creating a [ui.PictureRecorder] until a band misses cache.
class _ReplayPlan {
  _ReplayPlan(this.drawn, this.ops, this.entry, this._stack);

  final List<Object?> drawn;
  final List<_ReplayOp> ops;
  final _Behind entry;
  final _TransformStack _stack;

  // A layer's effects are applied only once something under it draws.
  final _entered = <(ContainerLayer, Offset?, Matrix4?, bool)>[];
  final _saves = <int>[];

  Color? _veil;

  /// Collects the slot, answering the veil left for the shader to lay over it.
  Color run() {
    _stack.reset(entry.rootToHost);
    _walk(entry.root, root: true);
    return _veil ?? const Color(0x00000000);
  }

  bool _walk(ContainerLayer layer, {required bool root}) {
    if (!root && !entry.ancestors.contains(layer) && !_mayShow(layer)) {
      return false;
    }
    final (translation, matrix) = _stack.push(layer, recordLocal: true);
    _entered.add((layer, translation, matrix, root));
    var reached = false;
    for (Layer? child = layer.firstChild; child != null && !reached;) {
      switch (child) {
        case _ when identical(child, entry.pane):
          reached = true;
        case final _LiquidGlassLayer pane
            when pane._capturedPass == _LiquidGlassHostLayer._pass:
          if (pane._captured case final picture? when _shows(pane.rect)) {
            _draw(picture);
          }
        case final PictureLayer recorded:
          if (recorded.picture case final picture?
              when _shows(recorded.canvasBounds.inflate(_overflow))) {
            _draw(picture);
          }
        case final _LiquidGlassVeilLayer veil when _liesEvenly(veil):
          final under = _veil;
          _veil = under == null
              ? veil.color
              : Color.alphaBlend(veil.color, under);
        case final ContainerLayer container:
          reached = _walk(container, root: false);
      }
      child = child.nextSibling;
    }
    _leave();
    _stack.pop();
    return reached;
  }

  bool _mayShow(ContainerLayer layer) {
    if (layer is OpacityLayer && layer.alpha == 0) {
      return false;
    }
    final clip = layer.describeClipBounds();
    return clip == null || _shows(clip);
  }

  bool _shows(Rect bounds) =>
      MatrixUtils.transformRect(_stack.current, bounds).overlaps(entry.slot);

  bool _liesEvenly(_LiquidGlassVeilLayer veil) {
    final toHost = _stack.current;
    final m = toHost.storage;
    if (m[1] != 0 ||
        m[4] != 0 ||
        m[3] != 0 ||
        m[7] != 0 ||
        !_encloses(MatrixUtils.transformRect(toHost, veil.rect), entry.slot)) {
      return false;
    }
    for (final (index, (layer, _, _, root)) in _entered.indexed) {
      final clip = layer.describeClipBounds();
      if (!root && _effectOf(layer) != null ||
          clip != null &&
              !_encloses(
                MatrixUtils.transformRect(_stack.at(index + 1), clip),
                entry.slot,
              )) {
        return false;
      }
    }
    return true;
  }

  void _draw(ui.Picture picture) {
    // What the canvas has applied so far lay over the veil too, and neither
    // tints nor cuts it.
    if (_veil case final veil?) {
      ops.add(_OpDrawVeil(veil));
      drawn.add(veil);
      _veil = null;
    }
    while (_saves.length < _entered.length) {
      _saves.add(_apply(_entered[_saves.length]));
    }
    final shift = _wholeTexelShift();
    ops.add(_OpDrawPicture(picture, shift.dx, shift.dy));
    drawn.add(picture);
  }

  Offset _wholeTexelShift() {
    final m = _stack.current.storage;
    if (m[1] != 0 || m[4] != 0 || m[3] != 0 || m[7] != 0) {
      return Offset.zero;
    }
    final scale = entry.texelsPerDp;
    double by(double translation, double stretch) {
      final texels = translation * scale;
      return stretch == 0
          ? 0
          : (texels.roundToDouble() - texels) / (scale * stretch);
    }

    return Offset(by(m[12], m[0]), by(m[13], m[5]));
  }

  int _apply((ContainerLayer, Offset?, Matrix4?, bool) entered) {
    final (layer, translation, matrix, root) = entered;
    var saves = 0;
    if (translation != null) {
      ops.add(_OpSaveTranslate(translation.dx, translation.dy));
      drawn.add(translation);
      saves++;
    } else if (matrix != null) {
      ops.add(_OpSaveTransform(matrix));
      drawn.addAll(matrix.storage);
      saves++;
    }
    final effect = root ? null : _effectOf(layer);
    if (effect case (final paint, final key)?) {
      ops.add(_OpSaveLayer(paint));
      drawn
        ..add(layer.runtimeType)
        ..add(key);
      saves++;
    }
    if (_clip(layer)) {
      saves++;
    }
    return saves;
  }

  static (Paint, Object?)? _effectOf(ContainerLayer layer) => switch (layer) {
    OpacityLayer(:final alpha?) when alpha < 255 => (
      Paint()..color = Color.fromARGB(alpha, 0, 0, 0),
      alpha,
    ),
    ColorFilterLayer(:final colorFilter?) => (
      Paint()..colorFilter = colorFilter,
      colorFilter,
    ),
    ImageFilterLayer(:final imageFilter?) => (
      Paint()..imageFilter = imageFilter,
      imageFilter,
    ),
    ShaderMaskLayer(:final shader) => (Paint(), shader),
    _ => null,
  };

  bool _clip(ContainerLayer layer) {
    final Object clip;
    switch (layer) {
      case ClipRectLayer(:final clipRect?, :final clipBehavior)
          when clipBehavior != Clip.none:
        ops.add(_OpClipRect(clipRect, clipBehavior != Clip.hardEdge));
        clip = clipRect;
      case ClipRSuperellipseLayer(
            :final clipRSuperellipse?,
            :final clipBehavior,
          )
          when clipBehavior != Clip.none:
        ops.add(
          _OpClipRSuperellipse(
            clipRSuperellipse,
            clipBehavior != Clip.hardEdge,
          ),
        );
        clip = clipRSuperellipse;
      case ClipPathLayer(:final clipPath?, :final clipBehavior)
          when clipBehavior != Clip.none:
        ops.add(_OpClipPath(clipPath, clipBehavior != Clip.hardEdge));
        clip = clipPath;
      default:
        // Lib clips to no rounded rect, so one a package draws clips by its
        // bounds here.
        final bounds = layer.describeClipBounds();
        if (bounds == null) {
          return false;
        }
        ops.add(_OpClipRect(bounds, true));
        clip = bounds;
    }
    drawn.add(clip);
    return true;
  }

  void _leave() {
    final (layer, _, _, root) = _entered.removeLast();
    if (_saves.length <= _entered.length) {
      return;
    }
    final saves = _saves.removeLast();
    if (layer case ShaderMaskLayer(
      :final shader?,
      :final maskRect?,
      :final blendMode?,
    ) when !root) {
      ops.add(_OpShaderMask(shader, maskRect, blendMode));
      drawn
        ..add(maskRect)
        ..add(blendMode);
    }
    if (saves > 0) {
      ops.add(_OpRestore(saves));
    }
    drawn.add(saves);
  }
}
