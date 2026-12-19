# 湖应通（hatu-campus-hub）项目总地图（Architecture Atlas）

> 本文档面向需要快速定位源码的开发者与协作者，基于 `worker/hatu-campus-hub/` 真实源码与配置整理，所有路径均为仓库相对路径。

---

## 一、工作区与仓库拓扑

### 1.1 上级工作区结构

上级工作区包含主开发仓库与可选外部只读参考目录：

| 目录（相对上级工作区） | 角色与状态 | 说明 |
|---|---|---|
| `worker/hatu-campus-hub/` | **主开发仓（读写）** | 湖应通 Flutter Android 客户端，包名 `com.fireflyneko.hatucampushub`，版本 `0.1.0+1`（全栈零旧版兼容）。 |
| `worker/湖应通/` | **可选外部只读旧 Kotlin 仓** | 外部历史参照（干净交接包不含该目录；若挂载则绝对只读），本工程不保留对旧版的兼容性与迁移逻辑。 |
| `flclash/` | **可选外部只读上游参考仓** | `chen08209/FlClash`（GPL-3.0）源码（干净交接包不含该目录；若挂载仅作只读参考）。 |
| `AGENTS.md` / `CLAUDE.md` | 工作区级规则 | 上级工作区协作总纲（`CLAUDE.md` 仅作指向 `AGENTS.md` 的单行入口）。 |

### 1.2 `worker/hatu-campus-hub/` 根目录全清单

| 路径 | 职责说明 |
|---|---|
| `lib/` | Dart 应用源码（入口、应用壳层、本地化、UI 骨架、数据域、业务视图）。 |
| `android/` | Android 原生薄壳（`HatuApplication`、`MainActivity`、4 个原生 `MethodChannel` 宿主、提醒广播/通知/闹钟、安全配置、ProGuard、Gradle 构建配置）。 |
| `plugins/` | 官方与社区示范插件套组包仓库（`schemaVersion: 2`）：`湖应教务.hatuplugin.json`（教务、图书馆与钉钉校园入口）、`chaoxing_homework_suite.hatuplugin.json`、`ityxb_homework_suite.hatuplugin.json`、`homework_tools_suite.hatuplugin.json`、`aischedule_demo_suite.hatuplugin.json`、`hatu_export.hatuplugin.json`、`demo_export.hatuplugin.json` 与静态索引 `index.json`。 |
| `assets/` | 运行时静态资源：`assets/about/`（应用图标、赞助二维码与随包兜底 `sponsors.json`）、`assets/library/`（公众号二维码与馆务图文）、`assets/ai_mermaid/`（离线 Mermaid 渲染宿主）与 `assets/ai/personas/`（AI 人设矢量头像）已注册进 `pubspec.yaml`；`assets/plugins/` 存放首启播种的 3 个官方套组包（ASCII 文件名，与 `plugins/` 下原件逐字节一致，由 `lib/data/plugins/bundled_plugin_suites.dart` 读取）；`assets/widget/` 存放 512×512 小组件与快捷入口透明 PNG（小组件功能暂缓，尚未在 `pubspec.yaml` 注册）。 |
| `assets_source/` | 不打进 APK 的高分辨率母版资源：`launcher/hatucampushub_campus_launcher.png`（1254×1254 启动图标母版）、`widget/widget_art_*.png`（小组件插画母版）、`icons/`（Lucide SVG 图标源文件）与 `README.md`。 |
| `third_party/prism_ui/` | vendored 的 `prism_ui` 0.1.3 UI 库（源自 FlClash，`VENDORED.md` 记录 commit 与本地补丁）；另有 `third_party/licenses/` 存放第三方开源许可。 |
| `docs/` | 技术文档集合：含 `docs/foundation/`、`docs/ui-system/`、`docs/examples/`、插件套组完整设计方案与 package v2 规范。 |
| `test/` | Flutter 单元测试、Widget 测试、图标测试及导入与架构规范守卫（`test/lint/`）。 |
| `tool/` | 仓库维护脚本：`lucide_to_glyph.py`（24 格 Lucide SVG 转 `HatuGlyphs` 代码）。 |
| `output/` | 本地构建日志、截图与临时脚本输出目录（已在 `.gitignore` 中忽略，禁止提交到其他目录）。 |
| 根目录配置文件 | `pubspec.yaml`、`analysis_options.yaml`、`lint_options.yaml`、`l10n.yaml`、`AGENTS.md`、`AGENT.md`、`CLAUDE.md`、`README.md`、`THIRD_PARTY_NOTICES.md`。 |

---

## 二、「我要改 X，去哪找文件？」高频任务定位表

