# Third-Party Notices

湖应通（hatu-campus-hub）以 GNU General Public License v3.0 授权（见 `LICENSE`）。
界面组件、图标与动效来自下列项目；本项目与 FlClash 及其作者没有关联，也未获其背书，不使用 FlClash 的名称或图标作为品牌。

## prism_ui
https://github.com/chen08209/prism_ui — Copyright (c) chen08209 — GPL-3.0

- 用法：整库 vendored 在 `third_party/prism_ui/`（commit `cb1e76c`，详见 `third_party/prism_ui/VENDORED.md`），以 path 依赖引入。
- 用到的部分：App 骨架、导航 dock 与侧栏、页面转场、表面层级、配色生成、字体刻度、glyph 图标、液态玻璃材质与 shader、弹簧动效。
- 改动：浮动导航栏按选中状态驱动图标填充、缩小图标，浮动顶栏增加裁剪模糊，横幅默认驻留统一为 2.2/2.8/3.2 秒，详见 VENDORED.md。
- prism_ui 内含的第三方代码（各自许可原文在对应文件头，汇总见 `third_party/prism_ui/NOTICE`）：
  - `lib/hct/`：material_color_utilities，Copyright 2021 Google LLC，Apache-2.0
  - `lib/shapes/`：material_new_shapes，Copyright (c) 2025 Agbama Gifted，MIT（其上游 AndroidX graphics-shapes 为 Apache-2.0）
  - `lib/sliver_list/`：super_sliver_list，Copyright (c) 2024 Matej Knopp, Superlist and the contributors，MIT
  - `lib/navigator_resizable.dart`：navigator_resizable，Copyright (c) 2024 Daichi Fujita，MIT
  - `shaders/ink_sparkle.frag`：Flutter，Copyright 2013 The Flutter Authors，BSD-3-Clause

## FlClash
https://github.com/chen08209/FlClash — Copyright (c) chen08209 — GPL-3.0

- 用到的部分：
  - `lib/ui/icons/app_glyphs.dart`（应用 glyph 图标路径，取自 commit `afe7136`，文件头注明出处，未修改）；
  - App 外壳与全局偏好：`lib/ui/shell/home_page.dart`（参照 `lib/pages/home.dart`、`lib/manager/app_manager.dart`，已修改）、`lib/app/appearance_preferences.dart`（参照 `lib/enum/enum.dart`）、`lib/common/app_localizations.dart` 接线思路；
  - 设置与功能视图：`lib/views/settings/settings_view.dart`（参照 `lib/views/navigation.dart`，已修改）、`lib/views/features/features_view.dart`（参照 `lib/views/tools.dart`，已修改）、`lib/views/settings/appearance_view.dart`（参照 `lib/views/theme.dart`、`lib/views/font_family.dart`、`lib/ui/list_item.dart`，已修改）、`lib/views/settings/color_palette.dart`（参照 `lib/widgets/palette.dart`、`lib/views/theme.dart`、`lib/views/theme_preview.dart`，已修改）；
  - 页面骨架：`lib/ui/page/page_scaffold.dart`（衍生自 `lib/ui/scaffold/scaffold.dart`、`lib/ui/scaffold/scaffold_actions.dart`，已修改）、`lib/ui/page/page_scaffold_search.dart`（衍生自 `lib/ui/scaffold/scaffold_search.dart`，已适配）。
- This project is not affiliated with or endorsed by FlClash.

## Flutter SDK 与官方包
https://github.com/flutter/flutter — Copyright 2014 The Flutter Authors — BSD-3-Clause

- `flutter`、`flutter_localizations`、`flutter_test`；`intl`（Dart 团队，BSD-3-Clause）。

## Riverpod
https://github.com/rrousselGit/riverpod — Copyright (c) 2020 Remi Rousselet — MIT

- `flutter_riverpod`。

## AI 富文本

- [Dart markdown](https://github.com/dart-lang/tools/tree/main/pkgs/markdown)，Copyright 2012, the Dart project authors，BSD-3-Clause。通过 pub 依赖解析 CommonMark/GFM。
- [flutter_math_fork](https://pub.dev/packages/flutter_math_fork)，Apache-2.0。通过 pub 依赖在 Flutter 中绘制 TeX 公式。
- [Mermaid 12.4.0](https://github.com/mermaid-js/mermaid)，Copyright (c) 2014–2022 Knut Sveidqvist，MIT。离线图示使用上游发布包，随 APK 分发 [Mermaid 许可证](assets/ai_mermaid/LICENSE.mermaid.txt)及[上游第三方声明](assets/ai_mermaid/THIRD_PARTY_NOTICES.mermaid.txt)。

## 构建期工具（不进入 APK）

- `flutter_launcher_icons`（MIT）：由 `assets_source/launcher/` 母版生成 Android 启动图标。
- `flutter_lints`（BSD-3-Clause）。

Flutter 会把所有 pub 依赖自带的 `LICENSE` 收进 APK 的许可清单（`LicenseRegistry`），上面未单列的传递依赖以该清单为准。

## 导航与图标

prism_ui 浮动导航栏已修改选中态绘制。HatuGlyphs 使用 Lucide 0.468.0，逐项来源见[清单](assets_source/icons/lucide/hatu-manifest.json)。保留 [Lucide ISC](third_party/licenses/LICENSE.lucide) 与 [Feather MIT](third_party/licenses/LICENSE.feather) 许可。动效移植自 Lucide Animated，见[动效说明](docs/ui-system/icon-motion.md)与 [MIT 许可](third_party/licenses/LICENSE.lucide-animated)。

## Lobe Icons

`lib/ui/icons/ai_provider_glyphs.dart` 中的供应商品牌路径来自 [Lobe Icons 1.107.0](https://github.com/lobehub/lobe-icons) 的 SVG 图标包，遵循 [MIT 许可证](third_party/licenses/LICENSE.lobe-icons)。
