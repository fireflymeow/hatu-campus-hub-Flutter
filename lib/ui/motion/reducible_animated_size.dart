import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart';

/// 响应系统「减少动画」的 [AnimatedSize]。
///
/// `RenderAnimatedSize` 在零时长下会在自身布局途中再次标脏并触发框架断言，
/// 因此减少动画时直接返回子节点，立刻呈现目标尺寸。
class ReducibleAnimatedSize extends StatelessWidget {
  const ReducibleAnimatedSize({
    super.key,
    required this.duration,
    required this.child,
    this.curve = Curves.easeOutCubic,
    this.alignment = Alignment.topCenter,
  });

  final Duration duration;
  final Curve curve;
  final AlignmentGeometry alignment;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (context.disableAnimations) {
      return child;
    }
    return AnimatedSize(
      duration: duration,
      curve: curve,
      alignment: alignment,
      child: child,
    );
  }
}
