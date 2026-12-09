<a id="readme-top"></a>

<div align="center">

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/assets/readme-banner-dark.svg" />
  <source media="(prefers-color-scheme: light)" srcset="docs/assets/readme-banner-light.svg" />
  <img alt="湖应通 · hatu-campus-hub" src="docs/assets/readme-banner-light.svg" width="100%" />
</picture>

<br />
<br />

<img src="docs/assets/logo-256.png" width="84" alt="湖应通应用图标" />

<h1>湖应通 · hatu-campus-hub</h1>

<p>
  <strong>把分散的校园网页、教务、作业与 AI 助手，收进一个液态玻璃 Android 客户端</strong>
</p>

<p>
  <a href="LICENSE"><img src="https://img.shields.io/badge/License-GPL--3.0-blue.svg?style=flat-square" alt="GPL-3.0 License" /></a>
  <img src="https://img.shields.io/badge/Android-8.0%2B%20(API%2026)-3DDC84.svg?style=flat-square&logo=android&logoColor=white" alt="Android 8.0+" />
  <img src="https://img.shields.io/badge/Flutter-3.50.1-02569B.svg?style=flat-square&logo=flutter&logoColor=white" alt="Flutter 3.50.1" />
  <img src="https://img.shields.io/badge/Version-0.1.0%2B1%20Preview-orange.svg?style=flat-square" alt="Version 0.1.0+1 Preview" />
  <a href="https://github.com/fireflymeow/hatu-campus-hub-Flutter/actions/workflows/ci.yml"><img src="https://img.shields.io/github/actions/workflow/status/fireflymeow/hatu-campus-hub-Flutter/ci.yml?branch=main&style=flat-square&label=CI" alt="CI" /></a>
  <a href="https://github.com/fireflymeow/hatu-campus-hub-Flutter/actions/workflows/nightly-apk.yml"><img src="https://img.shields.io/github/actions/workflow/status/fireflymeow/hatu-campus-hub-Flutter/nightly-apk.yml?branch=dev&style=flat-square&label=Nightly%20APK" alt="Nightly APK" /></a>
  <a href="https://github.com/fireflymeow/hatu-campus-hub-Flutter/stargazers"><img src="https://img.shields.io/github/stars/fireflymeow/hatu-campus-hub-Flutter?style=flat-square&color=F59E0B" alt="GitHub Stars" /></a>
  <a href="https://github.com/fireflymeow/hatu-campus-hub-Flutter/issues"><img src="https://img.shields.io/github/issues/fireflymeow/hatu-campus-hub-Flutter?style=flat-square&color=6366F1" alt="GitHub Issues" /></a>
</p>

<p>
  <a href="#核心亮点">核心亮点</a> ·
  <a href="#界面预览">界面预览</a> ·
  <a href="#全景功能">全景功能</a> ·
  <a href="#插件套组与微内核">插件微内核</a> ·
  <a href="#架构与技术栈">架构设计</a> ·
  <a href="#快速开始">快速开始</a> ·
  <a href="#隐私与数据边界">隐私边界</a> ·
  <a href="#参与贡献">参与贡献</a>
</p>

</div>

> [!IMPORTANT]
> 本项目为**非官方开源客户端**，与湖南应用技术学院、超星学习通、传智教育、FlClash 及 `prism_ui` 均无隶属或背书关系。
> 当前处于 **预览阶段（`0.1.0+1`）**，未上架应用商店；学校接口可能随教务系统调整而变化，请以实际使用为准。

---

## 核心亮点

