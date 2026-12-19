# 湖应通（hatu-campus-hub）架构、存储、原生桥接、安全、性能与避坑总手册

> 本文档为工程地基与底层避坑总手册，所有类名、Provider、Channel、请求码与数值约束均核自 `worker/hatu-campus-hub/` 真实源码。

---

## 一、分层依赖规则与 Riverpod 3 规范

### 1.1 模块依赖方向与静态红线

```text
  views/  ──►  ui/  &  data/  &  app/
    ui/   ──►  third_party/prism_ui  &  极简壳层状态 (navigation_state / plugin_manager / appearance_preferences)
  data/   ──►  dart/flutter 基础库、SQLite/Keystore/网络库  （严禁反向 import views/！）
```

- **UI 组件禁区（强校验）**：整个 `lib/`、`test/`、`tool/`（除生成的 `lib/l10n/generated/` 外）**严禁 import** `package:flutter/material.dart`、`package:flutter/cupertino.dart`、`package:material_ui/`、`package:cupertino_icons/`。UI 只能引入 `package:flutter/widgets.dart`（含 `foundation`/`services`/`rendering` 等非 Material 包）与 `package:prism_ui/prism_ui.dart`。CI/提交前由 `test/lint/import_rules_test.dart` 自动拦截。
- **视觉原语规范**：圆角统一走 `AppCorner` / `AppRadius` / `AppShape`（superellipse）；字号统一走 `AppTextStyle.xxx.of(context)`；图标统一走 `GlyphIcon(AppGlyphs.xxx)`；容器层次依赖 `Card` / `SurfaceScope` 自动递增明度，不手写边框或硬编码 `SurfaceLevel`。
- **第三方与参考仓红线**：`third_party/prism_ui/` 禁止随意修改（确需补丁须在 `VENDORED.md` 记录并同步 `THIRD_PARTY_NOTICES.md`）；只读旧仓 `worker/湖应通/` 与上游参考仓 `flclash/` 禁止修改。

### 1.2 Riverpod 3 工程规范

1. **Legacy Provider 显式导入**：Riverpod 3 已将 `StateProvider` 与 `ChangeNotifierProvider` 移入 `package:flutter_riverpod/legacy.dart`。项目中 `homeworkSelectedSourceIdProvider`、`chaoxingControllerProvider`、`ityxbControllerProvider` 均通过 `import 'package:flutter_riverpod/legacy.dart';` 引入。新代码优先使用 `NotifierProvider` / `AsyncNotifierProvider`。
2. **大状态必须使用 `.select(...)` 精准切片**：
   - `HatuApp` 仅 `select` 影响主题、字体和缩放的 8 个标量字段；
   - `timetableWeekProvider` 先订阅主课表套组。强智分支只切当前周表，插件分支订阅快照和插件选中周。控制器先等待插件清单完成，再绑定主套组和驱动。
   - `AppLoginFlow` 仅 `select` `(s.value?.webLoginOpen, s.value?.saveCredentialPrompt)`；
   - `watchFeatureReader` 仅 `select` `(account, featureGeneration, accountTransitioning, restoring)`。
3. **异步写队列串行化 + `ref.mounted` 防释放后赋值**：
   - 所有跨异步边界写设备偏好/数据库的 `AsyncNotifier`（`AppearancePreference`、`InstalledPluginsNotifier`、`LocalProfileNotifier`、`TimetableViewPreference`）与 `NoticeUnreadBadgeNotifier` 均维护 `Future<void> _pendingWrite = Future.value();` 串行链。
   - 写链每步 `await` 之后必须检查 `if (!ref.mounted) return;`，且只把清理错误吞掉的尾部挂到 `_pendingWrite`（`write.then<void>((_) {}, onError: (Object _, StackTrace _) {})`），既不阻塞后续写，也不吞掉调用方返回的异常。
4. **内容签名切片防止长生命周期会话重建**：
   - `importedHomeworkPluginsProvider` 不直接 `ref.watch(installedPluginsProvider)`，而是通过私有值对象 `_PackageListSlice` 对已启用 `contributes.homeworkProviders`（含所属 `suite.id`）序列化后的 JSON 字符串做 `==` 比较。即使导入了教务/拓展插件、开关功能节点、或 `installedPluginsProvider` 刚完成异步加载但作业插件集合未变，都不会重建 `homeworkPluginSessionsProvider` 从而避免销毁用户正在使用的超星/传智会话。

---

## 二、三层本地与安全存储地基

### 2.1 第一层：SQLite `SchoolCacheDatabase`

- **位置与引擎**：位于 `<ApplicationSupportDirectory>/school-data/cache.sqlite`（由 `path_provider` 的 `getApplicationSupportDirectory()` 解析），使用 `drift` 的 `NativeDatabase.createInBackground` 在独立后台 isolate 执行 SQL，避免阻塞 UI 线程。
- **PRAGMA 与并发建库韧性**：
  - `PRAGMA busy_timeout = 5000`；
  - 首次切换 `PRAGMA journal_mode = WAL` 时若遇到并发 `SQLITE_BUSY`，最多退避重试 10 次（`10ms * (attempt + 1)`）；
  - `PRAGMA synchronous = NORMAL`、`PRAGMA temp_store = MEMORY`、`PRAGMA cache_size = -4000`。
- **单表多命名空间设计**：唯一数据表 `cache_entries(account TEXT, entry_key TEXT, revision INTEGER, body TEXT, PRIMARY KEY (account, entry_key))`：
  - **设备级全局命名空间**（`account = ''`）：
    - `'preference:<key>'`（如 `'preference:appearance'`、`'preference:local-profile'`、`'preference:hatu-installed-plugins'`、`'preference:ai-interface-settings'`、`'preference:ai-assistant-custom-personas'`、`'preference:ai-assistant-selected-persona'`、`'preference:ai-assistant-memories'`、`'preference:ai-assistant-session-index'`、`'preference:ai-assistant-current-session-id'`、`'preference:ai-assistant-session:<id>'`、`'preference:timetable-view'`、`'preference:timetable-sync-interval'`、`'preference:web-login-ua-preset'`、`'preference:homework-enabled-plugins'`、`'preference:notice-seen-<sha256>'` 等）
    - `'schedule:guest'` 与 `'schedule:guest:431'`（`GuestScheduleOwner`：未登录访客日程快照与闹钟修订号）
    - `'reminder:settings'`、`'reminder:course-owner'`、`'reminder:schedule-alarms'`
  - **主教务套组作用域**。`AcademicCacheEntries` 为教务条目加套组前缀，逻辑键 `'active-account'` 放在作用域的空账号条目。课表、查询、刷新进度和课程提醒使用套组内账号条目。切换时隔离同号账号和迟到响应，退出或换号按作用域清理教务缓存，卸载仅清理目标套组。
    - `'timetable'`（课表与个人信息快照，经 `TimetableCacheCodec` 编解码与事务内回读校验）
    - `'feature:<path><sortedJsonParams>'` 与 `'feature-epoch'`（只读业务缓存；`FeatureCache._containsSecret` 递归拦截任何包含 `authorization`、`cookie`、`set-cookie`、`token`、`password`、`pwd` 字段的响应体，拒绝落盘）
    - `'refresh-attempt'`、`'refresh-success'`
  - **跨退出保留的日程与业务记录**（`account = <学号>` 或独立哈希账号键，`AppStore.clearAccount` **不删除**）：
    - 个人日程与作业覆盖层：`account = <学号>`，`entry_key = 'schedule'` 与 `'schedule:431'`（`AccountScheduleOwner`，`schema: 2`）；退出登录或切换账号时保留用户个人日程，仅由 `ReminderController.clearAccount` → `ScheduleReminderScheduler.clearAccount` 撤销旧账号的系统闹钟与已投递通知。
    - 教室借用幂等锁（仍在所属套组作用域内）：`account = 'borrow:${base64Url(sha256(学号))}'`，`entry_key = 'borrow-pending'`。退出登录或切号后仍保留，防止未确认借用请求被二次提交，需人工二次解锁。
    - 提醒账本与最近成功课表快照：`account = reminderAccountKey(学号)`（64 位小写十六进制 SHA-256），键为 `'reminder:successful-timetable'`、`'reminder:course-ledger'`、`'reminder:guide'`、`'reminder:inactive'`。
- **乐观锁防覆盖**：`replaceEntry` 自动递增 `revision = cache_entries.revision + 1`。`AppStore.commitTimetable` 与 `recordSuccess` 在同一事务中比对 `expectedRevision` 与 `isCurrent()`，失配则抛出 `StaleTimetableWrite`，彻底杜绝切号/退登竞态把旧账号数据写进新账号。

### 2.2 第二层：Android Keystore `SecureSecretStore`