| 我要改 / 排查 X | 视图层（`lib/views/` & `lib/ui/`） | 数据 / 控制 / 协议层（`lib/data/` & `lib/app/`） | 原生 / 资源 / 配置 |
|---|---|---|---|
| **1. 课表展示与切周动画** | `lib/views/timetable/timetable_view.dart`、`timetable_grid_view.dart`、`timetable_timeline_view.dart`、`timetable_animations.dart`、`timetable_modals.dart`、`timetable_format.dart` | `lib/data/timetable/timetable_week.dart`（`timetableWeekProvider`）、`timetable_grid.dart`、`timetable_timeline.dart`、`timetable_preferences.dart`、`week_swipe_sequence.dart`；刷新主控在 `lib/data/app/app_controller.dart` | 动画偏好枚举：`lib/app/appearance_preferences.dart`（`TimetableGridAnimation` / `TimetableTimelineAnimation` / `TimetableDayAnimation`）；学科识别色：`lib/app/brand.dart` |
| **2. 个人日程 / 作业投影 / 四象限 / 日历** | `lib/views/schedule/schedule_view.dart`（今日核心轻量版、日历与四象限视图）、`schedule_calendar_view.dart`、`schedule_quadrant_view.dart`、`schedule_form_sheet.dart`、`schedule_task_tile.dart`、`schedule_quick_add_sheet.dart`（一句话离线快速录入 Sheet）；跨页直达入口：`lib/views/timetable/timetable_modals.dart`、`lib/views/features/notice_view.dart` | `lib/data/schedule/schedule_provider.dart`（`scheduleControllerProvider`）、`schedule_controller.dart`、`schedule_models.dart`（`ScheduleOwner` / `ScheduleWhen` / `HomeworkScheduleOverlay` / `ScheduleTask` / `ScheduleData`）、`schedule_store.dart`（`schema: 2`、访客持久化与账号并入）、`schedule_homework_projection.dart`（跨平台作业直接投影）、`schedule_quick_parser.dart`（零 AI Key 快速解析与通知草稿提取） | 提醒联动：`onSaved` 触发 `ReminderController.scheduleChanged` → `ScheduleReminderScheduler`；点击通知聚焦信标：`lib/data/reminder/schedule_focus_target.dart`（`ScheduleFocusTarget`、`scheduleFocusTargetProvider`）；上海日期对齐：`lib/data/core/school_clock.dart`；文案：`lib/l10n/schedule_localizations.dart` |
| **3. AI 接口与日程智能导入** | `lib/views/settings/ai_settings_view.dart`、`lib/views/schedule/schedule_ai_import_view.dart` | `lib/data/ai/ai_providers.dart`（`aiSettingsProvider`、`aiClientProvider`、`aiConfigStoreProvider`）、`ai_client.dart`、`ai_config_store.dart`、`ai_models.dart`、`ai_provider_presets.dart`；导入解析：`lib/data/schedule/schedule_import_api.dart`、`schedule_import_parser.dart`、`scheduleAiConfiguredProvider` | API Key 单信封：`SecretPurpose.aiProviderKeys`（`hatu.ai.provider_keys`） |
| **4. 跨平台作业聚合（超星/传智/导入插件）** | `lib/views/homework/homework_view.dart`、`homework_navigation.dart`、`homework_cover.dart`、`homework_web_view.dart`、`homework_web_port.dart`；底栏红点：`lib/ui/shell/homework_badge.dart` | `lib/data/homework/homework_registry.dart`、`homework_aggregator.dart`、`homework_platform_runner.dart`、`homework_plugin.dart`、`homework_vault_store.dart`、`homework_transport.dart`、`homework_providers.dart`；内置实现：`lib/data/chaoxing/*`、`lib/data/ityxb/*` | 明文白名单：`android/app/src/main/res/xml/network_security_config.xml`；WebView 启动辅助：`lib/ui/page/web_view_bootstrap.dart`；套组配置：`plugins/chaoxing_homework_suite.hatuplugin.json`、`plugins/ityxb_homework_suite.hatuplugin.json` |
| **5. 教务只读查询（成绩 / 培养方案 / 站内通知与角标）** | `lib/views/features/features_view.dart`、`grades_view.dart`、`execution_plan_view.dart`、`feature_common.dart`；站内通知入口位于**课表顶栏铃铛**（`lib/views/timetable/timetable_view.dart` → `lib/views/features/notice_view.dart`，展开行支持零 AI Key 一键加入日程） | `lib/data/grade/*`（`gradesControllerProvider`）、`lib/data/execution/*`（`executionControllerProvider`）、`lib/data/notice/*`（`noticeControllerProvider`、`noticeUnreadBadgeProvider`）；作用域守卫：`lib/data/app/feature_query_provider.dart`（`watchFeatureReader`）、`feature_query.dart`、`feature_reader.dart`、`feature_rows.dart`、`lib/data/core/feature_cache.dart`；通知转日程提取：`lib/data/schedule/schedule_quick_parser.dart` | 端点白名单：`lib/data/core/school_endpoints.dart`；错误映射：`lib/data/core/feature_error_mapping.dart`、`feature_error.dart` |
| **6. 空闲教室查询与借用提交** | `lib/views/features/classroom_query_view.dart`（底部胶囊合并「空闲教室」与「我的借用」）、`borrow_application_view.dart`、`borrow_records_view.dart`（`BorrowRecordsTabBody` 嵌入复用及独立压栈页） | 查询：`lib/data/classroom/classroom_provider.dart`、`classroom_query_controller.dart`、`borrow_records_controller.dart`、`classroom_repository.dart`、`classroom_parser.dart`、`classroom_models.dart`、`classroom_query.dart`；提交与幂等锁：`lib/data/borrow/borrow_provider.dart`（`borrowSubmissionProvider`）、`borrow_submission.dart`、`borrow_journal.dart`、`borrow_protocol.dart`、`borrow_repository.dart`、`lib/data/core/borrow_submission_payload.dart` | 借用锁跨退出保留在 `borrow:<base64url(sha256)>` 命名空间，人工两步解锁（`armUnlock` → `confirmUnlock`） |
| **7. 图书馆 / 座位 / 二维码导出** | `lib/views/library/library_seat_view.dart`、`library_web_view.dart`、`library_databases_view.dart`、`database_web_view.dart`、`library_image_viewer.dart`、`library_about_view.dart` | `lib/data/library/library_providers.dart`、`library_web_policy.dart`、`library_browser_store.dart`、`library_autofill.dart`、`library_credentials_controller.dart`、`library_credential_store.dart`、`library_databases.dart`、`library_qr_export.dart`、`library_wechat_entry.dart`、`library_assets.dart` | 图片资源：`assets/library/public_account_qr.png`；相册导出：`LibraryQrGalleryHost.kt`（`hatucampushub/library_qr_gallery`，请求码 `805`）；微信可见性：`AndroidManifest.xml` `<queries>` |
| **8. 钉钉拉起（晚归打卡 / 学工主页）** | `lib/views/features/features_view.dart`（及套组节点驱动入口） | `lib/data/dingtalk/dingtalk_provider.dart`（`dingTalkLauncherProvider`）、`lib/data/dingtalk/dingtalk_launcher.dart`（`DingTalkService`、`DingTalkLauncher`） | 通过 `android_intent_plus` 的 `AndroidIntent.parseAndLaunch` 走 `intent://...#Intent;scheme=dingtalk;package=com.alibaba.android.rimet;end` |
| **9. 教务 Web 登录与凭据保存** | `lib/app/app_login_flow.dart`、`lib/views/login/web_login_view.dart`、`lib/views/settings/account_view.dart` | `lib/data/login/web_login_controller.dart`、`web_login_scripts.dart`、`web_login_ua_store.dart`、`school_origin.dart`、`scanned_credentials.dart`；账号与加密保险库：`lib/data/app/app_controller.dart`、`lib/data/security/*` | 密码加密传输：`lib/data/core/school_password_encoding.dart`；安全层级探测：`MainActivity.kt` 的 `hatucampushub/secure_storage` |
| **10. 课程与日程系统提醒** | `lib/app/app_reminder_guide.dart`、`lib/views/settings/reminder_settings_view.dart` | `lib/data/reminder/reminder_providers.dart`、`reminder_controller.dart`、`course_reminder_planner.dart`、`course_reminder_scheduler.dart`、`schedule_reminder_planner.dart`、`schedule_reminder_scheduler.dart`、`reminder_store.dart`、`reminder_models.dart`、`reminder_identity.dart`、`reminder_ports.dart`、`reminder_timetable_target.dart`、`schedule_focus_target.dart`、`android_reminder_platform.dart` | 原生宿主与接收器：`ReminderHost.kt`、`ReminderAlarms.kt`、`ReminderNotifications.kt`、`ReminderReceivers.kt`、`HatuApplication.kt`、`MainActivity.kt`（含 `OPEN_SCHEDULE_REMINDER` 通道派发与 `schedule_reminders` 渠道）、`res/values/reminder_strings.xml`、`res/drawable/ic_course_reminder.xml` |
| **11. 外观主题 / 调色盘 / 自定义字体 / 底栏** | `lib/views/settings/appearance_view.dart`（当前 UI 直选本机扫描字体）、`lib/views/settings/color_palette.dart`、`lib/ui/shell/home_page.dart` | `lib/app/appearance_preferences.dart`（`appearancePreferenceProvider`）、`lib/app/app.dart`、`lib/app/brand.dart`、`lib/data/core/native_bridge.dart`（`CustomFontRegistry`） | 系统字体扫描与 SAF 字体导入桥：`NativeBridgeHost.kt`（`listSystemFonts`、`pickFontFile` 请求码 `912`） |
| **12. 设置 → 插件中心与套组托管** | `lib/views/settings/plugins_view.dart`、`lib/ui/shell/plugin_floating_ball.dart`；顶栏挂载：`homework_view.dart`、`timetable_view.dart` | `lib/data/plugins/plugin_manager.dart`、`plugin_package.dart`、`bundled_plugin_suites.dart`、`declarative_homework_plugin.dart`、`extension_executor.dart` | 插件文件选择与导出文本保存：`NativeBridgeHost.kt`（`pickPluginFile` `913`、`saveTextFile` `914`）；套组仓库：`plugins/*.hatuplugin.json`、`plugins/index.json`；首启播种：`assets/plugins/`（3 个固定官方套组，见 [plugin-and-extension-rules.md](plugin-and-extension-rules.md) 3.4 节）；规范与设计：`docs/plugin_package_spec.md`、`docs/plugin_suite_complete_design.md` |
| **13. 原生 Android 桥接** | 调用方分布在 `profile_detail_view.dart`、`appearance_view.dart`、`plugins_view.dart`、`library_seat_view.dart`、`reminder_settings_view.dart`、`ai_composer_bar.dart` | `lib/data/core/native_bridge.dart`、`lib/data/reminder/android_reminder_platform.dart`、`lib/data/library/library_qr_export.dart`、`lib/data/security/secure_secret_store.dart`、`lib/data/security/android_key_security_level_probe.dart` | `HatuApplication.kt`、`MainActivity.kt`、`NativeBridgeHost.kt`、`ReminderHost.kt`、`LibraryQrGalleryHost.kt` |
| **14. 本地化与图标生成** | `lib/ui/icons/icons.dart`、`app_glyphs.dart`、`ai_provider_glyphs.dart`、`hatu_glyphs.dart`、`glyph_motion.dart` | `lib/l10n/app_zh.arb`、`l10n.dart`、`schedule_localizations.dart`、`security_localizations.dart`、`lib/app/ui_localizations.dart` | `l10n.yaml`、`tool/lucide_to_glyph.py`、`assets_source/icons/`、`assets_source/launcher/`、`pubspec.yaml` |
| **15. AI 超级助手与两段式负一屏** | `lib/ui/shell/ai_entry_button.dart`、`home_page.dart`；`lib/views/ai/`（`ai_assistant_overlay.dart`、`ai_minus_one_dashboard.dart`、`ai_chat_timeline.dart`、`ai_composer_bar.dart`、`ai_markdown_view.dart`、`ai_service_cards.dart`、`ai_persona_memory_sheet.dart`、`ai_sessions_sheet.dart`、`ai_backup_sheet.dart`、`ai_memory_management.dart`、`ai_harness_cards.dart`、`ai_harness_navigation.dart`、`ai_p0_cards.dart`、`ai_document_tile.dart`、`ai_mermaid_view.dart`、`ai_persona_avatar.dart`） | `lib/data/ai/ai_assistant_controller.dart`、`ai_assistant_models.dart`、`ai_assistant_store.dart`、`ai_conversation_models.dart`、`ai_client.dart`、`ai_tool_registry.dart`、`ai_plugin_bridge.dart`、`ai_today_pulse_provider.dart`、`ai_memory_backup_codec.dart`、`ai_memory_importer.dart`、`ai_memory_recall.dart`、`ai_shared_import.dart`、`ai_document_text.dart` | 识图、文档、语音与系统分享原生桥：`NativeBridgeHost.kt`（`pickAiImage` `915`、`pickAiFiles` `918`、`readClipboardAvatar`、`requestMicrophonePermission` `806`、`startSpeechRecognition` / `stopSpeechRecognition` / `cancelSpeechRecognition`、`onSpeechEvent`、`shareReady` / `onSystemShare`、`REQUEST_SPEECH_INTENT = 916`）；`AndroidManifest.xml`（`RECORD_AUDIO`、语音识别与分享接收 `<intent-filter>` / `<queries>`） |
| **16. 关于页、应用内更新检查与赞助名单** | `lib/views/settings/about_view.dart`、`about_update_tile.dart`、`about_sheets.dart`、`about_licenses_view.dart` | `lib/data/about/app_update.dart`（`checkAppUpdate`、`appUpdateCheckerProvider`）、`github_api.dart`（GitHub API 与仓库静态 JSON 多端点竞速）、`github_contributors.dart`、`github_sponsors.dart` | 设备 ABI：`NativeBridgeHost.kt` 的 `listSupportedAbis`；外部打开：`lib/ui/page/web_view_open_in_browser.dart`；随包资源：`assets/about/sponsors.json`、`sponsor_qr.png`、`app_icon.png` |
| **17. 脱敏诊断报告导出** | `lib/views/settings/diagnostic_report_tile.dart`；入口挂载：`lib/views/settings/settings_view.dart` | `lib/data/diagnostics/diagnostic_report_builder.dart`（`diagnosticReportBuilderProvider`、`DiagnosticReportBuilder`）、`diagnostic_redactor.dart`、`diagnostic_event_log.dart` | 设备白名单字段：`NativeBridgeHost.kt` 的 `getDeviceDiagnostics`；报告字节经 `share_plus` 内存文件交给系统分享面板 |

