# 湖应通 UI/UX 设计与开发总规范

> 适用仓库：`hatu-campus-hub`（湖应通）  
> 文档定位：**全量 UI/UX 设计系统与 `prism_ui` 开发总规范**（权威单一真相源）。  
> 关联文档：[插件与拓展开发约束规范](plugin-and-extension-rules.md) · [图标动效参数](../ui-system/icon-motion.md) · [`prism_ui` 维护说明](../../third_party/prism_ui/VENDORED.md)

---

## 1. 设计原则与零 Material / Cupertino 铁律

### 1.1 `third_party/prism_ui/` 定位与修改禁令

- `third_party/prism_ui/` 是内置（vendored）的 iOS 风格 UI 基础库，当前版本 **`0.1.3`**（见 `third_party/prism_ui/pubspec.yaml`）。
- **禁止在日常业务开发中直接修改 `third_party/prism_ui/` 源码**。该目录在 `analysis_options.yaml` 中已排除在 `flutter analyze` 之外，擅自修改会导致后续上游升级冲突与难以追踪的行为漂移。
- 确需针对底层渲染或交互打补丁时，必须遵守以下流程：
  1. 先在变更汇报/评审中提出必要性与影响面并获得批准；
  2. 补丁落地后，必须将精确改动文件、原因与上游 commit 记录到 `third_party/prism_ui/VENDORED.md` 的「本地修改」清单；
  3. 升级上游版本时整目录替换同名文件并同步更新 `third_party/prism_ui/VENDORED.md` 与根目录 `THIRD_PARTY_NOTICES.md`。

### 1.2 允许的 UI 导入边界

业务页面、通用组件、测试与脚本**仅允许**通过以下三类入口构建 UI：

| 允许入口 | 说明 |
| :--- | :--- |
| `package:flutter/widgets.dart`（及 `foundation`/`rendering`/`services`） | Flutter 基础渲染与布局原语 |
| `package:prism_ui/prism_ui.dart` | 主题、色彩、字阶、圆角形状、表面、按钮、弹窗、Sheet、列表、导航壳层等全套组件 |
| `lib/ui/`（如 `package:hatucampushub/ui/icons/icons.dart`、`page/page_scaffold.dart`、`page/collapsing_bar_switcher.dart`、`feedback/app_message.dart`） | 本项目基于 `prism_ui` 封装的统一页面骨架、折叠切换器、图标与轻量反馈 |

> **注意**：`package:prism_ui/prism_ui.dart` 主入口**不导出**图标相关符号，图标必须统一通过 `package:hatucampushub/ui/icons/icons.dart` 引入。

### 1.3 自动化守卫拦截规则

任何新增或重构代码均不得绕过以下自动化静态守卫：

- **导入守卫（`test/lint/import_rules_test.dart`）**：扫描 `lib/`、`test/`、`tool/`（排除 `lib/l10n/generated/`），严格禁止 `import` 或 `export`：
  - `package:flutter/material.dart`
  - `package:flutter/cupertino.dart`
  - `package:material_ui/`
  - `package:cupertino_icons/`
- **架构与 UI 规则守卫（`test/lint/architecture_and_ui_rules_test.dart`）**：已落地 11 项自动化静态守卫（内置 `_DartSourceScanner` 自动跳过注释与字符串内容，避免误报）：
  1. **规则 1（分层依赖）**：`lib/data/**` 严禁 `import`/`export` `lib/views/**`；
  2. **规则 2（UI 形状）**：`lib/**` 禁用 `ClipRRect`、`RoundedRectangleBorder` 与 `BoxDecoration(borderRadius:)`，统一使用 `AppCorner` / `AppRadius` / `AppShape`（superellipse）或 `ShapeDecoration`；
  3. **规则 3（脱敏路径）**：源码、测试、脚本与文档中禁止出现本机绝对路径与个人路径；
  4. **规则 4（插件边界）**：禁止占位词（`规划中` / `多校扩展引擎`）及 `features_view.dart` 引入 `lib/data/plugins/`；
  5. **规则 5（L10n 基线）**：校验 `_legacyChineseStringBaseline` 登记路径真实存在，且 `lib/views` 与 `lib/ui` 不得新增或超出基线的硬编码中文（见第 6 节）；
  6. **规则 6（文档与溯源）**：强制校验关键地基文档存在且非空、`AGENTS.md <= 20000` 字节、`CLAUDE.md <= 200` 字节且单入口指向 `AGENTS.md`、所有 `Derived from chen08209/FlClash` 文件均在 `THIRD_PARTY_NOTICES.md` 登记；
  7. **规则 7（排版字阶）**：`lib/**` 禁止硬编码 `fontSize:` 与 `fontWeight:`，统一走 `AppTextStyle.*`；
  8. **规则 8（图标唯一入口）**：仅 `lib/ui/icons/` 允许直接引入底层图标子文件（`prism_ui/icons/`、`app_glyphs.dart`、`hatu_glyphs.dart`、`glyph_motion.dart`），业务代码统一经 `package:hatucampushub/ui/icons/icons.dart` 引入；
  9. **规则 9（WebView 与平台性能安全）**：含 `InAppWebView` 的文件必须显式设置 `floatingBar: false`；`lib/**` 严禁调用 `initializeTimeZones()`、`CookieManager...flush()` 或正式代码中的 `print()`；
  10. **规则 10（零旧版兼容回潮）**：拦截已废止旧清理/迁移文件路径、`android/app` 中旧兼容标记、`app_zh.arb` 中 `x-android-source`、套组清单旧字段，以及 `lib`/`test` 中的已清零兼容与 v1 别名符号；
  11. **规则 11（随包官方套组）**：`assets/plugins/` 资产与 `plugins/` 原件逐字节一致，且资产清单、播种条目与 `pubspec.yaml` 注册条目固定为 3 个官方套组。
- **动效守卫（`test/lint/motion_rules_test.dart`）**：只扫描真实动效模式，不误伤 `Timer`、网络/业务等待与 Toast 驻留时长：
  1. **规则 M1（隐式动效时长）**：`Animated*` / `TweenAnimationBuilder` / `PageRouteBuilder` 的明码时长必须经 `context.motionDuration(...)` 或减少动画条件分支，存量调用点由基线封顶且只减不增；
  2. **规则 M2（`AnimatedSize` 零时长）**：`AnimatedSize` 不得接收可能为零的时长（`RenderAnimatedSize` 零时长会在布局途中标脏并触发框架断言），减少动画时应直接返回子节点（统一封装为 `lib/ui/motion/reducible_animated_size.dart` 的 `ReducibleAnimatedSize`）；
  3. **规则 M3（持续动画门控）**：`.repeat()` 持续动画必须在同一方法内同时门控 `TickerMode.valuesOf(context).enabled` 与 `context.disableAnimations`；
  4. **规则 M4（控制器明码时长）**：含明码时长的 `AnimationController` 所在文件必须引用减少动画处理。

---

## 2. 设计 Token 权威速查表

### 2.1 色彩与表面（`ColorStyle` / `ColorScheme` / `SurfaceLevel`）

#### 1) 主题色彩生成与风格（`third_party/prism_ui/lib/color.dart`）

```dart
final colorScheme = seededColorScheme(
  seedColor: Color(settings.seedColorValue), // 默认 brandSeedColor = Color(0xFF007AFF)
  brightness: brightness,
  style: settings.style, // 默认 brandColorStyle = ColorStyle.vivid
).toPureBlack(settings.pureBlack);
```

| `ColorStyle` | 语义 | 说明 |
| :--- | :--- | :--- |
| `ColorStyle.vivid` | 鲜明（默认） | 基于 `DynamicScheme.content` 并保留饱和主色，明暗态自动校准对比度 |
| `ColorStyle.tinted` | 染色 | `DynamicScheme.content` + 中性表面按 `min(source.chroma / 6.0, 10.0)` 轻微染色 |
| `ColorStyle.soft` | 柔和 | 基于 `DynamicScheme.tonalSpot`，低饱和柔和过渡 |
| `ColorStyle.monochrome` | 单色 | 基于 `DynamicScheme.monochrome`，纯灰阶无彩色倾向 |

