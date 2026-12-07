## 变更说明

<!-- 请简述本次 PR 解决的问题、动机与核心改动 -->

## 关联 Issue

- Closes #

## 变更类型

- [ ] 新功能（`feat`）
- [ ] 缺陷修复（`fix`）
- [ ] 文档与说明（`docs`）
- [ ] 重构与性能优化（`refactor` / `perf`）
- [ ] 测试与工程维护（`test` / `ci` / `chore`）

## 影响面

- [ ] 仅 Dart / UI / 业务逻辑，不涉及打包、资源、清单、ProGuard 或 Android 原生代码
- [ ] 涉及打包配置、资源、`AndroidManifest`、ProGuard 或 Android 原生代码
- [ ] 涉及插件协议、套组导入校验或安全门禁
- [ ] 涉及加密存储、账号凭据或网络安全
- [ ] 仅文档 / 模板 / CI 治理配置

## 验证范围（请按三档如实勾选）

- [ ] **已验证**：`dart format --output=none --set-exit-if-changed lib test`
- [ ] **已验证**：`flutter analyze`（零 error / warning）
- [ ] **已验证**：`flutter test`（含 `test/lint/` 全量守卫）
- [ ] **条件项已验证**：涉及打包、资源、清单、ProGuard 或 Android 原生代码时，已执行 `flutter build apk --release`，并在构建结束后执行 `gradlew --stop`；不涉及则勾选并注明「不适用」
- [ ] **已验证**：真机 / 模拟器实测（请附脱敏截图或说明）
- [ ] **仅编译 / 未验证**：<!-- 如未执行某项，请说明原因 -->

## 提交前自查

- [ ] 所有 Commit Message 均为英文 Conventional Commits（不含中文字符）
- [ ] 新增 UI 文案已全部写入 `lib/l10n/app_zh.arb` 并运行 `flutter gen-l10n`
- [ ] 未提交本机绝对路径、个人账号/密码/Cookie、构建产物或多余依赖
