# 湖应通插件与拓展开发约束规范

> 适用仓库：`worker/hatu-campus-hub/`（湖应通）
> 文档定位：固化湖应通微内核空白容器与 `schemaVersion: 2` 插件套组体系的**贡献域边界、架构隔离、安全确认与演进约束**。
> 关联权威文档：[标准插件套组包规范（v2）](../plugin_package_spec.md) · [插件套组完整设计方案](../plugin_suite_complete_design.md) · [官方套组仓库](../../plugins/index.json) · [单能力示例套组](../examples/) · [UI/UX 开发总规范](ui-ux-guidelines.md)

---

教务套组提供课表及可选的校内功能节点，湖应教务另含图书馆和钉钉入口。`hatu_export.hatuplugin.json` 提供课表 ICS 与成绩 CSV，`demo_export.hatuplugin.json` 提供演示课表 ICS。确认新装教务后它立即成为主教务，更新已安装教务保留原选择，停用或卸载主教务后留空。

## 1. 微内核空白容器与套组分类

湖应通采用**空白容器宿主 + `schemaVersion: 2` 插件套组**架构：应用分发以**套组（Suite Package）**为单元，安装后以**子能力节点**为控制单元，允许用户在套组详情页独立开关每一项能力。所有能力严格归属 `contributes` 的贡献字段，并须遵循[按分类校验的贡献矩阵](../plugin_package_spec.md)。

| 贡献域 (`contributes.*`) | 核心职责边界 | 宿主驱动与存储模型 | 严禁越界行为 |
| :--- | :--- | :--- | :--- |
| `timetable` | **只负责课表与校级教务数据源及作息定义** | 支持 `qiangzhi_app`、`zfsoft_new`、`shuwei`、`aischedule_js`、`declarative`、`static`；同一时刻仅激活一个主课表套组；支持可配置 `noticeBell` | 不得挂载第三方作业聚合列表，不得在插件内提供抢课、代刷或绕过教务风控能力 |
| `featureSections` | **只负责「功能」空白容器的分组与受控节点** | 仅允许使用宿主 5 套原生 `prism_ui` 模板：`queryList`、`filterAction`、`webview`、`guidePage`、`externalLink`；支持列表/四列网格自动排版与节点级独立开关 | 不得加载未审核远端 HTML/JS UI，不得向非 `allowedHosts` 外发用户身份数据 |
| `homeworkProviders` | **只负责第三方作业/课程平台抓取与会话管理** | 绑定内置驱动（`chaoxing`/`ityxb`）、`declarative` 或只读 `js`；凭据统一存入单加密信封 `HomeworkVaultStore`（`SecretPurpose.homeworkVault`） | 不得篡改教务课表数据源，不得挂载悬浮球或劫持非作业页路由 |
| `extensions` | 使用宿主已有数据提供软件拓展 | 日程顶栏和菜单、课表顶栏、成绩顶栏、作业顶栏、悬浮球及手动调用，完整挂载和动作见[插件包规范](../plugin_package_spec.md) | 禁止任意远程脚本和加密凭据访问 |
| `hooks` | 接管已开放目标的外观或点击 | 仅 feature 分类可声明，目标与通道见[插件包规范](../plugin_package_spec.md) | 禁止接管未开放、已停用或失效目标 |

### 1.1 `timetable` 贡献域边界细则

- 支持纯声明式配置（如强智 `qiangzhi_app`、`declarative`）、离线静态预览（`static` / `staticData`）以及三段式 `aischedule_js`（`jsProvider`、`jsParser`、`jsTimer`）。
- `aischedule_js` 必须运行在**零外联 CSP 沙箱**中：仅允许在用户完成登录后的当前教务页面抽取 DOM 或同源内容，严禁向 `allowedHosts` 以外任意第三方域名发起请求。
- 当未启用任何课表套组时，课表容器进入 `unconfigured` 空白状态并渲染标准 `NullStatus` 引导，不硬编码虚构课表。

### 1.2 `featureSections` 空白容器纯插件驱动细则

- 「功能」主 Tab 是**纯插件节点驱动的空白容器宿主**：按 `section.order` 排序渲染已安装且已启用的套组节点，未安装/未启用任何功能节点时呈现标准 `NullStatus` 空态与插件中心入口。
- 所有节点仅可配置宿主预置的 5 套安全模板与已注册 `AppGlyphs` / `HatuGlyphs` 语义图标键，禁止新增脱离 `prism_ui` 规范的自定义界面或 `Material`/`Cupertino` 组件。
- 涉及 `webview` 模板时必须遵守 `PageScaffold(floatingBar: false)` 铁律，并锁死 `allowedHosts` 域名白名单。

