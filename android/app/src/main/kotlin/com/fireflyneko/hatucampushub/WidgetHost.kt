package com.fireflyneko.hatucampushub

import android.app.Activity
import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.net.Uri
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import android.util.Log
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.StandardMethodCodec
import java.io.ByteArrayOutputStream
import java.io.File
import java.util.concurrent.Executors
import kotlin.math.max
import kotlin.math.roundToInt

internal const val OPEN_WIDGET_TARGET = "com.fireflyneko.hatucampushub.OPEN_WIDGET_TARGET"
internal const val EXTRA_WIDGET_TARGET_TYPE = "widget_target_type"
internal const val EXTRA_WIDGET_ACCOUNT_KEY = "widget_account_key"
internal const val EXTRA_WIDGET_TASK_ID = "widget_task_id"
internal const val EXTRA_WIDGET_DATE_TEXT = "widget_date_text"
internal const val EXTRA_WIDGET_APP_WIDGET_ID = "widget_app_widget_id"
internal const val EXTRA_WIDGET_KIND = "widget_kind"
internal const val EXTRA_WIDGET_SLOT_INDEX = "widget_slot_index"
internal const val EXTRA_WIDGET_SHORTCUT_ID = "widget_shortcut_id"

internal class WidgetHost(private val app: HatuApplication) {
    private val main = Handler(Looper.getMainLooper())
    private val worker = Executors.newSingleThreadExecutor()

    @Volatile
    private lateinit var channel: MethodChannel
    private var ready = false
    private val waiting = ArrayDeque<Delivery>()
    private var activity: MainActivity? = null
    private var pendingBgPickActivity: MainActivity? = null
    private var pendingBgPickResult: MethodChannel.Result? = null
    private var pendingBgPickWidgetId: Int = AppWidgetManager.INVALID_APPWIDGET_ID