- **纯黑模式 `toPureBlack(bool isPureBlack)`**：仅在 `Brightness.dark` 下生效；将 `surface`、`surfaceDim`、`surfaceContainerLowest` 设为 `Colors.black`（`0xFF000000`），并将 `surfaceContainerLow` 至 `surfaceContainerHighest`、`surfaceBright` 同步下移 `surface.tone` 亮度，保持层级阶梯不断裂。
- **壳层色 `chromeSurface`**：`brightness == Brightness.dark ? surfaceContainerLow : surfaceContainerHighest`，专用于宽屏侧边栏 `NavigationSidebar` 等导航铬层。
- **抬升表面主题 `ElevatedSurfaceTheme`**：`ThemeData` 在暗色模式下传入 `elevatedColorScheme: colorScheme.elevated`（将暗色容器色阶整体上移一个层级差）；`FormSheetRoute`、`SnapSheetRoute` 与 `showModalSideSheet` 内置包裹 `ElevatedSurfaceTheme`，使弹窗/表单内部表面与底层页面自然拉开层次。

#### 2) 语义色与透明度扩展

| 语义角色 | 用法来源 | 色值/映射说明 | 使用边界 |
| :--- | :--- | :--- | :--- |
| `destructive` | `colorScheme.destructive` | 亮色 `0xFFFF383C` / 暗色 `0xFFFF4245` | `AlertDialog(destructive: true)` 末位危险操作文字 |
| `error` / `onError` / `errorContainer` / `onErrorContainer` | `colorScheme.error*` | 动态 HCT 错误色阶 | 错误提示文字、图标、作业红点/逾期标记；`errorContainer` 仅用于小 chip 或错误卡片底色 |
| `success` / `onSuccess` / `successContainer` / `onSuccessContainer` | `colorScheme.success*` | 基于 `0xFF4CAF50` 调色板（light `40/100/90/30`，dark `80/20/30/90`） | 同步成功、已登录/已启用状态胶囊与 Toast 指示点 |
| `warning` / `onWarning` / `warningContainer` / `onWarningContainer` | `colorScheme.warning*` | 基于 `0xFFFF9800` 调色板（light `40/100/90/30`，dark `80/20/30/90`） | 待审批/降级警告卡片、版本覆盖高亮、警告 Toast |
| `modalScrim` / `alertScrim` | `colorScheme.modalScrim` | `scrim` 透明度：亮色 `0.20` / 暗色 `0.48` | Sheet 与居中 Alert 背景遮罩 |

`ColorExtension` 透明度与明度快捷扩展（禁止手写零散 `.withOpacity`）：
- `opacity80` (`0.8`)、`opacity60` (`0.6`)、`opacity50` (`0.5`)、`opacity38` (`0.38`)、`opacity30` (`0.3`)、`opacity15` (`0.15`)、`opacity12` (`0.12`)、`opacity10` (`0.1`)、`opacity0` (`0`)
- 辅助方法：`tone`（获取 HCT 明度）、`shiftTone(double delta)`、`hex`（返回 `#RRGGBB` 大写）

#### 3) `SurfaceLevel` 自动抬级与无边框层级原则

`SurfaceLevel` 严格按 **`page -> card -> block -> inset`** 单向递进（`inset.next` 仍为 `inset`）：

| `SurfaceLevel` | 亮色模式映射 (`colorOf`) | 暗色模式映射 (`colorOf`) | 典型宿主 |
| :--- | :--- | :--- | :--- |
| `SurfaceLevel.page` | `colorScheme.surfaceContainer` | `colorScheme.surface` | 页面根背景、`SettingsList` 底色 |
| `SurfaceLevel.card` | `colorScheme.surfaceBright` | `colorScheme.surfaceContainer` | `Card`、分组列表 `DecorationListItem`、课表周网格容器 |
| `SurfaceLevel.block` | `colorScheme.surfaceContainer` | `colorScheme.surfaceContainerHigh` | 卡片内嵌子块（课表格内课程块、日程小卡） |
| `SurfaceLevel.inset` | `colorScheme.surfaceContainerHighest` | `colorScheme.surfaceContainerHighest` | 内凹槽、标签 chip 底色、输入底衬 |

- **读取与传递**：通过 `SurfaceScope(level: ...)` 向下传递当前层级；子组件读取 `context.surfaceLevel` 或使用 `context.raisedSurfaceLevel`（即 `surfaceLevel.next`）自动抬升一级；浮层面板使用 `SurfaceLevel.floatingOf(colorScheme)`（暗色取 `block`，亮色取 `card`）。
- **无边框层级原则**：**层级靠相邻表面明度差区分，不画外框线**。课表网格线、卡片容器均不使用硬边框；状态色（`primary`、`error`、`success`、`warning`）只上文字、图标、细竖条与小胶囊 chip，不做大面积整块染色。

#### 4) 课表学科 7 色固定调色板（`lib/app/brand.dart`）

固定学科识别色**仅用于左侧 3dp 圆角竖条或列表 8dp 小圆点**，禁止对课程块整块着色：

| 索引 | `lightSubjectAccents`（浅色） | `darkSubjectAccents`（深色） |
| :--- | :--- | :--- |
| `0` | `Color(0xFFD9534F)` | `Color(0xFFFF7B77)` |
| `1` | `Color(0xFFD97724)` | `Color(0xFFFFA552)` |
| `2` | `Color(0xFFC49218)` | `Color(0xFFF2C85B)` |
| `3` | `Color(0xFF2E945B)` | `Color(0xFF5CD18E)` |
| `4` | `Color(0xFF1F8F99)` | `Color(0xFF58CDD6)` |
| `5` | `Color(0xFF3373D9)` | `Color(0xFF6FA4FF)` |
| `6` | `Color(0xFF8C52CC)` | `Color(0xFFC292FA)` |

---

### 2.2 排版（`AppTextStyle` 全部 13 档字阶表）

定义于 `third_party/prism_ui/lib/typography.dart`。字号 `< title3.size`（`< 20`）自动使用 `ThemeData.bodyTextStyle`（iOS 上为 `CupertinoSystemText`），`>= 20` 使用 `displayTextStyle`（iOS 上为 `CupertinoSystemDisplay`）；统一 `letterSpacing: 0`。

| 枚举档位 | 字号 (`size`) | 行高 (`leading`) | 默认字重 (`weight`) | 强调字重 (`emphasizedWeight`) | 典型场景 |
| :--- | :---: | :---: | :---: | :---: | :--- |
| `display` | `40` | `44` | `w400` | `w700` | 仪表盘超大数字（注：成绩页主 GPA 当前使用 `title2`） |
| `largeTitle` | `34` | `41` | `w400` | `w700` | 大标题展示 |
| `title1` | `28` | `34` | `w400` | `w700` | 一级大标题 |
| `pageTitle` | `24` | `30` | `w600` | `w700` | 根页面与宽屏 `PageScaffold` 顶栏标题 |
| `title2` | `22` | `28` | `w400` | `w700` | 二级大标题 |
| `title3` | `20` | `25` | `w400` | `w600` | 卡片内核心大标题（Display/Body 字体分界线） |
| `headline` | `17` | `22` | `w600` | `w600` | 窄屏压栈页/紧凑 Sheet 顶栏标题、`AlertDialog` 标题、`NullStatus` 主标题 |
| `body` | `17` | `22` | `w400` | `w600` | 正文、表单输入、`AlertDialog` 按钮、`DecorationListItem` 主标题 |
| `callout` | `16` | `21` | `w400` | `w600` | 强调型列表/段落文案 |
| `subheadline` | `15` | `20` | `w400` | `w600` | 次级标题、卡片标题、`FilledButton`/`TextButton` 文本、`NullStatus` 描述 |
| `footnote` | `13` | `18` | `w400` | `w600` | `PageScaffold` 副标题、`ListFooter`、次要说明、卡片副文本 |
| `caption1` | `12` | `16` | `w400` | `w600` | 时间轴时间列、小标签 chip、元信息角标 |
| `caption2` | `11` | `13` | `w400` | `w600` | 极小角标、行首/行尾辅助标注 |