- **底层实现**：基于 `flutter_secure_storage ^10.0.0`（Android 默认采用 RSA OAEP + AES-GCM 密钥封装写入 `SharedPreferences`），由 `SecureSecretStore` 封装版本化信封 `{"version": 1, "purpose": "<namespace>", "account": "<account>", "value": "<secret>"}`。
- **全部 5 个 `SecretPurpose` 命名空间**（定义于 `lib/data/security/password_protection.dart`）：
  1. `schoolSession('hatu.school.session')` —— 教务令牌（`SessionVault`）
  2. `schoolPassword('hatu.school.password')` —— 教务密码（`CredentialVault`）
  3. `libraryPassword('hatu.library.password')` —— 个人图书馆密码（`CredentialVault`）
  4. `homeworkVault('hatu.homework.vault')` —— **多作业平台单信封**（`HomeworkVaultStore`）
  5. `aiProviderKeys('hatu.ai.provider_keys')` —— **AI 多供应商密钥单信封**（`AiConfigStore`）
- 教务令牌与密码使用 `FlutterSecretStorage.academicSuite` 的套组条目。作业与 AI 按各自单信封管理，个人日程使用设备库的访客或账号槽。
- **核心工程机制**：
  - **按 `purpose` 串行队列**：`SecureSecretStore._pending[purpose]` 保证同一命名空间的读/写/删严格串行。
  - **原生 `commit` 同步落盘**：`FlutterSecretStorage.write` 与 `delete` 在调用插件后，必须通过 `hatucampushub/secure_storage` 调用原生 `prefs.edit().commit()` 强制同步写盘并回读校验，防止系统强杀进程导致刚保存或刚删除的凭据失效/复活。
  - **空命名空间探测优化**：`read()` 先调用原生 `hasStoredNamespace` 检查磁盘 XML 是否存在，不存在直接返回 `null`，避免无意义触发 Keystore 读取。
  - **硬件安全级别守卫**：`CredentialVault` 与 `HomeworkVaultStore.writeCredentials` 在读写密码前通过 `AndroidKeySecurityLevelProbe`（查询 `${packageName}.FlutterSecureStoragePluginKeyOAEP.$namespace`）检查密钥等级：`KeySecurityLevel.canSavePassword` 仅放行 `strongBox`、`tee`、`legacyHardware`，以及调试模式（`kDebugMode`）下的 `debugSoftware`；若确认等级不足（`software` / Release 下 `unverified`），主动拒绝保存密码并清理无效密文；若仅是通道异常（`unavailable`），保留现有密文以免误删。
  - **单信封收敛设计**：`HomeworkVaultStore`（键 `'plugins'`）和 `AiConfigStore`（键 `'ai-provider-keys'`）将多作业平台的会话/凭据与 AI 多供应商密钥分别收敛进单个加密信封，避免每新增平台或供应商就多出一套 Keystore 非对称密钥对开销，不再保留按平台或旧功能拆分的兼容命名空间与迁移逻辑。

### 2.3 第三层：内存态与冷启动恢复完整时序

```text
1. [Android 进程创建] HatuApplication.onCreate()
   └─► 动态注册 ReminderRecoveryReceiver (ACTION_USER_UNLOCKED，API 33+ 使用 RECEIVER_NOT_EXPORTED)

2. [首次获取引擎] MainActivity.onCreate() / 后台 BroadcastReceiver -> HatuApplication.sharedEngine()
   ├─► 绑定 4 条 MethodChannel 到 cached engine ("hatu-process-engine")
   └─► executeDartEntrypoint() -> Dart main() -> startApp(ProviderContainer)

3. [Dart 引擎连接原生] AndroidReminderPlatform.connect()
   ├─► 注册通道处理器（showApp / openCourseReminder / onCourseAlarm / ... / reconcile）
   └─► invokeMethod('ready') ──► 原生 ReminderHost 将 ready=true，刷出等待中的后台事件；
       若此时 MainActivity 已附着（activity != null），原生下发 showApp()

4. [UI 挂载与闲时预热]
   ├─► Dart showApp() -> runApp(UncontrolledProviderScope(child: _ForegroundReminders -> HatuApp))
   └─► MainActivity.onCreate() -> requestHighRefreshRate() & 1200ms 后 IdleHandler 预热 WebView

5. [状态恢复与自动同步] _ForegroundReminders / HatuApp 触发 appControllerProvider
   ├─► AppController.initialize() -> _restore()
   │     ├─► 读 active-account；若非空，并行从 SessionVault 读 token、从 TimetableCache 读缓存课表与借用锁状态
   │     ├─► _emit(restoring: false, authenticated: token != null, requiresLogin: token == null)
   │     └─► reminders?.restoreAccount(account) 对账当天闹钟与未展示通知
   ├─► 若存在账号，自动执行 renewSession()（若已保存硬件级密码则静默登录续期）
   └─► refresh(force: renewed) -> 检查 AutomaticRefreshPolicy.isDue(now, lastAttempt, intervalMinutes)
         (默认 180 分钟；"每次打开"档位为 0 分钟并附带 30 秒节流 everyOpenThrottleMillis；"-1" 为仅手动)
```

---

## 三、Android 原生薄壳与 4 条 `MethodChannel` 全量契约

### 3.1 通用原生工程纪律

- **后台任务队列**：4 条通道全部使用 `messenger.makeBackgroundTaskQueue()` 注册 `MethodChannel`，防止原生反射/文件/Keystore 调用阻塞平台主线程。
- **I/O 与主线程严格分离**：文件拷贝、字体头解析、系统字体目录扫描等重操作放入 `Executors.newSingleThreadExecutor()`（如 `NativeBridgeHost.io`），涉及 `Activity`（弹系统选择器、权限弹窗、`startActivity`）与所有 `result.success` / `result.error` 回调均切回 `Handler(Looper.getMainLooper()).post`（`main.post`）。
- **引擎重启与 Activity 销毁清理**：
  - `FlutterEngine.EngineLifecycleListener.onPreEngineRestart()` 与 `onEngineWillDestroy()` 必须清理所有挂起的 `MethodChannel.Result`（如 `NativeBridgeHost.cancelPending()`）与暂存文件（`LibraryQrGalleryHost.cleanupAllPending()`），并将 `ReminderHost.ready` 复位为 `false`。
  - `detach(activity)` 时仅当 `!activity.isChangingConfigurations` 才取消正在等待的权限或选择器 `Result`，保证屏幕旋转/配置变更不中断用户操作。
- **备份隔离与混淆规则**：
  - `AndroidManifest.xml` 设置 `android:allowBackup="false"` 与 `android:dataExtractionRules="@xml/data_extraction_rules"`（排除 `file:school-data/` 与全部 `sharedpref`）。
  - Release 开启 `isMinifyEnabled = true` 与 `isShrinkResources = true`，`android/app/proguard-rules.pro` 保留了 `com.fireflyneko.hatucampushub.**`、`io.flutter.**`、`com.pichillilorenzo.flutter_inappwebview_android.**`、`@JavascriptInterface`、`com.it_nomads.fluttersecurestorage.**`、`com.google.crypto.tink.**`、`androidx.security.crypto.**`、`dev.fluttercommunity.plus.**`、`com.github.dart_lang.jni.**`、`eu.simonbinder.sqlite3_flutter_libs.**`。（注：`build.gradle.kts` 已支持通过未入库的 `android/key.properties` 与密钥库创建正式 `release` 签名；在干净源码 checkout 或 `key.properties` 缺失时，`release` 回退到 `debug` 签名；`key.properties` 存在但缺少必填字段或指向的密钥库不存在时，构建直接失败。）
- **核心工具链版本锁定（严禁降级）**：
  - AGP `9.3.1`、Kotlin `2.4.20`（`android/settings.gradle.kts`）、Gradle `9.5.0`（`gradle-wrapper.properties`）、`minSdk = 26`、`compileOptions / jvmTarget = 17`、`androidx.core:core:1.17.0`。
  - `flutter_inappwebview: 6.2.0-beta.3`（`6.1.x` 仍引用 AGP 9 已移除的 `proguard-android.txt`，禁止降级）。

### 3.2 四条 `MethodChannel` 全量契约

#### 1) `hatucampushub/native_bridge`（`NativeBridgeHost.kt` ↔ `lib/data/core/native_bridge.dart`）