### 1.3 `homeworkProviders` 贡献域边界细则

- 内置高性能驱动 `chaoxing`（学习通）与 `ityxb`（传智）及第三方 `declarative` / `js` 平台统一输出 `UnifiedHomeworkCourse` 与 `UnifiedHomeworkTask` 至 `HomeworkAggregator`。
- 会话 Cookie 与可选自动续期账密统一托管在 `HomeworkVaultStore` 单一加密信封中（按 `pluginId` 分桶），禁止为新作业平台新增独立 `SecretPurpose` 或明文写入偏好。

### 1.4 `extensions` 贡献域边界细则

- 仅允许声明白名单挂载点与宿主安全动作；当多个悬浮球拓展同时启用时，宿主聚合渲染为可展开胶囊面板，避免互相覆盖。
- 顶栏按钮挂载严格受 `PageScaffold` 顶栏 `_maxBarButtons = 3` 自动折叠上限约束。

---

## 2. 两条红线

1. **红线 1 — 禁止放置虚构或不可运行的占位卡片**：
   - 严禁在插件中心或空白容器页任何分类下放置不可运行的占位条目、虚假预告卡片或空壳开关。
   - 容器只能展示真实已安装套组与真实启用的功能节点；无可用套组或节点时，统一展示标准 `NullStatus` 空态并引导用户前往插件中心导入或订阅静态仓库。
2. **红线 2 — 严禁未确认静默安装与伪造越权能力**：
   - 严禁任何静态仓库拉取、本地导入或内置资源以跳过安装确认弹窗的方式静默落库并启用（唯一豁免见 3.4 节官方随包套组首启播种）；每次安装或升级覆盖必须向用户透明展示完整套组清单、权限与允许域名。
   - 严禁以套组配置伪装官方背书或突破 `allowedHosts` 白名单访问本地敏感凭据。

---

## 3. 导入、仓库订阅与安装确认强制规范

### 3.1 导入入口与物理限制

- **从文件导入**：调用 `NativeBridge.pickPluginFile()` 选择本地 `.hatuplugin.json` / `.hatuplugin` / `.json` 文件（UTF-8 编码，体积上限 **2 MB**）。
- **粘贴 JSON 导入**：在 `showFormSheet` 表单中支持从剪贴板一键粘贴并校验格式。
- **直接 HTTPS 套组 URL**。可填预期 SHA-256，填写后必须匹配实际下载内容。
- **HTTPS 静态仓库订阅**。仓库发布与订阅必须提供并验证实际套组字节流的 SHA-256：索引须声明 `schemaVersion: 1`，条目缺少摘要或摘要失配即拒绝，详见[插件包规范](../plugin_package_spec.md)。

### 3.2 Schema v2 解析强制门禁

| 校验项 | 强制规则 |
| :--- | :--- |
| `schemaVersion` | 必须为整数 `2` |
| `id` 格式与保留字 | 长度 2–64 位，匹配 `^[a-zA-Z0-9][a-zA-Z0-9._-]{1,63}$`；包级禁止为 `chaoxing`、`ityxb`、`all` 或以 `hatu.builtin.` 开头 |
| 元信息长度与版本 | `name`（1–48 字）、`author`（1–48 字）、`description`（1–240 字）去空白非空；`version` 匹配语义化版本正则 |
| `contributes` 非空 | 至少一项有效贡献，按 `category` 校验允许字段与作业源数量。每个作业源 ID 只可属于一个已安装套组，停用后仍保留归属。 |
| 外部 URL 安全 | 所有外部地址（`webLoginUrl`、`apiBaseUrl`、`loginUrl`、`coursesEndpoint`、`webview.config.url`、`externalLink.config.fallbackUrl`、`openWebPage.webUrl`）须为合法 `https://` 且含有效主机名 |

### 3.3 强制安装确认弹窗（不可跳过）

校验通过后**严禁静默落库或直接启用**，必须弹出 `showFloatingDialog<bool>` + `AlertDialog(title: '安装插件确认')`，完整展示：

1. **套组名称**（`name`）、**分类标签**（`category`）、**作者**（`author`）与**版本号**（若同 `id` 覆盖升级，使用 `colorScheme.warning` 高亮 `v旧版本 → v新版本`）；
2. **功能简介**（`description`）；
3. **贡献能力清单**（`contributes` 中的课表驱动、功能节点数、作业供应商、拓展挂载点）；
4. **允许域名白名单**（`allowedHosts`）与**声明权限标签组**（`permissions`）。

