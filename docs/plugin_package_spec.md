# 湖应通标准插件套组包规范（v2）

本文档定义湖应通（`hatu-campus-hub`）客户端支持的 **标准插件套组包规范（`schemaVersion: 2`）**。

所有插件套组均采用**纯声明式 JSON** 格式，在微内核空白容器架构下以**套组（Suite）**为分发单元、以**子能力节点**为运行期开关单元，由客户端宿主执行严格 Schema 与安全校验后方可使用，不加载外部原生二进制代码或任意不可信远端可执行脚本。

> 完整架构设计与状态机说明见：[插件套组完整设计方案](./plugin_suite_complete_design.md)
> 约束与边界红线见：[插件与拓展开发约束规范](./foundation/plugin-and-extension-rules.md)

---

## 1. 文件格式与体积限制

| 项目 | 规范要求 |
| :--- | :--- |
| 文件扩展名 | `.hatuplugin.json` 或 `.hatuplugin` / `.json` |
| 文本编码 | UTF-8（无 BOM 优先） |
| 体积上限 | 最大 **2 MB**（`2 * 1024 * 1024` 字节） |
| 根节点格式 | 必须为 JSON 对象（`{ ... }`） |

---

## 2. 顶层字段规范

| 字段 | 类型 | 必填 | 约束与说明 |
| :--- | :--- | :--- | :--- |
| `schemaVersion` | `int` | 是 | 规范版本号，当前必须为 `2`。 |
| `id` | `string` | 是 | 套组包全局唯一标识，长度 **2–64** 位，须匹配正则 `^[a-zA-Z0-9][a-zA-Z0-9._-]{1,63}$`（如 `edu.hatu.campus.suite`）。<br>禁止与系统保留包标识冲突：`chaoxing`、`ityxb`、`all`，以及任何以 `hatu.builtin.` 开头的 ID。 |
| `name` | `string` | 是 | 套组名称，去除首尾空白后长度 **1–48** 个字符。 |
| `author` | `string` | 是 | 作者或组织名称，去除首尾空白后长度 **1–48** 个字符。 |
| `version` | `string` | 是 | 三段数字版本，支持预发布和构建元数据，解析正则为 `^\d+\.\d+\.\d+(?:-[0-9A-Za-z.-]+)?(?:\+[0-9A-Za-z.-]+)?$`。例如 `1.2.3-beta.1+build.5`。 |
| `description` | `string` | 是 | 套组功能简介，去除首尾空白后长度 **1–240** 个字符。 |
| `category` | `string` | 是 | `academic`、`homework`、`feature` 之一，允许的贡献组合见下表。 |
| `enabled` | `bool` | 否 | 套组总开关初始值，默认 `true`。新教务安装后启用；带 Hook 的功能插件首次安装时停用。 |
| `permissions` | `string[]` | 否 | 声明套组所需权限标签列表（默认 `[]`），在安装确认弹窗中完整展示。常用标签：`network:<host>`、`webview:login`、`script:sandbox_js`、`timetable:read_write`、`feature:mount`、`homework:read`、`homework:read_write`、`storage:export`、`clipboard:write`、`navigation:jump`。 |
| `allowedHosts` | `string[]` | 否 | 套组级允许访问的域名白名单（自动转小写，默认 `[]`）。 |
| `preferences` | `PreferenceField[]` | 否 | 套组级可配置偏好清单（默认 `[]`），自动渲染在套组详情设置面板中。 |
| `sourceUrl` | `string` | 否 | 套组来源，非空时须为 HTTPS URL。 |
| `sha256` | `string` | 否 | 套组自带的可选摘要，非空时须为 64 位十六进制，解析时转小写。仓库下载另使用索引声明的摘要。 |
| `contributes` | `object` | 是 | 贡献能力对象，至少有一项非空贡献，并满足分类约束。 |

| 分类 | 允许的贡献 |
| :--- | :--- |
| `academic` | 必须声明 `timetable`，可含 `featureSections`。 |
| `homework` | 仅允许一个 `homeworkProviders` 作业源。 |
| `feature` | 可含 `featureSections`、`extensions`、`hooks`，支持只声明 Hook。 |