| 方法名 | 方向 | 参数 | 返回值 / 错误码 | 请求码与安全限制 |
|---|---|---|---|---|
| `pickAvatarImage` | Dart → Android | 无 | `String?`（拷贝至 `filesDir/profile_avatars/avatar_<ts>.<ext>` 的绝对路径，取消返回 `null`）；错误：`file_too_large` / `copy_failed` | `REQUEST_AVATAR = 911`；上限 `MAX_AVATAR_BYTES = 16 MiB`；覆盖写入前清空旧头像文件 |
| `pickFontFile` | Dart → Android | 无 | `Map<String, String>?`（`{"family": displayFamily, "path": targetPath}`）；错误：`file_too_large` / `invalid_font` / `copy_failed` | `REQUEST_FONT = 912`；上限 `MAX_FONT_BYTES = 40 MiB`；**魔数校验**前 4 字节必须为 `00 01 00 00`（TTF）、`OTTO`（OTF CFF）、`true` 或 `ttcf`；只保留最新一份 |
| `listSystemFonts` | Dart → Android | 无 | `List<Map<String, String>>`（`[{"family": ..., "path": ...}]`） | 扫描 `/system/fonts`、`/product/fonts`、`/system_ext/fonts`、`/odm/fonts`、`/vendor/fonts`、`/data/system/theme/fonts`，解析 sfnt `name` 表（Name ID 1/16）并按国产品牌/CJK/Roboto 优先级排序 |
| `listSupportedAbis` | Dart → Android | 无 | `List<String>`（按 Android `Build.SUPPORTED_ABIS` 优先顺序返回设备支持 ABI） | 供应用内更新检查匹配 Release APK 资产；Dart 侧通道异常时安全回退为空列表 |
| `getDeviceDiagnostics` | Dart → Android | 无 | `Map`：`manufacturer`、`brand`、`model`、`release`、`sdkInt`、`supportedAbis` | 诊断专用白名单设备字段；原生实现明确禁止加入 `fingerprint`、`serial` 等可标识信息 |
| `pickPluginFile` | Dart → Android | 无 | `String?`（UTF-8 解码后的插件文本内容，取消返回 `null`）；错误：`file_too_large` / `read_failed` | `REQUEST_PLUGIN_FILE = 913`；上限 `MAX_PLUGIN_BYTES = 2 MiB` |
| `pickSoulFile` | Dart → Android | 无 | `String?`（SOUL Markdown 原文，取消返回 `null`）；错误：`not_markdown` / `file_too_large` / `invalid_encoding` / `read_failed` | `REQUEST_SOUL_FILE = 917`；仅 `.md` 和 `.markdown`，严格 UTF-8，读取上限 64 KiB |
| `pickMemoryBackupFile` | Dart → Android | 无 | `String?`（UTF-8 备份文本，取消返回 `null`）；错误：`not_backup` / `file_too_large` / `invalid_encoding` / `read_failed` | `REQUEST_MEMORY_BACKUP = 919`；仅 `.hatubackup`、`.hatubackup.txt`、`.json`，读取上限 `MAX_MEMORY_BACKUP_BYTES = 8 MiB` |
| `saveTextFile` | Dart → Android | `{"fileName": String, "content": String}` | `bool`（通过系统 SAF `ACTION_CREATE_DOCUMENT` 写出 UTF-8 文本是否成功） | `REQUEST_SAVE_FILE = 914` |
| `saveBackupFile` | Dart → Android | `{"fileName": String, "content": String}` | `bool`（通过系统 SAF `ACTION_CREATE_DOCUMENT` 以 `application/octet-stream` 写出 UTF-8 备份内容是否成功） | 与文本导出共享 `REQUEST_SAVE_FILE = 914`；供加密记忆备份导出使用 |
| `launchPackage` | Dart → Android | `String packageName` | `bool`（`PackageManager.getLaunchIntentForPackage` 加 `FLAG_ACTIVITY_NEW_TASK` 拉起外部应用） | — |
| `pickAiImage` | Dart → Android | 无 | `Map?`（`path` 拷贝至 `cacheDir/ai_attachments/ai_<ts>_<uuid8>.<ext>`、`mimeType`、`name`、`sizeBytes`；取消返回 `null`）；错误：`file_too_large` / `copy_failed` | `REQUEST_AI_IMAGE = 915`；上限 `MAX_AI_IMAGE_BYTES = 8 MiB`；写入前清理超过 `24 小时`（`MAX_AI_CACHE_AGE_MILLIS`）的过期缓存 |
| `pickAiFiles` | Dart → Android | 无 | 多选文件的 `path`、`name`、`sizeBytes` 列表，Dart 将取消归一为空列表。错误包括 `picker_failed`、`file_too_large`、`copy_failed` | 请求码 918，单文件 20 MiB 上限，暂存在 `cacheDir/ai_document_input` |
| `savePngFile` | Dart → Android | `fileName`、`bytes` | `bool`，空字节、取消或保存失败返回 `false` | 与文本导出共享 SAF 请求码 914，MIME 类型为 `image/png` |
| `pickAssistantAvatar` | Dart → Android | 无 | `String?`（缩小后的 JPEG data URL，取消返回 `null`）；错误：`invalid_avatar` | 与 `pickAiImage` 共用选择器，请求处理在内存中，最长边 192 px |
| `readClipboardAvatar` | Dart → Android | 无 | `String?`（系统剪贴板照片的 JPEG data URL，最长边 192 px；无图片、读取失败或不支持时返回 `null`） | 使用 `ClipboardManager` 读取 `image/*` URI，在内存中解码压缩，不写入持久化文件 |
| `requestMicrophonePermission` | Dart → Android | 无 | `bool`（申请 `RECORD_AUDIO`，并发请求入队统一结算） | `REQUEST_RECORD_AUDIO = 806`；非配置变更 `detach` 时结束挂起队列为 `false` |
| `startSpeechRecognition` | Dart → Android | `{"locale": String}`（默认 `'zh-CN'`） | `bool`；错误：`permission_denied` / `speech_unavailable` | `SpeechRecognizer` 优先（支持 `EXTRA_PARTIAL_RESULTS` 与 RMS 回调），不可用或启动异常时回退 `RecognizerIntent.ACTION_RECOGNIZE_SPEECH`（`REQUEST_SPEECH_INTENT = 916`） |
| `stopSpeechRecognition` | Dart → Android | 无 | `null`（触发 `speechRecognizer?.stopListening()` 结算终态结果） | — |
| `cancelSpeechRecognition` | Dart → Android | 无 | `null`（递增 `speechSessionToken` 并取消销毁 `SpeechRecognizer`） | — |
| `onSpeechEvent` | Android → Dart | `{"kind": "ready" \| "rms" \| "partial" \| "final" \| "error", "rms"?: double, "text"?: String, "errorCode"?: String}` | `null`（由 `NativeBridge.speechEvents` 广播流分发 `AiSpeechEvent`） | 受 `speechSessionToken` 代际与 `speechFinalSent` 幂等保护，避免旧会话迟到事件串流 |
| `shareReady` | Dart → Android | 无 | `null`；标记 Dart 分享事件处理器就绪，并立即冲刷 `waitingShares` 队列 | 引擎重启或销毁时复位为 `false`；`NativeBridge.markSystemShareReady()` 在订阅系统分享前调用 |
| `onSystemShare` | Android → Dart | `{"text": String, "files": [{"path", "mimeType", "name", "sizeBytes"}], "failedCount": int, "tooLargeCount": int, "excessCount": int}` | `null`（由 `NativeBridge.systemShareEvents` 广播 `SystemSharePayload`） | 系统分享文件复制到 `cacheDir/ai_shared_input`；最多 `MAX_SHARE_ITEMS = 5` 个，单文件上限 `MAX_SHARED_DOCUMENT_BYTES = 20 MiB`，并清理超过 24 小时的缓存 |

#### 2) `hatucampushub/reminders`（`ReminderHost.kt` ↔ `lib/data/reminder/android_reminder_platform.dart`）