常用样式调用与扩展（`third_party/prism_ui/lib/text_style.dart`）：

```dart
AppTextStyle.headline.of(context)                    // 默认字重
AppTextStyle.subheadline.of(context, emphasized: true) // 切换至 emphasizedWeight
AppTextStyle.caption1.of(context).toTabular          // 等宽数字（课表节次/时间/倒计时必用）
AppTextStyle.body.of(context).toLight                // 颜色叠加 opacity80
AppTextStyle.footnote.of(context).toLighter          // 颜色叠加 opacity60
AppTextStyle.custom(context, size: 14, leading: 18, weight: FontWeight.w500)
```

---

### 2.3 圆角与形状（`AppCorner` / `AppRadius` / `AppShape`）

定义于 `third_party/prism_ui/lib/shape.dart`。**所有矩形圆角形状统一为平滑超椭圆 `RoundedSuperellipseBorder`**。

| `AppCorner` 常量 | 数值（dp） | `AppRadius` | `AppShape` | 典型用途 |
| :--- | :---: | :--- | :--- | :--- |
| `AppCorner.none` | `0` | `AppRadius.none` | `AppShape.none` | 无圆角直角 |
| `AppCorner.xs` | `4` | `AppRadius.xs` | `AppShape.xs` | 学科色条、微型进度块 |
| `AppCorner.sm` | `8` | `AppRadius.sm` | `AppShape.sm` | 课表课程块、下拉选项高亮、小色块 |
| `AppCorner.md` | `16` | `AppRadius.md` | `AppShape.md` | `Card` 默认圆角、`PopupMenuItem`、内嵌块、`AppInputBorder` |
| `AppCorner.lg` | `20` | `AppRadius.lg` | `AppShape.lg` | 业务内容大卡片、周网格容器、外观设置卡片 |
| `AppCorner.xl` | `24` | `AppRadius.xl` | `AppShape.xl` | `MoreActionButton`、调色板容器 |
| `AppCorner.xxl` | `28` | `AppRadius.xxl` | `AppShape.xxl` | BottomSheet 顶角兜底圆角 |
| `AppCorner.listGroup` | `26` | `AppRadius.all(26)` | `AppShape.all(26)` | 分组列表外轮廓圆角 |
| `AppCorner.alert` | `34` | `AppRadius.all(34)` | `AppShape.all(34)` | `AlertDialog` 与 `FormSheetRoute` 圆角 |
| `AppCorner.full` | `1000` | `AppRadius.full` | `AppShape.full` | 全圆角胶囊按钮、标签 Pill、搜索框 |

- 动态圆角自适应：`AppCorner.fit(shortestSide)` 按短边 `1/3` 自动下取最接近的标准档位。
- 工厂方法：`AppShape.all(corner)`、`AppShape.top(corner)`、`AppShape.vertical(top:, bottom:)`、`AppShape.of(borderRadius)`、`AppShape.circle`、`AppShape.input`。

---

### 2.4 间距与布局指标（`ListInsets` / `metrics.dart` / `collapsing_bar_switcher.dart`）

#### 1) `ListInsets` 三档视口自适应规则

通过 `context.listInsets` 或 `ListInsets.forWidth(width)` 获取（优先读 `ViewScope` 缓存）：

| 视口宽度区间 | 档位常量 | 外边距 `margin` / `trailing` | 标题行首缩进 `leading` |
| :--- | :--- | :---: | :---: |
| `width < 400` | `ListInsets.compact` | `16.0` | `16.0` |
| `400 <= width <= 402` | `ListInsets.regular` | `20.0` | `16.0` |
| `width > 402` | `ListInsets.wide` | `20.0` | `20.0` |

> 列表内边距标准写法：`context.listInsets.page(top: context.contentTopPadding, bottom: 20 + context.bottomInset)`。

#### 2) 核心布局指标常量表

| 常量名 | 数值 | 来源文件 | 说明 |
| :--- | :--- | :--- | :--- |
| `figureCardPadding` | `EdgeInsets.symmetric(horizontal: 16, vertical: 12)` | `prism_ui/lib/metrics.dart` | 信息卡、状态卡、插件卡标准内边距 |
| `infoSectionSpacing` | `16.0` | `prism_ui/lib/metrics.dart` | 非分组自绘区段之间垂直间距 |
| `infoSectionContentGap` | `8.0` | `prism_ui/lib/metrics.dart` | 标题与内容、同类卡片列表垂直间距 |
| `listSectionGap` | `35.0` | `prism_ui/lib/metrics.dart` | `ListHeader` 上方分组间距 |
| `listHeaderGap` | `6.0` | `prism_ui/lib/metrics.dart` | `ListHeader` 与其下方列表首行的最小间距 |
| `pageToolbarHeight` | `72.0` | `prism_ui/lib/metrics.dart` | 标准页面浮动顶栏高度 |
| `sheetToolbarHeight` | `48.0` | `prism_ui/lib/metrics.dart` | 紧凑 Sheet 顶栏工具区高度 |
| `sheetAppBarHeight` | `68.0` | `prism_ui/lib/metrics.dart` | 紧凑 Sheet 顶栏总留白 |
| `appBarContentGap` | `12.0` | `prism_ui/lib/metrics.dart` | 顶栏与页面正文起点间距 |
| `bannerBarClearance` | `59.0` | `prism_ui/lib/metrics.dart` | 横幅在顶栏内的避让高度 |
| `collapsingBarScrollExtent` | `72.0` | `lib/ui/page/collapsing_bar_switcher.dart` | 顶栏折叠收拢联动滚动距离 |
| `collapsingBarExpandedTopGap` | `4.0` | `lib/ui/page/collapsing_bar_switcher.dart` | 展开态切换器距顶栏底缘间距 |
| `collapsingBarExpandedHeight` | `40.0` | `lib/ui/page/collapsing_bar_switcher.dart` | 展开态切换器高度 |
| `collapsingBarExtraTopPadding` | `52.0` | `lib/ui/page/collapsing_bar_switcher.dart` | `4.0 + 40.0 + 8.0`，折叠顶栏页额外顶部留白 |
| `barButtonGap` | `8.0` | `prism_ui/lib/scaffold.dart` | 顶栏按钮组之间间距 |
| `listRowMinHeight` | `44.0` | `prism_ui/lib/metrics.dart` | iOS 最小可点击行高 |
| `listRowVerticalPadding` | `15.5` | `prism_ui/lib/metrics.dart` | 单行 `ListRow` 默认垂直内边距 |
| `listTwoLineRowVerticalPadding` | `10.0` | `prism_ui/lib/metrics.dart` | 双行 `ListRow` 默认垂直内边距 |
| `viewSwitcherHeight` | `44.0` | `prism_ui/lib/metrics.dart` | 视图切换器标准高度 |
| `footnoteGlyphSize` | `14.0` | `prism_ui/lib/metrics.dart` | 行内脚注图标尺寸 |
| `TonalButtonSize` | `bar(44,24)` / `docked(48,24)` / `section(36,20)` / `compact(32,20)` | `prism_ui/lib/button.dart` | `(button高度, icon尺寸)` 4 档按钮规格 |

---

## 3. 组件选型矩阵与标准代码范式

### 3.1 页面骨架 `PageScaffold`（`lib/ui/page/page_scaffold.dart`）

#### 核心能力与参数分工

1. **标题（`assert(title != null || titleWidget != null)`）**：
   - `title` + 可选 `subtitle`（仅非紧凑顶栏显示，字阶 `AppTextStyle.footnote` + `onSurfaceVariant`）+ 可选 `titleMenuItems`（自动包裹 `PopupAnchor(placement: PopupPlacement.overAnchorStart, bare: true)`）；
   - 需要随滚动淡出时改传 `titleWidget: CollapsingBarTitle(...)`。