### 2.1 `preferences` 偏好字段定义

| 字段 | 类型 | 必填 | 说明 |
| :--- | :--- | :--- | :--- |
| `key` | `string` | 是 | 偏好键名（套组内唯一）。 |
| `label` | `string` | 是 | 设置项展示标题。 |
| `type` | `string` | 是 | 控件类型：`text`、`boolean`、`number`、`select`。 |
| `description` | `string` | 否 | 辅助说明文案。 |
| `defaultValue` | `any` | 否 | 可省略。非空的布尔或数字默认值须与对应控件类型一致。建议为设置项声明默认值。 |
| `options` | `object[]` | 条件必填 | `select` 必须有非空选项列表，格式为 `[{ "label": "...", "value": "..." }]`。面板无可匹配选项时展示当前值，未设当前值时为空。 |

---

## 3. 套组贡献字段

### 3.1 `contributes.timetable`（课表与校级核心数据驱动）

用于向客户端空白课表容器注册学校课表、作息时间表及可选的课表顶栏通知铃铛。

| 字段 | 类型 | 必填 | 默认值 | 说明 |
| :--- | :--- | :--- | :--- | :--- |
| `driver` | `string` | 是 | — | 驱动标识：`qiangzhi_app`、`zfsoft_new`、`shuwei`、`aischedule_js`、`declarative`、`static`。 |
| `schoolName` | `string` | 是 | — | 院校或课表源名称（非空）。 |
| `webLoginUrl` | `string` | 条件必填 | `""` | 教务 Web 登录页地址。`qiangzhi_app` 和 `declarative` 必填，其余驱动可省略。非空地址须为 HTTPS。 |
| `apiBaseUrl` | `string` | 否 | `""` | 教务 API 基址，非空时须为 HTTPS。 |
| `endpoint` | `string` | 否 | `null` | 数据端点，接受绝对 HTTPS 地址，或与 HTTPS `apiBaseUrl` 配合的单斜杠相对路径。 |
| `allowedHosts` | `string[]` | 否 | `[]` | 允许的教务与统一身份认证域名白名单（小写）。 |
| `capabilities` | `string[]` | 否 | `[]` | 支持能力标签列表（如 `["课表", "个人信息", "成绩与绩点", "站内通知"]`）。 |
| `maxWeek` | `int` | 否 | `20` | 学期总周数（范围 `1..60`）。 |
| `semesterStartMonday` | `string` | 否 | `null` | 学期第一周周一日期（`YYYY-MM-DD`）。 |
| `sectionTimes` | `SectionTime[]` | 否 | `[]` | 节次作息列表，每项为 `{ "period": int, "startTime": "HH:mm", "endTime": "HH:mm" }`。 |
| `noticeBell` | `object` | 否 | `null` | 课表顶栏站内通知铃铛：`{ "enabled": bool, "driver": string, "title": string, "endpoint": string }`。 |
| `jsProvider` | `string` | 条件必填 | `null` | 当 `driver == "aischedule_js"` 时必填，定义 `scheduleHtmlProvider(iframeContent, frameContent, dom)`。 |
| `jsParser` | `string` | 条件必填 | `null` | 当 `driver == "aischedule_js"` 时必填，定义 `scheduleHtmlParser(html)` 返回标准课程数组。 |
| `jsTimer` | `string` | 否 | `null` | `aischedule_js` 模式下可选声明 `scheduleTimer(...)` 补充周数、开学周一与节次配置。 |
| `staticData` | `object` | 否 | `null` | `static` 驱动主数据源或 `aischedule_js` 离线预览数据，结构为 `{ "semesterId", "currentWeek", "maxWeek", "courses": [...] }`。 |

驱动名可解析与实际校网接入分开判断。实装的强智网页登录和 API 同步、AISchedule 导入、声明式同步及静态预览由宿主按驱动进入相应链路。`zfsoft_new` 与 `shuwei` 为可识别的驱动标识，真实站点接入需单独核验。`fullLive` 要求有效开学周一和足以覆盖涉及节次的作息时间；降级行为见[套组设计](plugin_suite_complete_design.md)。

