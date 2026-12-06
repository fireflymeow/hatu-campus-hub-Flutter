// Derived from chen08209/FlClash (GPL-3.0): lib/widgets/palette.dart、lib/views/theme.dart、lib/views/theme_preview.dart（已修改）

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart'
    show ValueListenable, clampDouble, listEquals;
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:hatucampushub/l10n/l10n.dart';
import 'package:hatucampushub/ui/icons/icons.dart';
import 'package:hatucampushub/ui/motion/reducible_animated_size.dart';
import 'package:hatucampushub/ui/page/page_scaffold.dart';
import 'package:prism_ui/hct/hct.dart';
import 'package:prism_ui/prism_ui.dart';

const _trackHeight = 20.0;
const _thumbRadius = 14.0;
const _thumbRingWidth = 3.0;
const _padCorner = AppCorner.sm;

enum _PaletteMode { grid, spectrum, sliders }

/// 主题色彩圆点调色板：首项为默认品牌色（带吸管角标），其后为预设与自定义颜色，尾部为 `+` 新增按钮。
class ThemeColorSwatches extends StatelessWidget {
  const ThemeColorSwatches({
    super.key,
    required this.colors,
    required this.selected,
    required this.defaultColor,
    required this.onSelect,
    required this.onEdit,
    required this.onDelete,
    required this.onAdd,
  });

  static const double _minGap = 6;
  static const double _inset = 16 - (_ColorSwatch.size - _ColorSwatch.dot) / 2;

