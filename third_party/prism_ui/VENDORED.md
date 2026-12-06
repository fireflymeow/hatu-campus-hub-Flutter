# prism_ui（vendored）

| 项 | 值 |
|---|---|
| 来源仓库 | https://github.com/chen08209/prism_ui （本机取自 FlClash 的 `plugins/prism_ui` 子模块） |
| commit | `cb1e76c35eec57e67eb5ac770641eaced954e2a6`（2026-11-23，`fix(list-row): measure a row as tall as it lays out`） |
| 版本 | 0.1.3（见 `pubspec.yaml`） |
| 拷入日期 | 2026-11-24 |
| 授权 | GPL-3.0（`LICENSE`）；内含第三方代码见 `NOTICE` |
| 改动 | 浮动导航图标选中态与尺寸、浮动顶栏背景模糊、横幅默认驻留统一为 2.2/2.8/3.2 秒、共享组件系统「减少动画」即时路径（见下文） |

只拷了 `lib/ shaders/ pubspec.yaml LICENSE NOTICE README.md CHANGELOG.md analysis_options.yaml lint_options.yaml`，
没有 `test/`、`build.yaml` 和 `.git`。`lib/generated/` 是上游已生成的 freezed 代码，本项目不跑 build_runner。

升级时整目录替换为新 commit 的同名文件，更新本表，并在根目录 `THIRD_PARTY_NOTICES.md` 同步 commit。
本目录不在 `flutter analyze` 范围内，也不要在这里改代码；确需补丁时先在汇报里提出。

本地修改：

- `lib/popup.dart` 保留 `maxVisibleItems` 的滚动上限与按需构建，由内容测定单行高度，修复 Android 中数字与中文使用不同回退字体时的行溢出。上游基线见上表。

- `lib/navigation_dock.dart` 按真实选中状态驱动 `AnimatedGlyph`，图标为 22 dp，图标与标签间隔为 2 dp；`_Lens` 仅在液态玻璃开启时求解并按 `(secondary, brightness)` 缓存 HCT 托盘色，避免底栏动画每帧重复执行 `HctSolver`；缓存 `_measureLabel` 文本测量；`_Lens` 与 `_HoverHighlight` 改为 `CustomPaint` 纯绘制避免弹簧动画触发 `RenderStack` 重排；`_GlassLens` 与 `_LensContent` 改由自定义 `RenderObject` 直接驱动 `LiquidGlassPane` 并以 `pushClipRSuperellipse` 替代逐帧 `ClipPath`/`Positioned`/`TweenAnimationBuilder`；`_RenderLensTint` 在放大镜不重叠时跳过 `markNeedsPaint` 并对 `_inside` 使用 `pushClipRSuperellipse`；`ElasticPress` 与底栏缩放改由 `_RenderPressTransform` 直接监听弹簧而不经过 `AnimatedBuilder` 重建。
- `lib/scaffold.dart` 的 `ScaffoldBar` 新增 `floating` 开关（默认 `true`），供 WebView 页面关闭浮动模糊顶栏与 `overhang`，避免 `BackdropFilter` 叠在 Android `PlatformView` 之上引发每帧合成开销。
- `lib/sheet_header.dart` 的 `FloatingHeader` 在顶部遮蔽带内添加受裁剪的 14 sigma 背景模糊。由于 `ShaderMask(blendMode: BlendMode.dstIn)` 会引入离屏图层阻断 `BackdropFilter` 对底层页面内容的采样，改为移除 `ShaderMask` 并通过 `FractionallySizedBox(heightFactor: effectiveFadeStart)`（`effectiveFadeStart = max(fadeStart, 0.72)`）直接限定顶部模糊区；顶部渐隐遮罩的最大不透明度调为 `0.88`，按 `(size, backgroundColor, fadeStart, overhang)` 缓存 `ui.Shader`，消除滚动文字穿透标题重影并保留平滑渐隐过渡，同时为 `child` 增加 `RepaintBoundary`。
- `lib/liquid_glass.dart`、`lib/liquid_glass_capture.dart` 与 `shaders/liquid_glass.frag`：
  - `liquidGlassCornerCurves` 去重相同圆角半径的曲线计算；`_LiquidGlassLayer` 缓存 `cornerCurves`、`rimUniforms` 与 `inner` 几何，并在 `_captureFrom` 前增加轻量标量/引用快速缓存检查以跳过稳态帧的 `mapping`/`_look`/`uniforms` 分配；缓存暗色 banner tint 与 `_frostFrom` 光学 `ColorFilter.matrix`；`_paintShadows` 直接使用 `addRSuperellipse`。
  - `liquid_glass_capture.dart` 将 `_Replay` 拆分为轻量的 `_ReplayPlan` 签名/指令收集阶段与按需回放阶段，整图集或单 band 命中缓存时完全跳过 `ui.PictureRecorder`/`Canvas` 创建与销毁；`_gather` 与 `_ReplayPlan` 使用预分配 `_TransformStack` 与纯平移快速路径；有界缓存 `ui.ImageFilter.blur`；复用 `_panes`/`_nextPanes` 集合避免每帧 `Set.difference` 分配。
  - `liquid_glass_capture.dart`（2026-12-05）在 `_place` 拒绝宽或高不大于 0 的捕获槽位，并由 `_snapshot` 对空 band 或零尺寸图集复用上一帧 atlas、首次无可用 atlas 时安全跳过本轮发布，避免冷启动偶发 `Invalid image dimensions` 整屏红屏。
  - `shaders/liquid_glass.frag` 为 glow `exp()`（`uGlow.z > 0.0`）、rim 高光 ALU（`uLight.x > 0.0`）与 `endShade` `exp()`（`uLight.z != 0.0`）增加 uniform 分支守卫。