### 3.2 `contributes.featureSections`（功能页分段与模板节点）

用于驱动客户端「功能」空白容器页的分组与功能节点，支持列表与四列网格两种布局自动渲染，每个节点可在套组详情页独立开关。

#### 分段对象（`FeatureSectionSpec`）

| 字段 | 类型 | 必填 | 说明 |
| :--- | :--- | :--- | :--- |
| `id` | `string` | 是 | 分段标识（套组内唯一）。 |
| `title` | `string` | 是 | 分段标题（展示于 `ListHeader`）。 |
| `order` | `int` | 否 | 排序权重（升序排列，默认 `0`）。 |
| `nodes` | `FeatureNodeSpec[]` | 是 | 分段下挂载的功能节点列表（非空）。 |

#### 节点对象（`FeatureNodeSpec`）

| 字段 | 类型 | 必填 | 默认值 | 说明 |
| :--- | :--- | :--- | :--- | :--- |
| `id` | `string` | 是 | — | 套组内唯一节点 ID（用于子开关状态键，如 `hatu.grades`）。 |
| `title` | `string` | 是 | — | 功能入口名称。 |
| `glyph` | `string` | 否 | `"sparkle"` | 宿主语义图标键（见第 4 节）。 |
| `openHook` | `bool` | 否 | `false` | 是否对 Hook 开放此节点。为 `true` 时节点 ID 仅允许 ASCII 字母、数字、点、下划线与连字符。 |
| `template` | `string` | 是 | — | 宿主原生模板枚举：`queryList`、`filterAction`、`webview`、`guidePage`、`externalLink`。 |
| `driver` | `string` | 否 | `null` | 内置业务驱动标识，例如 `qiangzhi_grades`。静态模板可按配置渲染，模板与驱动仍须满足宿主的可渲染条件。 |
| `requiresAuth` | `bool` | 否 | `false` | 是否依赖当前激活教务账号登录态。 |
| `badgeKind` | `string` | 否 | `null` | 可选状态提示角标类型（如 `"borrowPending"`）。 |
| `defaultEnabled` | `bool` | 否 | `true` | 安装后的初始子开关状态。 |
| `config` | `object` | 否 | `{}` | 模板声明参数：如 `webview` 的 `url`（须 `https://`）、`externalLink` 的 `fallbackUrl`（须 `https://`）、`guidePage` 的 `summary`/`blocks`、`queryList` 的 `items` 等。 |

### 3.3 `contributes.homeworkProviders`（作业聚合数据源）

用于在「作业」空白容器中注册平台数据源，统一输出标准课程与待办任务结构。