| 方法名 | 方向 | 参数 / 语义 | 返回值 / 错误码 / 请求码 |
|---|---|---|---|
| `ready` | Dart → Android | 无；通知原生 Dart 端已注册好回调，刷新 `waiting` 队列并在有 Activity 时触发 `showApp` | `null` |
| `replaceCourseAlarm` | Dart → Android | `{"kind": int (421/422/423), "alarm": {"accountKey": String, "atMillis": int, "events"?: [...]} \| null}` | `null`；闹钟请求码：`421` 课程链（`setExactAndAllowWhileIdle`）、`422` 跨天对账、`423` 进度刷新（普通 `AlarmManager.RTC` 不占 `allow-while-idle` 配额） |
| `replaceScheduleAlarms` | Dart → Android | `{"accountKey": String?, "alarms": [{"taskId", "atMillis"}], "keepTaskIds": List<String>}` | `null`；统一使用请求码 `431` + 独立 URI `hatucampushub://schedule/reminder/<taskId>` 区分 `PendingIntent`，先持久化 `flutter_reminder_alarms` 再注册 |
| `postCourseNotice` | Dart → Android | 课程提醒载荷（含 `instanceKey`, `accountKey`, `openPayload`, `startMillis`, `alert`, `promote`, `hideLockScreenDetails`, `progress`, `courses`） | `bool`（通知权限及渠道允许时返回 `true`）；API 36.1+ 先反射探测 `canPostPromotedNotifications` 再启用 `ProgressStyle` 实况通知 |
| `cancelCourseNotice` / `cancelCourseNotices` | Dart → Android | `String instanceKey` / 无 | `null` |
| `postScheduleNotice` / `cancelScheduleNotice` / `cancelScheduleNotices` | Dart → Android | `{"accountKey", "taskId", "title", "subtitle", "date", "dueMillis", "hideLockScreenDetails"}` / `String taskId` / 无 | 成功返回 `null`；投递因权限或频道关闭而被拒绝时返回 `permission_denied`。使用独立渠道 `schedule_reminders`（`SCHEDULES`）、tag `schedule_reminder:<taskId>`；未来 `dueMillis` 启用倒计时，`hideLockScreenDetails == true` 启用锁屏 `VISIBILITY_PRIVATE` + 脱敏公共版本 |
| `protectScheduleNotices` | Dart → Android | 无；开启锁屏隐私后处理仍公开的已发日程通知 | `null`；原位更新通知的锁屏脱敏版本且不重复提醒，无法安全更新时撤回 |
| `diagnostics` | Dart → Android | 无 | `Map`：`notificationsAllowed`, `channelEnabled`, `scheduleChannelEnabled`, `exactAlarmsAllowed`, `promotionSupported`, `promotionAllowed`, `promotable`, `actuallyPromoted` |
| `requestNotificationPermission` | Dart → Android | 无（API 33+ 弹 `POST_NOTIFICATIONS`，低版本跳通知设置页） | `bool`；权限请求码 `NOTIFICATION_REQUEST = 804`，授权回调后自动向 Dart 派发 `reconcile` |
| `openPermissionSettings` | Dart → Android | `String permission`（`notifications` / `exactAlarms` / `promotion`，OEM 缺失页面时自动回退应用详情页） | `bool` |
| `showApp` / `openCourseReminder` / `openScheduleReminder` / `onCourseAlarm` / `onCourseDay` / `onCourseProgress` / `stopCourse` / `dismissCourse` / `onScheduleAlarm` / `reconcile` | Android → Dart | 由 `ReminderHost.deliver`（8 秒 `BROADCAST_TIMEOUT_MILLIS` 保护 `BroadcastReceiver.goAsync()`）或 `MainActivity.openReminder` 路由跳转派发 | 无返回值（失败或缺失均记录日志并结束 `PendingResult`） |

系统恢复广播派发 `reconcile` 时附带 `systemRecovery: true`，重新安排未来闹钟。通知权限回调使用普通对账，保留等待系统回调的有效到期闹钟。

#### 3) `hatucampushub/library_qr_gallery`（`LibraryQrGalleryHost.kt` ↔ `lib/data/library/library_qr_export.dart`）

| 方法名 | 方向 | 参数 | 返回值 / 错误码 / 机制 |
|---|---|---|---|
| `requestStoragePermission` | Dart → Android | 无 | `bool`；API 29+ 直接返回 `true`；API 26–28 动态申请 `WRITE_EXTERNAL_STORAGE`（请求码 `STORAGE_REQUEST = 805`） |
| `stageQr` | Dart → Android | `Uint8List`（PNG 字节） | `String token`；API 29+ 写入 `MediaStore` `Pictures/湖应通` 并设 `IS_PENDING = 1` 与 24 小时 `DATE_EXPIRES` 防进程被杀残留；API 26–28 写入 `.tmp` 暂存文件；错误：`empty_qr` / `permission_denied` / `stage_failed` |
| `publishQr` | Dart → Android | `String token` | `bool`；API 29+ 将 `IS_PENDING` 置 `0`；API 26–28 原子 `renameTo` 并调用 `MediaScannerConnection.scanFile`；错误：`missing_token` / `unknown_token` / `publish_failed` |
| `removeQr` | Dart → Android | `String token` | `true`（失败回滚删除暂存条目） |

#### 4) `hatucampushub/secure_storage`（`MainActivity.kt` 顶层函数 `registerSecureStorageChannel` ↔ `lib/data/security/secure_secret_store.dart` & `android_key_security_level_probe.dart`）

| 方法名 | 方向 | 参数 | 返回值 / 错误码 |
|---|---|---|---|
| `hasStoredNamespace` | Dart → Android | `String namespace` | `bool`（检查 `context.dataDir/shared_prefs/$namespace.xml` 是否存在） |
| `keySecurityLevel` | Dart → Android | `String namespace` | `String`：查询 `AndroidKeyStore` 别名 `${packageName}.FlutterSecureStoragePluginKeyOAEP.$namespace`，返回 `'strongBox'` / `'tee'` / `'legacyHardware'` / `'software'` / `'unknownSecure'` / `'unknown'` / `'missing'` |
| `commit` | Dart → Android | `String namespace` | `bool`（同步执行 `getSharedPreferences(namespace, MODE_PRIVATE).edit().commit()`） |

---

## 四、网络、WebView、安全与第三方服务边界

### 4.1 强智教务网络协议与幂等约束（`SchoolApi`）

- **端点与 UA**：Web 登录基址 `https://mjwxt.hatu.edu.cn/sjd/`，接口基址 `https://mjwxt.hatu.edu.cn/bzb_njwhd`，统一模拟钉钉客户端 UA（`DingTalk/7.6.0`），只读端点与路径白名单由 `SchoolEndpoints.checkFeature` 严格校验（`getzzdzdb` 仅允许 `table=zzdjslx`）。
- **超时与连接池分离**：
  - `connectTimeout: 3s`、`receiveTimeout: 4s`，每个请求外部加总截止定时器 `deadline = 5s`（超时即 `cancel` + 强关流）。
  - `followRedirects: false`，遇到 302 指向 `/login` 或 401/403 直接映射为 `SchoolAuthenticationException`；遇到 429/503 按 `Retry-After` 映射 `SchoolRateLimitException`。
  - 只读非登录请求复用全局 `_sharedReadDio`（`persistentConnection: true`、`idleTimeout: 15s`、`maxConnectionsPerHost: 6`）；`/login` 与 `/teacher/saveborrowingClassrooms`（借教室提交）使用 `_createIsolatedDio()`（`persistentConnection: false`，用毕 `close(force: true)`），杜绝复用旧认证连接。
- **后台 Isolate 解析与内存清零**：响应流分块收集并立即将原 chunk 置零；字节数 `< 16 KB`（`_backgroundParseThreshold`）主线程解码，`**>= 16 KB**` 通过 `TransferableTypedData` 零拷贝移交 `Isolate.run(...)` 解码并随后清零缓冲区。
- **登录密码编码（`encodeSchoolPassword`）**：对齐旧版 Android `JSONObject.quote()` 语义（双引号、反斜杠、**正斜杠 `/` 均转义**，未配对 UTF-16 代理项替换为 `?`），UTF-8 编码后使用固定密钥 `'qzkj1kjghd=876&*'` 做 `AES/ECB/PKCS7` 加密，再经**两次 Base64 编码**（先 Base64 得 ASCII 字节，再 Base64）；`finally` 块清零明文、密钥与中间字节数组。
- **借教室单次提交与幂等锁（`BorrowSubmission` + `BorrowJournal`）**：
  - 提交前复核可用教室与审批人列表，先写入持久化锁 `borrow:<base64url(sha256)>` 再发 **单次** HTTP 请求，**绝不自动重试**。
  - 仅服务端返回 `code == '1'` 为 `accepted`（清锁并使借用记录缓存失效）；`code == '0'` 为 `rejected`（清锁，若文案指向认证失效则同时触发 `noteBorrowAuthenticationFailure` 丢弃教务会话）；任何超时、断网、HTTP 异常或非 `0/1` 均视为 `unconfirmed`，**保持磁盘锁**。
  - 解锁仅支持人工两步确认：`armUnlock()`（内存置位，进程重启即重置）→ `confirmUnlock()`（校验磁盘 `revision` 后清锁）。

### 4.2 `network_security_config.xml` 明文白名单与 Dart 同步要求

- `android/app/src/main/res/xml/network_security_config.xml` 全局默认 `cleartextTrafficPermitted="false"`，**仅对以下 4 个顶级域名（含子域）放行明文 HTTP**，用于承接超星学习通与传智 SSO 跳转链路中的历史 HTTP 节点：
  - `chaoxing.com`、`xuexi365.com`、`chaoxing.net`、`ityxb.com`
