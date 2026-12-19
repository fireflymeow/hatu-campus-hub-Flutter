package com.fireflyneko.hatucampushub

import android.content.Context
import android.content.Intent
import android.content.pm.ApplicationInfo
import android.os.Build
import android.os.Bundle
import android.os.Debug
import android.os.Handler
import android.os.Looper
import android.security.keystore.KeyInfo
import android.security.keystore.KeyProperties
import android.webkit.CookieManager
import android.webkit.WebSettings
import android.webkit.WebView
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.StandardMethodCodec
import java.io.File
import java.security.KeyFactory
import java.security.KeyStore
import java.security.PrivateKey
import javax.crypto.SecretKey
import javax.crypto.SecretKeyFactory

class MainActivity : FlutterActivity() {
    private val hatu get() = application as HatuApplication

    override fun provideFlutterEngine(context: Context): FlutterEngine = hatu.sharedEngine()
    override fun getCachedEngineId(): String = HatuApplication.ENGINE_ID
    override fun shouldDestroyEngineWithHost(): Boolean = false

    override fun onCreate(savedInstanceState: Bundle?) {
        val incoming = intent
        val reminder = incoming.isReminderOpen()
        val share = incoming.isShareOpen()
        val widgetOpen = incoming.isWidgetOpen()
        if (reminder || share || widgetOpen) setIntent(launcherIntent())
        // 在 FlutterActivity 附着前初始化共享引擎与原生通道。
        hatu.sharedEngine()
        super.onCreate(savedInstanceState)
        requestHighRefreshRate()
        scheduleIdleWebViewWarmup()
        hatu.reminderHost.attach(this)
        hatu.libraryQrGalleryHost.attach(this)
        hatu.nativeBridgeHost.attach(this)
        hatu.widgetHost.attach(this)
        if (savedInstanceState == null &&
            incoming.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY == 0
        ) {
            if (reminder) openReminder(incoming)
            if (share) hatu.nativeBridgeHost.handleShareIntent(incoming)
            if (widgetOpen) hatu.widgetHost.handleOpenIntent(incoming)
        }
    }

    override fun onNewIntent(intent: Intent) {
        if (intent.isReminderOpen() || intent.isShareOpen() || intent.isWidgetOpen()) {
            val consumed = launcherIntent()
            setIntent(consumed)
            super.onNewIntent(consumed)
            when {
                intent.isReminderOpen() -> openReminder(intent)
                intent.isWidgetOpen() -> hatu.widgetHost.handleOpenIntent(intent)
                else -> hatu.nativeBridgeHost.handleShareIntent(intent)
            }
        } else {
            super.onNewIntent(intent)
            setIntent(intent)
        }
    }

    override fun onDestroy() {
        hatu.reminderHost.detach(this)
        hatu.libraryQrGalleryHost.detach(this)
        hatu.nativeBridgeHost.detach(this)
        hatu.widgetHost.detach(this)
        super.onDestroy()
    }

    @Suppress("DEPRECATION")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (hatu.nativeBridgeHost.onActivityResult(requestCode, resultCode, data)) {
            return
        }
        if (hatu.widgetHost.onActivityResult(requestCode, resultCode, data)) {
            return
        }
        super.onActivityResult(requestCode, resultCode, data)
    }

    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<out String>, grantResults: IntArray) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        hatu.reminderHost.onPermissionResult(requestCode, grantResults)
        hatu.libraryQrGalleryHost.onPermissionResult(requestCode, grantResults)
        hatu.nativeBridgeHost.onPermissionResult(requestCode, grantResults)
    }

    private fun launcherIntent() = Intent(this, MainActivity::class.java).setAction(Intent.ACTION_MAIN)
    private fun Intent.isReminderOpen() = action == OPEN_COURSE_REMINDER || action == OPEN_SCHEDULE_REMINDER
    private fun Intent.isShareOpen() = action == Intent.ACTION_SEND || action == Intent.ACTION_SEND_MULTIPLE
    private fun Intent.isWidgetOpen() = action == OPEN_WIDGET_TARGET

    private fun openReminder(intent: Intent) {
        val uri = intent.data ?: return
        if (uri.scheme != "hatucampushub") return
        val parts = uri.pathSegments
        when (intent.action) {
            OPEN_COURSE_REMINDER -> {
                if (uri.authority != "reminder" || parts.size != 3 || parts[0] != "open") return
                val payload = runCatching {
                    mapOf(
                        "action" to OPEN_COURSE_REMINDER,
                        "reminder_account_key" to intent.getStringExtra("reminder_account_key"),
                        "reminder_semester" to intent.getStringExtra("reminder_semester"),
                        "reminder_week" to intent.getIntExtra("reminder_week", 0),
                        "reminder_date" to intent.getStringExtra("reminder_date"),
                        "reminder_course_ids" to intent.getStringArrayListExtra("reminder_course_ids")?.take(128),
                    )
                }.getOrNull() ?: return
                if (payload["reminder_account_key"] == parts[1]) {
                    hatu.reminderHost.deliver("openCourseReminder", payload)
                }
            }
            OPEN_SCHEDULE_REMINDER -> {
                if (uri.authority != "schedule" || parts.size != 3 || parts[0] != "open") return
                val accountKey = parts[1]
                val taskId = parts[2]
                if (accountKey.isBlank() || taskId.isBlank()) return
                val extraAccount = runCatching { intent.getStringExtra("schedule_account_key") }.getOrNull()
                if (extraAccount != accountKey) return
                val extraDate = runCatching { intent.getStringExtra("schedule_date") }.getOrNull()
                val payload = mapOf(
                    "action" to OPEN_SCHEDULE_REMINDER,
                    "schedule_account_key" to accountKey,
                    "schedule_task_id" to taskId,
                    "schedule_date" to extraDate,
                )
                hatu.reminderHost.deliver("openScheduleReminder", payload)
            }
        }
    }

    private fun requestHighRefreshRate() {
        runCatching {
            val currentDisplay = if (Build.VERSION.SDK_INT >= 30) {
                display
            } else {
                @Suppress("DEPRECATION")
                windowManager.defaultDisplay
            } ?: return
            val current = currentDisplay.mode ?: return
            val best = currentDisplay.supportedModes
                .filter {
                    it.physicalWidth == current.physicalWidth &&
                        it.physicalHeight == current.physicalHeight
                }
                .maxByOrNull { it.refreshRate } ?: return
            window.attributes = window.attributes.apply {
                preferredDisplayModeId = best.modeId
            }
        }
    }

    // 首帧渲染稳定后的主线程空闲期预热 Chromium WebView Provider，避免首次打开网页页卡顿。
    private fun scheduleIdleWebViewWarmup() {
        val isDebuggable = (applicationInfo.flags and ApplicationInfo.FLAG_DEBUGGABLE) != 0
        if (!isDebuggable) {
            runCatching { WebView.setWebContentsDebuggingEnabled(false) }
        }
        if (webViewWarmupScheduled) return
        webViewWarmupScheduled = true
        val appContext = applicationContext
        Handler(Looper.getMainLooper()).postDelayed(
            {
                Looper.myQueue().addIdleHandler {
                    runCatching {
                        WebSettings.getDefaultUserAgent(appContext)
                        CookieManager.getInstance()
                    }
                    false
                }
            },
            1200L,
        )
    }

    private companion object {
        @Volatile
        private var webViewWarmupScheduled = false
    }
}