| 字段 | 类型 | 必填 | 默认值 | 说明 |
| :--- | :--- | :--- | :--- | :--- |
| `id` | `string` | 是 | — | 作业源标识，跨已安装套组唯一。第三方自定义源不得占用内置保留 ID，内置映射通过对应的 `driver` 绑定。 |
| `name` | `string` | 是 | — | 平台完整名称。 |
| `shortName` | `string` | 否 | `name` 前 4 字 | 分段切换器与导出清单显示简称。 |
| `driver` | `string` | 否 | `"declarative"` | 驱动模式：`chaoxing`、`ityxb`、`declarative`、`js`。 |
| `loginUrl` | `string` | 条件必填 | 内置驱动默认登录地址 | `chaoxing` 和 `ityxb` 可省略，`declarative` 与 `js` 需显式填写 HTTPS 登录地址。 |
| `coursesEndpoint` | `string` | 条件必填 | `""` | 声明式驱动必填。JS 驱动可由宿主请求此地址并把响应交给脚本解析。非空地址须为 HTTPS。 |
| `courseTasksEndpoint` | `string` | 否 | `null` | 声明式驱动可额外声明 HTTPS 作业端点，按课拉取任务，用于与课程内嵌任务不同的两阶段接口。 |
| `httpMethod` / `headers` / `requestBody` | 方法名／字符串映射／JSON | 否 | `GET`／`{}`／`null` | 课程请求的方法、请求头及请求体。方法只允许 GET 或 POST。 |
| `tasksHttpMethod` / `tasksHeaders` / `tasksRequestBody` | 方法名／字符串映射／JSON | 否 | `GET`／`{}`／`null` | 两阶段任务请求配置。方法只允许 GET 或 POST。 |
| `jsScript` | `string` | 条件必填 | `null` | `js` 驱动必填，由零外联沙箱解析宿主传入的数据。 |
| `loginTitle` | `string` | 否 | `登录<name>` | 登录页顶栏标题。 |
| `loginHint` | `string` | 否 | 默认登录提示 | 登录页引导提示文案。 |
| `userAgent` | `string` | 否 | 桌面浏览器 UA | WebView 与数据请求的 `User-Agent`。 |
| `trustedHttpHosts` | `string[]` | 否 | `[]` | 必要 SSO 跳转的受信任 HTTP 域名后缀列表（小写）。 |
| `sessionCookies` | `string[]` | 否 | `[]` | 判定登录成功的关键 Cookie 名列表。 |
| `capabilities` | `string[]` | 否 | `[]` | 能力标签，如 `courseList`、`courseCover`、`singleCourseRefresh`、`autoRelogin`、`saveCredentials`、`webviewDetail`。 |
| `defaultViewMode` | `string` | 否 | `"todo"` | 默认视图模式：`todo` 或 `courses`。 |
| `defaultEnabled` | `bool` | 否 | `true` | 安装后的初始子开关状态。 |
| JSON 路径映射字段 | `string` | 否 | 见右列 | `declarative` 模式可用：`courseListPath` (`"data"`)、`courseIdField` (`"id"`)、`courseTitleField` (`"title"`)、`courseTeacherField` (`"teacher"`)、`taskListPath` (`"tasks"`)、`taskIdField` (`"id"`)、`taskTitleField` (`"title"`)、`taskDeadlineField` (`"deadline"`)、`taskStatusField` (`"status"`)、`taskUrlField` (`"url"`)。 |

### 3.4 `contributes.extensions`（宿主安全软件拓展）

用于在客户端指定挂载点添加快捷按钮、菜单项或悬浮球，并执行宿主白名单安全动作。

| 字段 | 类型 | 必填 | 默认值 | 说明 |
| :--- | :--- | :--- | :--- | :--- |
| `id` | `string` | 是 | — | 拓展项唯一 ID（用于子开关持久化）。 |
| `mount` | `string` | 是 | — | 挂载位置：`homeworkAction`（作业页顶栏）、`timetableAction`（课表页顶栏）、`scheduleAction`（日程页顶栏）、`scheduleMenu`（日程页菜单，动作约束与 `scheduleAction` 一致）、`gradesAction`（成绩页顶栏）、`floatingBall`（全局快捷悬浮球；支持多球聚合胶囊）、`manualOnly`。 |
| `action` | `string` | 是 | — | 宿主安全动作：`exportHomeworkTxt`、`exportTimetableTxt`、`exportTimetableIcs`、`exportScheduleIcs`、`exportGradesCsv`、`quickJump`、`openWebPage`。 |
| `label` | `string` | 是 | — | 按钮文字或无障碍标签（非空）。 |
| `iconName` | `string` | 否 | `"sparkle"` | 图标名称（不区分大小写，见第 4 节）。 |
| `fileNamePrefix` | `string` | 否 | 动作默认值 | 导出文件名前缀（生成 `<prefix>_yyyyMMdd_HHmm.<ext>`）。 |
| `target` | `string` | 条件必填 | `null` | `quickJump` 必填。页面目标：`timetable` / `schedule` / `features` / `homework` / `profile` / `settings`；稳定目标：`host:schedule:add`（宿主开放入口）与 `plugin:<suiteId>:node:<nodeId>`（插件功能节点，与 Hook 目标语法一致）。 |
| `webUrl` | `string` | 条件必填 | `null` | 当 `action == "openWebPage"` 时必填，须为合法 `https://` URL。 |
| `defaultEnabled` | `bool` | 否 | `true` | 安装后的初始子开关状态。 |

---

### 3.5 Hook 声明与运行

