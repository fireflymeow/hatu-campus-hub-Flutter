# Changelog

本项目版本变更记录遵循 [Keep a Changelog](https://keepachangelog.com/zh-CN/1.1.0/) 规范，版本号遵循语义化版本约定。

## [Unreleased]

### Added
- 新增 GitHub Actions 代码质量 CI 门禁（`ci.yml`：格式化、静态分析与测试）。
- 新增本地 `.githooks/commit-msg` 与云端 `commit-lint.yml`，强制英文 Conventional Commits。
- 新增 `CODE_OF_CONDUCT.md`、`CHANGELOG.md`、PR 模板与 Issue 分流配置。

## [0.1.0-preview] - 2026-12-06

### Added
- **核心校园模块**：课表（网格 / 时间线 / 日视图 + 多套切周动效）、日程（今日 / 日历 / 四象限 / 零 AI Key 离线快录 / 作业截止投影）、教务查询（成绩、培养方案、站内通知、空闲教室查询与借用）、图书馆与钉钉校园入口。
- **跨平台作业聚合**：支持超星学习通、传智教育与声明式插件源统一聚合与待办导出。
- **AI 超级助手与两段式负一屏**：兼容 OpenAI Chat Completions / Responses 双协议，支持流式输出、Markdown / 数学公式 / Mermaid 渲染、识图导入日程、语义记忆与三档操作权限（请求批准 / YOLO 模式 / 完全权限）。
- **微内核插件套组（Schema v2）**：空白容器宿主，首启播种 3 个官方套组，支持本地文件 / HTTPS / JSON / 静态仓库导入、SHA-256 校验与安装确认弹窗。
- **液态玻璃界面与本地优先存储**：基于 vendored `prism_ui` 构建；SQLite 乐观锁缓存 + Android Keystore 硬件级加密信封，零自建后端。
- **关于页与设置体系**：现代 Bento 旗舰风关于页（实时 GitHub 贡献者列表 + 镜像回退）与重排版的 AI 设置主页/二级页/两步配置向导。