- Dart 侧在 `lib/views/homework/homework_web_view.dart` 中定义了网页跳转白名单：
  - `chaoxingTrustedHttpHostSuffixes`：`chaoxing.com`、`xuexi365.com`、`chaoxing.net`、`superlib.net`、`chaoxing.edu.cn`
  - `ityxbTrustedHttpHostSuffixes`：`ityxb.com`、`boxuegu.com`、`itcast.cn`
  - 用户导入的声明式作业插件通过 `HomeworkProviderPluginSpec.trustedHttpHosts` 声明额外可信 HTTP 域名。
- **同步约束**：Android 原生系统网络栈受 `network_security_config.xml` 约束，若在 Dart 侧新增需走明文 HTTP 的核心跳转域（例如把某跳转域从纯 HTTPS 降级为必须经过 HTTP），必须同步更新 `network_security_config.xml`，否则 Android 9+ 会直接拦截底层 HTTP 请求；反之，不要随意扩大 XML 明文白名单。

### 4.3 WebView 预热、域名隔离与 Cookie 清理

- **闲时预热与延迟挂载**：
  1. `MainActivity.onCreate` 在首帧稳定 **1200ms** 后，通过 `Looper.myQueue().addIdleHandler` 在主线程空闲期预热 `WebSettings.getDefaultUserAgent` 与 `CookieManager.getInstance()`。
  2. 页面在合适的生命周期调用 `prepareWebView(context)`，等待 `whenRouteSettled` 和 `endOfFrame`。关闭 Web 内容调试按当前平台实例设置，见 [WebView 启动辅助](../../lib/ui/page/web_view_bootstrap.dart)。
- **安全沙盒与域名/子框架隔离**：
  - 全站 WebView 统一禁用 `javaScriptBridgeEnabled`、`allowFileAccessFromFileURLs`、`allowUniversalAccessFromFileURLs`，默认 `MIXED_CONTENT_NEVER_ALLOW`（仅开启 `allowedHttpHostSuffixes` 的作业登录页按需设为 `MIXED_CONTENT_COMPATIBILITY_MODE`）。
  - **教务登录页（`WebLoginView`）**：`shouldOverrideUrlLoading` 仅允许 `https://`；`regexToCancelSubFramesLoading: r'(?i)^(http|file|content):'`；`WebLoginController` 仅对主框架（`isMainFrame == true`）且域名满足 `hatu.edu.cn` 或 `*.hatu.edu.cn`（`isSchoolUrl`）的已加载文档执行凭据/会话脚本扫描，且提交前后二次校验实时 URL 与代际 `_generation`。
  - **作业与功能网页**。作业登录使用平台域名策略，受信任 HTTP 同时受 Dart 与 Android 配置限制。功能网页按节点域名白名单及模板策略执行，见 [作业 WebView](../../lib/views/homework/homework_web_view.dart) 和[插件模板](../../lib/views/features/templates/plugin_feature_templates.dart)。
  - **课表导入与离线图示**。AISchedule 在[受控登录页](../../lib/views/login/ai_schedule_import_web_view.dart)中抽取，再交无联网沙箱解析。 [AI Mermaid](../../lib/views/ai/ai_mermaid_view.dart) 仅加载本机资源，禁止网络加载与跨文件访问。
  - **个人图书馆页（`LibraryWebView`）**：`trustedLibraryPage` 严格锁定 `https://mfindhatu.libsp.cn(:443)`；`librarySubFrameCancelPattern`（`^(?!https://mfindhatu\.libsp\.cn(?::443)?(?:[/?#]|$)).*$`）拦截所有非本馆源子框架；非本馆 HTTPS 主框架交由系统外部浏览器打开，其余拦截；仅在 `canFillLibraryPage`（主框架 + 加载完成 + 精确匹配 `/#/login`）时才允许自动填表；切换账号时立即停载、加载 `about:blank`、清历史并弹回栈根。
- **Cookie 按源清理与 `__Host-` 规则（`InAppWebViewLibraryBrowserCleaner`）**：
  - 仅在标记使用过（`markUsed()`）时，于页面 `dispose()` 或教务登出（`onClearAccount`）触发按源清理（退出清理上限 `libraryBrowserClearTimeout = 5s`），内置 `_generation` 防止旧清理任务误删刚打开的新会话 Cookie。
  - 先调用 `WebStorageManager.deleteOrigin('https://mfindhatu.libsp.cn')`，再读取 `CookieManager.getCookies`，用 `setCookie(..., maxAge: 0, isSecure: true)` 逐条写过期。
  - **关键规范**：对于 `__Host-` 前缀 Cookie，必须**不传 `domain` 且 `path` 强制为 `'/'`**，否则浏览器内核拒绝覆盖该 Cookie 导致无法清除。

### 4.4 AI 双协议流式智能体总线、钉钉拉起与微信可见性

- **AI 双协议 SSE 客户端（`AiClient`）**：
  - 强制校验基础地址与自定义端点必须为合法 `https://`（不含 userInfo/query/fragment），`followRedirects: false`，`connectTimeout: 20s`、`receiveTimeout: 90s`。
  - 同一客户端按 `AiProtocol` 自动路由：`/models`（拉取与能力推断）、`/chat/completions`（支持 `reasoning_effort`）、`/responses`（使用 `instructions`、`input`、`max_output_tokens`、`reasoning: {'effort': ...}`，响应同时兼容 `output_text`、`output` 数组及部分服务商回落的 `choices` 结构）。
  - `streamConversation` 基于 `ResponseType.stream` 与可取消字节封装（`_cancellableBytes`）同时支持双协议 SSE 流式输出与多模态识图（`AiImageAttachment`），向上发射 `AiTextDeltaEvent`、`AiReasoningDeltaEvent`、`AiToolCallsEvent`、`AiTurnCompleteEvent`，并在服务商未返回 `text/event-stream` 时兼容纯 JSON 响应兜底解析。
- **AI 超级助手多轮工具循环与持久化（`AiAssistantController` / `AiAssistantStore`）**：
  - `_runGenerationLoop` 截取最近 `_maxHistoryMessages = 24` 条历史消息，执行最多 `_maxToolRounds = 6` 轮工具调用循环；生成代际 `_generationId` 与 `CancelToken` 双重防护，支持随时中断（`stopGenerating`）并串行落盘（`AiAssistantStore` 每人格最多保留 `maxSessions = 30` 条会话）。
  - Zero-Token 今日校园脉搏（`aiTodayPulseProvider`）通过 `.select(...)` 精细切片本地课表（自动适配强智与插件课表）、48h 紧急作业、待办/逾期日程与未读通知，零网络、零 Token 实时聚合。
- **Schema v2 插件套组智能体总线（`AiToolRegistry` / `AiToolPlugin` / `HatuSuiteBridgeToolPlugin`）**：
  - `AiToolRegistry` 汇总当前内置校园、应用与会话工具、`HatuSuiteBridgeToolPlugin`（`hatu.builtin.suite_bridge`）与外部扩展入口 `aiExternalToolPluginsProvider`（统一实现 `AiToolPlugin` 接口）。
  - `HatuSuiteBridgeToolPlugin` 严格受 `HatuPluginSuite.enabled` 与 `SuiteToggleConfig` 细粒度开关门控：绝不暴露未安装/已停用能力、脚本源码或含 `password`/`token`/`cookie`/`secret`/`key` 的敏感偏好；`query_plugin_capabilities` 支持在传入 `node_id` 或关键词搜索 `features` 时自动提取 `guidePage`（最多 `_maxGuideBlocks = 20` 块）与 `queryList`/`filterAction`（最多 `_maxListItems = 25` 条）静态知识；`invoke_plugin_capability` 生成 `AiPluginActionCard` 引导用户打开已启用功能节点、执行已启用扩展动作或前往插件中心。
- **会话、附件与工具入口**。Chat Completions 通过 `messages`、`tool_calls` 与 tool message 往返，Responses 通过 `input`、`function_call` 与 `function_call_output` 往返。两路统一为流式事件供上层消费。模型能力决定图片和思考参数是否发送。入口见 [AI 请求适配](../../lib/data/ai/ai_client.dart)、[工具注册表](../../lib/data/ai/ai_tool_registry.dart)、[文档输入](../../lib/data/ai/ai_document_text.dart)与[会话备份](../../lib/data/ai/ai_assistant_backup.dart)。
- **模型请求与本地卡片**。助手使用用户配置的服务商和该服务商 API Key。默认只把可共享的工具结果交给模型，敏感数据与本地卡片可见内容由工具层按场景分隔。成绩等明细的分析共享由显式分析请求和作用域判定控制。教务密码、会话和各作业平台凭据继续按原有本地边界保护。
- **隐私脱敏与日程写操作确认**：
  - 系统提示词（`buildSystemPrompt`）与本地工具执行层双重禁止索要、猜测或输出密码、Cookie、Session Token 或学号等敏感凭据。
  - 日程创建、完成、改期、删除和应用设置变更由助手权限控制。请求批准模式逐项等待用户确认。YOLO 模式自动审查，删除日程、修改课程提醒等高风险操作仍由用户确认，审查无法判断时也等待用户确认。完全权限模式直接执行受控操作。日程写入前还需复核账号与目标任务。空闲教室支持只读查询及预填跳转。