---

## 三、`lib/` 完整分层与模块目录

### 3.1 入口 `lib/main.dart`（冷启动前台/后台提醒双路径）

`main()` 调用 `WidgetsFlutterBinding.ensureInitialized()` 后进入 `startApp(ProviderContainer())`：
- **Android 路径**（`platform is AndroidReminderPlatform`）：**不会立刻 `runApp`**，而是先调用 `platform.connect(...)` 向原生 `hatucampushub/reminders` 发送 `'ready'`：
  - **后台广播拉起路径**（闹钟触发、开机恢复、通知停止/滑动删除）：原生 `HatuApplication.sharedEngine()` 启动缓存引擎但没有 `MainActivity` 附着，因此只回调 `reminders` / `onCourseAlarm` / `onScheduleAlarm` / `reconcile` 等后台方法，不挂载 UI 树。
  - **前台 Activity 附着路径**：`ReminderHost.attach(MainActivity)` 后原生发送 `showApp`，Dart 侧通过 `_mountApp(container, const _ForegroundReminders())` 挂载 `HatuApp`。`_ForegroundReminders` 在首帧后建立 `ForegroundRefreshConnector`，监听 `WidgetsBindingObserver.didChangeAppLifecycleState`，每次回到 `resumed` 时自动触发 `reminderController.reconcile()` 与按策略节流的 `appController.refresh()`。
  - **点击提醒通知跳转路径**：原生 `MainActivity.openReminder` 通过 `ReminderHost.deliver` 派发课程提醒 `openCourseReminder`（在 `main.dart` 触发 `appController.openReminderPayload(payload)` 跳转至对应学期/周次/课程），以及日程提醒 `openScheduleReminder`（原生通道与 `AndroidReminderPlatform.connect` 的 `openScheduleReminder` 参数及 `ScheduleFocusTarget` / `scheduleFocusTargetProvider` 已落地，`main.dart` 与壳层跳转接线由并入分支对接）。
- **非 Android / 测试宿主路径**：直接 `_mountApp(container, const HatuApp())`。

### 3.2 `lib/app/`（应用壳层与全局偏好，共 6 个文件）