- `lib/common_button.dart` 为 `ButtonStyle` 与 `ButtonThemeData` 实现 `==`/`hashCode`，并提供按 `Expando<ReverseAnimation>` 记忆化的 `reverseAnimationOf`。
- `lib/banner.dart` 的 `BannerLevel.duration` 默认驻留改为普通/成功 `2200 ms`、警告 `2800 ms`、错误 `3200 ms`，与宿主 `lib/ui/feedback/app_message.dart` 的 `showAppToast` 口径一致；仅改默认驻留，入退场时长（`_exitDuration` 等）、布局、`_queuedHold` 队列节流、可点击横幅的 `_actionMinDuration` 下限与拖拽手势均未改动。上游基线 `cb1e76c35eec57e67eb5ac770641eaced954e2a6` 为 `info/success 3s`、`warning 5s`、`error 6s`；升级上游时须复核并重新套用，同步删除该条记录。
- `lib/icons/glyph.dart` 与 `lib/icons/glyph_painter.dart`：在 `GlyphShape` 基类用 `Expando` 统一缓存 7 个子类的 `Path` 与 `bounds`，在 `Glyph` 缓存 `hasDetails`；`GlyphPainter` 在不透明且无 detail 镂空时跳过 `canvas.saveLayer`。
- `lib/list_row_separator.dart`：仅当 `_paintedOverhang != null` 时注册到 `_PixelRealignment._rows`；`_PixelRealignment._check` 按容器批量缓存祖先 `getTransformTo(null)`；`updateRenderObject` 仅在下方邻居变化或高亮状态变更时触发 `markNeedsPaint`。
- `lib/surface.dart` 与 `lib/dialog.dart`：`Surface` 在 `OutlinedBorder.side == BorderSide.none` 时省略 `_ShapeSidePainter`，在 `elevation == 0 && clipBehavior == Clip.none` 时跳过 `PhysicalModel`/`PhysicalShape`，并暴露 `RenderSurfaceBox` 供 `dialog.dart` 的 `_surfaceIn` 定位弹窗表面。
- `lib/page_transition.dart`：记忆化 `_settlingTimeOf`；通过 `canvas.translate` 复用左右两组静态 `ui.Gradient.linear` 阴影着色器；`_paintBesideCard` 跳过零圆角与空区域且免除列表分配。
- `lib/press_surface.dart`、`lib/card_surface.dart`、`lib/card.dart` 与 `lib/press_sparkle.dart`：按需延迟创建 `PressSparkles`；在 `progress >= 1.0` 时短路颜色与描边插值；对 `RoundedSuperellipseBorder` 使用 `pushClipRSuperellipse`/`clipRSuperellipse`；在 `_Sparkle` 中提升三角函数常量并避免逐帧列表分配；`Card` 改用 `IconTheme.merge` 收窄依赖范围。

