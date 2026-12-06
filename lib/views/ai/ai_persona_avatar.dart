import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:hatucampushub/data/ai/ai_assistant_models.dart';
import 'package:hatucampushub/data/ai/ai_persona_avatar_presets.dart';
import 'package:hatucampushub/ui/icons/icons.dart';
import 'package:prism_ui/prism_ui.dart';

/// 临时 GlyphIcon 前景色：schedule 素材未到，按底色明度二选一保证可读；素材到齐后随回退分支删除。
const _glyphOnLight = Color(0xFF23201C);
const _glyphOnDark = Color(0xFFF7F4EE);

/// 在人设列表、聊天和标题栏中显示同一个头像。
///
/// 预制 key 渲染「用户自选圆形底色 + 透明的角色层」；色板缺省或未知的底色回落到该角色
/// 默认色，未登记的 key（含历史任意字符串）按通用助手处理。相册图片头像铺满圆形并忽略底色。
class AiPersonaAvatar extends StatefulWidget {
  const AiPersonaAvatar({super.key, required this.persona, required this.size});

  final AiPersona persona;
  final double size;

  @override
  State<AiPersonaAvatar> createState() => _AiPersonaAvatarState();
}

class _AiPersonaAvatarState extends State<AiPersonaAvatar> {
  static const _maxEncodedLength = 180000;
  late Uint8List? _image = _decodeAvatar(widget.persona.normalizedAvatar);

  @override
  void didUpdateWidget(covariant AiPersonaAvatar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.persona.normalizedAvatar != widget.persona.normalizedAvatar) {
      _image = _decodeAvatar(widget.persona.normalizedAvatar);
    }
  }

  Uint8List? _decodeAvatar(String avatar) {
    if (!AiPersonaAvatars.isPickedImage(avatar) ||
        avatar.length > _maxEncodedLength) {
      return null;
    }
    try {
      return base64Decode(
        avatar.substring(AiPersonaAvatars.pickedImagePrefix.length),
      );
    } on FormatException {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colorScheme;
    final size = widget.size;
    final image = _image;
    final normalizedAvatar = widget.persona.normalizedAvatar;
    final preset = AiPersonaAvatars.presetOf(
      image == null && AiPersonaAvatars.isPickedImage(normalizedAvatar)
          ? AiPersonaAvatars.defaultKey
          : normalizedAvatar,
    );
    final background = image != null
        ? colors.surfaceContainerHigh
        : _parseHexColor(preset.resolveColor(widget.persona.avatarColor));
    final glyph = Center(
      child: GlyphIcon(
        _temporaryGlyph(preset.key),
        size: size * 0.55,
        color:
            ThemeData.estimateBrightnessForColor(background) == Brightness.dark
            ? _glyphOnDark
            : _glyphOnLight,
      ),
    );
    return SizedBox.square(
      dimension: size,
      child: ClipPath(
        clipper: const ShapeBorderClipper(shape: AppShape.full),
        child: ColoredBox(
          color: background,
          child: image == null
              ? _characterLayer(preset.svgAsset, glyph)
              : Image.memory(
                  image,
                  fit: BoxFit.cover,
                  excludeFromSemantics: true,
                  errorBuilder: (context, error, stackTrace) =>
                      _characterLayer(preset.svgAsset, glyph),
                ),
        ),
      ),
    );
  }

  Widget _characterLayer(String? svgAsset, Widget glyph) => svgAsset == null
      ? glyph
      : SvgPicture.asset(
          svgAsset,
          fit: BoxFit.contain,
          excludeFromSemantics: true,
          placeholderBuilder: (context) => glyph,
          errorBuilder: (context, error, stackTrace) => glyph,
        );
}

Color _parseHexColor(String hex) =>
    Color(0xFF000000 | int.parse(hex.substring(1), radix: 16));

/// 素材未到的角色暂用现有图标库中最接近的内置 Glyph。
Glyph _temporaryGlyph(String key) => switch (key) {
  'book' => HatuGlyphs.bookOpen,
  'sparkle' => AppGlyphs.sparkle,
  'heart' => HatuGlyphs.heartPulse,
  'schedule' => HatuGlyphs.calendar,
  'due' => AppGlyphs.clock,
  'campus' => HatuGlyphs.mapPin,
  _ => HatuGlyphs.bot,
};