| 文件 | 职责与关键符号 |
|---|---|
| `lib/app/app.dart` | 根 Widget `HatuApp`：订阅 `appearancePreferenceProvider` 切片，缓存按 `(Brightness, seedColorValue, style, pureBlack, fontFamily)` 索引的 `ThemeData`，异步加载自定义字体 `CustomFontRegistry.ensureLoaded`，构建 `PrismApp`、`ViewScope(isMobile: size.width < mobileBreakpoint)` 与根路由 `AppReminderGuide(child: AppLoginFlow(child: HomePage()))`。 |
| `lib/app/appearance_preferences.dart` | `AppearanceSettings` 数据模型（深浅模式、主色种子与调色盘列表 `defaultPrimaryColorValues`、色彩风格、纯黑暗色、液态玻璃档位、字号缩放、Tab 动画、底栏样式 `NavigationBarStyle`、侧栏模糊、功能页布局 `FeatureLayoutMode`、自定义字体、三套课表动画枚举）及串行写入的 `appearancePreferenceProvider`（`AppearancePreference`）。 |
| `lib/app/app_login_flow.dart` | 全局登录与保存凭据协调器 `AppLoginFlow`：监听 `appStateProvider` 的 `(webLoginOpen, saveCredentialPrompt)`，在帧后统一调度压栈 `WebLoginView` 或弹出「是否保存教务密码」`AlertDialog`。 |
| `lib/app/app_reminder_guide.dart` | 首次同步成功后的通知授权引导浮层 `AppReminderGuide`：监听 `reminderPermissionGuideProvider` 与登录态，每个账号最多提示一次，结果交回 `ReminderController.finishPermissionGuide`。 |
| `lib/app/brand.dart` | 集中定义视觉硬常量：默认品牌色 `brandSeedColor = Color(0xFF007AFF)`、`brandColorStyle = ColorStyle.vivid`、`ThemeGlass`、`ThemeSeed`、断点 `mobileBreakpoint = 600.0`、`sidebarExpandBreakpoint = 840.0`、以及日/夜间 7 色固定学科识别色 `lightSubjectAccents` / `darkSubjectAccents`。 |
| `lib/app/ui_localizations.dart` | `AppUiLocalizations` 适配器：把 `AppLocalizations` 中的 `ui*` 条目映射为 `prism_ui` 所需的 `UiLocalizations` 代理。 |

### 3.3 `lib/l10n/`（本地化体系，共 6 个文件）

| 文件 | 职责 |
|---|---|
| `lib/l10n/app_zh.arb` | 唯一模板语言（中文 `zh`）ARB 源文件，启用了 `l10n.yaml` 的 `use-escaping: true`（严禁携带历史 `x-android-source` 元数据）。 |
| `lib/l10n/l10n.dart` | 导出生成类 `AppLocalizations` 并提供 `BuildContext.l10n` 扩展。 |
| `lib/l10n/schedule_localizations.dart` | `ScheduleLocalizations` 扩展：格式化星期、相对日期（今天/明天/后天/未安排 `formatScheduleDateOrUnscheduled`）、重复规则、四象限标签、日程分类、提醒提前量与 AI 导入失败提示 `formatImportFailure`。 |
| `lib/l10n/security_localizations.dart` | `SecurityLocalizations` 扩展：教务/传智/图书馆凭据保存提示（区分 `kDebugMode`）与 `KeySecurityLevel` 硬件安全等级文案映射。 |
| `lib/l10n/generated/app_localizations.dart` / `app_localizations_zh.dart` | `flutter gen-l10n` 自动生成并提交入库的本地化代码，禁止手改。 |

### 3.4 `lib/ui/`（公共 UI 组件、壳层、图标与反馈，共 20 个文件）

| 子目录 | 文件 | 职责 |
|---|---|---|
| `lib/ui/shell/` | `home_page.dart` | 主壳层 `HomePage`：响应式切换手机底部 `NavigationDock` / 贴底 `NavigationBar` 与平板侧边 `NavigationSidebar`；管理 5 个常驻 `_DestinationPage`（内嵌 `PageActivityScope`、`TickerMode(enabled: isActive)`、`ExcludeFocus`、`KeepScope`，宽屏各持独立 `Navigator`）、Tab 原地淡入快照 `_FadeTabPage`、全局悬浮球挂载、三态独立 AI 入口与两段式 `AiAssistantOverlay` 挂载及返回键拦截 `_HomeBackScope`（不改动 `prism_ui` 与 `AppDestination.values`）。 |
| `lib/ui/shell/` | `ai_entry_button.dart` | 独立 AI 入口按钮：`AiStandaloneOrbButton`（手机悬浮/贴底态底部左侧独立圆形胶囊，含呼吸光环与 `TickerMode` / `disableAnimations` 约束）与 `AiSidebarEntryButton`（平板/桌面侧栏底部自适应入口）。 |
| `lib/ui/shell/` | `destination.dart` | 定义 `AppDestination` 五大主导航枚举：`timetable`、`schedule`、`features`、`homework`、`profile`。 |
| `lib/ui/shell/` | `navigation_state.dart` | `currentDestinationProvider`（当前主 Tab）与 `sidebarExpandedProvider`（宽屏侧栏展开态）。 |
| `lib/ui/shell/` | `homework_badge.dart` | `HomeworkBadge` 自绘红点指示器：通过遍历 `Element` 树定位目标 `AnimatedGlyph`（兼容侧栏展开时的 `OverlayPortal` 双视图），不改动 `prism_ui` 内部布局结构。 |
| `lib/ui/shell/` | `plugin_floating_ball.dart` | `PluginFloatingBallOverlay`：监听 `floatingBallExtensionsProvider`，渲染可拖拽且松手自动吸边的全局快捷悬浮球（多球聚合胶囊）。 |
| `lib/ui/page/` | `page_scaffold.dart` | 基于 FlClash 改造的统一页面骨架 `PageScaffold`：支持浮动模糊顶栏（或设 `floatingBar: false` 关闭）、标题菜单、状态控件、主次操作按钮自动折叠、搜索胶囊联动与底部区域。 |
| `lib/ui/page/` | `page_scaffold_search.dart` | `PageScaffold` 的 `part` 文件：实现 `AppBarSearchState` 与顶栏右侧液态融合展开搜索胶囊动效。 |
| `lib/ui/page/` | `collapsing_bar_switcher.dart` | 滚动联动收拢顶栏与液态玻璃分段切换器：`CollapsingBarController`、`CollapsingBarScrollObserver`、`CollapsingBarTitle`、`CollapsingBarOverlay`、`LiquidGlassCapsule`、`LiquidGlassSegmentedControl<T>`。 |
| `lib/ui/page/` | `web_view_bootstrap.dart` | `prepareWebView(BuildContext)`：关闭 `PlatformInAppWebViewController` 调试日志，等待当前路由转场动画结束（`whenRouteSettled` + `endOfFrame`）再挂载原生 WebView 并全局关闭一次 WebContents 调试。 |
| `lib/ui/page/` | `touch_target_scope.dart` | `TouchTargetScope`：在不改变组件绘制尺寸与布局的前提下，把紧凑可点击 `RenderCardSurface` 的命中区域补足到至少 48×48，同时保留滚动手势链。 |
| `lib/ui/page/` | `web_view_open_in_browser.dart` | WebView「用浏览器打开」工具：`isOpenableWebUrl`、`openWebViewInBrowser` 与 `WebViewOpenInBrowserButton`，点击时重读 WebView 实时地址并通过 `android_intent_plus` 拉起外部浏览器。 |
| `lib/ui/icons/` | `icons.dart` | 图标模块总出口：聚合导出 `prism_ui/icons/icons.dart`、`app_glyphs.dart`、`glyph_motion.dart`、`hatu_glyphs.dart`。 |
| `lib/ui/icons/` | `app_glyphs.dart` | 应用语义化图标映射 `AppGlyphs`（统一复用 `Glyphs` 与 `HatuGlyphs`，业务代码禁止直接使用底层字形名）。 |
| `lib/ui/icons/` | `hatu_glyphs.dart` | 由 `tool/lucide_to_glyph.py` 生成的 24-grid Lucide 矢量 `Glyph` 常量定义。 |
| `lib/ui/icons/` | `ai_provider_glyphs.dart` | `AiProviderGlyphs`：AI 供应商品牌标志字形（源自 Lobe Icons 1.107.0，许可见 `THIRD_PARTY_NOTICES.md`）。 |
| `lib/ui/icons/` | `glyph_motion.dart` | `GlyphMotion`（12 种一次性微动效）与 `MotionGlyph`（从 Lucide Animated 适配至 `Canvas` 绘制）。 |
| `lib/ui/motion/` | `reducible_animated_size.dart` | `ReducibleAnimatedSize`：展开/折叠统一尺寸过渡（`midDuration` 200 ms + `Curves.easeOutCubic`），系统「减少动画」时直接返回子节点，避免 `AnimatedSize` 零时长断言。 |
| `lib/ui/feedback/` | `app_message.dart` | 轻量底部浮层 Toast：`showAppToast`（默认驻留 2200 / 2800 / 3200 ms，按 `BannerLevel` 区分状态圆点颜色）。 |
| `lib/ui/lists/` | `glyph_list_header.dart` | `GlyphListHeader`：与 `prism_ui` `ListHeader` 同级排版的分组标题，在不修改 vendored 库的前提下追加左侧语义图标。 |