2. **顶栏操作自动折叠机制（`_maxBarButtons = 3`、`_maxGroupedActions = 2`）**：
   - `statusActions`：排在右侧操作区最前方，**不参与折叠**（用于同步状态徽标等自定义控件）；
   - `primaryAction`（单个 `IconButtonData?`）+ `iconActions`（`List<IconButtonData>`）：参与折叠；当 `leadSlots + widgetCount + foldable.length + (menuItems.isEmpty ? 0 : 1) > 3` 时，仅保留前 `slots` 个按钮，其余连同 `menuItems` 自动合并进末尾 `...` 溢出菜单（`_OverflowMenuButton`）；
   - 展示出的 `IconButtonData` 若数量 `> 1`，前 **`_maxGroupedActions = 2`** 个自动合入一个 `TonalButtonGroup` 胶囊；
   - `actions`（`List<Widget>`）：自定义操作控件，**不参与折叠**，由 `ElasticPress` 包装（或自带 `TonalButtonGroup`）。
3. **加载条 `isLoading`**：传入 `true` 时在顶栏底缘悬浮绘制 `LoadingBar`（3dp 高），**不推挤正文布局**。
4. **WebView 页面铁律：`floatingBar: false`**：
   - 凡包含 `InAppWebView` 的页面（如 `WebLoginView`、`HomeworkWebView`、`LibraryWebView`、`DatabaseWebView`）**必须显式传 `floatingBar: false`**，关闭浮动背景模糊与 overhang，避免 `BackdropFilter` 叠在 Android `PlatformView` 上引起每帧离屏合成卡顿。
5. **`body` 内层必须包 `Builder`**：
   - `PrismScaffold` 在内部向子树注入 `FloatingBarScope`、`TopInsetScope` 与 `MediaQuery.removePadding`。若直接在 `PageScaffold` 外部 `build(context)` 读取 `context.contentTopPadding` 或 `context.bottomInset`，会拿到错误值！务必使用 `body: Builder(builder: (context) => ...)`。
6. **搜索选型：`AppBarSearchState` vs `SearchField`**：
   - 主列表页全页检索：传 `PageScaffold(searchState: AppBarSearchState(onSearch:, query:, hintText:))`（及可选 `searchActions`），支持顶栏右侧搜索按钮液态融合展开胶囊及桌面端 `Ctrl/Cmd+F` 快捷键；
   - 表单 Sheet / 子列表内嵌过滤（如字体选择器、AI 模型选择）：直接在滚动列表内放置 `SearchField(fill: context.raisedSurfaceLevel.colorOf(colorScheme), hintText:, onChanged:)`。

```dart
PageScaffold(
  title: l10n.featureTitle,
  isLoading: isSyncing,
  primaryAction: IconButtonData(
    glyph: AppGlyphs.add,
    tooltip: l10n.scheduleAddAction,
    onPressed: _onAdd,
  ),
  iconActions: [
    IconButtonData(
      glyph: AppGlyphs.refresh,
      tooltip: l10n.settingsSyncAction,
      onPressed: isSyncing ? null : _onRefresh,
    ),
  ],
  menuItems: [
    PopupMenuItem(
      label: l10n.commonExport,
      glyph: AppGlyphs.export,
      onPressed: _onExport,
    ),
  ],
  body: Builder(
    builder: (context) => ListView(
      padding: context.listInsets.page(
        top: context.contentTopPadding,
        bottom: 20 + context.bottomInset,
      ),
      children: [...],
    ),
  ),
)
```

---

### 3.2 折叠切换顶栏 `CollapsingBarOverlay` 标准 4 步接入模板

参考实现：`lib/views/settings/plugins_view.dart`、`lib/views/homework/homework_view.dart`、`lib/views/timetable/timetable_view.dart`。

1. **步骤 1 — 持有并释放控制器**：
   在 `State` 中创建 `final _scrollController = ScrollController();` 与 `final _barCollapse = CollapsingBarController();`，并在 `dispose()` 中依次释放。
2. **步骤 2 — 外层包裹 `CollapsingBarOverlay`（含返回键避让）**：
   - 用 `trailingReservedWidth: collapsingBarTrailingWidth(context, buttonCount:, groupCount:)` 精准计算右侧预留宽度；
   - 若页面可能是压栈二级页（`ModalRoute.of(context)?.impliesAppBarDismissal == true`），必须计算 `leadingReserve = TonalButtonSize.bar.button + barButtonGap`，将其累加到 `maxCollapsedWidth`，并在 `switcherBuilder` 内随 `(_barCollapse.value - 0.10) / 0.90` 对切换器做 `Padding(padding: EdgeInsetsDirectional.only(start: lerpDouble(0, leadingReserve, rise)!))` 避让左侧返回按钮；
   - 在 `switcherBuilder` 中渲染 `LiquidGlassSegmentedControl<T>`（或自定义 `LiquidGlassCapsule`）。
3. **步骤 3 — 内层 `PageScaffold` + `CollapsingBarScrollObserver`**：
   - 标题传 `titleWidget: CollapsingBarTitle(progress: _barCollapse, title: ...)`；
   - `body` 内用 `Builder` + `CollapsingBarScrollObserver(controller: _barCollapse, child: ...)` 包裹主垂直滚动容器；
   - 滚动容器顶部留白设为 `context.contentTopPadding + collapsingBarExtraTopPadding`（+52dp），确保首条内容不钻入展开态胶囊底缘。
4. **步骤 4 — 切换 Tab 时同步收拢进度**：
   切换分段 Tab/视图并重置或更换滚动位置后，调用 `_barCollapse.scheduleSyncFromController(() => _scrollController)`，防止胶囊卡在半收拢/错位状态。

```dart
@override
Widget build(BuildContext context) {
  final hasLeadingBack = ModalRoute.of(context)?.impliesAppBarDismissal == true;
  final leadingReserve =
      hasLeadingBack ? TonalButtonSize.bar.button + barButtonGap : 0.0;

  return CollapsingBarOverlay(
    controller: _barCollapse,
    trailingReservedWidth: collapsingBarTrailingWidth(
      context,
      buttonCount: 1,
      groupCount: 1,
    ),
    maxCollapsedWidth: 232.0 + leadingReserve,
    switcherBuilder: (context, metrics) {
      final switcher = LiquidGlassSegmentedControl<MyTab>(
        segments: const [(MyTab.a, '分类 A'), (MyTab.b, '分类 B')],
        value: _tab,
        compact: (metrics.width - leadingReserve) < 180,
        onChanged: _selectTab,
      );
      if (leadingReserve <= 0) return switcher;
      return AnimatedBuilder(
        animation: _barCollapse,
        builder: (context, child) {
          final rise = Curves.easeInOutCubic.transform(
            ((_barCollapse.value - 0.10) / 0.90).clamp(0.0, 1.0),
          );
          return Padding(
            padding: EdgeInsetsDirectional.only(
              start: ui.lerpDouble(0, leadingReserve, rise)!,
            ),
            child: child,
          );
        },
        child: switcher,
      );
    },
    child: PageScaffold(
      titleWidget: CollapsingBarTitle(progress: _barCollapse, title: title),
      primaryAction: ...,
      body: Builder(
        builder: (context) => CollapsingBarScrollObserver(
          controller: _barCollapse,
          child: ListView(
            controller: _scrollController,
            padding: context.listInsets.page(
              top: context.contentTopPadding + collapsingBarExtraTopPadding,
              bottom: 20 + context.bottomInset,
            ),
            children: [...],
          ),
        ),
      ),
    ),
  );
}

void _selectTab(MyTab next) {
  if (_tab == next) return;
  setState(() => _tab = next);
  if (_scrollController.hasClients) _scrollController.jumpTo(0);
  _barCollapse.scheduleSyncFromController(() => _scrollController);
}
```

