# 贡献指南

感谢你愿意参与湖应通。项目处于预览阶段，维护者会优先处理可复现的缺陷与校园场景中的真实断点。

## 开始之前

1. 阅读 [docs/foundation/](docs/foundation/) 四份架构与规范手册，了解分层、UI 与插件边界。
2. 按 [README 的快速开始](README.md#快速开始) 配置 Flutter 3.50.1、JDK 21 与 Android SDK。
3. 搜索现有 Issue，避免重复报告；大改动请先开 Issue 描述动机与方案。

## 报告问题

- 学校接口类问题请附：出现时间、页面路径、错误提示、应用版本与 Android 版本。**不要提交账号、密码、Cookie、Token 或完整请求头。**
- 截图与日志请遮盖学号、姓名、课表、通知与聊天内容。
- 界面问题请注明设备尺寸、深浅色模式与是否开启字号缩放。
- 插件问题请附套组 `id`、版本与导入方式；不要附带含个人凭据的套组包。

## 提交改动

```powershell
dart format --output=none --set-exit-if-changed lib test
flutter analyze
flutter test
```

- 涉及打包、资源、依赖升级、清单、ProGuard 或 Android 原生代码时，使用 `pwsh -File tool/verify.ps1 -Mode Release` 运行完整校验与隔离构建。调试签名产物仅供测试。
- PR 描述中按「**已验证 / 仅编译 / 未验证**」写明验证范围，不要用历史测试结果代替本轮验证。
- 一个提交只做一件事，**Git 提交信息必须使用英文（遵循 Conventional Commits，如 `feat: ...`、`fix: ...`、`docs: ...`、`chore: ...`，禁止包含中文字符）**。
- 克隆仓库后请先启用内置提交校验钩子：
  ```powershell
  git config core.hooksPath .githooks
  ```
  `.githooks/commit-msg` 与 GitHub Actions（`commit-lint.yml`）会自动拒绝包含中文字符或不符合规范的提交信息。
- 不提交 `build/`、`output/`、本机绝对路径、签名文件或任何凭据。
- 遵循「全栈零旧版兼容」：不添加旧字段兜底、旧数据清理或历史迁移逻辑。
- 界面改动遵守 [UI/UX 总规范](docs/foundation/ui-ux-guidelines.md)：不使用 Material / Cupertino，不硬编码字号与中文文案，圆角走 `AppCorner` / `AppShape`。

## 插件与套组

- 单校或单平台能力优先做成 `schemaVersion: 2` 套组，不把学校逻辑硬编码进客户端。
- 套组需通过导入校验：体积 ≤ 2 MB、外链 HTTPS、`allowedHosts` 最小化、脚本零外联。
- 新增官方套组时，同时更新 `plugins/` 下的套组文件与 `plugins/index.json` 索引，并保持哈希一致。
- 安装确认弹窗、域名白名单与脚本沙箱不得绕过。

## 依赖与第三方代码

- 新增第三方依赖前先确认必要性、许可与体积影响，并在 [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md) 登记。
- `third_party/prism_ui/` 为 vendored 目录，禁止直接修改；确需打补丁时先在 Issue 中说明，并同步更新 `third_party/prism_ui/VENDORED.md` 与第三方声明。
- 不复制其他项目的品牌、文案、截图或美术资源；仅可借鉴公开的设计思路。

## 安全问题

请勿在公开 Issue 中披露可利用细节，按 [SECURITY.md](SECURITY.md) 私下报告。