### 3.5 `lib/data/`（全部 22 个子域清单）

| 子域目录 | 职责概要 | 代表性文件与关键导出（非逐文件全量） |
|---|---|---|
| `lib/data/about/` | 关于页 GitHub 数据、应用内更新检查与赞助名单 | `app_update.dart`（`checkAppUpdate`、`appUpdateCheckerProvider`、GitHub Release 可信链接校验与 ABI 资产选择）、`github_api.dart`（GitHub API 与仓库静态 JSON 多端点竞速）、`github_contributors.dart`（`githubContributorsProvider`）、`github_sponsors.dart`（`githubSponsorsProvider`、远端优先与随包资产兜底） |
| `lib/data/app/` | 应用全局状态机、数据库协调、自动同步策略、只读功能作用域守卫 | `app_controller.dart`（`AppController`）、`app_providers.dart`（`academicStoreProvider`、`appControllerProvider`、`appStoreProvider`、`appStateProvider`、`reminderControllerProvider`、`reminderPlatformProvider`）、`app_state.dart`（`AppState`、`AppIssue`）、`app_store.dart`（`AppStore`、`StaleTimetableWrite`）、`automatic_refresh_policy.dart`、`foreground_refresh_connector.dart`、`feature_query.dart`、`feature_query_provider.dart`（`watchFeatureReader`）、`feature_reader.dart`、`feature_rows.dart`、`sync_status.dart` |
| `lib/data/core/` | 强智教务底层协议、SQLite 数据库、密码加密、解析器、课表/功能缓存、教务套组数据清理、语义化版本、原生桥接与东八区时钟 | `school_cache_database.dart`（`SchoolCacheDatabase`）、`school_api.dart`（`SchoolApi`、`SchoolDataSource`）、`school_endpoints.dart`（`SchoolEndpoints`）、`school_password_encoding.dart`（`encodeSchoolPassword`）、`school_parser.dart`、`school_session.dart`、`school_errors.dart`、`school_clock.dart`（`shanghaiTime`、`shanghaiWallTime`）、`academic_suite_data.dart`（`AcademicSuiteRuntime`、`clearAcademicSuiteData`）、`semantic_version.dart`（`SemanticVersion`）、`semester_importer.dart`、`timetable_cache.dart`、`timetable_cache_codec.dart`、`feature_cache.dart`、`feature_response.dart`、`feature_error.dart`、`feature_error_mapping.dart`、`response_meta.dart`、`borrow_submission_payload.dart`、`course.dart`、`student_profile.dart`、`week_date.dart`、`week_timetable.dart`、`native_bridge.dart`（`NativeBridge`、`CustomFontRegistry`） |
| `lib/data/diagnostics/` | 一键导出脱敏诊断报告与内存环形事件日志 | `diagnostic_report_builder.dart`（`diagnosticReportBuilderProvider`、`DiagnosticReportBuilder` 白名单组装与 fail-closed 出口校验）、`diagnostic_redactor.dart`（凭据、个人身份与本机路径脱敏）、`diagnostic_event_log.dart`（最近 50 条预脱敏结构化事件） |
| `lib/data/security/` | Android Keystore 分级探测与加密信封存储 | `secure_secret_store.dart`（`SecretStorage`、`FlutterSecretStorage`、`SecureSecretStore`、`secureStorageChannel`）、`android_key_security_level_probe.dart`、`password_protection.dart`（`KeySecurityLevel`、`SecretPurpose`）、`credential_vault.dart`、`session_vault.dart` |
| `lib/data/timetable/` | 课表视图数据组装与切周滑动序列 | `timetable_week.dart`（`timetableWeekProvider`、`TimetableWeek`、`TimetableDay`）、`timetable_preferences.dart`（`TimetableViewPreference`、`timetableViewPreferenceProvider`）、`timetable_grid.dart`、`timetable_timeline.dart`、`week_swipe_sequence.dart` |
| `lib/data/schedule/` | 日程 2.0 核心数据：访客/账号双归属持久化、未排期与排期模型、作业覆盖层直接投影、零 AI Key 快速解析与通知提取、AI 智能文本导入 | `schedule_provider.dart`（`scheduleControllerProvider`、`scheduleAiConfiguredProvider`）、`schedule_controller.dart`（`ScheduleController`、`rolloverOverdueToToday`、`resolveGuestMerge`）、`schedule_models.dart`（`ScheduleOwner` / `GuestScheduleOwner` / `AccountScheduleOwner`、`ScheduleWhen` / `ScheduleUnscheduled` / `ScheduleOnDay`、`HomeworkScheduleOverlay` / `HomeworkOverlayDisposition`、`Quadrant`、`RepeatKind`、`ScheduleTask`、`ScheduleData`）、`schedule_store.dart`（`schema: 2`、`guestContentCount`、`mergeGuestIntoAccount`）、`schedule_homework_projection.dart`（`ProjectedHomeworkItem`、`projectTodayHomeworks`、`projectDayHomeworks`、`homeworkDaySummary`、`searchHomeworks`）、`schedule_quick_parser.dart`（`QuickTokenKind`、`QuickParsedToken`、`QuickScheduleDraft`、`parseQuickScheduleInput`、`extractNoticeScheduleDraft`）、`schedule_import_api.dart`（`ScheduleImportApi`）、`schedule_import_parser.dart` |
| `lib/data/ai/` | OpenAI 兼容双协议 SSE 客户端（Chat Completions & Responses）、预设库与多密钥存储；AI 超级助手会话、人设、长期记忆、加密备份与导入、系统分享接入、文档解析、权限审查、两段式浮层状态机、Zero-Token 今日脉搏、本地工具注册表与 `.hatuplugin` Schema v2 微内核桥接 | `ai_providers.dart`（`aiSettingsProvider`、`aiConfigStoreProvider`、`aiClientProvider`、`aiSecretStorageProvider`）、`ai_client.dart`（`AiClient`、`streamConversation`）、`ai_config_store.dart`（`AiConfigStore`）、`ai_models.dart`、`ai_provider_presets.dart`、`ai_conversation_models.dart`（`AiStreamEvent`、`AiToolSpec`、`AiToolCall`、`AiToolResult`、`AiImageAttachment`）、`ai_document_text.dart`（PDF / Office / 文本提取）、`ai_assistant_models.dart`（`AiPersona`、`AiMemoryItem`、`AiChatSession`、`AiServiceCard` 系列卡片）、`ai_assistant_store.dart`（`AiAssistantStore`，含 `ai_assistant_backup.dart` 快照 part）、`ai_assistant_controller.dart`（`aiOverlayControllerProvider`、`aiAssistantControllerProvider`、`aiClassroomPrefillProvider`）、`ai_memory_backup_codec.dart`（加密 `.hatubackup`）、`ai_memory_engine.dart` / `ai_memory_recall.dart` / `ai_memory_importer.dart`（记忆写入、召回与导入）、`ai_harness_approval.dart`（助手权限档位）、`ai_shared_import.dart`（系统分享导入）、`ai_today_pulse_provider.dart`（`aiTodayPulseProvider`、`AiTodayPulse`）、`ai_tool_registry.dart`（`AiToolRegistry`）、`ai_plugin_bridge.dart`（`AiToolPlugin`、`aiExternalToolPluginsProvider`、`HatuSuiteBridgeToolPlugin`） |
| `lib/data/homework/` | 跨平台作业统一插件抽象、通用状态机、单信封保险库、封面抓取、隐藏条目偏好与待办聚合器（含 `plugins/` 子目录） | `homework_plugin.dart`（`HomeworkPlugin`、`HomeworkPlatformManifest` 等统一模型）、`homework_platform_runner.dart`（`HomeworkPlatformSession`、`GenericHomeworkPlatformRunner`）、`homework_registry.dart`（`homeworkPluginSessionsProvider`、`homeworkEnabledSessionsProvider`、`homeworkEnabledPluginIdsProvider`，重导出 `homeworkVaultStoreProvider`）、`homework_aggregator.dart`（`homeworkAggregatedTodosProvider`、`homeworkAnyDueSoonProvider`）、`homework_vault_store.dart`（`HomeworkVaultStore`）、`homework_transport.dart`、`homework_controller.dart`（`HomeworkController` 会话基类）、`homework_cover_fetcher.dart`（`HomeworkCoverFetcher` 与按目标尺寸解码）、`homework_time.dart`（`schoolWallTime`、`dueWithin48`）、`homework_visibility.dart`（`homeworkVisibilityProvider`、隐藏课程/任务偏好）、`homework_providers.dart`（`homeworkVaultStoreProvider`、内置控制器 Provider 与 `homeworkDueSoonProvider`）、`lib/data/homework/plugins/chaoxing_plugin.dart`、`lib/data/homework/plugins/ityxb_plugin.dart` |
| `lib/data/chaoxing/` | 超星学习通抓取、HTML 解析、封面内存 LRU 缓存与会话状态 | `chaoxing_controller.dart`、`chaoxing_repository.dart`、`chaoxing_parser.dart`、`chaoxing_web_session.dart` |
| `lib/data/ityxb/` | 传智播客平台抓取、Web 会话与账密自动重登 | `ityxb_controller.dart`、`ityxb_repository.dart`、`ityxb_web_session.dart` |
| `lib/data/plugins/` | 插件包（`.hatuplugin` / JSON）Schema v2 解析校验、持久化安装管理、仓库订阅、宿主安全执行器与运行时沙箱 | `plugin_package.dart`、`plugin_manager.dart`、`bundled_plugin_suites.dart`（首启播种 3 个随包官方套组）、`plugin_change_plan.dart`（安装/更新/卸载变更计划）、`plugin_repo_client.dart`（静态仓库索引、条目解析；仓库条目强制 SHA-256 比对，直接 URL 摘要可选）、`declarative_homework_plugin.dart`、`extension_executor.dart`（`PluginExtensionExecutor`）、`runtime/ai_schedule_extractor.dart`、`runtime/plugin_js_sandbox.dart`、`runtime/plugin_self_tester.dart`、`runtime/plugin_timetable_store.dart`、`specs/feature_node_spec.dart`、`specs/homework_spec.dart`、`specs/timetable_spec.dart` |
| `lib/data/grade/` | 成绩与学期绩点只读查询 | `grades_provider.dart`（`gradesControllerProvider`）、`grades_controller.dart`、`grades.dart` |
| `lib/data/execution/` | 培养方案 / 执行计划只读查询 | `execution_provider.dart`（`executionControllerProvider`）、`execution_controller.dart`、`execution_plan.dart` |
| `lib/data/notice/` | 校内站内通知查询与未读角标计数/本地已读记录 | `notice_provider.dart`（`noticeControllerProvider`、`noticeUnreadBadgeProvider`）、`notice_controller.dart`、`notices.dart` |
| `lib/data/classroom/` | 空闲教室条件查询与借用记录查询 | `classroom_provider.dart`（`classroomQueryControllerProvider`、`borrowRecordsControllerProvider`）、`classroom_query_controller.dart`、`borrow_records_controller.dart`、`classroom_repository.dart`、`classroom_parser.dart`、`classroom_models.dart`、`classroom_query.dart`、`classroom_messages.dart` |
| `lib/data/borrow/` | 教室借用提交协议、审批人校验与跨退幂等锁 | `borrow_provider.dart`（`borrowSubmissionProvider`）、`borrow_submission.dart`（`BorrowSubmission`）、`borrow_journal.dart`（`BorrowJournal`）、`borrow_protocol.dart`、`borrow_repository.dart`、`borrow_messages.dart` |
| `lib/data/library/` | 图书馆官网安全域策略、自动填表、会话清理、数据库目录、二维码导出与拉起微信 | `library_providers.dart`、`library_web_policy.dart`、`library_browser_store.dart`（`InAppWebViewLibraryBrowserCleaner`）、`library_autofill.dart`、`library_credentials_controller.dart`、`library_credential_store.dart`、`library_databases.dart`、`library_qr_export.dart`、`library_wechat_entry.dart`、`library_assets.dart` |
| `lib/data/dingtalk/` | 钉钉业务跳转（晚归打卡、学工主页）与防重入节流 | `dingtalk_provider.dart`（`dingTalkLauncherProvider`）、`dingtalk_launcher.dart`（`DingTalkService`、`DingTalkLauncher`） |
| `lib/data/login/` | 教务 Web 登录域守卫、JS 凭据嗅探脚本与 UA 偏好 | `web_login_controller.dart`、`school_origin.dart`、`web_login_scripts.dart`、`web_login_ua_store.dart`、`scanned_credentials.dart` |
| `lib/data/profile/` | 本地昵称与本地头像路径偏好（独立于教务账号） | `local_profile_store.dart`（`LocalProfile`、`LocalProfileStore`、`localProfileProvider`） |
| `lib/data/reminder/` | 课程提醒与日程提醒的纯 Dart 规划器、排程器、账本存储、聚焦信标及 Android 通道桥 | `reminder_providers.dart`（`reminderSettingsProvider`、`reminderDiagnosticsProvider`、`reminderPermissionGuideProvider`）、`reminder_controller.dart`、`course_reminder_planner.dart`、`course_reminder_scheduler.dart`、`schedule_reminder_planner.dart`、`schedule_reminder_scheduler.dart`、`reminder_store.dart`、`reminder_models.dart`、`reminder_identity.dart`、`reminder_ports.dart`（含 `ScheduleNoticePayload`）、`reminder_timetable_target.dart`、`schedule_focus_target.dart`（`ScheduleFocusTarget`、`ScheduleFocusTargetNotifier`、`scheduleFocusTargetProvider`）、`android_reminder_platform.dart` |

