# 湖应通文档导航

> 本页是 `docs/` 的统一入口。**地基手册**描述现行实现与硬约束，**规范**描述协议与边界，**规划**只描述尚未落地的设想——写代码前请先以地基手册为准。

## 入门与地基

| 文档 | 内容 |
| --- | --- |
| [foundation/project-map.md](foundation/project-map.md) | 项目全景：目录职责、高频任务定位表、`lib/` 分层与 22 个数据子域清单。 |
| [foundation/ui-ux-guidelines.md](foundation/ui-ux-guidelines.md) | UI/UX 权威规范：设计 Token、`prism_ui` 落地、组件选型、12 条 UI 红线与本地化要求。 |
| [foundation/architecture-and-native.md](foundation/architecture-and-native.md) | 分层依赖、Riverpod、三层存储、WebView、安全、4 条 `MethodChannel` 契约与避坑清单。 |
| [foundation/plugin-and-extension-rules.md](foundation/plugin-and-extension-rules.md) | 微内核空白容器与四大贡献域的边界、导入校验、安装确认流程。 |

## 插件与 UI 体系

| 文档 | 内容 |
| --- | --- |
| [plugin_package_spec.md](plugin_package_spec.md) | `schemaVersion: 2` 套组包规范：字段、贡献域、限制与校验规则。 |
| [plugin_suite_complete_design.md](plugin_suite_complete_design.md) | 套组体系完整设计：状态机、宿主、模板映射与沙箱执行机制。 |
| [examples/](examples/) | 可导入的最小示例套组：作业 TXT 导出、快捷悬浮球。 |
| [ui-system/icon-motion.md](ui-system/icon-motion.md) | `HatuGlyphs` 与 `MotionGlyph` 的图标来源、动效参数与移植说明。 |

## 路线图与规划

> 以下文档为规划或历史蓝图，**未落地的条目不得视为现行实现**。

| 文档 | 内容 |
| --- | --- |
| [后续计划.md](后续计划.md) | 首轮明确推后的事项：原因、历史参考、已定结论与接回前提。 |
| [campus_feature_expansion_roadmap.md](campus_feature_expansion_roadmap.md) | 校园功能拓展与多高校适配的远期路线图。 |
| `ai_full_chain_plan.md`（历史文档，已移除） | AI 助手全链路早期规划；原文仅可从历史提交查阅，检索方式见[后续计划.md](后续计划.md)。 |
| `plugin_architecture_plan.md`（历史文档，已移除） | 插件化架构的早期/中期演进记录（含已废止的兼容设想）；原文仅可从历史提交查阅，检索方式见[后续计划.md](后续计划.md)。 |

## 仓库展示层

| 文档 | 内容 |
| --- | --- |
| [repository-presentation.md](repository-presentation.md) | README 信息结构、参考项目与借鉴点、素材来源与截图策略。 |

## 相关入口

- 仓库首页：[../README.md](../README.md)
- 第三方来源与许可：[../THIRD_PARTY_NOTICES.md](../THIRD_PARTY_NOTICES.md)
- 贡献与校验流程：[../CONTRIBUTING.md](../CONTRIBUTING.md)
- 安全报告：[../SECURITY.md](../SECURITY.md)
- 开发规范总入口：[../AGENTS.md](../AGENTS.md)

## 维护约定

- 新增文档先判断归属：现行实现进 `foundation/`，协议进根 `docs/`，未落地设想标注为规划。
- 避免复制全文到多个文件；需要摘录时给出链接与一句话摘要，防止文档漂移。
- 路径、命令与版本号统一使用仓库相对路径与当前基线，不写入本机绝对路径。