---

### 3.3 列表、分组与卡片（`DecorationListItem` / `Card` / 4 列网格）

| 组件/工具 | 适用场景 | 关键用法与注意点 |
| :--- | :--- | :--- |
| `SettingsList` | 设置页与纯配置列表页 | 自动应用 `horizontal: 16, top: contentTopPadding, bottom: 20 + bottomInset` |
| `DecorationListItem` + `generateGroup` | 分组列表行 | `generateGroup` 注入 `ItemPositionProvider` 自动生成首行/中间/末行圆角（`AppCorner.listGroup`）与像素对齐分隔线；多行复杂内容用 `alignment: ListRowAlignment.top` |
| `generateSection` / `generateSliverSection` | 带页眉/页脚的完整分组 | 组合 `ListHeader(title:, atTop:, actions:)` + 分组内容 + `ListFooter(text:, last:)`；`ListFooter` 自带 `_HangingBottom` 悬挂间距补偿，禁止手动在下面再加硬编码 `SizedBox` |
| `Card` | 独立信息块/可点卡片 | 常规大卡片传 `radius: AppCorner.lg`；纯展示不可点击卡片**必须传 `inert: true`**（避免禁用态灰化文字）；信息卡内边距用 `padding: figureCardPadding` |

**列表视图 vs 4 列网格卡片视图切换范式**（见 `lib/views/features/features_view.dart`）：
- 顶栏右侧提供单按钮切换 `FeatureLayoutMode.list` / `FeatureLayoutMode.card`（图标在 `AppGlyphs.appsList` 与 `HatuGlyphs.grid2x2` 间切换）；
- 列表模式使用 `generateSection`；卡片模式使用 `ListHeader` + 4 列等宽网格（`IntrinsicHeight` + `Row(crossAxisAlignment: CrossAxisAlignment.stretch)` + 列间 `SizedBox(width: infoSectionContentGap)` + 末行不足 4 列补 `Expanded(child: SizedBox.shrink())` 防止卡片被拉伸，行间 `SizedBox(height: 8)`）。

---

### 3.4 按钮选型与提交态避坑

| 按钮组件 | 视觉形态与适用场景 |
| :--- | :--- |
| `FilledButton` / `FilledButton.icon` | 主填充胶囊按钮，页面/空态/表单中的**唯一主操作** |
| `TonalButton` | 抬升表面填充胶囊（`TonalButtonSize`：`section`/`compact`/`bar`），适合次要独立操作（如「设为当前」「运行」「从剪贴板粘贴」） |
| `TonalButtonGroup` | 共享同一胶囊底面的图标按钮组（顶栏、卡片操作组） |
| `TextButton` / `TextButton.icon` | 无底色文字按钮，适合 `AlertDialog` 操作条、卡片内辅助操作（如卸载可配 `ButtonStyle.from(foregroundColor: colorScheme.error)`） |
| `OutlinedButton` / `OutlinedButton.icon` | 描边次要按钮 |
| `IconButton` / `IconButton.filled` | 纯图标按钮，必须传 `tooltip` 以保证无障碍与桌面悬停提示 |

#### 关键避坑：提交态禁用按钮必传 `key: ValueKey(<enabled>)`

在 `third_party/prism_ui/lib/button.dart` 中，`_StyledButtonState` 在 `initState()` 监听 `WidgetStatesController` 并调用 `setState(() {})`；而当 `onPressed` 从非空变为 `null`（或反向变化）时，若复用同一个 `Element`，`didUpdateWidget` 会同步调用 `_states.update(WidgetState.disabled, ...)`，从而在 widget 更新阶段同步触发 `setState()` 引发 Flutter debug 断言错误。

```dart
// ✅ 正确：通过 ValueKey 随禁用态重建，绕过 didUpdateWidget 同步 setState 断言
FilledButton(
  key: ValueKey(canSubmit),
  onPressed: canSubmit ? _submit : null,
  child: Text(l10n.commonConfirm),
)

// ❌ 错误：直接动态切换 onPressed 而不加 key，Debug 模式下可能触发 _StyledButtonState 断言
FilledButton(
  onPressed: canSubmit ? _submit : null,
  child: Text(l10n.commonConfirm),
)
```

---

### 3.5 弹窗、底部表单与锚定菜单

| 交互形态 | API 入口 | 响应式表现 | 规范细则 |
| :--- | :--- | :--- | :--- |
| 居中确认/说明弹窗 | `showFloatingDialog<T>` + `AlertDialog` | 全平台居中浮窗（圆角 `AppCorner.alert = 34`） | **iOS 动作顺序**：取消放首位（左），默认主动作放末位（右，自动填充）；末位是危险动作时传 `destructive: true`；含输入框时设 `hasFields: true` |
| 表单与录入工作流 | `showFormSheet<T>` | 窄屏：`SnapSheetRoute` 底部吸附<br>宽屏：`FormSheetRoute` 居中卡片（最大 440×720） | 内部用 `PageScaffold(resizeToAvoidBottomInset: true)`；自动注入 `ElevatedSurfaceTheme` |
| 列表/详情/说明浮层 | `showSheet<T>`（或可多档拖拽 `showSnapSheet<T>`） | 窄屏：`SnapSheetRoute` 底部吸附<br>宽屏：`showModalSideSheet` 侧边 Sheet | 通过 `SheetProps(detents: [...])` 指定停靠高度比例；轻量列表与说明优先用 `showSheet` |
| 锚定弹出菜单 | `PopupAnchor` + `PopupMenu` + `PopupMenuItem` | 紧贴触发控件液态展开 | 当前选中项用 `checked: true`；危险项设 `danger: true`；分段用 `section: PopupMenuSection(title: ...)` |

---

### 3.6 四态完整性与反馈规范

每个数据驱动页面必须完整覆盖 **加载态 / 空态 / 错误态 / 正常态** 四态：

1. **加载态**：
   - 首屏全页加载：使用居中 `ActivityIndicator()` 或 `ActivityIndicator.page()`；
   - 带缓存增量刷新：使用 `PageScaffold(isLoading: true)` 顶部 `LoadingBar`；
   - **严禁使用骨架屏**（不得引入 `Skeleton` 或矩形闪烁占位块）。
2. **空态与错态**：
   - 统一使用 `NullStatus(label:, description:, illustration:, action:)`；`illustration` 实现 `Illustration` 接口（错态置 `isError: true` 自动切为 `error` 配色）；
   - **Sliver 容器坑位必守**：在 `CustomScrollView` 的 `SliverFillRemaining(hasScrollBody: false)` 中放置 `NullStatus` 时，**必须包裹 `Center(child: IntrinsicHeight(child: NullStatus(...)))`**，以抵消 `NullStatus` 内部 `Align(alignment: Alignment(0.0, -0.2))` 与 `SingleChildScrollView` 导致的居中偏移与高度膨胀异常（见 `lib/views/homework/homework_view.dart`）。
3. **内联告警与表单校验**：
   - 错误/警告卡片或字段下方内联报错文本**必须包裹 `Semantics(liveRegion: true)`**，确保无障碍读屏器实时播报。
4. **轻量提示统一 `showAppToast`（`lib/ui/feedback/app_message.dart`）**：
   - 统一调用 `showAppToast(context, text, level: BannerLevel.xxx)`；

| `BannerLevel` | 指示点色（`ColorScheme`） | 默认驻留时长 | 适用场景 |
| :--- | :--- | :---: | :--- |
| `BannerLevel.info`（默认） | `colorScheme.primary` | `2200 ms` | 常规状态切换、已复制、已停用提示 |
| `BannerLevel.success` | `colorScheme.success` | `2200 ms` | 同步成功、保存成功、安装/导出成功 |
| `BannerLevel.warning` | `colorScheme.warning` | `2800 ms` | 非致命限制、剪贴板为空、部分降级提醒 |
| `BannerLevel.error` | `colorScheme.error` | `3200 ms` | 操作失败、网络/解析校验错误 |