### 3.6 `lib/views/`（全量 9 组视图）

| 视图组 / 目录 | 文件列表 | 对应页面与功能 |
|---|---|---|
| 根个人视图 | `profile_view.dart`、`profile_detail_view.dart` | 「我的」主 Tab 页（本地头像/昵称、账号状态概览、安全状态与设置入口）与个人详情页（本地资料编辑、各作业平台账号与安全等级管理）。 |
| `lib/views/ai/` | `ai_assistant_overlay.dart`、`ai_minus_one_dashboard.dart`、`ai_chat_timeline.dart`、`ai_composer_bar.dart`、`ai_markdown_view.dart`、`ai_service_cards.dart`、`ai_persona_memory_sheet.dart`、`ai_sessions_sheet.dart`、`ai_backup_sheet.dart`、`ai_document_tile.dart`、`ai_harness_cards.dart`、`ai_harness_navigation.dart`、`ai_memory_management.dart`、`ai_mermaid_view.dart`、`ai_p0_cards.dart`、`ai_persona_avatar.dart` | 两段式 AI 超级助手浮层（半屏上下文快捷问答 ↔ 容器形变展开至全屏负一屏看板/流式对话）、Zero-Token 今日校园脉搏、P0 课表/作业/成绩卡与 Harness 审批卡跳转、SSE 流式 Markdown / Mermaid 与思考折叠时间线、图片和文档输入与三态按住说话输入栏、日程写操作确认与插件交互卡片、内置默认人设与自定义人设头像、长期记忆管理/备份/恢复/导入预览 Sheet、历史会话管理 Sheet。 |
| `lib/views/timetable/` | `timetable_view.dart`、`timetable_grid_view.dart`、`timetable_timeline_view.dart`、`timetable_animations.dart`、`timetable_modals.dart`、`timetable_format.dart` | 课表主 Tab：周网格 / 周时间线 / 日视图切换、切周/切日 14 种精细动效、课程详情弹窗（展示课程关联 `ScheduleTask` 列表并支持一键调起 `showScheduleQuickAddSheet` 录入待办）、今日定位、未安排课程折叠区与顶栏拓展插件按钮。 |
| `lib/views/schedule/` | `schedule_view.dart`、`schedule_calendar_view.dart`、`schedule_quadrant_view.dart`、`schedule_form_sheet.dart`、`schedule_ai_import_view.dart`、`schedule_task_tile.dart`、`schedule_quick_add_sheet.dart` | 日程主 Tab（今日核心轻量版演进）：支持月/周日历视图与四象限视图收拢切换、新建/编辑任务表单 Sheet、AI 文本智能解析导入页，以及 `schedule_quick_add_sheet.dart`（`showScheduleQuickAddSheet` 离线快录底栏，供日程页、课表课程详情与站内通知共用）。 |
| `lib/views/features/` | `features_view.dart`、`grades_view.dart`、`execution_plan_view.dart`、`notice_view.dart`、`classroom_query_view.dart`、`borrow_application_view.dart`、`borrow_records_view.dart`、`feature_common.dart` | 校园功能主 Tab（支持列表/卡片网格布局切换）：成绩与绩点、培养方案、站内通知（带未读红点同步，展开区支持零 AI Key 提取 `extractNoticeScheduleDraft` 并一键加入日程）、空闲教室查询、借用提交页、借用记录页、图书馆与钉钉入口。 |
| `lib/views/homework/` | `homework_view.dart`、`homework_cover.dart`、`homework_navigation.dart`、`homework_web_view.dart`、`homework_web_port.dart` | 作业主 Tab：全平台待办聚合列表 / 分平台课程视图、课程封面降采样缓存渲染、内置受控登录与详情 WebView（支持传智附件上传）及安全导航封装。 |
| `lib/views/library/` | `library_seat_view.dart`、`library_web_view.dart`、`library_databases_view.dart`、`database_web_view.dart`、`library_image_viewer.dart`、`library_about_view.dart` | 图书馆座位预约引导与公众号二维码保存/放大查看、个人图书馆受控 WebView（带密码保险库自动填表）、馆藏数据库列表与内置安全浏览、馆务简介页。 |
| `lib/views/login/` | `web_login_view.dart`、`ai_schedule_import_web_view.dart` | 教务 HTTPS 强制受控登录页：地址编辑、UA 预设切换（含钉钉 UA）、脚本自动识别登录态并二次确认导入；AI 课表导入受控网页：按套组域名策略打开登录/接口入口，抽取网页内容后交给零外联 JS 沙箱解析。 |
| `lib/views/settings/` | `settings_view.dart`、`settings_list.dart`、`account_view.dart`、`account_sync_rows.dart`、`appearance_view.dart`、`color_palette.dart`、`timetable_animation_preview.dart`、`ai_settings_view.dart`、`reminder_settings_view.dart`、`plugins_view.dart`、`plugin_permission_labels.dart`、`plugin_suite_sheets.dart`、`diagnostic_report_tile.dart`、`about_view.dart`、`about_update_tile.dart`、`about_sheets.dart`、`about_licenses_view.dart` | 设置中心及全部二级页：账号与各平台凭据管理、课表同步状态与周期设置、外观与自定义调色盘/字体/课表动画预览、AI 供应商与模型测速管理、课程/日程提醒及系统权限诊断、插件中心（套组导入/订阅/子能力开关/卸载、权限标签与详情/自测 Sheet）、脱敏诊断报告导出、关于页（应用内更新检查、贡献者与赞助名单、许可/第三方说明，含内部 `_aboutVersionProvider`）。 |

