# 湖应通文档导航

> 本页是 `docs/` 的统一入口。**架构与开发手册**描述现行实现与硬约束，**规范文档**描述插件协议与技术边界。

## 架构与开发手册

| 文档 | 内容 |
| --- | --- |
| [foundation/project-map.md](foundation/project-map.md) | 项目全景：目录职责、高频任务定位表、`lib/` 分层与 20 个数据子域清单。 |
| [foundation/ui-ux-guidelines.md](foundation/ui-ux-guidelines.md) | UI/UX 权威规范：设计 Token、`prism_ui` 落地、组件选型、12 条 UI 红线与本地化要求。 |
| [foundation/architecture-and-native.md](foundation/architecture-and-native.md) | 分层依赖、Riverpod、三层存储、WebView、安全、4 条 `MethodChannel` 契约与避坑清单。 |
| [foundation/plugin-and-extension-rules.md](foundation/plugin-and-extension-rules.md) | 微内核空白容器与贡献域边界、导入校验与安装确认流程。 |

## 插件、AI 与 UI 体系

| 文档 | 内容 |
| --- | --- |
| [plugin_package_spec.md](plugin_package_spec.md) | `schemaVersion: 2` 套组包规范：字段、贡献域、限制与校验规则。 |
| [plugin_suite_complete_design.md](plugin_suite_complete_design.md) | 套组体系完整设计：状态机、宿主、模板映射与沙箱执行机制。 |
| [ai_memory_system.md](ai_memory_system.md) | AI 助手记忆系统数据结构、检索与存储边界说明。 |
| [examples/](examples/) | 可导入的最小示例套组：作业 TXT 导出、快捷悬浮球。 |
| [ui-system/icon-motion.md](ui-system/icon-motion.md) | `HatuGlyphs` 与 `MotionGlyph` 的图标来源、动效参数与移植说明。 |

## 相关入口

- 仓库首页：[../README.md](../README.md)
- 第三方来源与许可：[../THIRD_PARTY_NOTICES.md](../THIRD_PARTY_NOTICES.md)
- 贡献与校验流程：[../CONTRIBUTING.md](../CONTRIBUTING.md)
- 安全报告：[../SECURITY.md](../SECURITY.md)
