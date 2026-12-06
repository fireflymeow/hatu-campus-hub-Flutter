/// AI 人格预制头像的集中素材表：头像 key → 角色素材（SVG 资源或临时 GlyphIcon 回退）+ 10 色底色板。
///
/// 定稿素材与色板逐字取自 `assets_source/personas/persona-final-palettes.json`（#65 已批准：
/// 通用头像嘴部加粗 + 色板收紧到面罩 ≥3:1）；heart / due / campus 的 10 色沿用
/// `assets_source/personas/palettes.json`。`nameKey` 只作稳定标识，显示名在
/// `lib/l10n/app_zh.arb` 维护。素材调整时只改本表与 `assets/ai/personas/` 下的资源。
library;

import 'package:flutter/foundation.dart' show immutable;

/// 一个可选底色：大写 `#RRGGBB` + 供本地化文案查找使用的稳定名称 key。
@immutable
class AiPersonaAvatarColor {
  const AiPersonaAvatarColor(this.hex, this.nameKey);

  final String hex;
  final String nameKey;
}

/// 一个头像 key 对应的角色素材与底色板。
@immutable
class AiPersonaAvatarPreset {
  const AiPersonaAvatarPreset({
    required this.key,
    required this.colors,
    this.svgAsset,
  });

  final String key;

  /// 角色 SVG 资源路径；`null` 表示素材未到，用临时 GlyphIcon 回退。
  final String? svgAsset;

  final List<AiPersonaAvatarColor> colors;

  String get defaultColor => colors.first.hex;

  /// 缺省或不在本角色色板里的底色一律回落到该角色的默认色（色板第一项）。
  String resolveColor(String? color) {
    final normalized = AiPersonaAvatars.normalizeColor(color);
    for (final entry in colors) {
      if (entry.hex == normalized) return entry.hex;
    }
    return defaultColor;
  }
}

/// 头像 key、素材与色板的唯一来源。
abstract final class AiPersonaAvatars {
  static const defaultKey = 'bot';

  /// 相册图片头像由 `NativeBridge` 以 JPEG data URL 写入，与预制 key 互斥。
  static const pickedImagePrefix = 'data:image/jpeg;base64,';

  /// 编辑页角色选择行与数据模型的合法 key 顺序。
  static const presets = <AiPersonaAvatarPreset>[
    AiPersonaAvatarPreset(
      key: defaultKey,
      svgAsset: 'assets/ai/personas/bot-1.svg',
      colors: _botColors,
    ),
    // 已定稿：book 用棕色猫头鹰 book-1，sparkle 用粉色 sparkle-2（默认 #8A9BC0）；
    // schedule 矢量素材尚未生成，沿用原规范的日程图标占位，底色板临时借用通用头像。
    AiPersonaAvatarPreset(
      key: 'book',
      svgAsset: 'assets/ai/personas/book-1.svg',
      colors: _bookColors,
    ),
    AiPersonaAvatarPreset(
      key: 'sparkle',
      svgAsset: 'assets/ai/personas/sparkle-2.svg',
      colors: _sparkleColors,
    ),
    AiPersonaAvatarPreset(
      key: 'heart',
      svgAsset: 'assets/ai/personas/heart-1.svg',
      colors: _heartColors,
    ),
    AiPersonaAvatarPreset(key: 'schedule', colors: _botColors),
    AiPersonaAvatarPreset(
      key: 'due',
      svgAsset: 'assets/ai/personas/due-1.svg',
      colors: _dueColors,
    ),
    AiPersonaAvatarPreset(
      key: 'campus',
      svgAsset: 'assets/ai/personas/campus-1.svg',
      colors: _campusColors,
    ),
  ];

  static final _hexPattern = RegExp(r'^#?([0-9a-fA-F]{6})$');

  /// 未登记的 key（含历史写入的任意字符串）统一按通用助手处理。
  static AiPersonaAvatarPreset presetOf(String key) => presets.firstWhere(
    (preset) => preset.key == key,
    orElse: () => presets.first,
  );

  static bool isPickedImage(String avatar) =>
      avatar.startsWith(pickedImagePrefix);

  /// 把持久化头像值归一成合法预制 key 或 JPEG data URL；未知 key 按通用助手处理。
  static String normalizeAvatar(Object? raw) {
    if (raw is! String) return defaultKey;
    final avatar = raw.trim();
    if (isPickedImage(avatar)) return avatar;
    return presets.any((preset) => preset.key == avatar) ? avatar : defaultKey;
  }

  /// 把任意 JSON 值归一成大写 `#RRGGBB`；非法值返回 `null`（渲染时回落到角色默认色）。
  static String? normalizeColor(Object? raw) {
    if (raw is! String) return null;
    final match = _hexPattern.firstMatch(raw.trim());
    return match == null ? null : '#${match.group(1)!.toUpperCase()}';
  }
}

