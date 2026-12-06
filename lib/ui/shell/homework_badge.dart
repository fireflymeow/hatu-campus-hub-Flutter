import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:hatucampushub/ui/icons/icons.dart';
import 'package:prism_ui/prism_ui.dart';

class HomeworkBadge extends StatefulWidget {
  const HomeworkBadge({
    super.key,
    required this.visible,
    required this.glyph,
    this.label,
    this.navigationAnchor,
    required this.child,
  });

  final Glyph glyph;
  final bool visible;
  final String? label;
  final GlobalKey? navigationAnchor;
  final Widget child;

  @override
  State<HomeworkBadge> createState() => _HomeworkBadgeState();
}

class _IconCache {
  final icons = <RenderBox>[];
  bool dirty = true;

  void invalidate() {
    dirty = true;
  }

  void clear() {
    icons.clear();
    dirty = true;
  }
}

class _HomeworkBadgeState extends State<HomeworkBadge> {
  final _paintKey = GlobalKey();
  final _scroll = ValueNotifier(0);
  final _cache = _IconCache();

  @override
  void didUpdateWidget(HomeworkBadge oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.glyph != widget.glyph ||
        oldWidget.navigationAnchor != widget.navigationAnchor ||
        !widget.visible) {
      _cache.clear();
    } else if (!identical(oldWidget.child, widget.child) ||
        oldWidget.visible != widget.visible) {
      _cache.invalidate();
    }
  }

  bool _onSidebarNotification(Notification notification) {
    final source = switch (notification) {
      ScrollUpdateNotification(:final context) => context,
      ScrollMetricsNotification(:final context) => context,
      _ => null,
    };
    final sidebar = widget.navigationAnchor?.currentContext?.widget;
    if (source == null ||
        sidebar == null ||
        source.findAncestorWidgetOfExactType<NavigationSidebar>() != sidebar) {
      return false;
    }
    // OverlayPortal 展开时会创建第二个滚动视口与对应图标。
    if (notification is ScrollMetricsNotification) _cache.clear();
    _scroll.value++;
    return false;
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final paint = CustomPaint(
      key: _paintKey,
      foregroundPainter: !widget.visible
          ? null
          : _BadgePainter(
              _paintKey,
              widget.navigationAnchor,
              widget.glyph,
              context.colorScheme.error,
              Directionality.of(context),
              _cache,
              _scroll,
            ),
      child: widget.child,
    );
    return Semantics(
      label: widget.visible ? widget.label : null,
      child: widget.navigationAnchor == null
          ? paint
          : NotificationListener<Notification>(
              onNotification: widget.visible ? _onSidebarNotification : null,
              child: paint,
            ),
    );
  }
}

class _BadgePainter extends CustomPainter {
  _BadgePainter(
    this.anchor,
    this.navigationAnchor,
    this.glyph,
    this.color,
    this.direction,
    this.cache,
    Listenable repaint,
  ) : super(repaint: repaint);

  final GlobalKey anchor;
  final GlobalKey? navigationAnchor;
  final Glyph glyph;
  final Color color;
  final TextDirection direction;
  final _IconCache cache;

  void _findIcons(Element element, List<RenderBox> found) {
    if (element.widget case AnimatedGlyph(glyph: final icon)
        when icon == glyph) {
      final box = element.findRenderObject();
      if (box is RenderBox) found.add(box);
      return;
    }
    element.visitChildren((child) => _findIcons(child, found));
  }

  void _syncIcons(BuildContext source) {
    final icons = cache.icons;
    final found = <RenderBox>[];
    source.visitChildElements((element) => _findIcons(element, found));
    var stale = found.length != icons.length;
    if (!stale) {
      for (var i = 0; i < found.length; i++) {
        if (!identical(found[i], icons[i])) {
          stale = true;
          break;
        }
      }
    }
    if (stale) {
      icons
        ..clear()
        ..addAll(found);
    }
    cache.dirty = false;
  }

  Rect? _visibleBounds(RenderBox box, RenderObject host, Size size) {
    if (!box.hasSize) return null;
    final bounds = MatrixUtils.transformRect(
      box.getTransformTo(host),
      Offset.zero & box.size,
    );
    RenderObject? ancestor = box.parent;
    while (ancestor != null && ancestor != host) {
      if (ancestor is RenderAbstractViewport &&
          !MatrixUtils.transformRect(
            ancestor.getTransformTo(host),
            ancestor.paintBounds,
          ).contains(bounds.center)) {
        return null;
      }
      ancestor = ancestor.parent;
    }
    return ancestor == host && (Offset.zero & size).contains(bounds.center)
        ? bounds
        : null;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final root = anchor.currentContext;
    final host = root?.findRenderObject();
    if (root == null || host == null) return;

    final icons = cache.icons;
    final hadCount = icons.length;
    icons.removeWhere((box) => !box.attached);
    if (cache.dirty || icons.isEmpty || icons.length != hadCount) {
      _syncIcons(navigationAnchor?.currentContext ?? root);
    }
    Rect? icon;
    for (final box in navigationAnchor == null ? icons : icons.reversed) {
      icon = _visibleBounds(box, host, size);
      if (icon != null) break;
    }
    if (icon == null) return;
    const diameter = AppCorner.sm;
    final center = direction == TextDirection.ltr
        ? icon.topRight
        : icon.topLeft;
    canvas.drawCircle(center, diameter / 2, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_BadgePainter oldDelegate) =>
      oldDelegate.navigationAnchor != navigationAnchor ||
      oldDelegate.glyph != glyph ||
      oldDelegate.color != color ||
      oldDelegate.direction != direction;
}
