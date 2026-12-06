# 湖应通图标动效

动效参数来自 Lucide Animated 的本地源码快照
`0f9920917a5d45d1d263299d56f9015c69c21b70`。项目以 Lucide 0.468.0 的轮廓为绘制几何。
Lucide Animated 的 MIT 许可及版权声明收录在 [第三方许可](../../third_party/licenses/LICENSE.lucide-animated)。
[Lucide Animated 源码](https://github.com/pqoqubbw/icons/tree/0f9920917a5d45d1d263299d56f9015c69c21b70/icons)

下表时长和延迟以毫秒计，位移以 24 格坐标计，旋转以角度计。未给出时间点的多关键帧均匀分段，未指定的关键帧缓动按本地 Motion 生成器的 `easeInOut` 处理。`easeInOut` 是 `cubic-bezier(.42,0,.58,1)`，`easeOut` 是 `cubic-bezier(0,0,.58,1)`。上游以悬停结束触发还原，Flutter 在单次播放结束自动回到静止图标。

| Flutter 对应 | 上游原参数 | Flutter 移植 |
| --- | --- | --- |
| `bell` | 整体旋转 `[0,-10,10,-10,0]`，500，easeInOut。 | 同关键帧和时长，SVG 中心 `(12,12)` 为转轴。 [bell.tsx](https://github.com/pqoqubbw/icons/blob/0f9920917a5d45d1d263299d56f9015c69c21b70/icons/bell.tsx) |
| `calendarCheck` | 勾线长度和透明度均为 `[0,1]`，400，easeInOut，静止均为 1。 | 以路径度量揭示勾线，并同步过渡透明度。选中时揭示镂空的勾。 [calendar-check.tsx](https://github.com/pqoqubbw/icons/blob/0f9920917a5d45d1d263299d56f9015c69c21b70/icons/calendar-check.tsx) |
| `calendarDays` | 六点各以 400 播放透明度 `[1,.3,1]`，时间点 `[0,.5,1]`，每点多延迟 100，从左上到右下。 | 使用同样的延迟、透明度与顺序，总长 900。选中时用同样的透明度调节日期镂空。 [calendar-days.tsx](https://github.com/pqoqubbw/icons/blob/0f9920917a5d45d1d263299d56f9015c69c21b70/icons/calendar-days.tsx) |
| `clipboardCheck` | 勾线长度和透明度均为 `[0,1]`，300，easeInOut。上游静止态的勾为透明。 | 播放时沿用原参数，Flutter 静止态保留可见的勾以表明图标语义。 [clipboard-check.tsx](https://github.com/pqoqubbw/icons/blob/0f9920917a5d45d1d263299d56f9015c69c21b70/icons/clipboard-check.tsx) |
| `fileText` | 整体缩放 `1→1.05`，300，easeOut。三条文字路径的长度 `[1,0,1]`，700，延迟 300、500、700。上游也给 SVG `path` 配置了 `x1`、`x2`，这些属性作用于 SVG `line`。 | 保留整体缩放和从右端展缩的路径长度变化。最后一行完成后以 300、easeOut 恢复整体缩放，总长 1700。 [file-text.tsx](https://github.com/pqoqubbw/icons/blob/0f9920917a5d45d1d263299d56f9015c69c21b70/icons/file-text.tsx) |
| `graduationCap` | 帽身以 `(12,12)` 为中心旋转 `[0,-2,2,0]`，Y 位移 `[0,-2,0]`，600，easeInOut。帽穗绕顶端旋转 `[0,15,-10,5,0]`，800，延迟 100，easeInOut。 | 沿用帽身的运动和帽穗的嵌套旋转，帽穗轴心取 Lucide 路径顶端 `(22,10)`，总长 900。 [graduation-cap.tsx](https://github.com/pqoqubbw/icons/blob/0f9920917a5d45d1d263299d56f9015c69c21b70/icons/graduation-cap.tsx) |
| `heartPulse` | 心形瞬间隐藏。先画心电线，长度 `[0,1]`、偏移 `[1,0]`、600、linear，再于 500 内以 easeOut 从零画心形。两条线各在自己的前 100 淡入。心形随后以 `(12,12)` 为中心缩放 `[1,1.08,1]`，每次 900，easeInOut，共两次。 | 同样的三阶段，总长 2900。借由路径度量从尾端揭示心电线。填充期间，心形完整轮廓的填充随描边揭示进度渐入。 [heart-pulse.tsx](https://github.com/pqoqubbw/icons/blob/0f9920917a5d45d1d263299d56f9015c69c21b70/icons/heart-pulse.tsx) |
| `mapPin` | 整体 Y 位移 `[0,-5,-3]`，500，时间点 `[0,.6,1]`。内圈延迟 300，长度 `[0,1]`、偏移 `[.5,0]`、500，透明度 `[0,1]`、100。 | 同参数，以路径度量绘制内圈。内圈完成后整体以 300、easeOut 落回原位，总长 1100。 [map-pin.tsx](https://github.com/pqoqubbw/icons/blob/0f9920917a5d45d1d263299d56f9015c69c21b70/icons/map-pin.tsx) |
| `mic` | 话筒胶囊 Y 位移 `[0,-3,0,-2,0]`，600，easeInOut。 | 保留胶囊位移与时序，支架保持原位。 [mic.tsx](https://github.com/pqoqubbw/icons/blob/0f9920917a5d45d1d263299d56f9015c69c21b70/icons/mic.tsx) |
| `download` | 箭头整体向下移动 2，弹簧刚度 200、阻尼 10、质量 1。离开悬停时回到 Y=0。 | 以相同参数求阻尼弹簧响应，分配 900 用于下移。再用 Motion 默认变换弹簧的刚度 500、阻尼 25、质量 1，分配 600 回到原位，总长 1500。 [download.tsx](https://github.com/pqoqubbw/icons/blob/0f9920917a5d45d1d263299d56f9015c69c21b70/icons/download.tsx) |
| `arrowRight` | 横线长度 `[14,9,14]`，箭头 X 位移 `[0,-3,0]`，400。 | 用路径度量缩短横线，并同步平移箭头。镜像沿用 Glyph 的文字方向设置。 [arrow-right.tsx](https://github.com/pqoqubbw/icons/blob/0f9920917a5d45d1d263299d56f9015c69c21b70/icons/arrow-right.tsx) |
| `history` | 外围箭头旋转至 −50°，弹簧刚度 250、阻尼 25。时针绕接点转至 −360°，600，`cubic-bezier(.4,0,.2,1)`。分针绕接点转至 −45°，500，easeInOut。 | 轴心均取 `(12,12)`。播放时把 Lucide 的双针连续路径从接点拆为两段。600 后外围箭头用同一弹簧回位，分针以 500、easeInOut 回位。时针转完一周已在静止位置，总长 1200。 [history.tsx](https://github.com/pqoqubbw/icons/blob/0f9920917a5d45d1d263299d56f9015c69c21b70/icons/history.tsx) |

## 使用方式

```dart
MotionGlyph(
  glyph: HatuGlyphs.calendarCheck,
  motion: GlyphMotion.calendarCheck,
  trigger: tapCount,
  filled: selected,
)
```

首次绘制为静止态。为每次点击递增 `tapCount`，或用需要观察的状态值作为 `trigger`。状态在新的 `trigger` 到达时从头播放动效。`filled` 独立控制与 `AnimatedGlyph` 一致的 350ms easeInOutCubic 填充和最多 10% 的选中弹跳。系统开启减少动画时不播放关键帧，图标立即绘制对应的填充态。预览与测试可通过 `progress` 直接指定帧。

静止帧交给 prism_ui 的 `GlyphIcon`。播放帧需要对独立路径应用变换、显隐与长度，继续使用 prism_ui 的 24 格路径，保持 1.8 的基本描边、2.2 的选中线宽以及 `fill=0.5` 的细节转换时点。两层效果使用相同的 Glyph 角色，镂空只作用于图标自身的绘制层。动效绑定所列的 12 个 HatuGlyphs 常量及其 SVG 形状顺序。