- **默认驻留单一口径**：上表同时是 `third_party/prism_ui/lib/banner.dart` 中 `BannerLevel.duration` 的默认值（vendored 补丁，见 `VENDORED.md`），即 App Toast 与 `BannerHost` 横幅共用 2200 / 2800 / 3200 ms；调用侧显式传入 `duration:` 时以其为准；入退场时长（App Toast 入场 `200 ms` / 退场 `160 ms`，透明度分别 `Curves.easeOutCubic` / `Curves.easeInCubic`；`prism_ui` 横幅退场 `170 ms`）与可点击横幅的最短展示时长不受此口径约束。

---

## 4. 壳层、响应式、外观、字体与动效规范

### 4.1 壳层架构与响应式断点（`lib/ui/shell/home_page.dart`）

- **5 个主目的地（`AppDestination`，顺序即显示顺序）**：
  1. `timetable`（课表 · `HatuGlyphs.calendarDays`）
  2. `schedule`（日程 · `HatuGlyphs.calendarCheck`）
  3. `features`（功能 · `HatuGlyphs.grid2x2`）
  4. `homework`（作业 · `HatuGlyphs.clipboardCheck`）
  5. `profile`（我的 · `HatuGlyphs.circleUserRound`）
- **响应式断点**：通过 `ViewScope.isMobileOf(context)` 判断（不得自行硬编码 `MediaQuery` 阈值）：
  - `width < 600.0`（`mobileBreakpoint`）：底部导航，二级页压入根 `Navigator`（`CardPageRoute`）盖住底栏；
  - `width >= 600.0`：左侧边栏 `NavigationSidebar`，每个目的地包一层独立 `Navigator(pages: [RootPage(...)])`，二级页只在右侧内容区切换（`FadePageRoute`）；
  - `width > 840.0`（`sidebarExpandBreakpoint`）：侧栏支持展开/收起切换（`sidebarExpandedProvider`）。
- **底部导航样式（`NavigationBarStyle`）**：
  - `NavigationBarStyle.floating`（默认）：`NavigationDock` 悬浮胶囊，底部预留 `NavigationDock.insetOf(context)`；
  - `NavigationBarStyle.docked`：贴底固定 80dp `NavigationBar`（带顶部分隔线），底部预留 `80.0 + MediaQuery.paddingOf(context).bottom`。
- **宽屏侧栏模糊**：`sidebarBlur`（默认 `true`）开启时使用 `chromeSurface.withValues(alpha: 0.78)` + `BackdropFilter(sigmaX: 20, sigmaY: 20)`，关闭时使用实色 `chromeSurface`。
- **离屏常驻页隔离**：5 个目的地放在 `NeverScrollableScrollPhysics` 的 `PageView.builder` 中并通过 `KeepScope` 常驻，每页包裹：
  - `PageActivityScope(isActive: isActive)`
  - `TickerMode(enabled: isActive)`（禁止离屏页面继续空转 Ticker 重绘）
  - `ExcludeFocus(excluding: !isActive)`（阻止焦点移入离屏页面）
- **作业 48 小时红点**：`HomeworkBadge` 监听 `homeworkDueSoonProvider`，窄屏叠在 dock 图标上，宽屏叠在侧栏图标上（折叠侧栏展开面板通过 `OverlayPortal` 跟随定位），附带 `l10n.homeworkDueSoon` 无障碍语义。

### 4.2 全局悬浮球 `PluginFloatingBallOverlay`（`lib/ui/shell/plugin_floating_ball.dart`）

- 挂载在 `_HomeShell` 顶层 `Stack`（`Positioned.fill` 位于底部导航栏之上），监听 `floatingBallExtensionsProvider` 列表（对应各套组 `contributes.extensions` 中 `mount == floatingBall` 且已启用的条目），仅当列表非空时显示。
- 几何与安全边界：52×52 dp 圆形胶囊（`ValueKey('plugin_floating_ball')`），主色 `colorScheme.primary.withValues(alpha: 0.92)`，水平边距 `16.0`，垂直区间避开顶栏与底栏；支持跨会话持久化吸附比例（`floatingBallPositionProvider`）。
- 交互行为：支持 `GestureDetector` 全域拖动（拖动中 `duration: Duration.zero`），松手（`onPanEnd`）按水平中线自动吸附至左侧或右侧边缘（`220 ms`、`Curves.easeOutCubic`）；仅 1 项时点击直接调用 `PluginExtensionExecutor.execute(context, ref, singleItem)`，多于 1 项时展示角标数量并通过 `PopupAnchor` 展开聚合动作面板。

### 4.3 AI 超级助手入口与两段式负一屏交互规范

- **独立三态入口挂载（`lib/ui/shell/ai_entry_button.dart`、`lib/ui/shell/home_page.dart`）**：
  - 严禁修改 `third_party/prism_ui/` 或向 `AppDestination.values` 新增第 6 个 Tab，AI 入口作为独立胶囊挂载在既有 5 目的地导航之外：
  - **手机悬浮底栏态（`NavigationBarStyle.floating`）**：`AiStandaloneOrbButton`（`ValueKey('ai_standalone_orb_button')`）独立锚定在底部左侧（`start: 21`、`bottom: math.max(21.0, MediaQuery.paddingOf(context).bottom)`），自适应 `LiquidGlass` 与普通悬浮表面；右侧 `NavigationDock` 起点顺延至 `start: dockHeight + 10`；
  - **手机贴底态（`NavigationBarStyle.docked`）**：固定左侧渲染紧凑版 `AiStandaloneOrbButton(size: 48, compactLabel: true)`，右侧 `Expanded` 承载 `NavigationBar`；
  - **平板/桌面侧栏态**：左侧 `NavigationSidebar` 底部独立挂载 `AiSidebarEntryButton`，跟随 `expanded` 展开/收起态自动切换圆钮与完整胶囊。
- **两段式渐进 UI 与平滑容器形变（`lib/views/ai/ai_assistant_overlay.dart`、`ai_minus_one_dashboard.dart`）**：
  - **半屏对话**。从独立入口展开半屏，展示来源页上下文、对话时间线和输入栏。可从顶部进入全屏对话或负一屏看板，点击遮罩或返回可收起。
  - **第二段：全屏负一屏容器形变（`AiOverlayMode.fullScreen`）**：点击放大按钮通过 `_morphController`（`320 ms`、`Curves.easeOutCubic`，开启减少动画时直接跳转终态）将水平边距、底边距、高度与圆角（`AppCorner.xxl` → `0`）平滑形变至全屏负一屏，顶栏通过 `SegmentedControl<AiOverlayTab>` 在「负一屏看板（`dashboard`）」与「对话（`chat`）」间切换；
  - **负一屏看板**（`AiMinusOneDashboard`）展示问候、本地校园脉搏、简报入口、动态区与输入栏。人格、记忆和会话入口由对应助手面板维护，每人格最多保留 30 条会话。
- **豆包式按住说话三态手势、识图降采样与动画节能约束（`lib/views/ai/ai_composer_bar.dart`、`ai_chat_timeline.dart`）**：
  - **按住说话三态手势**：通过 `Listener` 追踪指针相对按压起点的位移划分三个交互区——默认区间**松手发送**（`_VoiceDragZone.send`）、上滑超过 `-56.0 dp`（`_slideCancelThresholdDy`）**取消发送**（`_VoiceDragZone.cancel`）、右滑超过 `64.0 dp`（`_slideEditThresholdDx`）**松手转入文字输入框微调**（`_VoiceDragZone.editText`）；
  - **波形与呼吸动画节流**：`AiStandaloneOrbButton` 的呼吸光环与 `_VoiceWaveformBars` 的 7 柱波形动画必须同时检查 `TickerMode.valuesOf(context).enabled && !context.disableAnimations`，离屏或系统开启「减少动画」时立即停止 `AnimationController` 并绘制静态终态；
  - **图片降采样与无 Material/Cupertino 约束**：识图附件上限 `8 MiB`，输入栏缩略图与气泡图分别显式传 `cacheWidth: 160` 与 `cacheWidth: 240`（`Image.file` 原生降采样）；`lib/views/ai/` 下全量组件严禁引入 `material.dart` / `cupertino.dart`，形状统一使用 `AppShape.*` + `ClipPath.shape` / `ClipRSuperellipse`，字阶统一 `AppTextStyle.*`，所有可见文案全量入 `lib/l10n/app_zh.arb`。

