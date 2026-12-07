package com.fireflyneko.hatucampushub

import android.Manifest
import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import android.provider.Settings
import android.util.Log
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.StandardMethodCodec

internal class ReminderHost(private val app: HatuApplication) {
    private val alarms by lazy { ReminderAlarms(app) }
    private val notices by lazy { ReminderNotifications(app) }
    private val main = Handler(Looper.getMainLooper())
    @Volatile
    private lateinit var channel: MethodChannel
    private var ready = false
    private val waiting = ArrayDeque<Delivery>()
    private var activity: MainActivity? = null
    private val permissionRequests = mutableListOf<MethodChannel.Result>()
    private var permissionActivity: MainActivity? = null

    fun bind(engine: FlutterEngine) {
        val messenger = engine.dartExecutor.binaryMessenger
        channel = MethodChannel(
            messenger,
            "hatucampushub/reminders",
            StandardMethodCodec.INSTANCE,
            messenger.makeBackgroundTaskQueue(),
        )
        engine.addEngineLifecycleListener(object : FlutterEngine.EngineLifecycleListener {
            override fun onPreEngineRestart() {
                if (Looper.myLooper() == Looper.getMainLooper()) {
                    ready = false
                } else {
                    main.post { ready = false }
                }
            }

            override fun onEngineWillDestroy() = Unit
        })
        channel.setMethodCallHandler { call, result ->
            try {
                when (call.method) {
                    "ready" -> main.post {
                        ready = true
                        result.success(null)
                        try {
                            while (waiting.isNotEmpty()) send(waiting.removeFirst())
                            if (activity != null) deliver("showApp")
                        } catch (error: Exception) {
                            Log.e(TAG, "Reminder ready flush failed", error)
                        }
                    }
                    "replaceCourseAlarm" -> {
                        alarms.replaceCourse(call.argument<Int>("kind")!!, call.argument<Map<*, *>>("alarm"))
                        result.success(null)
                    }
                    "replaceScheduleAlarms" -> {
                        alarms.replaceSchedules(
                            call.argument<String>("accountKey"),
                            call.argument<List<*>>("alarms")!!,
                            call.argument<List<*>>("keepTaskIds")!!,
                        )
                        result.success(null)
                    }
                    "postCourseNotice" -> result.success(notices.postCourse(call.arguments as Map<*, *>))
                    "cancelCourseNotice" -> {
                        notices.cancelCourse(call.arguments as String)
                        result.success(null)
                    }
                    "cancelCourseNotices" -> {
                        notices.cancelCourses()
                        result.success(null)
                    }
                    "postScheduleNotice" -> {
                        if (notices.postSchedule(call.arguments as Map<*, *>)) {
                            result.success(null)
                        } else {
                            result.error("permission_denied", null, null)
                        }
                    }
                    "cancelScheduleNotice" -> {
                        notices.cancelSchedule(call.arguments as String)
                        result.success(null)
                    }
                    "cancelScheduleNotices" -> {
                        notices.cancelSchedules()
                        result.success(null)
                    }
                    "protectScheduleNotices" -> {
                        notices.protectSchedules()
                        result.success(null)
                    }
                    "diagnostics" -> result.success(notices.diagnostics() +
                        ("exactAlarmsAllowed" to alarms.canScheduleExactly()))
                    "requestNotificationPermission" -> main.post {
                        try {
                            requestNotificationPermission(result)
                        } catch (_: SecurityException) {
                            result.error("permission_denied", null, null)
                        } catch (error: Exception) {
                            Log.e(TAG, "Reminder method failed: ${call.method}", error)
                            result.error("reminder_platform_failure", null, null)
                        }
                    }
                    "openPermissionSettings" -> {
                        val permission = call.arguments as String
                        main.post {
                            try {
                                result.success(openSettings(permission))
                            } catch (_: SecurityException) {
                                result.error("permission_denied", null, null)
                            } catch (error: Exception) {
                                Log.e(TAG, "Reminder method failed: ${call.method}", error)
                                result.error("reminder_platform_failure", null, null)
                            }
                        }
                    }
                    else -> result.notImplemented()
                }
            } catch (_: SecurityException) {
                result.error("permission_denied", null, null)
            } catch (error: Exception) {
                Log.e(TAG, "Reminder method failed: ${call.method}", error)
                result.error("reminder_platform_failure", null, null)
            }
        }
    }

    fun attach(activity: MainActivity) {
        this.activity = activity
        if (ready) deliver("showApp")
    }

