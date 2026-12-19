# assets_source

不打进 APK 的素材母版，用来重新生成运行时素材。

| 目录 | 内容 | 来源（旧仓库 `湖应通/`） |
|---|---|---|
| `launcher/hatucampushub_campus_launcher.png` | 启动图标母版 1254×1254，`dart run flutter_launcher_icons` 由它生成 `android/app/src/main/res/mipmap-*/ic_launcher.png` | `app/src/main/res/drawable-nodpi/` |
| `widget/widget_art_*.png` | 小组件 10 张情景插画母版 1254×1254 | `output/imagegen/widgets/final-assets-20261015/png/` |
| `personas/persona-final-palettes.json` | AI 人格头像定稿色板与对比度记录（#65 批准：通用头像嘴部加粗、面罩 ≥3:1），`assets/ai/personas/bot-1.svg` 与 `lib/data/ai/ai_persona_avatar_presets.dart` 的色值来源 | `bot-13/output/persona-final/palettes.json` |
| `personas/palettes.json` | 第二轮 8 个角色色板历史记录，heart / due / campus 的 10 色仍由此而来 | `bot/output/persona-svg/palettes.json` |
| `personas/bot-pilot-palette.json` | 试点 10 色历史记录，仅作溯源，不再用于最终结果 | `bot/output/persona-svg-pilot/src/palette.json` |

运行时 512×512 透明 PNG 在 `assets/widget/`（插画 10 张 + 快捷入口 10 张，取自旧仓库 `app/src/main/res/drawable-nodpi/`），
小组件暂缓，尚未在 `pubspec.yaml` 注册。旧仓库里快捷入口图标只找到 `widget_shortcut_notices` 一张 1254×1254 母版
（`output/imagegen/widgets/round2-icons/`），未搬入。