<table>
  <tr>
    <td width="50%" valign="top">
      <h3>🌊 Liquid Glass 液态玻璃美学</h3>
      <p>
        基于内置（vendored）的 <a href="third_party/prism_ui/VENDORED.md"><code>prism_ui</code></a>（源自 FlClash）深度构建：液态玻璃材质、超椭圆圆角、弹簧微动效与响应手机/平板双形态壳层，业务代码完全脱离 Material / Cupertino 默认观感。
      </p>
    </td>
    <td width="50%" valign="top">
      <h3>🧩 空白容器 · 微内核插件套组</h3>
      <p>
        客户端本体是克制的空白宿主，课表、教务、作业与拓展能力均由 <code>schemaVersion: 2</code> 声明式套组提供。支持本地文件、HTTPS 链接、JSON 与静态仓库导入，节点级独立启停，便于向其他高校扩展。
      </p>
    </td>
  </tr>
  <tr>
    <td width="50%" valign="top">
      <h3>✨ AI 超级助手与两段式负一屏</h3>
      <p>
        兼容 OpenAI Chat Completions / Responses 双协议，支持 SSE 流式输出、Markdown / 数学公式 / Mermaid 图示、识图导入日程、自定义人设与长期记忆，以及零 Token 消耗的「今日校园脉搏」看板。
      </p>
    </td>
    <td width="50%" valign="top">
      <h3>🔐 零后端 · 本地优先与硬件加密</h3>
      <p>
        不托管账号、不设自建后端、无统计/广告/崩溃上报 SDK。客户端直连学校教务、图书馆与作业平台；缓存落本机 SQLite，账号凭据与 AI 密钥统一封装进 Android Keystore 加密信封。
      </p>
    </td>
  </tr>
</table>

---

## 界面预览

<div align="center">
  <table>
    <tr>
      <td align="center" width="20%">
        <img src="docs/assets/screenshots/timetable.jpg" width="180" alt="课表视图" />
        <br />
        <sub><strong>周课表与学科色条</strong></sub>
      </td>
      <td align="center" width="20%">
        <img src="docs/assets/screenshots/schedule.jpg" width="180" alt="日程日历" />
        <br />
        <sub><strong>日程日历与截止提醒</strong></sub>
      </td>
      <td align="center" width="20%">
        <img src="docs/assets/screenshots/homework.jpg" width="180" alt="跨平台作业聚合" />
        <br />
        <sub><strong>跨平台作业聚合</strong></sub>
      </td>
      <td align="center" width="20%">
        <img src="docs/assets/screenshots/ai-assistant.jpg" width="180" alt="AI 超级助手" />
        <br />
        <sub><strong>AI 助手与通知解析</strong></sub>
      </td>
      <td align="center" width="20%">
        <img src="docs/assets/screenshots/plugins.jpg" width="180" alt="插件中心" />
        <br />
        <sub><strong>微内核插件中心</strong></sub>
      </td>
    </tr>
  </table>
</div>

---

## 全景功能

| 模块 | 核心能力 |
| :--- | :--- |
| 📅 **课表** | 网格 / 时间线 / 日视图切换、按周滑动与多套切周动画、单双周与节次作息、学科识别色、课程详情一键加入日程；顶栏铃铛直达站内通知并带未读角标。 |
| ✅ **日程** | 今日核心、日历与四象限视图；未排期待办；**零 AI Key 离线快录**（自动解析日期、时刻、分类、优先级）；AI 文本导入；跨平台作业截止投影与系统提醒。 |
| 🏫 **校园功能** | 由已启用套组节点动态驱动：成绩与绩点、培养方案、站内通知、空闲教室查询与借用提交（含跨退幂等锁）、图书馆（馆务、座位预约、电子资源）、钉钉校园入口。 |
| 📝 **跨平台作业** | 聚合超星学习通、传智教育与声明式插件作业源；课程封面降采样缓存、截止时间聚合、单课程刷新、会话管理与待办 TXT 导出。 |
| 🤖 **AI 助手** | 独立悬浮/侧栏入口拉起两段式浮层；OpenAI 兼容双协议流式对话、思考过程折叠、Markdown / LaTeX / Mermaid 渲染、识图转日程、自定义人设与记忆管理。 |
| 🔔 **系统提醒** | 课程与日程双通道本地闹钟通知、锁屏隐私脱敏、系统权限诊断、点击通知直达对应课程或待办。 |
| 🎨 **个性外观** | 深浅色与纯黑暗色、品牌种子色与自定义调色盘、本机系统字体扫描与字号缩放、液态玻璃档位、悬浮/贴底导航栏、多套课表切换动效。 |
| 🧩 **插件中心** | 本地文件 / HTTPS 链接 / JSON 文本 / 静态仓库订阅导入；安装前完整权限与域名确认、SHA-256 校验、套组内节点级细粒度开关。 |
| 🔄 **应用内更新检查与关于页** | 关于页手动检查 GitHub Releases 新版本，按设备 ABI 匹配 APK 资产；仅接受可信仓库 Release 链接，可选择加速镜像或官方链接并交外部浏览器打开；展示 GitHub 贡献者与赞助名单。 |
| 🩺 **诊断导出** | 设置页确认后生成 `schemaVersion: 1` 的 JSON 诊断报告，汇聚应用、设备白名单字段、插件启停、账号/AI/提醒状态与最近事件；凭据、个人身份与本机路径多重脱敏并做 fail-closed 校验，经系统分享面板导出。 |
| 👤 **我的与设置** | 本地头像与昵称、教务与各作业平台账号同步管理、提醒设置、外观、插件中心、AI 供应商配置与关于页。 |