    fun detach(activity: MainActivity) {
        if (this.activity !== activity) {
            // 新实例先 attach 时旧实例的 detach 会被忽略，仍须结束它发起的权限请求。
            if (permissionActivity === activity && !activity.isChangingConfigurations) {
                finishPermissionRequests(false)
            }
            return
        }
        this.activity = null
        if (!activity.isChangingConfigurations) finishPermissionRequests(false)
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

    private fun send(delivery: Delivery) {
        if (Looper.myLooper() != Looper.getMainLooper()) {
            main.post { send(delivery) }
            return
        }
        try {
            channel.invokeMethod(delivery.method, delivery.args, object : MethodChannel.Result {
                override fun success(result: Any?) = complete(delivery)

                override fun error(code: String, message: String?, details: Any?) {
                    Log.w(TAG, "Dart reminder callback failed: ${delivery.method} ($code)")
                    complete(delivery)
                }

                override fun notImplemented() {
                    Log.w(TAG, "Dart reminder callback missing: ${delivery.method}")
                    complete(delivery)
                }
            })
        } catch (error: Exception) {
            Log.e(TAG, "Unable to send Dart reminder callback: ${delivery.method}", error)
            complete(delivery)
        }
    }

    private fun complete(delivery: Delivery) {
        main.removeCallbacks(delivery.timeout)
        val finished = delivery.finished
        delivery.finished = null
        finished?.invoke()
    }

    private inner class Delivery(val method: String, val args: Any?, var finished: (() -> Unit)?) {
        val timeout = Runnable {
            waiting.remove(this)
            Log.w(TAG, "Dart reminder broadcast timed out: $method")
            complete(this)
        }
    }

    private fun requestNotificationPermission(result: MethodChannel.Result) {
        val current = activity
        if (notices.notificationsAllowed()) {
            result.success(true)
        } else if (Build.VERSION.SDK_INT < 33) {
            result.success(openSettings("notifications"))
        } else if (current == null || current.isFinishing) {
            result.success(false)
        } else {
            permissionRequests.add(result)
            permissionActivity = current
            if (permissionRequests.size == 1) {
                try {
                    current.requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), NOTIFICATION_REQUEST)
                } catch (_: SecurityException) {
                    finishPermissionRequests(false)
                }
            }
        }
    }

    fun onPermissionResult(requestCode: Int, grantResults: IntArray) {
        if (requestCode != NOTIFICATION_REQUEST) return
        finishPermissionRequests(grantResults.firstOrNull() == PackageManager.PERMISSION_GRANTED)
        deliver("reconcile")
    }

    private fun finishPermissionRequests(granted: Boolean) {
        val results = permissionRequests.toList()
        permissionRequests.clear()
        permissionActivity = null
        results.forEach { it.success(granted) }
    }

    private fun openSettings(permission: String): Boolean {
        val current: Activity = activity ?: return false
        val details = Intent(
            Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
            Uri.fromParts("package", app.packageName, null),
        )
        val primary = when (permission) {
            "notifications" -> notificationSettings()
            "exactAlarms" -> Intent(
                if (Build.VERSION.SDK_INT >= 31) Settings.ACTION_REQUEST_SCHEDULE_EXACT_ALARM
                else Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                details.data,
            )
            "promotion" -> if (notices.promotionSupported()) {
                Intent(Settings.ACTION_APP_NOTIFICATION_PROMOTION_SETTINGS)
                    .putExtra(Settings.EXTRA_APP_PACKAGE, app.packageName)
            } else {
                notificationSettings()
            }
            else -> return false
        }
        if (start(current, primary)) return true
        // OEM 可能未提供对应设置页，回落到应用级入口，避免点按无反应。
        val fallback = when (permission) {
            "promotion" -> notificationSettings()
            "exactAlarms" -> details
            else -> return false
        }
        return start(current, fallback)
    }

    private fun notificationSettings() = Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS)
        .putExtra(Settings.EXTRA_APP_PACKAGE, app.packageName)

    private fun start(activity: Activity, intent: Intent): Boolean = try {
        activity.startActivity(intent)
        true
    } catch (_: ActivityNotFoundException) {
        false
    } catch (_: SecurityException) {
        false
    }

    private companion object {
        const val TAG = "ReminderHost"
        const val NOTIFICATION_REQUEST = 804
        const val BROADCAST_TIMEOUT_MILLIS = 8_000L
    }
}
