import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart';

/// 在页面留白中补足紧凑按钮热区，不改变组件绘制尺寸或布局。
class TouchTargetScope extends SingleChildRenderObjectWidget {
  const TouchTargetScope({super.key, required super.child});

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderTouchTargets();
}

class _RenderTouchTargets extends RenderProxyBox {
  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    final original = BoxHitTestResult();
    super.hitTestChildren(original, position: position);
    // 已经命中的可交互控件拥有优先权，避免相邻扩展热区抢占。
    if (original.path.any(
      (entry) => switch (entry.target) {
        RenderCardSurface(:final interactive) => interactive,
        RenderSemanticsGestureHandler(:final onTap) => onTap != null,
        _ => false,
      },
    )) {
      return super.hitTestChildren(result, position: position);
    }

    RenderCardSurface? nearest;
    Offset? nearestPosition;
    var distance = double.infinity;
    void visit(RenderObject node) {
      if (node is RenderOffstage && node.offstage ||
          node is RenderIgnorePointer && node.ignoring ||
          node is RenderAbsorbPointer && node.absorbing ||
          node is RenderOpacity && node.opacity == 0) {
        return;
      }
      if (node is RenderBox && node.hasSize) {
        final local = node.globalToLocal(localToGlobal(position));
        if (node is RenderAbstractViewport && !node.size.contains(local)) {
          return;
        }
        if (node is RenderCardSurface && node.interactive) {
          final size = node.size;
          final target = Rect.fromCenter(
            center: size.center(Offset.zero),
            width: math.max(48, size.width),
            height: math.max(48, size.height),
          );
          final bounds = Offset.zero & size;
          if ((size.width < 48 || size.height < 48) && target.contains(local)) {
            final dx = math.max(
              0.0,
              math.max(-local.dx, local.dx - size.width),
            );
            final dy = math.max(
              0.0,
              math.max(-local.dy, local.dy - size.height),
            );
            final next = dx * dx + dy * dy;
            if (next < distance) {
              distance = next;
              nearest = node;
              // 圆角边缘也必须可点；事件仍交给原有手势识别器。
              nearestPosition = bounds.center;
            }
          }
        }
      }
      node.visitChildren(visit);
    }

    child?.visitChildren(visit);
    final target = nearest;
    if (target != null) {
      final inverse = Matrix4.tryInvert(target.getTransformTo(this));
      if (inverse != null) {
        final local = MatrixUtils.transformPoint(inverse, position);
        final delta = nearestPosition! - local;
        final redirected = result.addWithRawTransform(
          transform: Matrix4.translationValues(delta.dx, delta.dy, 0)
            ..multiply(inverse),
          position: position,
          hitTest: (result, transformed) =>
              target.hitTest(result, position: transformed),
        );
        if (redirected) {
          // 保留滚动手势链，扩展热区内拖动仍能滚动页面。
          super.hitTestChildren(result, position: position);
          return true;
        }
      }
    }
    return super.hitTestChildren(result, position: position);
  }
}
