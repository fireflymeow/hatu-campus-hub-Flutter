import 'package:flutter/widgets.dart';
import 'package:hatucampushub/ui/icons/icons.dart';
import 'package:prism_ui/prism_ui.dart';

/// 与 prism_ui `ListHeader` 同级的分组标题，左侧多一枚语义图标。
/// 因 `ListHeader` 不支持 leading 且 prism_ui 禁改，业务层在此复刻其
/// 标题排版（字样式、留白、atTop 行为），仅追加图标。
class GlyphListHeader extends StatelessWidget {
  const GlyphListHeader({
    super.key,
    required this.glyph,
    required this.title,
    this.atTop = false,
  });

  final Glyph glyph;
  final String title;
  final bool atTop;

  @override
  Widget build(BuildContext context) {
    final padding = listHeaderPaddingOf(context);
    final color = context.colorScheme.onSurfaceVariant;
    final header = ListTextScope.of(context).header;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        padding.left,
        atTop ? 0 : padding.top,
        padding.right,
        padding.bottom,
      ),
      child: Row(
        spacing: 8,
        children: [
          GlyphIcon(glyph, size: 18, color: color),
          Expanded(
            child: Text(
              title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: header
                  .of(context, emphasized: true)
                  .copyWith(color: color),
            ),
          ),
        ],
      ),
    );
  }
}