---

## 四、核心 Riverpod Provider 依赖拓扑图

```text
                        [基础原语与硬件接口]
  reminderPlatformProvider        libraryBrowserCleanerProvider     aiSecretStorageProvider
            │                                  │                            │
            ▼                                  │                            │
     appStoreProvider 打开 SchoolCacheDatabase，academicStoreProvider 绑定主教务套组
     appControllerProvider 经套组作用域装配控制器、凭据保险库与提醒控制器
            │
            ├──► appStoreProvider ──────────────────────┬──────────────┬────┴────────────────┐
            │       │                                   │              │                     │
            │       ▼                                   ▼              ▼                     ▼
            │  appearancePreferenceProvider   localProfileProvider   installedPluginsProvider  aiConfigStoreProvider
            │       │                                                  │ (select 签名切片)        │
            │       ▼                                                  ├──► importedHomeworkPluginsProvider
            │  [HatuApp / HomePage]                                    ├──► activeExtensionPluginsProvider
            │                                                          │      ├──► homeworkBarExtensionsProvider
            │                                                          │      ├──► timetableBarExtensionsProvider
            │                                                          │      ├──► scheduleBarExtensionsProvider
            │                                                          │      ├──► gradesBarExtensionsProvider
            │                                                          │      └──► floatingBallExtensionsProvider
            ├──► reminderControllerProvider ──► reminderSettingsProvider / reminderDiagnosticsProvider
            │
            └──► appControllerProvider ──► appStateProvider (StreamProvider<AppState>)
                    │                            │
                    │     [教务链路按主套组、账号与业务代际隔离]
                    │     ├─► watchFeatureReader(ref, app) ──► gradesControllerProvider (autoDispose)
                    │     │                                ──► executionControllerProvider (autoDispose)
                    │     │                                ──► noticeControllerProvider (autoDispose)
                    │     ├─► appStateProvider.select(authenticated, account) ──► noticeUnreadBadgeProvider
                    │     ├─► appStateProvider.select(account, gen, trans)  ──► classroomQueryControllerProvider / borrowRecordsControllerProvider
                    │     ├─► app.changes 监听绑定账号                      ──► borrowSubmissionProvider
                    │     ├─► activeTimetableSuiteProvider ──► 强智课表切片或插件快照与选中周 ──► timetableWeekProvider
                    │     └─► appStateProvider.select(account, gen, trans) + aiConfigStoreProvider ──► scheduleControllerProvider（按 ScheduleOwner 区分访客持久化与账号独立槽）
                    │
                    └─► scheduleFocusTargetProvider（NotifierProvider<ScheduleFocusTargetNotifier, ScheduleFocusTarget?>，承接点击日程通知传入的聚焦信标）

  ══════════════════════════════════════ 业务隔离边界（独立于教务账号生命周期）══════════════════════════════════════

  [作业聚合链路（独立 Keystore 单信封 HomeworkVaultStore + 平台 Cookie 会话）]
    chaoxingControllerProvider ──┐
    ityxbControllerProvider    ──┼──► homeworkPluginSessionsProvider ──► homeworkEnabledSessionsProvider
    importedHomeworkPluginsProvider ──┘          ▲                                    │
    homeworkExtraPluginsProvider ────────────────┘                                    ├──► homeworkAggregatedTodosProvider
    homeworkEnabledPluginIdsProvider ─────────────────────────────────────────────────┴──► homeworkAnyDueSoonProvider ──► homeworkDueSoonProvider

  [AI 超级助手链路（流式工具总线 + Zero-Token 脉搏聚合，不越权直写教务/借用）]
    appStoreProvider ──► aiAssistantStoreProvider ──┐
    aiConfigStoreProvider + aiClientProvider ───────┼──► aiAssistantControllerProvider (AsyncNotifier<AiAssistantState>)
    installedPluginsProvider + aiExternalToolPluginsProvider ──► AiToolRegistry (本地工具 + HatuSuiteBridgeToolPlugin)
    appStateProvider + homeworkAggregatedTodosProvider + scheduleControllerProvider + noticeUnreadBadgeProvider
                                                    └──► aiTodayPulseProvider (autoDispose .select 切片)
    aiOverlayControllerProvider (半屏/全屏负一屏状态)      aiClassroomPrefillProvider (空教室一次性预填)
```