private val ALLOWED_SECURE_STORAGE_NAMESPACES = setOf(
    "hatu.school.session",
    "hatu.school.password",
    "hatu.library.password",
    "hatu.homework.vault",
    "hatu.ai.provider_keys",
)

internal fun registerSecureStorageChannel(context: Context, engine: FlutterEngine) {
    val messenger = engine.dartExecutor.binaryMessenger
    val main = Handler(Looper.getMainLooper())
    MethodChannel(
        messenger,
        "hatucampushub/secure_storage",
        StandardMethodCodec.INSTANCE,
        messenger.makeBackgroundTaskQueue(),
    ).setMethodCallHandler { call, result ->
        val namespace = call.arguments as? String
        if (namespace.isNullOrEmpty()) {
            main.post { result.error("missing_namespace", null, null) }
            return@setMethodCallHandler
        }
        if (namespace !in ALLOWED_SECURE_STORAGE_NAMESPACES) {
            main.post { result.error("invalid_namespace", null, null) }
            return@setMethodCallHandler
        }
        // 文件、Keystore 和同步落盘留在通道队列，主线程只负责回送结果。
        val value: Any? = try {
            when (call.method) {
                "hasStoredNamespace" -> File(context.dataDir, "shared_prefs/$namespace.xml").exists()
                "keySecurityLevel" -> keySecurityLevel(context, namespace)
                "commit" -> {
                    val prefs = context.getSharedPreferences(namespace, Context.MODE_PRIVATE)
                    prefs.edit().commit()
                }
                else -> null
            }
        } catch (_: Exception) {
            main.post { result.error("secure_storage_failure", null, null) }
            return@setMethodCallHandler
        }
        main.post {
            if (value == null) result.notImplemented() else result.success(value)
        }
    }
}

@Suppress("DEPRECATION")
private fun keySecurityLevel(context: Context, namespace: String): String {
    val isDebuggable = (context.applicationInfo.flags and ApplicationInfo.FLAG_DEBUGGABLE) != 0
    if (!isDebuggable && (Debug.isDebuggerConnected() || Debug.waitingForDebugger())) {
        return "debuggerAttached"
    }
    val provider = "AndroidKeyStore"
    val store = KeyStore.getInstance(provider).apply { load(null) }
    // 与 flutter_secure_storage 10.3.4 的 RSA OAEP 命名空间别名一致。
    val alias = "${context.packageName}.FlutterSecureStoragePluginKeyOAEP.$namespace"
    val key = store.getKey(alias, null) ?: return "missing"
    val info = when (key) {
        is SecretKey -> SecretKeyFactory.getInstance(key.algorithm, provider)
            .getKeySpec(key, KeyInfo::class.java) as KeyInfo
        is PrivateKey -> KeyFactory.getInstance(key.algorithm, provider)
            .getKeySpec(key, KeyInfo::class.java)
        else -> return "unknown"
    }
    if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S) {
        return if (info.isInsideSecureHardware) "legacyHardware" else "software"
    }
    return when (info.securityLevel) {
        KeyProperties.SECURITY_LEVEL_STRONGBOX -> "strongBox"
        KeyProperties.SECURITY_LEVEL_TRUSTED_ENVIRONMENT -> "tee"
        KeyProperties.SECURITY_LEVEL_SOFTWARE -> "software"
        KeyProperties.SECURITY_LEVEL_UNKNOWN_SECURE -> "unknownSecure"
        else -> "unknown"
    }
}