- **钉钉拉起（`DingTalkLauncher`）**：
  - `DingTalkService` 定义 `nightCheckIn`（晚归打卡）与 `studentAffairs`（学工主页），通过 `AndroidIntent.parseAndLaunch` 发射 `intent://dingtalkclient/page/link?url=<encoded>#Intent;scheme=dingtalk;package=com.alibaba.android.rimet;end`（绕开 `android_intent_plus` 在直接传 `dingtalk://` 时解析失败或清空包名的问题）。
  - 内置 **800ms 防重入节流**（`_clock`），并在宿主页面 `onResume` 时重置防重入计时与代际。
- **微信拉起与 `<queries>`**：
  - `AndroidManifest.xml` `<queries>` 声明 `<package android:name="com.tencent.mm" />` 与 `weixin` scheme。
  - `requestWeChat` 优先调用 `NativeBridge.launchAndroidPackage('com.tencent.mm')` 拉起微信主入口，失败后回退 `AndroidIntent(action: 'action_view', data: 'weixin://')`。

### 4.5 应用内更新检查、GitHub 关于页数据与脱敏诊断导出

- **应用内更新检查（非自动安装）**：`lib/data/about/app_update.dart` 的 `checkAppUpdate` 先经 `NativeBridge.listSupportedAbis()` 读取设备 ABI 优先顺序，再通过 `github_api.dart` 请求 `/repos/fireflymeow/hatu-campus-hub-Flutter/releases?per_page=10`；解析语义化版本号、跳过草稿并选择最高版本后，按设备 ABI 顺序寻找文件名包含对应 ABI 且以 `.apk` 结尾的资产，找不到资产时回退到可信 Release 页面。
- **Release URL 可信校验**：`isTrustedRepoReleaseUrl` 只接受 `https://github.com/fireflymeow/hatu-campus-hub-Flutter/releases/tag/<tag>` 或 `.../releases/download/<tag>/<file>` 形态，拒绝非 HTTPS、非 `github.com`、带 userInfo、路径段越界或与 Release tag 不一致的链接；`appUpdateAcceleratedUrlsFor` 仅在校验通过后为官方直链生成 `https://ghfast.top/` 与 `https://gh-proxy.com/` 前缀镜像。`AboutUpdateTile` 让用户选择镜像或官方链接，并统一交给系统外部浏览器打开，应用本身不下载或安装 APK。
- **GitHub 数据多端点竞速**：`github_api.dart` 对 `api.github.com` 与若干公共反代、CDN 入口做并发竞速，校验 HTTP 200、非 HTML、合法 JSON 与 API 限流响应，并在内存中记住优选端点；`github_contributors.dart` 拉取公开贡献者并过滤非 User 与非 HTTPS 资料链接，`github_sponsors.dart` 优先读取仓库 `main` 分支 `docs/meta/sponsors.json`，失败时回退到随包 `assets/about/sponsors.json`。
- **脱敏诊断报告**：`lib/data/diagnostics/diagnostic_report_builder.dart` 生成 `schemaVersion: 1`、`kind: hatu_diagnostic_report` 的 JSON，字段限于应用版本/构建号/包名、设备白名单信息（`operatingSystem`、`manufacturer`、`brand`、`model`、`release`、`sdkInt`、`supportedAbis`）、插件 ID/版本/启停状态、账号与 AI/提醒的布尔或计数状态，以及 `DiagnosticEventLog` 最近 50 条预脱敏结构化事件；不导出账号名、凭据、会话、AI Key 或提醒正文。
- **fail-closed 脱敏边界**：`diagnostic_redactor.dart` 对 Authorization/Cookie/敏感键值、常见 API Token、JWT、邮箱、手机号、身份证号、学号样式数字与 Windows/Unix/Android 用户路径做不可逆替换；`assertNoSensitivePayload` 在出口递归校验 JSON，命中敏感键、敏感文本、8–14 位整数或非 JSON 对象时直接抛出不含命中内容的 `DiagnosticRedactionException`，宁可拒绝导出也不带出疑似隐私。设置页 `DiagnosticReportTile` 先弹确认，再把内存字节作为 `hatu-diagnostic-report.json` 交给系统分享面板。

---

## 五、十大历史真实避坑清单

### ① `shanghaiWallTime` 与手工固定东八区（禁止主线程解压全量 IANA）
- **现象**：若在应用启动或课表/日程首帧计算时调用 `timezone` 库的 `initializeTimeZones()` + `getLocation('Asia/Shanghai')`，会在 UI 主线程同步解压并反序列化全量 IANA 时区数据库，造成首帧明显卡顿/掉帧。
- **原因**：`Asia/Shanghai` 自 1992 年起无夏令时，固定为 UTC+8（`CST`），校园业务并不需要历史百年的全球夏令时跳变表。
- **正确做法**：`lib/data/core/school_clock.dart` 直接构造静态单段 `tz.Location('Asia/Shanghai', const [tz.minTime], const [0], const [tz.TimeZone(Duration(hours: 8), isDst: false, abbreviation: 'CST')])`，全工程统一调用 `shanghaiTime(...)` / `shanghaiWallTime(...)`（以及由 `homework_time.dart` / `schedule_models.dart` 复用），绝不在主线程初始化全量 tzdata。

### ② Android 严禁独立调用 `CookieManager.flush()`
- **现象**：在注销或清理超星/传智/图书馆 Cookie 时，若显式调用 `CookieManager.instance().flush()`，Dart 侧 `await` 会永久挂起（或阻塞登出流程直到超时）。
- **原因**：`flutter_inappwebview 6.2.0-beta.3`（底层 android 端源自 `1.2.0-beta.3` 实现）在 Android 平台调用原生 `flush()` 后未正确回调 `result.success`，而其 `setCookie` / `deleteCookies` 内部已经自动执行了同步 flush。
- **正确做法**：`InAppWebViewLibraryBrowserCleaner`（`library_browser_store.dart`）与 `InAppHomeworkWebPort.expire`（`homework_web_port.dart`）只调用 `setCookie(..., maxAge: 0)` 与 `deleteCookies(...)`，**严禁单独调用 `CookieManager.instance().flush()`**。

### ③ `SecureSecretStore` 必走原生 `commit()` 同步落盘
- **现象**：用户刚保存或刚清除教务/图书馆/作业密码，随后立即退后台或被系统杀进程，重启后发现新密码丢失，甚至已删除的旧密码“复活”。
- **原因**：`flutter_secure_storage` Android 端底层对 `SharedPreferences` 使用异步的 `apply()`，该方法仅先改内存副本并排队异步刷盘；若进程在落盘前终止，磁盘上的 XML 仍是旧状态。
- **正确做法**：`FlutterSecretStorage.write` 与 `delete` 在插件调用之后，立即通过 `hatucampushub/secure_storage` 触发原生 `prefs.edit().commit()` 强制同步落盘，并再次回读/检查 `containsKey` 确认结果，未确认则抛出 `StateError`。

### ④ `importedHomeworkPluginsProvider` 必须用内容签名切片
- **现象**：App 初始化刚完成读取插件列表，或者用户在插件中心安装/启停了教务或功能拓展插件，正在刷新的超星/传智作业页面与登录态会突然被重置或销毁。
- **原因**：`homeworkPluginSessionsProvider` `watch` 了 `importedHomeworkPluginsProvider`。若后者直接依赖整个 `installedPluginsProvider`，任意插件列表状态变更或异步从 `loading` 变为 `data([])` 都会触发上游重建，进而级联重建并 `dispose` 所有 `HomeworkPlatformSession`。
- **正确做法**：`plugin_manager.dart` 中使用 `_PackageListSlice` 仅在已启用的 `contributes.homeworkProviders` 序列化签名真正发生变化时才重建 `importedHomeworkPluginsProvider`。