> [!TIP]
> **空白容器机制**：应用以「空白容器宿主」启动，首次启动仅随包播种 **3 个官方套组**（湖应教务、学习通、传智）。播种只在用户从未做过任何插件选择时执行一次；卸载或禁用后不会自动回装。其他高校接入可参考 `plugins/` 中的 AISchedule 示例套组。

---

## 插件套组与微内核

湖应通将学校协议与平台能力完全解耦为声明式单文件套组（`.hatuplugin.json` / `.hatuplugin`，`schemaVersion: 2`，体积上限 `2 MB`），通过 `contributes` 向五个正交贡献域注册能力：

```text
.hatuplugin (schemaVersion: 2)
 ├── timetable         课表数据源与周视图适配（含 aischedule_js 零外联沙箱）
 ├── featureSections   校园功能分组与业务入口（教务查询、图书馆、钉钉等）
 ├── homeworkProviders 声明式作业平台接入
 ├── extensions        页面顶栏拓展按钮与全局可拖拽悬浮球
 └── hooks             可仅声明能力接管而不附带独立功能页
```

- **导入必确认**：从本地文件、粘贴 JSON、HTTPS 套组直链、HTTPS 仓库索引四种外部入口导入时，均会弹出安装确认页，完整展示元信息、贡献清单、允许域名与权限标签。
- **完整性校验**：订阅 HTTPS 静态仓库时校验文件 SHA-256（索引条目当前允许省略摘要，但发布方规范要求必须提供摘要，详见 [套组包规范 v2](docs/plugin_package_spec.md)）。
- **脚本沙箱**：`aischedule_js` 等适配脚本运行于零外联沙箱，外部链接强制 HTTPS。

> 仓库内置示例位于 [`plugins/`](plugins/)，单能力示例位于 [`docs/examples/`](docs/examples/)。
> 深入阅读：[套组包规范（v2）](docs/plugin_package_spec.md) · [微内核完整设计](docs/plugin_suite_complete_design.md) · [插件边界约束](docs/foundation/plugin-and-extension-rules.md)

---

## 架构与技术栈

```mermaid
flowchart TB
  subgraph UI["表现层 · Presentation"]
    V["lib/views · 五大主目的地 / AI 浮层 / 设置子页"]
    U["lib/ui · PageScaffold / 响应式导航壳 / 图标 / Toast"]
    A["lib/app · 主题偏好 / 登录协调 / 本地化"]
  end
  subgraph DATA["数据与领域层 · Domain & Data"]
    D["lib/data · 22 个业务子域 · Riverpod 3 切片状态"]
    P["插件套组 · Schema v2 微内核"]
  end
  subgraph LOCAL["本机存储 · Local-First"]
    S[("SQLite (Drift) · revision 乐观锁")]
    K[("Android Keystore · 硬件级加密信封")]
  end
  subgraph EXT["外部直连 · Zero Backend"]
    E["学校教务 / 图书馆 / 作业平台"]
    AI["用户自配 AI 供应商"]
  end

  V --> U
  V --> A
  V --> D
  P --> D
  D --> S
  D --> K
  D -->|HTTPS| E
  D -->|HTTPS| AI
  D <--> N["Android 原生薄壳 · 4 条 MethodChannel"]
```