### 4.4 主题色、纯黑、字体、文本缩放与液态玻璃

定义于 `lib/app/app.dart`、`lib/app/brand.dart`、`lib/app/appearance_preferences.dart`、`lib/views/settings/appearance_view.dart`、`lib/data/core/native_bridge.dart`：

- **主题色预设与自定义调色盘**：内置 `defaultPrimaryColorValues` 8 个经典预设色（`0xFF007AFF`, `0xFFCB30E0`, `0xFFFF2D55`, `0xFFFF383C`, `0xFFFF8D28`, `0xFFFFCC00`, `0xFF34C759`, `0xFF8E8E93`），支持通过 `ThemeColorSwatches` + `CustomColorSheet` 新增、编辑、删除自定义主色及重置默认。
- **纯黑模式**：`pureBlack` 仅对 `Brightness.dark` 生效（`toPureBlack(settings.pureBlack)`）。
- **自定义字体与 CJK 回退**：通过 `NativeBridge.listSystemFonts()` / `pickFontFile()` 选取字体，经 `CustomFontRegistry.ensureLoaded(family:, path:)` 动态生成唯一运行期家族名 `hatu_custom_<hash>_<family>` 注册到 `FontLoader`；`ThemeData` 同步注入 `appFontFamilyFallback(platform:, locales: AppLocalizations.supportedLocales, fontFamily:)`，保证中文字符与符号不会因自定义西文字体缺失而回退到异体日文字形。
- **文本缩放**：`ThemeTextScale`（`system` / `small(0.85)` / `standard(1.0)` / `large(1.15)` / `extraLarge(1.3)`）及自定义滑块（UI 步进 `0.80..1.40` 分 12 档，存储兼容钳制 `0.75..1.5`）。
- **液态玻璃（`ThemeGlass`）**：`none`（关闭，默认）、`standard`（`LiquidGlassQuality.standard`）、`ultra`（`LiquidGlassQuality.ultra`）；开启减少透明效果时组件自动回退至磨砂/纯色表面。

### 4.5 动效规范与减少动画无障碍

- **通用动效参数基线**（全仓统一口径，新增动效优先复用；课表专属切换动画见下节清单）：
  - **展开/折叠**：统一 `ReducibleAnimatedSize(duration: midDuration, curve: Curves.easeOutCubic)`，即 `200 ms` + `easeOutCubic`（`midDuration` 由 `prism_ui/metrics.dart` 提供，默认 `alignment: Alignment.topCenter`）；
  - **内容切换**：通用（不含课表专属切换）`AnimatedSwitcher` 统一 `220 ms` + 入场 `Curves.easeOutCubic` / 退场 `Curves.easeInCubic`；当前 app 层共享调用点为 AI 服务商向导步骤，`timetable_animations.dart`、`timetable_view.dart` 与 `timetable_grid_view.dart` 内的 `AnimatedSwitcher` 属课表专属切换，走各自 220–300 ms 参数；
  - **胶囊滑动**：`LiquidGlassSegmentedControl` 与页面自绘胶囊（如空闲教室底栏）的滑动指示器统一 `250 ms` + `Curves.easeOutCubic`，时长经 `context.motionDuration(...)`；`prism_ui` 的 `SegmentedControl` 同口径；
  - **轻量提示**：`showAppToast` 默认驻留 `2200 / 2800 / 3200 ms`、入场 `200 ms` / 退场 `160 ms`（详见 3.6 节步骤 4）。
- **首页 Tab 切换（`TabAnimation`）**：
  - `TabAnimation.slide`（默认）：横向滑动（`kTabScrollDuration` + `Curves.easeOut`）；跨多页时先临时交换至相邻槽位再滑入，途经页面不构建不绘制；
  - `TabAnimation.fade`：通过 `_FadeTabPage` + `SnapshotWidget` 抵消横向位移实现原地叠化（`fadeTabDuration` + `fadeTabCurve`）。
- **课表三视图 14 套切换动画完整清单（`lib/app/appearance_preferences.dart` / `lib/views/timetable/timetable_animations.dart`）**：

| 视图类别 | 枚举值 | 中文名称 | 时长特征 | 视觉描述 |
| :--- | :--- | :--- | :--- | :--- |
| **周网格（5 套）**<br>`TimetableGridAnimation` | `sharedAxis` | 共享轴滑动 | `360 ms` | 横向平稳滑动并伴随柔和淡入淡出 |
| | `columnDomino` | 列多米诺波浪 | `820 ms` | 周一至周日按列依次错峰入场 |
| | `springDepth` | 景深弹性翻页 | `660 ms` | 带轻微景深缩放的立体弹性切周 |
| | `magneticFlip` | 磁力卡片翻转 | `760 ms` | 3D 透视翻转衔接新旧课表 |
| | `elasticParallax` | 弹性视差漂移 | `780 ms` | 前景卡片与网格背景分层视差滑动 |
| **周时间线（4 套）**<br>`TimetableTimelineAnimation` | `axisGrowth` | 轴线生长展开 | `420–820 ms` | 时间轴节点沿纵向依次舒展 |
| | `staggerSlide` | 错峰滑入 | `460–800 ms` | 课程卡片由近及远错位平推 |
| | `blindFold` | 百叶折叠展开 | `540–820 ms` | 卡片如百叶窗般流畅折叠切换 |
| | `liquidReveal` | 液态柔滑显现 | `580 ms` | 伴随轻微缩放与柔焦的液态显影 |
| **日视图（5 套）**<br>`TimetableDayAnimation` | `directionalPage` | 方向平移切换 | `340–620 ms` | 按前后日期方向顺滑平推 |
| | `liquidPill` | 液态胶囊过渡 | `520 ms` | 顶部日期胶囊与课程流联动过渡 |
| | `timelineRelay` | 时间流接力 | `620 / 680 ms` | 课程卡片按时间顺序接力入场 |
| | `tearCalendar` | 撕日历翻页 | `580 / 600 ms` | 拟物日历轻揭翻页动效 |
| | `containerTransform` | 容器形变展开 | `620 ms` | 焦点卡片平滑形变衔接日程详情 |

- **微动效与减少动画无障碍**：
  - 交互反馈微动效使用 `MotionGlyph`（支持 12 个绑定图标，参数详见 [图标动效](../ui-system/icon-motion.md)；减少动画下不播放关键帧，立即绘制对应填充态）；
  - 所有自定义动效**必须响应系统「减少动画」**：时长使用 `context.motionDuration(duration)`，或读取 `context.disableAnimations` / `MediaQuery.maybeDisableAnimationsOf(context)`，开启减少动画时直接跳转或绘制终态（由 `test/lint/motion_rules_test.dart` 静态守卫）。
  - **减少动画落地细则**：
    - 展开/折叠：`ReducibleAnimatedSize` 直接返回子节点，尺寸同帧到位（不得把零时长交给 `AnimatedSize`，见规则 M2）；
    - 内容切换：`AnimatedSwitcher` 跳过组件直接呈现目标子树，避免零时长过渡与残留退场帧；
    - 胶囊滑动：时长归零后同一帧落到目标分段；页面跨 Tab 重建时由 State 持有稳定 `GlobalKey`（如空闲教室 `_bottomBarKey`），使底栏元素被复用、指示器仍从旧位置续播 250 ms；
    - `prism_ui` 共享组件：导航底栏/侧栏弹簧与选中、路由（`DeferredPush`、`AlertDialog`、底部/侧边 Sheet、锚定菜单）、横幅、`AnimatedGlyph`、`AnimatedVisibility`、`ActivityIndicator` / `LoadingBar` 在减少动画时即时到位或改为静态绘制，正常模式的时长、曲线与弹簧参数一律不变；逐条登记于 [`VENDORED.md`](../../third_party/prism_ui/VENDORED.md)，由 `test/ui/prism_reduce_motion_test.dart` 覆盖两种模式。