### ⑤ 封面图片降采样与 `ui.Image.clone()` / `dispose()` 防 OOM
- **现象**：作业课程列表反复滚动、切页或切换封面后内存持续攀升甚至 OOM 崩溃，或出现已释放图像句柄被二次绘制报错。
- **原因**：直接解码原图（可能达数千像素）会占用巨额纹理内存；同时 Dart 的 `ui.Image` 持有原生 Skia/Impeller 纹理句柄，若多处共享同一实例且某一方 `dispose()`，其余引用方即失效；若缓存不回收又会泄漏。
- **正确做法**：
  1. `HomeworkCover` 按 `AppCorner.xl * 2 * devicePixelRatio` 计算 `targetWidth`，传给 `ui.instantiateImageCodec(raw, targetWidth: targetWidth)` 原生降采样；
  2. `ChaoxingRepository` 维护上限 **48 张** 的 LRU `_covers` 缓存，淘汰时主动 `dispose()` 原缓存句柄，每次向外返回时调用 `cached.clone()`（新句柄由调用方 `HomeworkCoverState._release()` 负责 `dispose()`）；
  3. 下载期间若请求已被取消或 Widget 已卸载，立即 `image?.dispose()`，且编解码结束必 `codec.dispose()`。

### ⑥ WebView 页面必须设 `PageScaffold(floatingBar: false)`
- **现象**：WebView 页面滚动、键盘弹起或顶栏加载指示器动画期间出现严重掉帧、闪烁甚至合成卡顿。
- **原因**：`PageScaffold` 默认 `floatingBar = true` 会启用跨过内容区上方的浮动模糊顶栏（含 `BackdropFilter` 与 `overhang`）；在 Android 上将 `BackdropFilter` 实时采样叠在 `PlatformView`（Chromium Surface/Texture）之上会导致每帧高昂的 GPU 离屏合成与读回开销。
- **正确做法**：本项目已在 `third_party/prism_ui/lib/scaffold.dart` 为 `ScaffoldBar` 新增 `floating` 开关，并在 `WebLoginView`、`LibraryWebView`、`DatabaseWebView`、`HomeworkWebView` 全部显式传入 `PageScaffold(floatingBar: false, ...)`（同时配合 `prepareWebView` 等入场动画完再挂载浏览器）。

### ⑦ 离屏常驻页通过 `TickerMode` 冻结定时器与动画
- **现象**：用户切到「作业」或「我的」Tab 后，离屏的课表页与日程页仍在后台每分钟触发 `setState` 或推进隐式动画，白白消耗 CPU/电量。
- **原因**：`HomePage` 的 `PageView` 配合 `KeepScope` 让 5 个主页面常驻内存以保持滚动位置与状态；若不加节流，离屏页的 `Ticker` 与分钟级 `Timer` 会持续运行。
- **正确做法**：`HomePage` 的 `_DestinationPage` 外层包裹 `TickerMode(enabled: isActive, ...)`。`TimetablePage`（`_clockTimer`）与 `ScheduleView`（`_dayTimer`）在 `didChangeDependencies`（及定时器回调内部）检查 `TickerMode.valuesOf(context).enabled`：离屏时立即 `cancel()` 定时器并置空；切回前台时立即同步当前上海时间/日期并重启定时器。

### ⑧ `CollapsingBarController` 在 `SchedulerPhase.persistentCallbacks` 内延迟更新
- **现象**：在页面布局/绘制过程中（如 `ScrollMetricsNotification` 于首帧或视图切换布局期同步触发）直接修改 `ValueNotifier<double>.value`，会触发 Flutter 框架断言异常：`setState() or markNeedsBuild() called during build/layout`。
- **原因**：`ScrollMetricsNotification` 可能在 `SchedulerPhase.persistentCallbacks`（build/layout/paint 管线执行期间）派发，此时同步 `notifyListeners()` 会波及正在监听的 `AnimatedBuilder` / `CustomSingleChildLayout`。
- **正确做法**：`CollapsingBarController._setProgress` 显式检测 `SchedulerBinding.instance.schedulerPhase == SchedulerPhase.persistentCallbacks`：若处于回调期，则暂存 `_deferredProgress` 并通过 `addPostFrameCallback` 合并延迟到帧末写入；同时 `CollapsingBarOverlay` 外层保持稳定的 `Stack` 结构，防止切换器显隐重建子树丢失滚动位置。

### ⑨ `NativeBridgeHost` `onPreEngineRestart` 块体返回 `Unit` 与挂起 `Result` 清理
- **现象**：Hot Restart 或引擎销毁/重连时，若 Kotlin 监听器写为单表达式 `override fun onPreEngineRestart() = main.post { cancelPending() }` 会直接编译报错；若重启时不清理 pending `MethodChannel.Result`，旧 Dart isolate 挂起的 Future 虽已失效但新老状态或内存引用会残留，且旧 `MethodChannel.Result` 二次回调会崩。
- **原因**：`Handler.post(...)` 返回 `Boolean` 而非 `Unit`，Kotlin 表达式体 `=` 会推导返回 `Boolean` 导致与 `EngineLifecycleListener.onPreEngineRestart(): Unit` 签名冲突；同时系统文件选择器与权限请求是跨 `Activity` 异步回调的。
- **正确做法**：
  1. `NativeBridgeHost.kt` 使用块体 `override fun onPreEngineRestart() { main.post { cancelPending() } }`（明确返回 `Unit`）；
  2. 在 `onPreEngineRestart`、`onEngineWillDestroy` 与非配置变更的 `detach` 中统一调用 `cancelPending()` / `finishPermissionRequests(false)` / `cleanupAllPending()`，先把成员置空再答复 `Result`，杜绝竞态抢答（如 `LibraryQrGalleryHost.requestStoragePermission` 捕获异常后立即 `finishPermissionRequests(false)` 防止与 `onPermissionResult` 抢答同一 `Result`）。

### ⑩ `flutter_inappwebview` 版本锁定与跨设备单构建 / 停 Gradle daemon 纪律
- **现象**：升级或回退 `flutter_inappwebview` 到 `6.1.x` 会因引用 `proguard-android.txt` 在 AGP `9.3.1` 下构建失败；或并行多个 Gradle 构建 / 长期驻留 Gradle daemon 导致构建内存峰值飙升或锁争用失败。
- **原因**：AGP 9 移除了旧版 `proguard-android.txt`，必须使用 `proguard-android-optimize.txt`（已配置于 `android/app/build.gradle.kts`）及适配后的 `flutter_inappwebview: 6.2.0-beta.3`；Gradle JVM 与元空间占用接近 3 GB（`org.gradle.jvmargs=-Xmx2g -XX:MaxMetaspaceSize=1g`）。
- **正确做法**：
  1. `pubspec.yaml` 锁定 `flutter_inappwebview: 6.2.0-beta.3`，`android/settings.gradle.kts` 锁定 AGP `9.3.1` / Kotlin `2.4.20`，`gradle-wrapper.properties` 锁定 Gradle `9.5.0`，禁止降级或调大 `gradle.properties` 内存参数。
  2. 同一时间**只运行一个** Gradle / APK 构建任务；构建完成后务必进入 `android/` 执行 `.\gradlew --stop` 释放后台守护进程内存。

---

## 六、日程 2.0 存储演进、零 AI 离线解析、作业覆盖层与通知链路

> 本节仅记录源码已确认落地机制。

### 6.1 日程 SQLite `schema: 2`、`ScheduleOwner` 与账号生命周期

- **归属密封类 `ScheduleOwner`（`lib/data/schedule/schedule_models.dart`）**：
  - `ScheduleOwner.fromAccount(account)` 按 `account.trim().isEmpty` 路由至两种归属：
    - `GuestScheduleOwner`：`storageAccount = ''`、`storageKey = 'schedule:guest'`、`reminderRevisionKey = 'schedule:guest:431'`、`snapshotOwnerTag = 'guest'`；
    - `AccountScheduleOwner(account)`：`storageAccount = account`、`storageKey = 'schedule'`、`reminderRevisionKey = 'schedule:431'`、`snapshotOwnerTag = account`。
- **`ScheduleStore` 事务与 `schema: 2` 校验（`lib/data/schedule/schedule_store.dart`）**：
  - 落盘结构固定为 `{'schema': 2, 'owner': owner.snapshotOwnerTag, 'tasks': [...], 'categories': [...], 'homeworkOverlays': [...]}`；读取时严格校验 `schema == 2`、`owner == owner.snapshotOwnerTag` 与任务 ID 唯一性（异常直接抛出 `FormatException`，不兼容或回退 `schema: 1`）。
  - `save(owner, revision, data, current)` 在单次 SQLite 事务内校验 `readRevision` 乐观锁与 `current()`，递增值同时写入主快照与 `owner.reminderRevisionKey`。