| 维度 | 选型与工程约束 |
| :--- | :--- |
| **UI 与动效** | `prism_ui`（vendored）、Lucide 24-grid 矢量字形（`HatuGlyphs`）、Lobe Icons 品牌图标、12 种一次性微动效与系统「减少动画」降级。 |
| **状态与分层** | Riverpod 3（`.select` 细粒度切片订阅），严格单向分层（`lib/data/` 禁止反向依赖 `lib/views/`），异步写入串行化。 |
| **三层存储** | Drift SQLite（带 `revision` 乐观锁防并发覆写）+ Android Keystore 加密信封 + Provider 内存态。 |
| **原生薄壳** | 仅保留系统强制能力：课程/日程精准闹钟与通知、字体与 SAF 文件选择、二维码保存相册、Keystore 安全等级探测（4 条 `MethodChannel`）。 |
| **自动化守卫** | `test/lint/` 静态扫描分层依赖、UI 形状、硬编码文案、图标出口、WebView 规范、脱敏与旧版兼容回潮。 |

<details>
<summary>📂 <strong>展开查看仓库目录导航</strong></summary>

<br />

| 路径 | 职责说明 |
| :--- | :--- |
| [`lib/views/`](lib/views/) | 页面层：五个主目的地、AI 超级助手浮层、设置子页与各功能二级页 |
| [`lib/data/`](lib/data/) | 数据层：教务协议、课表、日程、作业、AI、插件、提醒、关于页数据、诊断导出、存储与安全（共 22 个子域） |
| [`lib/app/`](lib/app/) | 应用壳层：主题与品牌常量、全局登录协调、本地化适配 |
| [`lib/ui/`](lib/ui/) | 公共 UI：页面骨架、折叠顶栏、响应式导航壳、图标与 Toast |
| [`lib/l10n/`](lib/l10n/) | `app_zh.arb` 与 `flutter gen-l10n` 生成的本地化代码 |
| [`android/`](android/) | Android 原生薄壳（Kotlin）与 Gradle 构建配置 |
| [`plugins/`](plugins/) | 官方与社区示例套组包、静态索引 `index.json` |
| [`test/`](test/) | 数据层单元测试、Widget 测试与 `test/lint/` 架构守卫 |
| [`docs/`](docs/) | 四份地基手册、插件规范、UI 体系与路线图，索引见 [docs/README.md](docs/README.md) |
| [`third_party/prism_ui/`](third_party/prism_ui/) | vendored 的 `prism_ui`（补丁与上游来源见 [`VENDORED.md`](third_party/prism_ui/VENDORED.md)） |
| [`assets/`](assets/) / [`assets_source/`](assets_source/) | 运行时静态资源与不打进 APK 的高清设计母版 |
| [`tool/`](tool/) | 仓库维护脚本（Lucide SVG 转 `HatuGlyphs` 代码生成等） |

更多架构细节见 [项目总地图](docs/foundation/project-map.md) 与 [架构与原生手册](docs/foundation/architecture-and-native.md)。

</details>

---

## 快速开始

### 方式一：下载每夜版体验（推荐尝鲜）

推送 `dev` 分支时，GitHub Actions 会自动构建每夜版 APK（应用名「湖应通每夜版」，包名后缀 `.nightly`，附带 `SHA256SUMS.txt` 校验文件，保留 14 天）：