仅当用户确认后方可落库。卸载套组须二次确认。

带 Hook 的 feature 套组首次安装后停用。启用时须能找到全部开放目标，同一目标的外观和点击分别裁决。一项冲突可影响整套接管方。变更计划会列出受影响并将停用的套组，涵盖冲突替换、主教务切换、提供方停用或卸载以及更新后的依赖变化。取消确认保留原状态，状态已变化的旧计划须重新确认。已安装 Hook 套组更新时，权限、有效域名或开放能力签名变化会使其停用，由用户重新评估。

### 3.4 官方随包套组首启播种（豁免）

上述安装确认弹窗的**唯一豁免路径**：客户端首次启动时把随包内置的固定官方套组直接播种为「已安装且已启用」，让用户开箱即用，无需导入或联网。实现位于 `lib/data/plugins/bundled_plugin_suites.dart`，资产位于 `assets/plugins/`（ASCII 文件名，与 `plugins/` 下原件逐字节一致，由 `test/lint/architecture_and_ui_rules_test.dart` 规则 11 守卫）。

固定清单只允许以下 3 个官方套组 id，不得增删：

| id | 类别 | 随包资产 |
| :--- | :--- | :--- |
| `edu.hatu.campus.suite` | academic | `assets/plugins/edu.hatu.campus.suite.hatuplugin.json` |
| `com.hatu.homework.chaoxing` | homework | `assets/plugins/com.hatu.homework.chaoxing.hatuplugin.json` |
| `com.hatu.homework.ityxb` | homework | `assets/plugins/com.hatu.homework.ityxb.hatuplugin.json` |

`com.hatu.feature.homework_tools`（通用作业工具插件）已从随包默认集合移出：原件仍留在 `plugins/` 供手动导入，但不得再进 `assets/plugins/`、`pubspec.yaml` 或首启播种清单。
豁免约束（缺一不可）：

1. **只在首次启动播种**：`hatu-bundled-plugins-seeded` 标记与 `hatu-installed-plugins` 插件状态偏好只要存在任意一个即整体跳过。用户此后卸载或禁用任何套组，下次启动都不得回装。
2. **必须走正式安装链路**：先经 `HatuPluginSuite` 解析校验，再调用 `InstalledPluginsNotifier.install`（`planInstall`）；严禁绕过 Schema v2 校验、权限模型与贡献域约束，严禁直接拼装偏好 JSON 落库。
3. **来源只能是随包资产**：不得来自网络、静态仓库订阅或用户文件；任何第三方套组一律不得纳入首启默认集合。
4. **完整清单批量提交**：先读取并校验全部套组，再串行提交一次安装状态。读取、校验或安装状态写入失败时记录诊断日志，下次启动可重试；调用方不得 `await` 阻塞首帧。
5. **保留用户版本**：已存在同 `id` 套组（含更高版本）时跳过，不覆盖、不重复安装。

清单扩容或口径调整须产品明确批准，并同步更新本节、`docs/foundation/project-map.md` 与规则 11 守卫测试。

---

## 4. 演进与开发约束

### 4.1 保护作业会话签名切片，避免开关功能节点误销毁会话

`importedHomeworkPluginsProvider`（及衍生作业聚合 Provider）必须通过内容签名切片（`_PackageListSlice` / `.select(...)`）仅监听**已启用的作业供应商配置签名**，严禁直接监听全量套组列表状态。

当用户在套组详情页开关某个 `featureSections` 功能节点、`extensions` 拓展按钮或修改 `preferences` 参数时，不得重建 `homeworkPluginSessionsProvider` 而导致正在进行的超星/传智登录与抓取会话被销毁。

### 4.2 拓展新模板、新挂载点或安全动作的同步清单

每当在客户端宿主中新增 `featureSections` 模板、拓展 `mount`、`action` 或 `glyph` 映射时，必须同步更新：
1. Schema 模型校验与序列化；
2. 宿主执行器 / `prism_ui` 模板渲染器与图标映射；
3. [标准插件套组包规范（v2）](../plugin_package_spec.md) 与 [插件套组完整设计方案](../plugin_suite_complete_design.md)；
4. `plugins/` 官方套组包与 `plugins/index.json`（更新真实 SHA-256 哈希）及对应单元测试。
