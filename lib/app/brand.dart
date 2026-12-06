import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart';

/// 默认品牌色（iOS 系统蓝，与 FlClash 默认一致），整套配色由它生成。
const brandSeedColor = Color(0xFF007AFF);

const brandColorStyle = ColorStyle.vivid;

enum ThemeGlass {
  none(null),
  standard(LiquidGlassQuality.standard),
  ultra(LiquidGlassQuality.ultra);

  const ThemeGlass(this.quality);

  final LiquidGlassQuality? quality;
}

const defaultLiquidGlass = ThemeGlass.none;

/// 对话输入区读取全局玻璃档位，默认档保留基础磨砂，保证下方正文隐约可见。
({double sigma, double opacity}) composerGlassOf(BuildContext context) {
  if (!LiquidGlassScope.of(context)) return (sigma: 5, opacity: 0.76);
  return switch (LiquidGlassScope.qualityOf(context)) {
    LiquidGlassQuality.standard => (sigma: 7, opacity: 0.76),
    LiquidGlassQuality.ultra => (sigma: 9, opacity: 0.74),
  };
}

enum ThemeSeed {
  blue(brandSeedColor),
  purple(Color(0xFFCB30E0)),
  red(Color(0xFFFF383C)),
  orange(Color(0xFFFF8D28)),
  green(Color(0xFF34C759));

  const ThemeSeed(this.color);

  final Color color;
}

/// 窄于它用底部 dock，否则用侧栏。
const mobileBreakpoint = 600.0;

/// 宽于它侧栏才可展开（FlClash 的 maxLaptopWidth）。
const sidebarExpandBreakpoint = 840.0;

/// 固定学科识别色（只用于左侧细色条与小圆点，不做整块填充）。
const lightSubjectAccents = <Color>[
  Color(0xFFD9534F),
  Color(0xFFD97724),
  Color(0xFFC49218),
  Color(0xFF2E945B),
  Color(0xFF1F8F99),
  Color(0xFF3373D9),
  Color(0xFF8C52CC),
];

const darkSubjectAccents = <Color>[
  Color(0xFFFF7B77),
  Color(0xFFFFA552),
  Color(0xFFF2C85B),
  Color(0xFF5CD18E),
  Color(0xFF58CDD6),
  Color(0xFF6FA4FF),
  Color(0xFFC292FA),
];