const _botColors = <AiPersonaAvatarColor>[
  AiPersonaAvatarColor('#AAC9E4', 'originalLightCoolBlue'),
  AiPersonaAvatarColor('#E8B4A2', 'lightCoral'),
  AiPersonaAvatarColor('#9DBFA6', 'sageGreen'),
  AiPersonaAvatarColor('#D8B25A', 'wheatYellow'),
  AiPersonaAvatarColor('#7FB6D9', 'skyAzure'),
  AiPersonaAvatarColor('#B49BC8', 'lotusPurple'),
  AiPersonaAvatarColor('#D99A78', 'warmTerracotta'),
  AiPersonaAvatarColor('#7C8FA8', 'mistyBlue'),
  AiPersonaAvatarColor('#6E9088', 'waterCyanGray'),
  AiPersonaAvatarColor('#8C7FA0', 'mistyPurple'),
];

const _bookColors = <AiPersonaAvatarColor>[
  AiPersonaAvatarColor('#ACC4A1', 'originalLightSageGreen'),
  AiPersonaAvatarColor('#D9C08A', 'maltYellow'),
  AiPersonaAvatarColor('#E8B4A2', 'lightCoral'),
  AiPersonaAvatarColor('#A8C4C0', 'shallowWaterCyan'),
  AiPersonaAvatarColor('#9FB7D9', 'skyAzure'),
  AiPersonaAvatarColor('#D6A982', 'warmTerracotta'),
  AiPersonaAvatarColor('#C78F8A', 'rosePottery'),
  AiPersonaAvatarColor('#7C8F6B', 'mossGreen'),
  AiPersonaAvatarColor('#5F7F84', 'deepTeal'),
  AiPersonaAvatarColor('#6B5B7B', 'deepIndigoPurple'),
];

const _sparkleColors = <AiPersonaAvatarColor>[
  AiPersonaAvatarColor('#8A9BC0', 'bluePurple'),
  AiPersonaAvatarColor('#8F9FA8', 'mistyBlueGray'),
  AiPersonaAvatarColor('#B08F9A', 'grayRose'),
  AiPersonaAvatarColor('#A08890', 'pinkGrayRose'),
  AiPersonaAvatarColor('#6E8FA8', 'mediumBlue'),
  AiPersonaAvatarColor('#7F7FA0', 'grayPurpleBlue'),
  AiPersonaAvatarColor('#8A6E5F', 'warmBrown'),
  AiPersonaAvatarColor('#5F7F8F', 'cyanGray'),
  AiPersonaAvatarColor('#6B5A6E', 'deepPurpleGray'),
  AiPersonaAvatarColor('#3F4F5F', 'deepBlueGray'),
];

const _heartColors = <AiPersonaAvatarColor>[
  AiPersonaAvatarColor('#BC8297', 'originalMutedRose'),
  AiPersonaAvatarColor('#C9AEC0', 'lightLotusRoot'),
  AiPersonaAvatarColor('#A9C0D9', 'mistySkyBlue'),
  AiPersonaAvatarColor('#C9B896', 'lightWheat'),
  AiPersonaAvatarColor('#9FB9AE', 'lightSage'),
  AiPersonaAvatarColor('#D0A08F', 'warmPotteryPink'),
  AiPersonaAvatarColor('#7E93AC', 'grayBlue'),
  AiPersonaAvatarColor('#8C7F9E', 'grayPurple'),
  AiPersonaAvatarColor('#5F6E86', 'deepMistBlue'),
  AiPersonaAvatarColor('#6E5A5F', 'deepRoseGray'),
];

const _dueColors = <AiPersonaAvatarColor>[
  AiPersonaAvatarColor('#C58473', 'originalMutedCoral'),
  AiPersonaAvatarColor('#E3C08E', 'maltYellow'),
  AiPersonaAvatarColor('#EFC5B0', 'lightPotteryPink'),
  AiPersonaAvatarColor('#A8C4C0', 'shallowWaterCyan'),
  AiPersonaAvatarColor('#9FB7D9', 'skyAzure'),
  AiPersonaAvatarColor('#C7A6C0', 'lotusRootPurple'),
  AiPersonaAvatarColor('#8FA97F', 'mossGreen'),
  AiPersonaAvatarColor('#7C8FA8', 'grayBlue'),
  AiPersonaAvatarColor('#5F7F84', 'deepTeal'),
  AiPersonaAvatarColor('#6B5B7B', 'deepIndigoPurple'),
];

const _campusColors = <AiPersonaAvatarColor>[
  AiPersonaAvatarColor('#799FC2', 'originalLakeBlue'),
  AiPersonaAvatarColor('#8FB4A8', 'shallowWaterGreen'),
  AiPersonaAvatarColor('#A9B4C9', 'mistyBlueGray'),
  AiPersonaAvatarColor('#C0A9A0', 'lightPottery'),
  AiPersonaAvatarColor('#88A9C9', 'mediumLakeBlue'),
  AiPersonaAvatarColor('#9E8FB0', 'grayPurple'),
  AiPersonaAvatarColor('#6B8F86', 'deepWaterCyan'),
  AiPersonaAvatarColor('#7A6A8F', 'deepPurpleGray'),
  AiPersonaAvatarColor('#4F6E62', 'inkGreen'),
  AiPersonaAvatarColor('#3F5560', 'deepTealGray'),
];
