# 湖应通微内核空白容器与插件套组（Schema v2）完整设计方案

> 适用仓库：`worker/hatu-campus-hub/`
> 文档定位：湖应通插件套组体系的权威架构设计蓝图，配套规范见 [标准插件套组包规范（v2）](plugin_package_spec.md) 与 [插件与拓展开发约束规范](foundation/plugin-and-extension-rules.md)。
> 官方套组仓库索引：[plugins/index.json](../plugins/index.json)

---

## 1. 背景与产品定位

### 1.1 从「硬编码单校应用」走向「微内核空白容器宿主」

传统高校工具客户端往往把某所学校的教务协议、功能入口菜单、第三方作业平台、图书馆入口和生活链接全部硬编码在应用二进制包内，导致三类结构性矛盾：

1. **客户端耦合过重**：增删一个校园服务入口、调整教务作息时间表或更换图书馆域名都要重新发版；
2. **能力颗粒度割裂**：用户为了接入一所学校，被迫在多个地方分别导入「课表插件」「某查询插件」「某导出按钮」，心智负担与配置成本过高；
3. **跨校与隐私边界不透明**：未安装对应套组前功能页仍充斥不可用按钮，或安装后缺乏清晰的域名白名单与子能力颗粒度控制。

湖应通（`hatu-campus-hub`）采用**「空白容器宿主（Blank Container Host）+ 插件套组分发（Suite Package）+ 安装后细粒度独立开关」**的微内核架构：

- **空白容器宿主**：客户端本体只保留纯粹的底层能力底座——`prism_ui` 液态玻璃界面壳层、课表网格/时间线渲染器、通用模板容器页、作业状态机与聚合器、日程四象限、本地提醒调度器、SQLite 缓存库、Android Keystore 硬件加密信封、受控 WebView 沙箱以及安全能力执行器。**在未安装或未启用任何插件套组之前，课表、功能、作业容器呈现清晰的 `NullStatus` 空白引导态，不内置虚构或硬绑定的商业/校级业务入口。**
- **分发颗粒度**。套组以 Schema v2 发布，分类决定可用贡献，包含课表、功能节点、作业源、软件拓展或 Hook。分类矩阵和字段见[包规范](plugin_package_spec.md)。首启三个官方随包套组的例外见[插件约束手册](foundation/plugin-and-extension-rules.md)。
- **控制颗粒度 = 子能力节点独立开关**：套组安装后，用户无需受制于“全有或全无”。在「插件中心 → 套组详情」面板中，可对同一套组内的每一条课表驱动、每一个功能节点（如单独关闭「晚归打卡」或「馆务简介」）、每一个作业供应商（如只保留「学习通」、关闭「传智」）以及每一个拓展按钮/悬浮球单独开启或停用，且随时可调参数偏好。

---

## 2. 参考项目借鉴矩阵

设计 `schemaVersion: 2` 插件套组体系时，综合汲取了 7 个开源标杆项目的成熟工程模式，并结合 Android 端侧直连与校园隐私红线完成收敛：

| 参考项目 | 借鉴的核心机制 | 在湖应通中的工程化落地 |
|---|---|---|
| **Kazumi** | 声明式规则包、静态仓库 JSON 索引、社区规则与客户端解耦 | `plugins/index.json` 静态索引仓库 + `.hatuplugin.json` 规则包结构；仓库与规则独立演进，客户端零后端直连。 |
| **Legado（阅读）** | 规则源可共享/可导入、JSON 路径映射、多源并行抓取与本地状态隔离 | `declarative` 作业抓取管线（点分路径提取课程/任务/截止时间）与单源失败局部降级提示。 |
| **小爱课程表 AISchedule** | `provider + parser + timer` 三段式网页提取标准 | `aischedule_js` 课表驱动：内嵌 `jsProvider` / `jsParser` / `jsTimer`，运行于零外联 CSP 沙箱，直接复现海量高校脚本生态。 |
| **拾光课表 / WakeUp** | 节次作息表 `sectionTimes`、学期起始周一 `semesterStartMonday`、单双周与 `.ics` 互操作 | `TimetableSpec` 统一声明 `maxWeek`、`sectionTimes`、`semesterStartMonday` 与 `exportTimetableIcs` 拓展动作。 |
| **MusicFree / Mihon** | 插件仓库 URL 订阅、SHA-256 完整性校验、多源独立启停与凭据隔离 | `PluginRepoClient` 强制 `https://` 订阅与 SHA-256 校验；`HomeworkVaultStore` 按 `pluginId` 分桶隔离各源凭据。 |
| **Miru** | 单一扩展包注册多项贡献的组织方式 | 以 `contributes` 组织字段，并按套组分类限制贡献组合。 |
| **Raycast** | `preferences` 声明式配置表单与 `contributes` 能力清单一目了然 | 顶层 `preferences`（`text` / `boolean` / `number` / `select`）自动渲染为套组设置页并注入节点运行期参数。 |