系统「减少动画」（`MediaQueryData.disableAnimations`）补丁——均基于上表 commit `cb1e76c35eec57e67eb5ac770641eaced954e2a6` 的本地改动；正常模式的毫秒值、曲线、弹簧参数、布局与手势一律未动，只在 `disableAnimations == true` 时改走即时路径。守卫测试见 `test/ui/prism_reduce_motion_test.dart`（两种模式各跑一遍）；app 层同类守卫为 `test/lint/motion_rules_test.dart` 的 M1–M4 四条规则（口径见 `docs/foundation/ui-ux-guidelines.md` 1.3 节与 4.5 节）。

- `lib/motion.dart`：新增 `reducedMotionOf(BuildContext)`，用 `getInheritedWidgetOfExactType<MediaQuery>()` 在 build 之外（路由 `install()` 期间）读取禁用动画，且不给导航器注册 `MediaQuery` 依赖。
- `lib/deferred_push.dart`（`DeferredPushRouteMixin.createAnimationController`）、`lib/dialog.dart`（`AlertMotionRouteMixin`，`FormSheetRoute` 同样受益）、`lib/side_sheet.dart`（`ModalSideSheetRoute.createAnimationController`）、`lib/popup.dart`（`AnchoredPopupRoute.createAnimationController` 与 `didPop`）：减少动画时把进入/退出时长置零，路由当帧落在目标处（`AnimationController` 的零时长同步完成分支，不启动 ticker）。
- `lib/page_transition.dart`：`CardRouteMixin.didPush` 在减少动画时不再 `settleTo(1)`，避免零时长之后仍留一条弹簧驱动的 ticker；正常模式的 push 弹簧、launch speed 与 settle 判定不变。
- `lib/snap_sheet.dart`：`SnapSheetRoute.createSimulation` 在减少动画时返回 `null`（改由零时长控制器驱动，`transitionDuration` 才会生效），`_restore` 直接置位、`_close` 跳过回弹直接关闭，`_SheetModel._settleTo` 直接落到目标档位；拖拽中的跟手与档位/投掷判定逻辑照旧。
- `lib/navigation_dock.dart`：`_Spring` 增加 `instant`，开启时 `springTo` 直接 `jumpTo` 目标（并在切换瞬间结束进行中的模拟、停掉 ticker）；`_ElasticPressState`（`ElasticPress`）与 `_FloatingNavigationBarState` 在 `didChangeDependencies` 里按 `context.disableAnimations` 打开。弹簧表、放大镜、jelly、hover 等参数在正常模式完全不变。
- `lib/icons/animated_glyph.dart`、`lib/sidebar.dart`（展开 `TweenAnimationBuilder`、抽屉 `_overlayExpansion`、`_SelectionIndicator`）与 `lib/animated_visibility.dart`：时长统一走 `context.motionDuration(...)`，减少动画时零时长直接落到终态，正常模式仍是 350 / 250 / 320 / 300 ms 原值。
- `lib/banner.dart`：`_drop` / `_drag` 弹簧与退场 `_exitDuration` 在减少动画时即时，`_fade` 同步零时长；横幅驻留与排队计时（`BannerLevel.duration`、`_queuedHold`）一律不动——默认驻留仍取上文「`BannerLevel.duration` 统一为 2200 / 2800 / 3200 ms」的口径，两处补丁互不覆盖。
- `lib/popup.dart`：`_PopupMorph` 新增 `instant`，减少动画时只画卡片本体（不画 platter/液滴/回弹的中间帧）；`_PopupMenuState._springTo` 直接置位子层级展开值；`PopupValueText` 在零时长时不再套 `AnimatedSize`（`AnimatedSize` 不能直接吃 `Duration.zero`），改由 `AnimatedSwitcher` 直接换值，正常模式的 `AnimatedSize` + `AnimatedSwitcher` 组合保持原样。
- `lib/loading.dart`：减少动画时 `ActivityIndicator` 的 `_progress` 不 `repeat()`（`didChangeDependencies` 里判停），`LoadingBar` 的循环不启动、`_presence` 零时长；两个 painter 的 `still` 分支改为只画一帧静态图形（原先仍用 `progress` 做透明度呼吸并逐帧重绘），正常模式的转动与 240/200/1800 ms 参数不变。