---

桌面小组件的素材与原生接入条件见[后续计划](../后续计划.md)。跨页统一错误 Banner 与目的地页「再次点击回到顶部」为待推进交互，落地后在相应规范登记。

## 5. 图标双轨制与新增流程

### 5.1 唯一入口与选型顺序

```dart
import 'package:hatucampushub/ui/icons/icons.dart';
```

该文件统一导出 `prism_ui` 的 `Glyph`、`Glyphs`、`GlyphIcon`、`AnimatedGlyph` 以及本项目的 `AppGlyphs`、`HatuGlyphs`、`MotionGlyph`、`GlyphMotion`。

选型优先级：
1. **优先选用 `Glyphs` / `AppGlyphs`**（`prism_ui` 与 FlClash 原版图标）；
2. **缺失时选用或新增 `HatuGlyphs`**（基于 Lucide `0.468.0` 24×24 SVG 生成）；
3. **静态展示用 `GlyphIcon`**，导航选中过渡用 `AnimatedGlyph`，单次交互微动效用 `MotionGlyph(glyph:, motion:, trigger:, filled:)`。

### 5.2 新增 `HatuGlyphs` 图标标准操作步骤

1. 将 **Lucide `0.468.0`** 原始 24×24 SVG 放入 `assets_source/icons/lucide/<slug>.svg`（仅支持 `path` / `rect` / `circle` / `ellipse` / `line` / `polyline` / `polygon`，`viewBox` 必须为 `0 0 24 24`）。
2. 在 `assets_source/icons/lucide/roles.json` 按 SVG 内元素顺序登记 `"<slug>"`：
   - `"roles"` 数组每项取 `"body"`（选中填充）、`"detail"`（选中镂空）或 `"line"`（描边由 1.8 加粗至 2.2），至少包含一个 `"body"` 或 `"line"`；
   - RTL 需要水平镜像时加 `"matchTextDirection": true`。
3. 运行生成脚本并核验一致性：

```bash
python tool/lucide_to_glyph.py
python tool/lucide_to_glyph.py --check
```

4. 运行图标与动效测试并导出预览图目视验收（输出至 `output/preview/`）：

```bash
flutter test test/ui/icons
flutter test test/ui/icons --dart-define=EXPORT_PREVIEWS=true
```

---

## 6. 严格全量本地化（`app_zh.arb`）规范

1. **禁止硬编码 UI 可见文案**：所有新增或重构页面的标题、按钮、提示、空态、错误信息、Toast 与无障碍标签，必须先在 `lib/l10n/app_zh.arb` 新增条目，运行：

   ```bash
   flutter gen-l10n
   ```

   然后通过 `import 'package:hatucampushub/l10n/l10n.dart';` 使用 `context.l10n.xxx`（无 `BuildContext` 时调用 `lookupAppLocalizations(const Locale('zh'))`）。
2. **`prism_ui` 组件文案映射**：`UiLocalizations` 的文案来自 `app_zh.arb` 中 `ui*` 前缀条目，经 `lib/app/ui_localizations.dart`（`AppUiLocalizations.delegate`）注入 `PrismApp`。
3. **禁止手动修改 `lib/l10n/generated/`**：该目录完全由 `flutter gen-l10n` 根据 `l10n.yaml` 自动生成。
4. **`l10n.yaml` 与 ICU 转义规则**：
   - `l10n.yaml` 已配置 `template-arb-file: app_zh.arb`、`nullable-getter: false`、`use-escaping: true`。
   - 启用 `use-escaping: true` 时，含 `{placeholder}` 的消息内若需字面单引号 `'` 必须双写为 `''`，并优先使用中文引号 `「」` 替代英文单引号；所有带占位符的键须提供 `@key` 与 `placeholders` 类型声明（`String` / `int` / `double`）。
5. **存量收敛机制（`test/lint/architecture_and_ui_rules_test.dart`）**：
   - 守卫会对 `lib/` 下界面文件中的硬编码中文字符串进行静态检查；
   - 当前共有 **2 个历史视图文件（累计 14 处字符串基线，记录于 `_legacyChineseStringBaseline`）** 暂存于存量白名单，**基线只减不增**——任何新写文件与已清零文件若出现硬编码中文将直接导致 lint 测试失败；修改存量文件时需同步将对应文案迁入 `lib/l10n/app_zh.arb`、运行 `flutter gen-l10n` 并按真实剩余数下调基线。

---

## 7. UI/UX 12 条硬红线检查清单

开发提交与 Code Review 逐项核对：

| # | 硬红线规则 | ❌ 错误反例 | ✅ 正确做法 / 守卫方式 |
| :-: | :--- | :--- | :--- |
| 1 | 零 Material / Cupertino 导入 | `import 'package:flutter/material.dart';` | 只用 `widgets.dart` + `prism_ui` + `lib/ui/`；`import_rules_test.dart` 拦截 |
| 2 | 禁改 `third_party/prism_ui/` | 顺手改 `prism_ui` 源码调间距 | 业务层封装适配；确需补丁必须先报批并记录 `VENDORED.md` |
| 3 | 禁用 `ClipRRect` / `RoundedRectangleBorder` / `BoxDecoration(borderRadius:)` | `ClipRRect(borderRadius: ...)`、`BoxDecoration(borderRadius: ...)` | `ClipRSuperellipse` / `ShapeDecoration` + `AppShape.*`；`architecture_and_ui_rules_test.dart` 拦截 |
| 4 | 禁止内联 `fontSize` / `fontWeight` | `TextStyle(fontSize: 14, fontWeight: FontWeight.w600)` | 统一走 `AppTextStyle.xxx.of(context)` / `AppTextStyle.custom(...)`；lint 拦截 |
| 5 | 必须使用 `PageScaffold` | 手写 `Stack` + 自建顶栏 | 统一用 `PageScaffold`，`body` 内层包 `Builder` 读 `contentTopPadding` |
| 6 | WebView 必关浮动顶栏 | WebView 页保留默认 `floatingBar: true` | 显式传 `PageScaffold(floatingBar: false)`，防止 Android 合成卡顿；lint 拦截 |
| 7 | 折叠顶栏避让规范 | 切换器覆盖返回按钮或内容钻入切换器 | 配 `leadingReserve`、+`collapsingBarExtraTopPadding`、切 Tab 调 `scheduleSyncFromController` |
| 8 | 提交态禁用按钮必带 Key | `FilledButton(onPressed: busy ? null : ...)` | 传 `key: ValueKey(!busy)`，规避 `_StyledButtonState` 更新断言 |
| 9 | 禁骨架屏、规范四态 | 加载时画灰色 shimmer `Skeleton` | 用 `ActivityIndicator` / `LoadingBar`；`SliverFillRemaining` 内包 `Center(child: IntrinsicHeight(child: NullStatus(...)))` |
| 10 | 层级靠明度差、禁状态色整块铺底 | 给课程块整个背景涂高饱和学科色 | 表面用 `SurfaceLevel` 自动抬级；学科色仅画左侧 3dp 竖条或 8dp 圆点 |
| 11 | 内联报错带实时无障碍、轻提示统一 Toast | 自绘顶部横幅或 `Semantics` 缺失 | 内联提示包 `Semantics(liveRegion: true)`；轻反馈统一 `showAppToast` |
| 12 | 图标走统一入口、文案全量入 `app_zh.arb` | 直引 `Icons.*`/`HatuGlyph.*` 或硬编码中文 | 图标经 `package:hatucampushub/ui/icons/icons.dart` 引入；文案入 `app_zh.arb` + `flutter gen-l10n`，双规则 lint 拦截 |