- **访客持久化与登录后并入（`mergeGuestIntoAccount` / `resolveGuestMerge`）**：
  - 未登录访客新增或编辑的待办直接持久化到 `GuestScheduleOwner` 槽位；登录后 `ScheduleController.load()` 通过 `store.guestContentCount()` 统计访客任务与作业覆盖层总数记录至 `pendingGuestCount`。
  - `ScheduleController.resolveGuestMerge(merge:)` 调用 `store.mergeGuestIntoAccount(account, discardOnly: !merge, current: ...)` 在同一事务内完成决策：
    - `discardOnly == true` 或无有效访客内容时清空访客槽并原样保留目标账号快照；
    - `merge == true` 时将访客任务并入账号（任务 ID 碰撞自动追加 `-guest` / `-guest-<n>` 后缀）、合并 `customCategories`、`HomeworkScheduleOverlay` 按 `updatedAt` 择新保留，递增写回账号快照后清空访客槽，并在合并后触发 `onSaved` 重建提醒闹钟。
- **退登与换号保留个人日程 + 撤销旧账号闹钟**：
  - `AppStore.clearAccount(account)`（`lib/data/app/app_store.dart`）仅清空 `timetable`、`features`、`refresh-attempt`、`refresh-success`，**显式保留**账号级 `'schedule'` 与 `'schedule:431'` 快照（个人日程跨退登不丢失）；
  - 同时 `AppController._clearAccount` 触发 `ReminderController.clearAccount(account)` → `ScheduleReminderScheduler.clearAccount(account)`，统一撤销请求码 `431` 闹钟（`replaceScheduleAlarms(null, const [])`）并撤下已投递通知（`cancelScheduleNotices()`）。调度器以 `ScheduleOwner` 区分访客与账号提醒。

### 6.2 零 AI Key 离线快速解析与跨入口直达

- **离线解析器（`lib/data/schedule/schedule_quick_parser.dart`）**：全程基于本地正则与东八区 `shanghaiTime`，不依赖 `AiConfigStore` 或外网请求：
  - `parseQuickScheduleInput(input, now:, courseNames:, categories:)`：按消费位图 `_stripConsumedText` 剥离已识别标记后生成纯标题（全句皆为标记时保留原句），依次提取：
    1. 象限标记：`!!` / `！！` / `!重要紧急` / `!重要` / `!紧急` / `!不重要`；
    2. 分类标签：`#名称` 按 `builtInCategories`（`作业`、`考试`、`生活`、`其他`）及自定义分类最长前缀匹配；未显式指定且命中 `期末/期中/四级/六级/考试/答辩/补考/重修` 关键词时建议 `'考试'`；
    3. 课程关联：`@名称` 或正文最长匹配 `courseNames`；
    4. 日期与收集箱：`待定`/`未安排`/`收集箱` 映射为 `ScheduleUnscheduled()`；`YYYY-MM-DD` / `M月D日` / `本周/下周/下下周/周X` / `今天/明天/后天/大后天` 映射为 `ScheduleOnDay`；
    5. 时刻识别：支持 `HH:MM`、中文数字、`X点半/一刻/三刻/X分`、上下午/晚间时段折算与独立 `明早`（`08:00`）/ `明晚`/`今晚`（`19:00`）兜底，并设 `_nonTimeAfterUnitPattern` 屏蔽「一点想法」「100点积分」误判。
  - `extractNoticeScheduleDraft({required String title, required String plainBody, required DateTime now})`：合并标题与纯文本正文，围绕 `截止/截至/前/于/时间/日期/开始` 线索词在句边界（`-20..+28` 字符）内优先截取 `ScheduleOnDay`；未命中时依次回退标题解析与 `ScheduleUnscheduled()`；标题截断至 60 字符、摘要截断至 200 字符作为 `note`。
- **上层直达入口**：
  - `lib/views/timetable/timetable_modals.dart`（`_CourseDetailSheet`）按 `courseId` 或 `courseName` 展示课程关联 `ScheduleTask` 列表（结合 `ScheduleTask.when` 与 `formatScheduleDateOrUnscheduled`），并提供一键加入本课待办；
  - `lib/views/features/notice_view.dart`（`_NoticeRow` 展开区）通过 `extractNoticeScheduleDraft` 生成零 AI Key 草稿并预填调起 `showScheduleQuickAddSheet`（`lib/views/schedule/schedule_quick_add_sheet.dart`）。

### 6.3 平台作业 `HomeworkScheduleOverlay` 状态机与投影

- **独立覆盖层模型（`lib/data/schedule/schedule_models.dart`）**：使用 `homeworkScheduleKey(pluginId, courseId, taskId)` 标识 `ScheduleData.homeworkOverlays` 中的作业，保存用户在日程侧设置的排期、提醒与处置状态。闹钟和通知跳转使用同一标识。
- **三态状态机 `HomeworkOverlayDisposition`**：
  - `normal`（默认）：可设置 `plannedDate`（校准为 `calendarDay`）、`plannedTime`（`HH:MM`，强约束存在 `plannedDate`）及 `reminderMinutes`（强约束存在 `plannedDate` 或 `deadlineMillis`）；
  - `manuallyDone`：仅在日程域标记完成并记录 `doneDate`（按该日投影入已完成）；
  - `ignored`：在今日、按日与检索视图中隐藏对应作业。
- **直接投影引擎（`lib/data/schedule/schedule_homework_projection.dart`）**：
  - 统一通过 `wallTime(deadline)` 与 `schoolWallTime(now)` 对齐上海墙钟口径（避免 23:59 截止时间加 8 小时跨天）：
    - `projectTodayHomeworks` 分桶输出 `overdue`（`plannedDate < today` 的计划逾期）、`urgentAndPlanned`（`plannedDate == today` 或未设 `plannedDate` 且无截止时间/截止时间在 `wallNow` 后 72 小时内的待办）、`completedToday`（`manuallyDone` 且 `doneDate == today`）；
    - `projectDayHomeworks` 按 `effectiveDay = overlay?.plannedDate ?? calendarDay(deadlineWall)` 输出目标日的 `pending` 与 `completed`；
    - `homeworkDaySummary` 为日历打点提供 `hasItems` / `hasUrgentOrOverdue`；`searchHomeworks` 按标题/课程/平台名称过滤并跳过 `ignored`；
    - `ScheduleController.rolloverOverdueToToday` 支持将个人逾期任务与逾期 `overdue` 作业覆盖层的 `plannedDate` 批量顺延至今天。

### 6.4 日程通知冷热启动跳转与锁屏隐私脱敏

- **独立渠道与锁屏隐私脱敏（`ReminderNotifications.kt`、`reminder_strings.xml`）**：
  - 渠道 `SCHEDULES = "schedule_reminders"`（`IMPORTANCE_HIGH`）独立于课程渠道 `course_reminders`，`diagnostics()` 同步上报 `scheduleChannelEnabled`；每条日程通知使用 tag `"schedule_reminder:$taskId"`、`ID = 1`。
  - 当 `dueMillis > System.currentTimeMillis()` 时自动启用倒计时（`setWhen` + `setUsesChronometer(true)` + `setChronometerCountDown(true)`）。
  - **锁屏脱敏**：当 `hideLockScreenDetails == true` 时设置 `NotificationCompat.VISIBILITY_PRIVATE`，并挂载 `setPublicVersion(...)`（`VISIBILITY_PUBLIC`）展示脱敏公共文案 `R.string.reminder_schedule_hidden_title`（“日程提醒”）与 `R.string.reminder_schedule_hidden_body`（“有一项待办事项即将到期”），防止锁屏界面泄露待办标题与备注。
- **冷/热启动 Intent 路由与通道投递（`MainActivity.kt`、`ReminderHost.kt`、`android_reminder_platform.dart`、`schedule_focus_target.dart`）**：
  - 通知 `PendingIntent` 携带 `action = "com.fireflyneko.hatucampushub.OPEN_SCHEDULE_REMINDER"`、Data URI `hatucampushub://schedule/open/<accountKey>/<taskId>` 及 extras `schedule_account_key`、`schedule_task_id`、可选 `schedule_date`。
  - **冷启动**：`MainActivity.onCreate` 在 `savedInstanceState == null` 且未带 `FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY` 时消费意图、重置主 Intent 并调用 `openReminder(incoming)` 校验 `schedule_account_key == parts[1]` 后交由 `ReminderHost.deliver("openScheduleReminder", payload)`；因 Dart 引擎尚未发出 `ready`，事件在 `ReminderHost.waiting` 中排队，待 `AndroidReminderPlatform.connect` 完成注册并发送 `ready` 后按序刷出。
  - **热启动**：Activity 已存在时由 `MainActivity.onNewIntent` 直接重置 Intent 并调用 `openReminder` 经已就绪的 `ReminderHost.deliver` 实时回调 `openScheduleReminder`。
  - **Dart 聚焦信标**。`AndroidReminderPlatform.connect` 将 `openScheduleReminder` 交给 `lib/main.dart`。有效负载写入 `scheduleFocusTargetProvider` 并选择日程目的地，`lib/views/schedule/schedule_view.dart` 按当前归属消费与清除聚焦信标。