---

## 3. 微内核总体分层与数据流图

```mermaid
flowchart TB
    subgraph Repo["静态插件仓库与导入入口"]
        Idx["plugins/index.json (HTTPS + SHA-256)"]
        Local["本地文件 / 剪贴板 JSON / 直接 HTTPS 套组 URL"]
    end

    subgraph Gate["解析、安全校验与确认门禁"]
        Parser["SuiteParser (Schema v2 + HTTPS + ID/长度检查)"]
        Hash["SHA-256 完整性校验 & allowedHosts 审核"]
        Confirm["AlertDialog 安装确认 (展示贡献清单/权限/域名)"]
    end

    subgraph Kernel["微内核状态管理与持久化层"]
        Manager["PluginSuiteManager (串行写入 + 子节点开关状态)"]
        Slice["内容签名切片 (_PackageListSlice / .select)"]
        SQLite["SchoolCacheDatabase (套组JSON/节点开关/偏好/缓存)"]
        Vault["SecureSecretStore (Keystore 硬件加密单信封)"]
    end

    subgraph Hosts["四大空白容器宿主"]
        TT["TimetableHost (课表页 + 铃铛通知)"]
        FT["FeaturesHost (功能页 5 套 prism_ui 模板)"]
        HW["HomeworkHost (作业聚合页 + 状态机)"]
        EX["扩展宿主与 Hook 目标 (按钮、菜单、悬浮球)"]
    end

    Idx --> Hash --> Parser
    Local --> Parser
    Parser --> Confirm --> Manager
    Bundled["三个固定随包资产"] --> Seed["首次启动校验与播种"] --> Manager
    Manager --> SQLite
    Manager --> Slice
    Slice --> TT
    Slice --> FT
    Slice --> HW
    Slice --> EX
    Vault --> TT
    Vault --> HW
```

### 关键架构约束

1. **单向依赖与签名切片防重建**：
   - `lib/data/` 严禁反向引入 `lib/views/`；宿主 UI 通过 Riverpod `.select(...)` 消费衍生切片。
   - 对 `homeworkProviders` 保持 `_PackageListSlice` 内容签名比较：用户在插件中心开关某个 `featureSections` 节点、修改 `exportPrefix` 偏好或停用悬浮球时，**绝不触发** `homeworkPluginSessionsProvider` 重建，防止正在进行中的学习通/传智会话被销毁。
2. **空白容器渲染原则**：
   - 当某一宿主无任何已启用贡献时，容器渲染标准 `NullStatus` 空态（配 `AppGlyphs` / `HatuGlyphs` 矢量插画与「前往插件中心导入」主按钮），**不展示半成品或占位按钮**。
3. **跨套组冲突裁决**：
   - **课表宿主（`timetable`）**：同一时刻仅激活一个主课表数据源（`activeTimetableSuiteId`），切换套组或卸载当前激活套组时自动更新课表容器状态；
   - **功能宿主（`featureSections`）**由当前主教务与符合条件的已启用 feature 套组贡献。按 `section.order` 排序，同权重按收集顺序。相同分段 ID 保持各自分组。
   - **作业宿主（`homeworkProviders`）**：多套组启用多个作业供应商时全部汇入 `HomeworkAggregator`；同一作业源 ID 只归属一个已安装套组，停用仍保留归属。
   - **拓展宿主（`extensions`）**：顶栏挂载遵循 `PageScaffold` 最多 3 槽折叠规则（超过自动收进溢出菜单）；悬浮球支持多启用项聚合成可展开胶囊面板。

---

## 4. 宿主运行状态

### 4.1 课表容器状态与数据合规结果

`TimetableView` 根据主教务选择、登录及数据可用性展示空态、登录或导入入口与可展示课表。主教务停用或卸载时留空，安装新的教务套组经确认成为主教务。静态套组可直接提供可展示数据。

```mermaid
flowchart LR
    Empty["无主课表套组"] --> Configured["有主套组，待登录或导入"]
    Empty --> Visible["静态数据可展示"]
    Configured --> Visible
    Visible --> Empty
```

数据合规结果由 `TimetableSpecValidator` 计算，有 `rejected`（拒绝）、`staticOnly`（只展示）、`fullLive`（满足时间相关能力要求）三级。静态数据可能缺少学期起点或完整作息，仍可展示，但不能用于课程提醒或 ICS 导出。字段、驱动与必填条件见[包规范](plugin_package_spec.md)，覆盖见[课表合规测试](../test/data/plugins/timetable_spec_test.dart)。