    fun bind(engine: FlutterEngine) {
        val messenger = engine.dartExecutor.binaryMessenger
        channel = MethodChannel(
            messenger,
            "hatucampushub/widgets",
            StandardMethodCodec.INSTANCE,
            messenger.makeBackgroundTaskQueue(),
        )
        engine.addEngineLifecycleListener(object : FlutterEngine.EngineLifecycleListener {
            override fun onPreEngineRestart() {
                if (Looper.myLooper() == Looper.getMainLooper()) {
                    ready = false
                    cancelPendingBackgroundPick()
                } else {
                    main.post {
                        ready = false
                        cancelPendingBackgroundPick()
                    }
                }
            }

            override fun onEngineWillDestroy() {
                main.post {
                    ready = false
                    cancelPendingBackgroundPick()
                }
            }
        })
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "ready" -> main.post {
                    ready = true
                    result.success(null)
                    try {
                        while (waiting.isNotEmpty()) send(waiting.removeFirst())
                    } catch (error: Exception) {
                        Log.e(TAG, "Widget ready flush failed", error)
                    }
                }
                "pushSnapshot" -> {
                    val jsonPayload = call.arguments as? String
                    if (jsonPayload.isNullOrBlank()) {
                        main.post { result.error("invalid_snapshot", null, null) }
                        return@setMethodCallHandler
                    }
                    worker.execute {
                        try {
                            WidgetStore.saveSnapshotJson(app, jsonPayload)
                            WidgetRenderer.refreshAllFromStore(app)
                            main.post { result.success(null) }
                        } catch (error: Exception) {
                            Log.e(TAG, "Widget snapshot update failed", error)
                            main.post { result.error("widget_update_failed", null, null) }
                        }
                    }
                }
                "listWidgetInstances" -> {
                    worker.execute {
                        try {
                            val list = listWidgetInstances()
                            main.post { result.success(list) }
                        } catch (error: Exception) {
                            Log.e(TAG, "Failed to list widget instances", error)
                            main.post { result.error("widget_list_failed", null, null) }
                        }
                    }
                }
                "getWidgetConfig" -> {
                    val appWidgetId = extractWidgetId(call.arguments)
                    if (appWidgetId <= 0) {
                        main.post { result.success(null) }
                        return@setMethodCallHandler
                    }
                    worker.execute {
                        try {
                            val kind = WidgetRenderer.resolveWidgetKind(app, appWidgetId)
                            val prefs = WidgetStore.readPrefs(app, appWidgetId)
                            main.post { result.success(prefs.toMap(appWidgetId, kind)) }
                        } catch (error: Exception) {
                            Log.e(TAG, "Failed to read widget config", error)
                            main.post { result.error("widget_config_read_failed", null, null) }
                        }
                    }
                }
                "saveWidgetConfig" -> {
                    val args = call.arguments as? Map<*, *>
                    val appWidgetId = extractWidgetId(args)
                    if (args == null || appWidgetId <= 0) {
                        main.post { result.error("invalid_widget_config", null, null) }
                        return@setMethodCallHandler
                    }
                    worker.execute {
                        try {
                            val resolvedKind = WidgetRenderer.resolveWidgetKind(app, appWidgetId)
                            val current = WidgetStore.readPrefs(app, appWidgetId)
                            val parsed = WidgetInstancePrefs.fromMap(args, current)
                            val sanitizedBgPath = WidgetStore.sanitizeBackgroundPath(app, parsed.backgroundImagePath)
                            val finalPrefs = parsed.copy(
                                widgetKind = parsed.widgetKind.ifBlank { resolvedKind },
                                backgroundImagePath = sanitizedBgPath,
                            )
                            WidgetStore.savePrefs(app, appWidgetId, finalPrefs)
                            WidgetRenderer.renderById(app, appWidgetId, finalPrefs.widgetKind)
                            main.post { result.success(finalPrefs.toMap(appWidgetId, resolvedKind)) }
                        } catch (error: Exception) {
                            Log.e(TAG, "Failed to save widget config", error)
                            main.post { result.error("widget_config_save_failed", null, null) }
                        }
                    }
                }
                "pickWidgetBackgroundImage" -> {
                    val appWidgetId = extractWidgetId(call.arguments)
                    main.post { startPickWidgetBackgroundImage(appWidgetId, result) }
                }
                "clearWidgetBackgroundImage" -> {
                    val appWidgetId = extractWidgetId(call.arguments)
                    if (appWidgetId <= 0) {
                        main.post { result.success(null) }
                        return@setMethodCallHandler
                    }
                    worker.execute {
                        try {
                            val resolvedKind = WidgetRenderer.resolveWidgetKind(app, appWidgetId)
                            val updated = WidgetStore.clearBackgroundImage(app, appWidgetId)
                            WidgetRenderer.renderById(app, appWidgetId, resolvedKind)
                            main.post { result.success(updated.toMap(appWidgetId, resolvedKind)) }
                        } catch (error: Exception) {
                            Log.e(TAG, "Failed to clear widget background image", error)
                            main.post { result.error("widget_bg_clear_failed", null, null) }
                        }
                    }
                }
                "loadArtPreviewBytes" -> {
                    val args = call.arguments as? Map<*, *>
                    val artStyle = WidgetInstancePrefs.normalizeArtStyle(args?.get("artStyle") as? String)
                    val artKey = (args?.get("artKey") as? String)?.trim().orEmpty().ifEmpty { "morning" }
                    worker.execute {
                        try {
                            val bytes = loadArtPreviewBytes(artStyle, artKey)
                            main.post { result.success(bytes) }
                        } catch (error: Exception) {
                            Log.e(TAG, "Failed to load art preview bytes", error)
                            main.post { result.success(null) }
                        }
                    }
                }
                "requestPinWidget" -> {
                    val widgetKind = when (val arg = call.arguments) {
                        is String -> arg
                        is Map<*, *> -> arg["widgetKind"] as? String
                        else -> null
                    }.orEmpty()
                    main.post {
                        result.success(requestPinWidget(widgetKind))
                    }
                }
                else -> main.post { result.notImplemented() }
            }
        }
    }

    fun attach(activity: MainActivity) {
        this.activity = activity
        if (pendingBgPickResult != null && pendingBgPickActivity == null) {
            pendingBgPickActivity = activity
        }
    }

    fun detach(activity: MainActivity) {
        if (this.activity === activity) {
            this.activity = null
        }
        if (pendingBgPickActivity === activity) {
            if (activity.isChangingConfigurations) {
                pendingBgPickActivity = this.activity
            } else {
                cancelPendingBackgroundPick()
            }
        }
    }

    fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?): Boolean {
        if (requestCode != REQUEST_WIDGET_BACKGROUND) return false
        val result = pendingBgPickResult
        val appWidgetId = pendingBgPickWidgetId
        pendingBgPickResult = null
        pendingBgPickWidgetId = AppWidgetManager.INVALID_APPWIDGET_ID
        pendingBgPickActivity = null
        if (result == null) return true
        val uri = if (resultCode == Activity.RESULT_OK) data?.data else null
        if (uri == null || appWidgetId <= 0) {
            result.success(null)
            return true
        }
        worker.execute {
            copyAndSaveBackgroundImage(uri, appWidgetId, result)
        }
        return true
    }

    fun handleOpenIntent(intent: Intent) {
        if (intent.action != OPEN_WIDGET_TARGET) return
        val targetType = runCatching { intent.getStringExtra(EXTRA_WIDGET_TARGET_TYPE) }.getOrNull()
            ?.takeIf(String::isNotBlank) ?: return

        val payload = mutableMapOf<String, Any?>()
        when (targetType) {
            "course" -> {
                val accountKey = runCatching { intent.getStringExtra("reminder_account_key") }.getOrNull()
                val semester = runCatching { intent.getStringExtra("reminder_semester") }.getOrNull()
                val week = runCatching { intent.getIntExtra("reminder_week", 0) }.getOrDefault(0)
                val date = runCatching { intent.getStringExtra("reminder_date") }.getOrNull()
                val ids = runCatching { intent.getStringArrayListExtra("reminder_course_ids") }.getOrNull()
                if (!accountKey.isNullOrBlank() && !semester.isNullOrBlank() && week > 0 && !date.isNullOrBlank() && !ids.isNullOrEmpty()) {
                    payload["action"] = OPEN_COURSE_REMINDER
                    payload["reminder_account_key"] = accountKey
                    payload["reminder_semester"] = semester
                    payload["reminder_week"] = week
                    payload["reminder_date"] = date
                    payload["reminder_course_ids"] = ids.take(128)
                }
            }
            "schedule" -> {
                payload["accountKey"] = runCatching { intent.getStringExtra(EXTRA_WIDGET_ACCOUNT_KEY) }.getOrNull()
                payload["taskId"] = runCatching { intent.getStringExtra(EXTRA_WIDGET_TASK_ID) }.getOrNull()
                payload["dateText"] = runCatching { intent.getStringExtra(EXTRA_WIDGET_DATE_TEXT) }.getOrNull()
            }
            "configure_widget" -> {
                val appWidgetId = runCatching {
                    intent.getIntExtra(EXTRA_WIDGET_APP_WIDGET_ID, AppWidgetManager.INVALID_APPWIDGET_ID)
                }.getOrDefault(AppWidgetManager.INVALID_APPWIDGET_ID)
                val widgetKind = runCatching { intent.getStringExtra(EXTRA_WIDGET_KIND) }.getOrNull()
                val slotIndex = runCatching { intent.getIntExtra(EXTRA_WIDGET_SLOT_INDEX, 0) }.getOrDefault(0)
                payload["appWidgetId"] = appWidgetId
                payload["widgetKind"] = widgetKind
                if (slotIndex > 0) {
                    payload["slotIndex"] = slotIndex
                }
            }
            "shortcut" -> {
                payload["shortcutId"] = runCatching { intent.getStringExtra(EXTRA_WIDGET_SHORTCUT_ID) }.getOrNull()
            }
        }
        deliver(
            method = "openWidgetTarget",
            args = mapOf("targetType" to targetType, "payload" to payload),
        )
    }

    fun deliver(method: String, args: Any? = null, finished: (() -> Unit)? = null) {
        if (Looper.myLooper() != Looper.getMainLooper()) {
            main.post { deliver(method, args, finished) }
            return
        }
        val started = SystemClock.uptimeMillis()
        app.sharedEngine()
        val delivery = Delivery(method, args, finished)
        if (finished != null) main.postAtTime(delivery.timeout, started + BROADCAST_TIMEOUT_MILLIS)
        if (ready) send(delivery) else waiting.addLast(delivery)
    }

    private fun extractWidgetId(arguments: Any?): Int = when (arguments) {
        is Number -> arguments.toInt()
        is Map<*, *> -> (arguments["appWidgetId"] as? Number)?.toInt() ?: AppWidgetManager.INVALID_APPWIDGET_ID
        else -> AppWidgetManager.INVALID_APPWIDGET_ID
    }

    private fun listWidgetInstances(): List<Map<String, Any?>> {
        val manager = AppWidgetManager.getInstance(app)
        val result = mutableListOf<Map<String, Any?>>()
        val providers = listOf(
            Pair(ComponentName(app, NextCourseWidgetProvider::class.java), WidgetInstancePrefs.KIND_NEXT_COURSE),
            Pair(ComponentName(app, TodayHubWidgetProvider::class.java), WidgetInstancePrefs.KIND_TODAY_HUB),
            Pair(ComponentName(app, WeekGridWidgetProvider::class.java), WidgetInstancePrefs.KIND_WEEK_GRID),
        )
        for ((component, kind) in providers) {
            val ids = manager.getAppWidgetIds(component)
            for (id in ids) {
                val prefs = WidgetStore.readPrefs(app, id)
                result.add(prefs.toMap(id, kind))
            }
        }
        return result
    }

    private fun startPickWidgetBackgroundImage(appWidgetId: Int, result: MethodChannel.Result) {
        val current = activity
        if (current == null || current.isFinishing || appWidgetId <= 0) {
            result.success(null)
            return
        }
        cancelPendingBackgroundPick()
        pendingBgPickActivity = current
        pendingBgPickResult = result
        pendingBgPickWidgetId = appWidgetId
        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
            addCategory(Intent.CATEGORY_OPENABLE)
            type = "image/*"
        }
        try {
            @Suppress("DEPRECATION")
            current.startActivityForResult(intent, REQUEST_WIDGET_BACKGROUND)
        } catch (error: Exception) {
            Log.e(TAG, "Unable to open widget background picker", error)
            pendingBgPickResult = null
            pendingBgPickWidgetId = AppWidgetManager.INVALID_APPWIDGET_ID
            pendingBgPickActivity = null
            result.success(null)
        }
    }

    private fun cancelPendingBackgroundPick() {
        pendingBgPickResult?.success(null)
        pendingBgPickResult = null
        pendingBgPickWidgetId = AppWidgetManager.INVALID_APPWIDGET_ID
        pendingBgPickActivity = null
    }

    private fun copyAndSaveBackgroundImage(
        uri: Uri,
        appWidgetId: Int,
        result: MethodChannel.Result,
    ) {
        var decoded: Bitmap? = null
        var scaled: Bitmap? = null
        val targetFile = WidgetStore.backgroundImageFile(app, appWidgetId)
        val tempFile = File(targetFile.parentFile, "${targetFile.name}.tmp")
        try {
            val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
            app.contentResolver.openInputStream(uri)?.use { input ->
                BitmapFactory.decodeStream(input, null, bounds)
            }
            if (bounds.outWidth <= 0 || bounds.outHeight <= 0) {
                main.post { result.success(null) }
                return
            }
            var sample = 1
            while (sample < MAX_BACKGROUND_SAMPLE_SIZE) {
                val nextSample = sample * 2L
                val sampledW = max(1L, bounds.outWidth.toLong() / sample)
                val sampledH = max(1L, bounds.outHeight.toLong() / sample)
                val exceedsEdge = bounds.outWidth.toLong() / nextSample >= MAX_BACKGROUND_EDGE_PX ||
                    bounds.outHeight.toLong() / nextSample >= MAX_BACKGROUND_EDGE_PX
                val exceedsPixels = sampledW * sampledH > MAX_BACKGROUND_DECODE_PIXELS
                if (!exceedsEdge && !exceedsPixels) break
                sample *= 2
            }
            decoded = app.contentResolver.openInputStream(uri)?.use { input ->
                BitmapFactory.decodeStream(
                    input,
                    null,
                    BitmapFactory.Options().apply { inSampleSize = sample },
                )
            }
            if (decoded == null) {
                main.post { result.success(null) }
                return
            }
            val longest = max(decoded.width, decoded.height)
            val outputBitmap = if (longest > MAX_BACKGROUND_EDGE_PX) {
                val factor = MAX_BACKGROUND_EDGE_PX.toFloat() / longest.toFloat()
                val nextW = max(1, (decoded.width * factor).roundToInt())
                val nextH = max(1, (decoded.height * factor).roundToInt())
                Bitmap.createScaledBitmap(decoded, nextW, nextH, true).also { scaled = it }
            } else {
                decoded
            }
            tempFile.outputStream().use { out ->
                val ok = outputBitmap.compress(Bitmap.CompressFormat.JPEG, 86, out)
                if (!ok) throw IllegalStateException("compress failed")
                out.flush()
            }
            if (targetFile.exists()) {
                targetFile.delete()
            }
            if (!tempFile.renameTo(targetFile)) {
                tempFile.copyTo(targetFile, overwrite = true)
                tempFile.delete()
            }
            val resolvedKind = WidgetRenderer.resolveWidgetKind(app, appWidgetId)
            val updated = WidgetStore.updateBackgroundImage(app, appWidgetId, targetFile.absolutePath)
            WidgetRenderer.renderById(app, appWidgetId, resolvedKind)
            main.post { result.success(updated.toMap(appWidgetId, resolvedKind)) }
        } catch (error: Exception) {
            Log.e(TAG, "Failed to save widget background image", error)
            runCatching { if (tempFile.exists()) tempFile.delete() }
            main.post { result.error("widget_bg_save_failed", null, null) }
        } finally {
            if (scaled != null && scaled !== decoded) {
                scaled?.recycle()
            }
            decoded?.recycle()
        }
    }

    private fun loadArtPreviewBytes(artStyle: String, artKey: String): ByteArray? {
        val resId = WidgetSnapshot.artDrawableRes(artKey, artStyle) ?: return null
        val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        BitmapFactory.decodeResource(app.resources, resId, bounds)
        if (bounds.outWidth <= 0 || bounds.outHeight <= 0) return null
        var sample = 1
        while (bounds.outWidth / (sample * 2) >= ART_PREVIEW_EDGE_PX &&
            bounds.outHeight / (sample * 2) >= ART_PREVIEW_EDGE_PX
        ) {
            sample *= 2
        }
        val decoded = BitmapFactory.decodeResource(
            app.resources,
            resId,
            BitmapFactory.Options().apply { inSampleSize = sample },
        ) ?: return null
        var scaled: Bitmap? = null
        try {
            val longest = max(decoded.width, decoded.height)
            val target = if (longest > ART_PREVIEW_EDGE_PX) {
                val factor = ART_PREVIEW_EDGE_PX.toFloat() / longest.toFloat()
                val nextW = max(1, (decoded.width * factor).roundToInt())
                val nextH = max(1, (decoded.height * factor).roundToInt())
                Bitmap.createScaledBitmap(decoded, nextW, nextH, true).also { scaled = it }
            } else {
                decoded
            }
            val out = ByteArrayOutputStream()
            return if (target.compress(Bitmap.CompressFormat.PNG, 100, out)) {
                out.toByteArray()
            } else {
                null
            }
        } finally {
            if (scaled != null && scaled !== decoded) {
                scaled?.recycle()
            }
            decoded.recycle()
        }
    }

    private fun requestPinWidget(widgetKind: String): Boolean {
        val manager = AppWidgetManager.getInstance(app)
        if (!manager.isRequestPinAppWidgetSupported) return false
        val component = when (widgetKind) {
            WidgetInstancePrefs.KIND_TODAY_HUB -> ComponentName(app, TodayHubWidgetProvider::class.java)
            WidgetInstancePrefs.KIND_WEEK_GRID -> ComponentName(app, WeekGridWidgetProvider::class.java)
            else -> ComponentName(app, NextCourseWidgetProvider::class.java)
        }
        return runCatching {
            manager.requestPinAppWidget(component, null, null)
        }.getOrDefault(false)
    }

    private fun send(delivery: Delivery) {
        if (Looper.myLooper() != Looper.getMainLooper()) {
            main.post { send(delivery) }
            return
        }
        try {
            channel.invokeMethod(delivery.method, delivery.args, object : MethodChannel.Result {
                override fun success(result: Any?) = complete(delivery)

                override fun error(code: String, message: String?, details: Any?) {
                    Log.w(TAG, "Dart widget callback failed: ${delivery.method} ($code)")
                    complete(delivery)
                }

                override fun notImplemented() {
                    Log.w(TAG, "Dart widget callback missing: ${delivery.method}")
                    complete(delivery)
                }
            })
        } catch (error: Exception) {
            Log.e(TAG, "Unable to send Dart widget callback: ${delivery.method}", error)
            complete(delivery)
        }
    }

    private fun complete(delivery: Delivery) {
        main.removeCallbacks(delivery.timeout)
        val finished = delivery.finished
        delivery.finished = null
        finished?.invoke()
    }

    private inner class Delivery(
        val method: String,
        val args: Any?,
        var finished: (() -> Unit)?,
    ) {
        val timeout = Runnable {
            waiting.remove(this)
            Log.w(TAG, "Dart widget broadcast timed out: $method")
            complete(this)
        }
    }

    private companion object {
        const val TAG = "WidgetHost"
        const val BROADCAST_TIMEOUT_MILLIS = 8_000L
        const val REQUEST_WIDGET_BACKGROUND = 920
        const val MAX_BACKGROUND_EDGE_PX = 640
        const val MAX_BACKGROUND_DECODE_PIXELS = 2_000_000L
        const val MAX_BACKGROUND_SAMPLE_SIZE = 1 shl 20
        const val ART_PREVIEW_EDGE_PX = 192
    }
}