`contributes.hooks` 是数组，单个套组中目标不可重复。`target` 接受宿主的 `host:schedule:add`，或 `plugin:<suiteId>:node:<nodeId>`。插件目标须处于可用范围，对应节点已开启且声明 `openHook: true`。

- `appearance` 与 `click` 至少声明一项。外观通道要求非空 `label`，可用 `iconName` 和 `replaceBlock`。点击通道使用宿主安全动作及其参数，由宿主按 `manualOnly` 校验。
- 外观与点击可由不同套组接管。同一目标的同一通道仅允许一个接管方。启用、更新、切换主教务或卸载前按变更计划处理冲突和失效依赖，需确认的行为见[插件约束手册](foundation/plugin-and-extension-rules.md)。
- 最小纯 Hook 示例可在必填元信息和 `"category": "feature"` 之外仅声明 `{"contributes":{"hooks":[{"target":"host:schedule:add","appearance":{"label":"新建日程"}}]}}` 中的贡献结构。首次安装后为停用，需用户启用才能接管。

## 4. 支持的语义图标键名映射表

同时覆盖功能节点的 `glyph` 与拓展项的 `iconName`（不区分大小写，未匹配项回退 `AppGlyphs.sparkle`）：

| 键名 | 对应客户端图标 | 适用场景建议 |
| :--- | :--- | :--- |
| `download`、`save` | `HatuGlyphs.download` | 导出、下载文件 |
| `export` | `AppGlyphs.export` | 成绩单/数据导出 |
| `copy` | `AppGlyphs.copy` | 复制文本或链接 |
| `share` | `HatuGlyphs.share` | 分享内容 |
| `calendar`、`timetable` | `HatuGlyphs.calendarDays` | 校历、课表导出/跳转 |
| `homework`、`clipboard` | `HatuGlyphs.clipboardCheck` | 作业清单、晚归打卡、悬浮球 |
| `schedule`、`check` | `AppGlyphs.checkCircle` | 日程待办、状态确认 |
| `chart`、`grades` | `HatuGlyphs.chartColumn` | 成绩查询、GPA 统计 |
| `plan`、`book` | `HatuGlyphs.bookOpen` | 培养方案、执行计划 |
| `classroom`、`door` | `HatuGlyphs.doorOpen` | 空闲教室与借用 |
| `library` | `HatuGlyphs.libraryBig` | 个人图书馆 |
| `seat` | `HatuGlyphs.armchair` | 座位预约 |
| `info` | `AppGlyphs.info` | 馆务简介、说明指南 |
| `dashboard` | `AppGlyphs.dashboard` | 电子资源、聚合面板 |
| `graduation` | `HatuGlyphs.graduationCap` | 学工主页、教务学业 |
| `web`、`globe` | `AppGlyphs.proxies` | 受控网页入口 |
| `phone`、`call`、`hotline` | `AppGlyphs.devices` | 常用校内服务电话 |
| `link` | `AppGlyphs.link` | 快捷链接 |
| `bolt`、`flash` | `AppGlyphs.bolt` | 快捷操作 |
| `speed` | `AppGlyphs.speed` | 效率工具 |
| `bell`、`notice` | `HatuGlyphs.bell` | 校内通知 |
| `sparkle`（默认回退） | `AppGlyphs.sparkle` | 通用能力默认图标 |

---

## 5. 静态仓库索引规范（`plugins/index.json`）

官方与社区可通过 HTTPS 提供 `index.json`。仓库发布格式使用索引版本 `1`，每个套组文件仍使用 Schema v2，两者各自版本化。

| 位置 | 发布要求 |
| :--- | :--- |
| 索引 | `schemaVersion: 1`、`name`、`plugins`，可附 ISO-8601 UTC `updatedAt`。 |
| 条目必填 | `id`、`name`、`version`、`downloadUrl`、`sha256`。摘要须为实际套组文件的 64 位小写十六进制 SHA-256。 |
| 条目元信息 | 可附套组 `schemaVersion`、`author`、`category`、`description`、`summary`、`sizeBytes`、`contributesSummary`。发布时请保留用于展示和校验的元信息。 |