### 4.2 `FeatureSectionSpec` / `FeatureNodeSpec` 与 5 套 `prism_ui` 原生模板

功能页（`FeaturesView`）自身不包含任何业务硬编码，完全由已启用套组的 `contributes.featureSections` 渲染。支持列表视图（`generateSection` + `DecorationListItem`）与 4 列网格视图（`Card` + `AppCorner.lg`）无缝切换。

每个 `node` 必须声明 5 套 `prism_ui` 原生受控模板之一：

| `template` 枚举 | 适用场景 | 核心配置与交互契约 | 典型示例 |
|---|---|---|---|
| `queryList` | 只读结构化列表与关键词搜索页 | 支持绑定内置数据驱动（如 `qiangzhi_grades`、`hatu_library_databases`）或读取 `config.items` 静态列表并自动启用 `AppBarSearchState` 搜索栏与列表复制 | 成绩查询、执行计划、电子资源、校内电话黄页 |
| `filterAction` | 多维条件筛选 + 状态记录/动作提交页 | 绑定受控筛选查询与幂等写操作驱动（如 `qiangzhi_classroom_borrow`），支持 `badgeKind: "borrowPending"` 触发功能页顶部警告横幅与角标 | 空闲教室查询与借用提交 |
| `webview` | 校内系统受控内嵌网页 | 强制 `PageScaffold(floatingBar: false)`，锁定 `allowedHosts` 域名白名单与子框架正则拦截，支持读取 `config.url` / `config.loginUrl` | 个人图书馆（`https://mfindhatu.libsp.cn/#/Home`）、通用教务入口 |
| `guidePage` | 校历、作息、二维码与静态图文指南页 | 渲染 `config.summary` + 分块 `config.blocks` 或对接官方本地图文资产驱动（如 `hatu_library_seats`、`hatu_library_about`），禁止外链任意未知图片脚本 | 图书馆座位预约、馆务简介、校历与作息指南 |
| `externalLink` | 外部 App Deep Link 拉起 + 失败兜底 | 尝试拉起声明的外部应用（如钉钉业务路由），失败时弹出标准 `AlertDialog` 展示 `config.fallbackUrl` 并提供一键复制兜底，带 800ms 防重入节流 | 晚归打卡、学工主页 |

> **图标语义约束**：节点 `glyph` 只能命中宿主注册的 `AppGlyphs` / `HatuGlyphs` 语义名白名单（如 `chart`、`plan`、`classroom`、`library`、`seat`、`info`、`dashboard`、`homework`、`graduation`、`calendar`、`web`、`phone`、`link`、`sparkle`），未匹配项安全回退为 `AppGlyphs.sparkle`。

### 4.3 `HomeworkProviderPluginSpec` 增强抓取管线

`contributes.homeworkProviders` 统一输出 `UnifiedHomeworkCourse` 与 `UnifiedHomeworkTask` 至 `HomeworkAggregator`：

1. **内置高阶驱动绑定（`driver: "chaoxing"` / `"ityxb"`）**：套组仅通过声明绑定宿主经过完整审计的高并发爬虫与封面懒加载引擎（保留 4 并发池、封面降采样、单课刷新、传智自动重登与附件上传策略），同时允许用户在套组面板单独开关学习通或传智；
2. **零脚本 JSON 路径管线（`driver: "declarative"`）**：通过 `loginUrl`（WebView 登录捕获 `sessionCookies`）+ `coursesEndpoint` + 点分路径字段（`courseListPath`、`taskListPath`、`taskDeadlineField`、`taskStatusField` 等）适配常规 REST 教学平台；
3. **沙箱脚本管线（`driver: "js"`）**：针对必须解析复杂 HTML DOM 的教学站点，在只读沙箱内执行声明解析函数并校验输出 Schema；
4. **凭据单信封隔离**：全部作业供应商会话 Cookie 与可选账密统一加密存入 `HomeworkVaultStore`（`SecretPurpose.homeworkVault`），按 `pluginId` 分桶互不干扰。

---

## 5. 执行引擎双模架构

为兼顾性能、安全与长尾高校覆盖率，套组执行引擎严格分为两个受控模式：

声明式路径由 Dart 读取强智教务、作业等宿主数据，按各来源处理域名、会话、重定向与结果校验。大体积教务响应按[架构手册](foundation/architecture-and-native.md) 移交 isolate。

AISchedule 使用两个执行环境。用户在受控课表登录页完成登录后手动触发抽取，宿主在当前页取得 Provider 抽取的 HTML，并尝试预计算 Timer。Parser 在独立、禁止联网的 Headless WebView 中接收 HTML。Timer 无预计算结果时可在该沙箱补跑。宿主将结果转换并交给课表合规校验器，再决定拒绝、静态展示或开放时间相关能力。