  final List<int?> colors;
  final int? selected;
  final Color defaultColor;
  final ValueChanged<int?> onSelect;
  final ValueChanged<int> onEdit;
  final ValueChanged<int> onDelete;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final level = context.raisedSurfaceLevel;
    return Container(
      padding: const EdgeInsets.all(_inset),
      decoration: ShapeDecoration(
        color: level.colorOf(colorScheme),
        shape: AppShape.xl,
      ),
      child: SurfaceScope(
        level: level,
        child: LayoutBuilder(
          builder: (_, constraints) {
            const cell = _ColorSwatch.size;
            final width = constraints.maxWidth;
            final columns = math.max(
              1,
              ((width + _minGap) / (cell + _minGap)).floor(),
            );
            final gap = columns > 1
                ? ((width - columns * cell) / (columns - 1)).floorToDouble()
                : 0.0;
            return Wrap(
              spacing: gap,
              runSpacing: gap,
              children: [
                for (final color in colors)
                  _ColorSwatch(
                    color: color == null ? null : Color(color),
                    defaultColor: defaultColor,
                    isSelected: color == selected,
                    label: color == null
                        ? context.l10n.colorPaletteDefaultThemeColor
                        : Color(color).hex,
                    onPressed: () => onSelect(color),
                    menuItems: color == null
                        ? null
                        : [
                            PopupMenuItem(
                              glyph: AppGlyphs.edit,
                              label: context.l10n.colorPaletteEditAction,
                              onPressed: () => onEdit(color),
                            ),
                            PopupMenuItem(
                              danger: true,
                              glyph: AppGlyphs.delete,
                              label: context.l10n.colorPaletteDeleteAction,
                              onPressed: () => onDelete(color),
                            ),
                          ],
                  ),
                _AddColorButton(onPressed: onAdd),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _ColorSwatch extends StatelessWidget {
  const _ColorSwatch({
    required this.color,
    required this.defaultColor,
    required this.isSelected,
    required this.label,
    required this.onPressed,
    this.menuItems,
  });

  static const double size = 44;
  static const double dot = 32;
  static const double _ring = 2.5;
  static const _duration = Duration(milliseconds: 200);
  static const double _badge = 20;

  final Color? color;
  final Color defaultColor;
  final bool isSelected;
  final String label;
  final VoidCallback onPressed;
  final List<PopupMenuItem>? menuItems;

  @override
  Widget build(BuildContext context) {
    final fill = color ?? defaultColor;
    final selected = isSelected;
    final check = ThemeData.estimateBrightnessForColor(fill) == Brightness.dark
        ? Colors.white
        : Colors.black;
    final swatch = SizedBox.square(
      dimension: size,
      child: PressSurface(
        fill: Colors.transparent,
        shape: AppShape.circle,
        ringStandsOff: selected,
        selected: selected,
        childFills: true,
        onPressed: onPressed,
        child: Semantics(
          button: true,
          selected: selected,
          label: label,
          child: Stack(
            alignment: Alignment.center,
            children: [
              AnimatedOpacity(
                opacity: selected ? 1 : 0,
                duration: context.motionDuration(_duration),
                child: DecoratedBox(
                  decoration: ShapeDecoration(
                    shape: AppShape.circle.copyWith(
                      side: BorderSide(color: fill, width: _ring),
                    ),
                  ),
                  child: const SizedBox.expand(),
                ),
              ),
              SizedBox.square(
                dimension: dot,
                child: DecoratedBox(
                  decoration: ShapeDecoration(
                    color: fill,
                    shape: AppShape.circle,
                  ),
                ),
              ),
              if (color == null)
                const Positioned(
                  right: 0,
                  bottom: 0,
                  child: _EyedropperBadge(size: _badge),
                ),
              AnimatedScale(
                scale: selected ? 1 : 0,
                duration: context.motionDuration(_duration),
                curve: Curves.easeOutBack,
                child: GlyphIcon(
                  AppGlyphs.check,
                  size: 18,
                  fill: 1,
                  color: check,
                ),
              ),
            ],
          ),
        ),
      ),
    );
    final items = menuItems;
    if (items == null) {
      return swatch;
    }
    return ContextMenuRegion(menuItems: items, child: swatch);
  }
}

class _EyedropperBadge extends StatelessWidget {
  const _EyedropperBadge({required this.size});

  static const double _gap = 2;

  final double size;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    return Container(
      width: size,
      height: size,
      padding: const EdgeInsets.all(_gap),
      decoration: ShapeDecoration(
        color: context.surfaceLevel.colorOf(colorScheme),
        shape: AppShape.circle,
      ),
      child: DecoratedBox(
        decoration: ShapeDecoration(
          color: context.raisedSurfaceLevel.colorOf(colorScheme),
          shape: AppShape.circle,
        ),
        child: Center(
          child: GlyphIcon(
            AppGlyphs.eyedropper,
            size: size - _gap * 2 - 4,
            color: colorScheme.onSurface,
          ),
        ),
      ),
    );
  }
}

class _AddColorButton extends StatelessWidget {
  const _AddColorButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    return Tooltip(
      message: context.l10n.colorPaletteAddCustomTooltip,
      child: SizedBox.square(
        dimension: _ColorSwatch.size,
        child: PressSurface(
          fill: Colors.transparent,
          shape: AppShape.circle,
          childFills: true,
          onPressed: onPressed,
          child: Center(
            child: Container(
              width: _ColorSwatch.dot,
              height: _ColorSwatch.dot,
              decoration: ShapeDecoration(
                color: context.raisedSurfaceLevel.colorOf(colorScheme),
                shape: AppShape.circle,
              ),
              child: GlyphIcon(
                AppGlyphs.add,
                size: 20,
                color: colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 自定义颜色弹窗（仿 FlClash）：顶部 Hex 输入，下方支持网格 / 光谱 / 滑块。
class CustomColorSheet extends StatefulWidget {
  const CustomColorSheet({
    super.key,
    required this.initialColor,
    required this.onConfirmed,
  });

  final Color initialColor;

  /// 在弹窗关闭动画完成后回调，避免整页重绘阻塞退出动画。
  final ValueChanged<int> onConfirmed;

  @override
  State<CustomColorSheet> createState() => _CustomColorSheetState();
}

class _CustomColorSheetState extends State<CustomColorSheet> {
  late final _controller = ValueNotifier<Color>(widget.initialColor);

  void _confirm() {
    final color = _controller.value.toARGB32();
    final onConfirmed = widget.onConfirmed;
    final route = ModalRoute.of(context);
    if (route != null) {
      unawaited(route.completed.whenComplete(() => onConfirmed(color)));
    } else {
      onConfirmed(color);
    }
    Navigator.of(context).pop();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final gestureInsets = MediaQuery.systemGestureInsetsOf(context);
    return PageScaffold(
      title: context.l10n.colorPaletteCustomTitle,
      primaryAction: IconButtonData(
        glyph: AppGlyphs.check,
        tooltip: context.l10n.colorPaletteConfirmTooltip,
        onPressed: _confirm,
      ),
      body: Builder(
        builder: (context) => ListView(
          padding: EdgeInsets.fromLTRB(
            math.max(16, gestureInsets.left),
            context.contentTopPadding,
            math.max(16, gestureInsets.right),
            20 + context.bottomInset,
          ),
          children: [
            _CustomColorHexInput(
              colorListenable: _controller,
              onChanged: (next) => _controller.value = next,
            ),
            const SizedBox(height: 16),
            ColorPalette(controller: _controller),
          ],
        ),
      ),
    );
  }
}

/// Hex 输入行左侧的实时颜色预览块。
class HexColorPreview extends StatelessWidget {
  const HexColorPreview({super.key, required this.color});

  static const double size = 36;

  final Color color;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      image: true,
      label: context.l10n.settingsAppearanceColorPreview,
      child: SizedBox.square(
        dimension: size,
        child: DecoratedBox(
          decoration: ShapeDecoration(
            color: color,
            shape: AppShape.sm.copyWith(
              side: BorderSide(
                color: context.colorScheme.outlineVariant.withValues(
                  alpha: 0.6,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CustomColorHexInput extends StatelessWidget {
  const _CustomColorHexInput({
    required this.colorListenable,
    required this.onChanged,
  });

  final ValueListenable<Color> colorListenable;
  final ValueChanged<Color> onChanged;

  @override
  Widget build(BuildContext context) {
    final level = context.raisedSurfaceLevel;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: ShapeDecoration(
        color: level.colorOf(context.colorScheme),
        shape: AppShape.xl,
      ),
      child: SurfaceScope(
        level: level,
        child: ValueListenableBuilder<Color>(
          valueListenable: colorListenable,
          builder: (_, color, _) => Row(
            children: [
              HexColorPreview(color: color),
              const SizedBox(width: 12),
              Expanded(
                child: HexColorField(color: color, onChanged: onChanged),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 三模式调色盘：网格（12×10 HCT）、光谱（2D HSL）、滑块（色相 / 饱和度 / 明度）。
class ColorPalette extends StatefulWidget {
  const ColorPalette({super.key, required this.controller});

  final ValueNotifier<Color> controller;

  @override
  State<ColorPalette> createState() => _ColorPaletteState();
}

class _ColorPaletteState extends State<ColorPalette> {
  var _mode = _PaletteMode.grid;
  late HSVColor _hsv = HSVColor.fromColor(widget.controller.value);

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_syncHsv);
  }

  @override
  void didUpdateWidget(ColorPalette oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_syncHsv);
      widget.controller.addListener(_syncHsv);
      _syncHsv();
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_syncHsv);
    super.dispose();
  }

  void _syncHsv() {
    if (_hsv.toColor() != widget.controller.value) {
      setState(() => _hsv = HSVColor.fromColor(widget.controller.value));
    }
  }

  void _pick(Color color) => widget.controller.value = color;

  void _pickHsv(HSVColor hsv) {
    setState(() => _hsv = hsv);
    widget.controller.value = hsv.toColor();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SegmentedControl<_PaletteMode>(
          segments: [
            (_PaletteMode.grid, context.l10n.colorPaletteModeGrid),
            (_PaletteMode.spectrum, context.l10n.colorPaletteModeSpectrum),
            (_PaletteMode.sliders, context.l10n.colorPaletteModeSliders),
          ],
          value: _mode,
          onChanged: (mode) => setState(() => _mode = mode),
        ),
        const SizedBox(height: 16),
        ReducibleAnimatedSize(
          duration: midDuration,
          child: ValueListenableBuilder<Color>(
            valueListenable: widget.controller,
            builder: (_, color, _) => switch (_mode) {
              _PaletteMode.grid => _ColorGrid(color: color, onPicked: _pick),
              _PaletteMode.spectrum => _Spectrum(color: color, onPicked: _pick),
              _PaletteMode.sliders => _HsvSliders(
                hsv: _hsv,
                onChanged: _pickHsv,
              ),
            },
          ),
        ),
      ],
    );
  }
}

class _ColorGrid extends StatelessWidget {
  const _ColorGrid({required this.color, required this.onPicked});

  static const _hues = [
    230.0,
    262.0,
    285.0,
    310.0,
    340.0,
    20.0,
    40.0,
    60.0,
    80.0,
    100.0,
    120.0,
    145.0,
  ];
  static const _tones = [25.0, 33.0, 41.0, 49.0, 57.0, 65.0, 73.0, 81.0, 89.0];

  static final List<List<Color>> _rows = [
    [
      for (var column = 0; column < _hues.length; column++)
        Color(Hct.from(0, 0, 100 - column * 100 / (_hues.length - 1)).toInt()),
    ],
    for (final tone in _tones)
      [for (final hue in _hues) Color(Hct.from(hue, 200, tone).toInt())],
  ];

  final Color color;
  final ValueChanged<Color> onPicked;

  @override
  Widget build(BuildContext context) {
    final columns = _hues.length;
    final rows = _rows.length;
    return AspectRatio(
      aspectRatio: columns / rows,
      child: _PickArea(
        onPicked: (position, size) {
          final column = (position.dx / size.width * columns).floor();
          final row = (position.dy / size.height * rows).floor();
          onPicked(_rows[row.clamp(0, rows - 1)][column.clamp(0, columns - 1)]);
        },
        child: CustomPaint(
          painter: _GridPainter(rows: _rows, selected: color),
        ),
      ),
    );
  }
}

class _GridPainter extends CustomPainter {
  const _GridPainter({required this.rows, required this.selected});

  final List<List<Color>> rows;
  final Color selected;

  @override
  void paint(Canvas canvas, Size size) {
    final cellWidth = size.width / rows.first.length;
    final cellHeight = size.height / rows.length;
    canvas.save();
    canvas.clipRSuperellipse(
      RSuperellipse.fromRectAndRadius(
        Offset.zero & size,
        const Radius.circular(_padCorner),
      ),
    );
    final paint = Paint()..isAntiAlias = false;
    Rect? selectedCell;
    for (var row = 0; row < rows.length; row++) {
      for (var column = 0; column < rows[row].length; column++) {
        final cell = Rect.fromLTWH(
          column * cellWidth,
          row * cellHeight,
          cellWidth,
          cellHeight,
        );
        final color = rows[row][column];
        canvas.drawRect(cell, paint..color = color);
        if (color == selected) {
          selectedCell = cell;
        }
      }
    }
    if (selectedCell != null) {
      final light =
          ThemeData.estimateBrightnessForColor(selected) == Brightness.dark;
      canvas.drawRSuperellipse(
        RSuperellipse.fromRectAndRadius(
          selectedCell.deflate(_thumbRingWidth / 2),
          const Radius.circular(AppCorner.xs),
        ),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = _thumbRingWidth
          ..color = light ? Colors.white : Colors.black,
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_GridPainter oldDelegate) =>
      oldDelegate.selected != selected || oldDelegate.rows != rows;
}

class _Spectrum extends StatefulWidget {
  const _Spectrum({required this.color, required this.onPicked});

  final Color color;
  final ValueChanged<Color> onPicked;

  @override
  State<_Spectrum> createState() => _SpectrumState();
}

class _SpectrumState extends State<_Spectrum> {
  ({Offset position, Color color})? _picked;

  Offset _positionOf(Color color) {
    final picked = _picked;
    if (picked != null && picked.color == color) {
      return picked.position;
    }
    final hsl = HSLColor.fromColor(color);
    return Offset(hsl.hue / 360, 1 - hsl.lightness);
  }

  void _handlePicked(Offset position, Size size) {
    final fraction = Offset(
      position.dx / size.width,
      position.dy / size.height,
    );
    final color = HSLColor.fromAHSL(
      1,
      clampDouble(fraction.dx * 360, 0, 359.99),
      1,
      1 - fraction.dy,
    ).toColor();
    _picked = (position: fraction, color: color);
    widget.onPicked(color);
  }

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: 6 / 5,
      child: _PickArea(
        onPicked: _handlePicked,
        child: CustomPaint(
          painter: _SpectrumPainter(
            color: widget.color,
            position: _positionOf(widget.color),
          ),
        ),
      ),
    );
  }
}

class _SpectrumPainter extends CustomPainter {
  const _SpectrumPainter({required this.color, required this.position});

  static final _hues = [
    for (var hue = 0; hue <= 360; hue += 60)
      HSLColor.fromAHSL(1, hue % 360, 1, 0.5).toColor(),
  ];

  final Color color;
  final Offset position;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final shape = RSuperellipse.fromRectAndRadius(
      rect,
      const Radius.circular(_padCorner),
    );
    canvas.drawRSuperellipse(
      shape,
      Paint()..shader = LinearGradient(colors: _hues).createShader(rect),
    );
    canvas.drawRSuperellipse(
      shape,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Colors.white,
            Color(0x00FFFFFF),
            Color(0x00000000),
            Colors.black,
          ],
          stops: [0, 0.5, 0.5, 1],
        ).createShader(rect),
    );
    _paintColorThumb(
      canvas,
      Offset(position.dx * size.width, position.dy * size.height),
      _thumbRadius,
      color,
    );
  }

  @override
  bool shouldRepaint(_SpectrumPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.position != position;
}

class _ImmediatePanGestureRecognizer extends PanGestureRecognizer {
  _ImmediatePanGestureRecognizer({super.debugOwner});

  @override
  void addAllowedPointer(PointerDownEvent event) {
    super.addAllowedPointer(event);
    resolve(GestureDisposition.accepted);
  }
}

class _PickArea extends StatelessWidget {
  const _PickArea({required this.onPicked, required this.child});

  final void Function(Offset position, Size size) onPicked;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (_, constraints) {
        final size = constraints.biggest;
        void pick(Offset position) => onPicked(
          Offset(
            clampDouble(position.dx, 0, size.width),
            clampDouble(position.dy, 0, size.height),
          ),
          size,
        );
        return MouseRegion(
          cursor: SystemMouseCursors.click,
          child: RawGestureDetector(
            behavior: HitTestBehavior.opaque,
            gestures: {
              _ImmediatePanGestureRecognizer:
                  GestureRecognizerFactoryWithHandlers<
                    _ImmediatePanGestureRecognizer
                  >(
                    () => _ImmediatePanGestureRecognizer(debugOwner: this),
                    (recognizer) => recognizer
                      ..onDown = ((details) => pick(details.localPosition))
                      ..onUpdate = ((details) => pick(details.localPosition)),
                  ),
            },
            child: child,
          ),
        );
      },
    );
  }
}

class _HsvSliders extends StatelessWidget {
  const _HsvSliders({required this.hsv, required this.onChanged});

  static final _hues = [
    for (var hue = 0; hue <= 360; hue += 60)
      HSVColor.fromAHSV(1, hue % 360, 1, 1).toColor(),
  ];

  final HSVColor hsv;
  final ValueChanged<HSVColor> onChanged;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final color = hsv.toColor();
    final level = context.raisedSurfaceLevel;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
      decoration: ShapeDecoration(
        color: level.colorOf(colorScheme),
        shape: AppShape.xl,
      ),
      child: SurfaceScope(
        level: level,
        child: Column(
          spacing: 20,
          children: [
            _LabeledSlider(
              label: context.l10n.colorPaletteHue,
              value: '${hsv.hue.round()}°',
              slider: _GradientSlider(
                value: hsv.hue,
                max: 360,
                thumbColor: hsv.withSaturation(1).withValue(1).toColor(),
                colors: _hues,
                onChanged: (value) => onChanged(hsv.withHue(value)),
              ),
            ),
            _LabeledSlider(
              label: context.l10n.colorPaletteSaturation,
              value: '${(hsv.saturation * 100).round()}%',
              slider: _GradientSlider(
                value: hsv.saturation,
                max: 1,
                thumbColor: color,
                colors: [
                  hsv.withSaturation(0).toColor(),
                  hsv.withSaturation(1).toColor(),
                ],
                onChanged: (value) => onChanged(hsv.withSaturation(value)),
              ),
            ),
            _LabeledSlider(
              label: context.l10n.colorPaletteValue,
              value: '${(hsv.value * 100).round()}%',
              slider: _GradientSlider(
                value: hsv.value,
                max: 1,
                thumbColor: color,
                colors: [
                  hsv.withValue(0).toColor(),
                  hsv.withValue(1).toColor(),
                ],
                onChanged: (value) => onChanged(hsv.withValue(value)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LabeledSlider extends StatelessWidget {
  const _LabeledSlider({
    required this.label,
    required this.value,
    required this.slider,
  });

  final String label;
  final String value;
  final Widget slider;

  @override
  Widget build(BuildContext context) {
    final style = AppTextStyle.subheadline
        .of(context)
        .copyWith(color: context.colorScheme.onSurfaceVariant);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 10,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: AppTextStyle.subheadline
                    .of(context, emphasized: true)
                    .copyWith(color: context.colorScheme.onSurfaceVariant),
              ),
            ),
            Text(
              value,
              style: style.copyWith(
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
        slider,
      ],
    );
  }
}

class _GradientSlider extends StatelessWidget {
  const _GradientSlider({
    required this.value,
    required this.max,
    required this.thumbColor,
    required this.colors,
    required this.onChanged,
  });

  final double value;
  final double max;
  final Color thumbColor;
  final List<Color> colors;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    return Slider(
      shape: _GradientSliderShape(
        colors: colors,
        outlineColor: context.colorScheme.outlineVariant,
        thumbColor: thumbColor,
      ),
      value: value,
      min: 0,
      max: max,
      onChanged: onChanged,
    );
  }
}

class _GradientSliderShape extends SliderShape {
  const _GradientSliderShape({
    required this.colors,
    required this.outlineColor,
    required this.thumbColor,
  });

  final List<Color> colors;
  final Color outlineColor;
  final Color thumbColor;

  @override
  double get height => _thumbRadius * 2;

  @override
  double get thumbInset => _thumbRadius;

  @override
  void paint(
    Canvas canvas,
    Size size, {
    required double value,
    required double activation,
    required bool enabled,
    required int? divisions,
    required TextDirection textDirection,
  }) {
    final top = (size.height - _trackHeight) / 2;
    final rect = Rect.fromLTWH(0, top, size.width, _trackHeight);
    final shape = RSuperellipse.fromRectAndRadius(
      rect,
      const Radius.circular(AppCorner.full),
    );
    canvas.drawRSuperellipse(
      shape,
      Paint()
        ..shader = LinearGradient(colors: colors).createShader(
          Rect.fromLTWH(
            _thumbRadius,
            top,
            size.width - _thumbRadius * 2,
            _trackHeight,
          ),
        ),
    );
    canvas.drawRSuperellipse(
      shape,
      Paint()
        ..color = outlineColor.withValues(alpha: 0.6)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1,
    );
    final travel = size.width - _thumbRadius * 2;
    final t = textDirection == TextDirection.ltr ? value : 1 - value;
    _paintColorThumb(
      canvas,
      Offset(_thumbRadius + travel * t, size.height / 2),
      _thumbRadius + activation * 2,
      thumbColor,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is _GradientSliderShape &&
      listEquals(other.colors, colors) &&
      other.outlineColor == outlineColor &&
      other.thumbColor == thumbColor;

  @override
  int get hashCode =>
      Object.hash(Object.hashAll(colors), outlineColor, thumbColor);
}

void _paintColorThumb(
  Canvas canvas,
  Offset center,
  double radius,
  Color color,
) {
  canvas.drawCircle(
    center.translate(0, 1),
    radius,
    Paint()
      ..color = Colors.black.withValues(alpha: 0.28)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.5),
  );
  canvas.drawCircle(center, radius, Paint()..color = Colors.white);
  canvas.drawCircle(center, radius - _thumbRingWidth, Paint()..color = color);
}

/// 6 位十六进制颜色输入框（与外部颜色实时双向同步）。
class HexColorField extends StatefulWidget {
  const HexColorField({
    super.key,
    required this.color,
    required this.onChanged,
  });

  final Color color;
  final ValueChanged<Color> onChanged;

  @override
  State<HexColorField> createState() => _HexColorFieldState();
}

class _HexColorFieldState extends State<HexColorField> {
  static const _length = 6;

  late final _controller = TextEditingController(text: _digitsOf(widget.color));

  static String _digitsOf(Color color) => color.hex.substring(1);

  static Color? _parse(String text) => text.length == _length
      ? Color(0xFF000000 | int.parse(text, radix: 16))
      : null;

  @override
  void didUpdateWidget(HexColorField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.color != oldWidget.color &&
        _parse(_controller.text) != widget.color) {
      final digits = _digitsOf(widget.color);
      _controller.value = TextEditingValue(
        text: digits,
        selection: TextSelection.collapsed(offset: digits.length),
      );
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FilledInputTheme(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: TextField(
        controller: _controller,
        autocorrect: false,
        textCapitalization: TextCapitalization.characters,
        style: const TextStyle(fontFeatures: [FontFeature.tabularFigures()]),
        decoration: InputDecoration(
          hintText: context.l10n.colorPaletteHexHint,
          prefixText: '#',
        ),
        inputFormatters: [
          FilteringTextInputFormatter.allow(RegExp('[0-9a-fA-F]')),
          LengthLimitingTextInputFormatter(_length),
          TextInputFormatter.withFunction(
            (_, value) => value.copyWith(text: value.text.toUpperCase()),
          ),
        ],
        onChanged: (text) {
          final color = _parse(text);
          if (color != null) {
            widget.onChanged(color);
          }
        },
      ),
    );
  }
}