下载 URL 可为绝对 HTTPS，或相对于索引的路径（如 `./campus.hatuplugin.json`），解析结果必须仍是 HTTPS。

当前 [索引与下载实现](../lib/data/plugins/plugin_repo_client.dart) 不读取索引的 `schemaVersion`，允许 `suites` 作为索引数组字段的历史别名，并允许条目省略摘要。缺失摘要时当前实现不能独立核对索引声明和下载内容，仓库发布和订阅仍必须提供并验证摘要。摘要缺失的强制处理、索引版本和别名收敛由协议维护方确认。直接 HTTPS 套组 URL 的预期摘要由用户选填，与仓库索引条目分开。

仓库内 [示例索引](../plugins/index.json) 的七个条目均通过本地文件大小和 SHA-256 校验。下载地址使用 `example/hatu-plugins` 占位，部署时填实际 HTTPS 地址。

---

## 6. 导入流程、强制确认与安全机制

1. **四种入口**。在「设置 → 插件」点击 `+`，可从本地文件、粘贴 JSON、直接 HTTPS 套组 URL 或 HTTPS 静态仓库索引导入。
2. **解析与完整性门禁**：
   - 仅读取 UTF-8 文本且限制体积 `<= 2 MB`；
   - 仓库下载先校验真实 SHA-256，不匹配直接中止；
   - 严格校验 `schemaVersion == 2`、ID 正则与保留字、语义化版本号、外链 `https://`（拒绝 `http://`、`javascript:`、`file://`）及节点/动作白名单。
3. **强制安装确认弹窗（不可跳过）**：校验通过后弹出 `showFloatingDialog` + `AlertDialog`，透明展示套组名称、作者、版本号（同 ID 升级时用警告色标出 `v旧 → v新`）、简介、`contributes` 贡献清单（课表、功能节点、作业源、拓展项及 Hook）、`allowedHosts` 与 `permissions`；仅当用户点击「确认安装」后方落库并按当前安装计划生效。三个固定官方随包资产的首次启动播种是唯一免确认路径，见[插件约束手册](foundation/plugin-and-extension-rules.md#34-官方随包套组首启播种豁免)。

---

确认安装新教务插件后，它立即成为主教务。安装确认会同时列出切换后失去目标而停用的 Hook 插件，取消时保留原状态。更新已安装教务保留原选择，可以手动切换主教务。停用或卸载主教务后留空。

## 7. 官方套组与社区示例目录

- **官方与社区示范套组仓库（`plugins/`）**：
  - [plugins/index.json](../plugins/index.json)：官方静态仓库索引示例（含真实 SHA-256）
  - [plugins/湖应教务.hatuplugin.json](../plugins/湖应教务.hatuplugin.json)：湖南应用技术学院校园套组（教务课表、图书馆与钉钉校园全部入口）
  - `plugins/hatu_export.hatuplugin.json` 和 `plugins/demo_export.hatuplugin.json` 独立提供湖应 ICS/CSV 和演示 ICS 导出。
  - [plugins/chaoxing_homework_suite.hatuplugin.json](../plugins/chaoxing_homework_suite.hatuplugin.json)：学习通作业聚合官方套组
  - [plugins/ityxb_homework_suite.hatuplugin.json](../plugins/ityxb_homework_suite.hatuplugin.json)：传智作业聚合官方套组
  - [plugins/homework_tools_suite.hatuplugin.json](../plugins/homework_tools_suite.hatuplugin.json)：通用作业工具官方套组（导出 TXT + 作业悬浮球）
  - [plugins/aischedule_demo_suite.hatuplugin.json](../plugins/aischedule_demo_suite.hatuplugin.json)：跨校通用 AISchedule 三段式沙箱课表与服务指南示例套组
- **单能力示例套组（`docs/examples/`）**：
  - [docs/examples/export_homework_txt.hatuplugin.json](./examples/export_homework_txt.hatuplugin.json)：作业导出 TXT 单能力套组（`schemaVersion: 2`）
  - [docs/examples/quick_floating_ball.hatuplugin.json](./examples/quick_floating_ball.hatuplugin.json)：作业快捷悬浮球单能力套组（`schemaVersion: 2`）