👉 前往 [GitHub Actions · 湖应通每夜版](https://github.com/fireflymeow/hatu-campus-hub-Flutter/actions/workflows/nightly-apk.yml) 下载最新运行产物。

### 方式二：从源码本地运行

| 依赖 | 锁定版本 / 说明 |
| :--- | :--- |
| **Flutter / Dart** | Flutter `3.50.1`（Dart `3.14`） |
| **JDK** | JDK `21`（需配置 `JAVA_HOME` / `PATH`） |
| **Android 工具链** | AGP `9.3.1` · Gradle `9.5`（NDK 随 Flutter 声明） |
| **运行设备** | Android 8.0（API 26）及以上的真机或模拟器 |

> [!NOTE]
> 核心依赖按仓锁定：`flutter_inappwebview` 固定 `6.2.0-beta.3`（6.1.x 引用 AGP 9 不支持的 `proguard-android.txt`，不得降级）。CI 使用 `flutter pub get --enforce-lockfile`，请勿手改 `pubspec.lock`。

```powershell
git clone https://github.com/fireflymeow/hatu-campus-hub-Flutter.git
cd hatu-campus-hub-Flutter
flutter pub get        # 拉取依赖
flutter gen-l10n       # 由 lib/l10n/app_zh.arb 独立生成 lib/l10n/generated/
flutter run            # 连接设备或启动模拟器后运行
```

本地化代码为生成产物且必须入库：新增或修改文案后请单独执行 `flutter gen-l10n`，**禁止手改** `lib/l10n/generated/`；`l10n.yaml` 已开启 `use-escaping`，文案中的 `'`、`{`、`}` 需按 ICU 规则转义。

<details>
<summary>🛠️ <strong>展开查看提交前校验、Release 打包与维护脚本</strong></summary>

<br />

#### 提交前校验与 Release APK 构建

```powershell
# 1. 提交前四步校验
dart format --output=none --set-exit-if-changed lib test
flutter analyze
flutter test

# 2. Release APK（仅 arm64-v8a；产物：build\app\outputs\flutter-apk\app-release.apk）
flutter build apk --release --target-platform android-arm64

# 3. 每次构建结束（含失败）务必释放 Gradle daemon
.\android\gradlew.bat --stop
```

- Release 构建目前沿用调试签名，仅用于本地安装验证，**不要用于对外分发**；产物仅含 `arm64-v8a` ABI，x86_64 模拟器无法安装。
- 同一时间只运行一个构建任务；`android/gradle.properties` 中的 `-Xmx2g` 为内存红线，请勿调大。
- 每夜版工作流配置见 [`.github/workflows/nightly-apk.yml`](.github/workflows/nightly-apk.yml)（版本号 `0.0.0-dev.<GITHUB_RUN_NUMBER>`，`versionCode` 取运行号）。

#### 常用维护脚本

```powershell
python tool/lucide_to_glyph.py          # 由 assets_source/icons/lucide/*.svg 生成 HatuGlyphs
python tool/lucide_to_glyph.py --check  # 校验生成代码与 SVG 源一致
dart run flutter_launcher_icons         # 由 assets_source/launcher/ 母版生成启动图标
```

</details>

---

## 隐私与数据边界

- **零自建后端，零遥测追踪**：无自建服务器，无统计、广告或崩溃上报 SDK。除用户主动配置的 AI 接口外，客户端仅与学校教务、图书馆和已启用的作业平台直连通信。
- **AI 请求透明可控**：未配置 AI 供应商时所有 AI 入口不可用；配置后，对话内容、附件与 API Key 仅直发用户选定的服务商，本项目不中转、不代管密钥、不收集对话记录。
- **数据留在本地**：课表、个人信息与查询缓存存放于应用私有 SQLite；退出登录自动清理教务缓存，个人日程与教室借用提交锁按设计跨退出保留。
- **硬件级 Keystore 加密**：教务与图书馆密码、会话令牌、作业平台凭据与 AI 密钥统一存入 Android Keystore 加密信封；Release / Profile 构建仅允许硬件级密钥保存密码，安全等级不可信时拒绝保存。
- **细节隐私防护**：锁屏通知支持隐藏课程与日程标题；展开站内通知不向学校系统回写已读状态；明文 HTTP 仅对白名单域名放行，WebView 严格限定已声明域名。
- **反馈脱敏提醒**：提交 Issue 截图或日志前，请务必遮盖学号、姓名、课表与通知内容；安全漏洞请按 [SECURITY.md](SECURITY.md) 私下报告。

---

## 参与贡献

这是一个预览阶段的开源个人项目，欢迎通过 Issue 反馈问题、通过 Pull Request 提交改进或分享高校适配套组：

1. **搜索与反馈**：先检索现有 Issue 避免重复；学校接口类问题请附上出现时间、页面与错误提示（**切勿提交账号、密码或 Cookie**）。
2. **校验与口径**：提交前跑通上文校验命令，并在 PR 描述中按「已验证 / 仅编译 / 未验证」如实说明验证范围。
3. **英文规范提交**：一个提交只做一件事，**Git 提交信息统一使用英文（Conventional Commits，禁止包含中文字符）**；本地可通过 `git config core.hooksPath .githooks` 启用自动校验钩子，CI 也会在推送与 PR 阶段自动拦截中文提交信息；不提交 `build/`、`output/`、本机绝对路径或任何凭据。
4. **插件优先**：新增单校或平台能力时优先做成套组；不得绕过导入确认、域名白名单与脚本沙箱。
5. **上游依赖约束**：`third_party/prism_ui/` 为 vendored 依赖，如需修改请先在 Issue 中说明理由。

完整协作规范见 [CONTRIBUTING.md](CONTRIBUTING.md)。

---

## Star History

<div align="center">

<a href="https://www.star-history.com/#fireflymeow/hatu-campus-hub-Flutter&Date">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="https://api.star-history.com/svg?repos=fireflymeow/hatu-campus-hub-Flutter&type=Date&theme=dark" />
    <source media="(prefers-color-scheme: light)" srcset="https://api.star-history.com/svg?repos=fireflymeow/hatu-campus-hub-Flutter&type=Date" />
    <img alt="Star History Chart" src="https://api.star-history.com/svg?repos=fireflymeow/hatu-campus-hub-Flutter&type=Date" width="100%" />
  </picture>
</a>

</div>

---

## 许可与素材归属

- 本仓库以 **GNU General Public License v3.0** 授权，完整条款见 [LICENSE](LICENSE)。再分发或修改后分发时，请保留 `LICENSE` 与 `THIRD_PARTY_NOTICES.md`，并按 GPL-3.0 提供对应源码。
- 界面库 [prism_ui](https://github.com/chen08209/prism_ui) 与 [FlClash](https://github.com/chen08209/FlClash) 均为 GPL-3.0；衍生文件已在文件头标注来源，并逐项登记在 [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md)。
- 图标与第三方组件：Lucide（ISC）、Lobe Icons（MIT）、Mermaid（MIT）、Flutter（BSD-3-Clause）、Riverpod（MIT）等，完整清单与许可原文见 [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md)。
- 仓库图片与矢量素材：应用图标母版为仓库自带素材；`docs/assets/logo-256.png` 由 `assets_source/launcher/` 母版等比缩放生成，`docs/assets/readme-banner-light.svg` 与 `docs/assets/readme-banner-dark.svg` 为仓库原创矢量头图。仓库不包含从其他开源项目复制的品牌或美术资源。
- 本项目与 FlClash、`prism_ui` 的作者无隶属关系，也未获其背书；不使用其名称或图标作为品牌。

<div align="center">
  <br />
  <p>如果湖应通对你的校园生活有帮助，欢迎点一颗 ⭐ Star 支持！</p>
  <p>
    <a href="#readme-top">⬆️ 回到顶部</a> ·
    <a href="https://github.com/fireflymeow/hatu-campus-hub-Flutter/issues">💬 反馈问题与建议</a> ·
    <a href="docs/README.md">📚 文档索引</a>
  </p>
</div>