```mermaid
flowchart LR
    Login["受控登录与课表页"] --> Extract["Provider 抽取 HTML，尝试预计算 Timer"]
    Extract --> Sandbox["无联网解析沙箱运行 Parser，必要时补跑 Timer"]
    Sandbox --> Domain["Dart 转换与课表合规校验"]
```

作业 JS 驱动由宿主处理获授权的登录和数据请求，脚本在无联网的解析沙箱中处理宿主传入的数据。实现入口见 [AISchedule 导入页](../lib/views/login/ai_schedule_import_web_view.dart) 和 [JS 沙箱](../lib/data/plugins/runtime/plugin_js_sandbox.dart)。

---

## 6. 插件中心 UI、子开关面板、仓库订阅、诊断与多悬浮球聚合

### 6.1 插件中心与套组详情子开关面板

- **插件中心**顶部按全部、课表、功能、作业四分段筛选，顶栏 `+` 打开文件、粘贴、直接 HTTPS 套组地址、仓库索引共四个入口。仓库发现和订阅在独立面板。
- **套组详情页（`PluginSuiteDetailSheet / View`）**：点击任意已装套组卡片进入详情面板，按贡献域分组展示：
  - **套组总开关**与版本/作者/允许域名/权限徽标；
  - **子能力独立开关**：`timetable` 激活开关、每个 `featureSections` 节点的 `Switch`、每个 `homeworkProviders` 源的 `Switch`、每个 `extensions` 挂载项的 `Switch`；
  - **偏好设置区**：根据套组 `preferences` 动态渲染 `TextField` / `Switch` / `Picker`，实时持久化至 `SchoolCacheDatabase` 并仅刷新受影响切片。

### 6.2 静态仓库订阅（`PluginRepoClient`）

- 仅接受合法 `https://` 仓库索引 URL（如 `plugins/index.json`）；
- 拉取索引后在客户端展示已安装和版本状态；
- 下载 `.hatuplugin.json` 时**先校验实际文件字节流的小写 SHA-256 与索引声明完全一致**，再解析套组并弹出安装确认；索引条目缺失或摘要非法即拒绝整个索引，详见[索引规范](plugin_package_spec.md)。

### 6.3 套组自检诊断面板

套组自检可呈现结构、配置及安全边界检查结果，也会探测声明的 HTTPS 端点可达性。执行和降级口径见 [PluginSelfTester](../lib/data/plugins/runtime/plugin_self_tester.dart)。

### 6.4 多悬浮球聚合设计

早期单悬浮球方案仅能激活最后一个启用的悬浮球，导致同时开启「作业快捷跳转」与「课表快捷导出」时互相覆盖，现已统一升级为 `floatingBallExtensionsProvider` 驱动的多球聚合：

- **单球直触**：当全应用仅启用 `1` 个 `mount: "floatingBall"` 拓展时，保持 52dp 可拖拽吸边悬浮球，点击直接触发对应动作；
- **多球聚合胶囊**：当同时启用 `>= 2` 个悬浮球拓展时，主球角标显示已挂载动作数，点击后在悬浮球侧向展开带 `AppShape.md` 与 `SurfaceLevel.floatingOf` 背景的紧凑动作胶囊列表，允许一键触发任意已启用悬浮球动作，既不增加屏幕遮挡又彻底消除覆盖冲突。

---

## 7. 安全、隐私与自动化测试守卫

### 7.1 不可逾越的安全与隐私底线

1. **强制安装确认**。四种外部入口统一走确认，首次启动三个固定官方随包套组播种是唯一例外。见[插件约束手册](foundation/plugin-and-extension-rules.md)。
2. **直连与凭据隔离**。教务登录与业务使用其平台凭据，敏感凭据经 `SecureSecretStore` 本地保护。用户启用 AI 功能后，模型请求内容与该服务商授权由客户端发送到所配置的服务商。见[架构手册](foundation/architecture-and-native.md)。
3. **只读克制合规**：严禁套组或插件引擎提供自动抢课、网课挂机刷时长、作业代答或绕过高校验证码风控的能力。

### 7.2 自动化静态与单元守卫

仓库通过 `test/lint/import_rules_test.dart`、`test/lint/architecture_and_ui_rules_test.dart` 及套组包单测构建持续防线：
- 禁止引入 `Material` / `Cupertino` 库，强制使用 `prism_ui` 超椭圆（`AppCorner` / `AppShape`）、`AppTextStyle` 与唯一图标入口 `lib/ui/icons/icons.dart`；
- 全仓源码、脚本与文档禁止出现本机绝对路径或个人路径；
- 插件与功能容器代码严禁出现虚构占位字符串；
- 套组文件须通过 Schema v2 解析，静态仓库索引另按索引格式解析并核对套组 SHA-256，随包资产再核对原件字节。