**关键切片与隔离要点**：
1. **作用域**。`appControllerProvider` 先等已安装插件清单加载，再根据主教务套组 ID 和驱动装配控制器，避免先建立空套组控制器。教务缓存、借用日志、活跃教务账号、教务会话与密码按套组隔离。切换主教务或账号时取消旧业务请求。个人日程按访客或账号存储，作业平台会话独立管理。详见[架构手册](architecture-and-native.md)和[启动作用域测试](../../test/data/app/app_providers_startup_scope_test.dart)。
2. **`select` 防抖防重建**：
   - `timetableWeekProvider` 监听主课表套组，强智分支按当前周表切片，其他插件分支订阅插件快照和插件选中周。
   - `noticeUnreadBadgeProvider` 仅监听 `(authenticated, account)`，切号或登出时才取消旧请求并重置角标；
   - `importedHomeworkPluginsProvider` 通过 `_PackageListSlice` 对作业供应商配置生成 `signature` 做相等性判定，确保开关功能节点或拓展插件时，不触发 `homeworkPluginSessionsProvider` 重建而销毁进行中的作业会话。

---

## 五、文档、套组与维护脚本地图

### 5.1 `docs/` 与 `plugins/` 资源目录

| 路径 | 说明 |
|---|---|
| `docs/foundation/project-map.md` | 本文档：仓库拓扑、高频任务定位、`lib/` 全目录、Provider 依赖图与脚本地图。 |
| `docs/foundation/architecture-and-native.md` | 架构与原生手册：依赖规则、Riverpod 规范、三层存储、4 条原生通道契约、网络与安全边界、十大避坑清单。 |
| `docs/foundation/plugin-and-extension-rules.md` | 微内核空白容器与插件套组开发约束规范：分类及 Hook、导入确认、播种与仓库摘要要求。 |
| `docs/plugin_suite_complete_design.md` | 微内核空白容器与插件套组（Schema v2）完整设计方案：参考矩阵、架构图、三态状态机、5 套原生模板、双模引擎、UI 与诊断设计。 |
| `docs/plugin_package_spec.md` | 标准插件套组包规范（v2）：`schemaVersion: 2` 顶层字段、按分类约束的贡献字段与 Hook、`preferences`、`index.json` 索引与安全机制。 |
| `plugins/` | 官方与示范套组仓库：`index.json`、`湖应教务.hatuplugin.json`（教务、图书馆与钉钉校园入口）、`chaoxing_homework_suite.hatuplugin.json`、`ityxb_homework_suite.hatuplugin.json`、`homework_tools_suite.hatuplugin.json`、`aischedule_demo_suite.hatuplugin.json`、`hatu_export.hatuplugin.json`、`demo_export.hatuplugin.json`。 |
| `docs/examples/*.hatuplugin.json` | 单能力示例套组（v2）：`export_homework_txt.hatuplugin.json`、`quick_floating_ball.hatuplugin.json`。 |
| [UI/UX 开发规范](ui-ux-guidelines.md)、[图标动效](../ui-system/icon-motion.md) | prism_ui 组件约定与 Lucide Animated 动效参数。 |
| [后续计划](../后续计划.md)、[校园功能路线档案](../campus_feature_expansion_roadmap.md) | 首轮决策与待办。现行 AI 协议和工具见[架构手册](architecture-and-native.md)。 |
| [Mermaid 资源维护](../../assets/ai_mermaid/README.md)、[Lucide 来源清单](../../assets_source/icons/lucide/hatu-manifest.json) | 离线图示、许可证与图标生成溯源。 |

### 5.2 `test/` 测试全图

| 分类 | 路径与覆盖范围 |
|---|---|
| **静态架构与规范守卫** | `test/lint/import_rules_test.dart` 与 `test/lint/architecture_and_ui_rules_test.dart`（规则覆盖禁止 Material/Cupertino、`lib/data` 禁反向依赖 `lib/views`、禁 `ClipRRect`/`RoundedRectangleBorder`/`BoxDecoration(borderRadius:)`、全仓禁泄露宿主个人路径、插件边界禁虚构占位、L10n 基线只减不增、地基/单入口与 FlClash GPL-3.0 登记检查、禁硬编码 `fontSize`/`fontWeight`、图标唯一入口、WebView 必设 `floatingBar: false` 及禁 `initializeTimeZones`/`CookieManager.flush`/`print`、零旧版兼容与 v1 别名回潮守卫）。 |
| **Widget 与页面测试** | `test/` 根目录覆盖 App 启动、登录、提醒、课表、功能、作业与日程。AI 交互见 `test/ai_super_assistant_view_test.dart`，Hook 确认见 `test/plugin_center_hook_test.dart`。 |
| **数据层单测（`test/data/`）** | `ai/`、`app/`、`borrow/`、`chaoxing/`、`classroom/`、`core/`、`dingtalk/`、`homework/`、`ityxb/`、`library/`、`login/`、`plugins/`、`read_only/`、`reminder/`、`schedule/`（含 `schedule_homework_projection_test.dart`、`schedule_quick_parser_test.dart`、`schedule_store_test.dart` 等）、`security/`、`timetable/`。 |
| **图标与动效测试（`test/ui/icons/`）** | `glyph_catalog.dart`、`glyph_test.dart`、`motion_test.dart`、`preview_support.dart`。 |

启动、套组与播种的回归入口为 `test/data/app/app_providers_startup_scope_test.dart`、`test/data/plugins/plugin_suite_and_repo_test.dart`、`test/data/plugins/bundled_plugin_suites_test.dart`。

### 5.3 `tool/` 维护脚本

| 脚本 | 职责与执行方式 |
|---|---|
| `tool/lucide_to_glyph.py` | 将 `assets_source/icons/` 下经审核的 24-grid Lucide SVG 图标（基于 Lucide `0.468.0`）转换为 `prism_ui` 的 `Glyph` 常量代码，输出到 `lib/ui/icons/hatu_glyphs.dart`。 |
