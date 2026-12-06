# assets_source

不打进 APK 的矢量与高清设计源文件，用于重新生成运行时图标与资源：

| 路径 | 用途 |
|---|---|
| `launcher/hatucampushub_campus_launcher.png` | 启动图标母版（1254×1254），经 `dart run flutter_launcher_icons` 生成 `android/app/src/main/res/mipmap-*/ic_launcher.png`。 |
| `icons/lucide/` | Lucide 24-grid SVG 源文件与角色映射，经 `python tool/lucide_to_glyph.py` 生成 `lib/ui/icons/hatu_glyphs.dart`。 |
| `personas/` | AI 预设头像矢量色板参考配置。 |
