package com.fireflyneko.hatucampushub

import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Bundle
import android.util.Log

internal const val ACTION_TOGGLE_SCHEDULE = "com.fireflyneko.hatucampushub.WIDGET_TOGGLE_SCHEDULE"
internal const val ACTION_WEEK_OFFSET = "com.fireflyneko.hatucampushub.WIDGET_WEEK_OFFSET"
internal const val ACTION_REFRESH_WIDGETS = "com.fireflyneko.hatucampushub.WIDGET_REFRESH"
internal const val EXTRA_WEEK_DELTA = "widget_week_delta"
internal const val EXTRA_WEEK_RESET = "widget_week_reset"

class NextCourseWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(context: Context, appWidgetManager: AppWidgetManager, appWidgetIds: IntArray) {
        val snapshot = WidgetStore.loadSnapshot(context)
        for (id in appWidgetIds) {
            WidgetRenderer.renderNextCourse(context, appWidgetManager, id, snapshot)
        }
        WidgetAlarms.reschedule(context)
    }

    override fun onAppWidgetOptionsChanged(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetId: Int,
        newOptions: Bundle,
    ) {
        WidgetRenderer.renderNextCourse(context, appWidgetManager, appWidgetId)
    }

    override fun onEnabled(context: Context) {
        WidgetAlarms.reschedule(context)
    }

    override fun onDeleted(context: Context, appWidgetIds: IntArray) {
        for (id in appWidgetIds) WidgetStore.clearPrefs(context, id)
        WidgetAlarms.reschedule(context)
    }

    override fun onDisabled(context: Context) {
        WidgetAlarms.reschedule(context)
    }
}

class TodayHubWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(context: Context, appWidgetManager: AppWidgetManager, appWidgetIds: IntArray) {
        val snapshot = WidgetStore.loadSnapshot(context)
        for (id in appWidgetIds) {
            WidgetRenderer.renderTodayHub(context, appWidgetManager, id, snapshot)
        }
        WidgetAlarms.reschedule(context)
    }

    override fun onAppWidgetOptionsChanged(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetId: Int,
        newOptions: Bundle,
    ) {
        WidgetRenderer.renderTodayHub(context, appWidgetManager, appWidgetId)
    }

    override fun onEnabled(context: Context) {
        WidgetAlarms.reschedule(context)
    }

    override fun onDeleted(context: Context, appWidgetIds: IntArray) {
        for (id in appWidgetIds) WidgetStore.clearPrefs(context, id)
        WidgetAlarms.reschedule(context)
    }

    override fun onDisabled(context: Context) {
        WidgetAlarms.reschedule(context)
    }
}

class WeekGridWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(context: Context, appWidgetManager: AppWidgetManager, appWidgetIds: IntArray) {
        val snapshot = WidgetStore.loadSnapshot(context)
        for (id in appWidgetIds) {
            WidgetRenderer.renderWeekGrid(context, appWidgetManager, id, snapshot)
        }
        WidgetAlarms.reschedule(context)
    }

    override fun onAppWidgetOptionsChanged(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetId: Int,
        newOptions: Bundle,
    ) {
        WidgetRenderer.renderWeekGrid(context, appWidgetManager, appWidgetId)
    }

    override fun onEnabled(context: Context) {
        WidgetAlarms.reschedule(context)
    }

    override fun onDeleted(context: Context, appWidgetIds: IntArray) {
        for (id in appWidgetIds) WidgetStore.clearPrefs(context, id)
        WidgetAlarms.reschedule(context)
    }

    override fun onDisabled(context: Context) {
        WidgetAlarms.reschedule(context)
    }
}

class WidgetActionReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        when (intent.action) {
            WidgetAlarms.ACTION_WIDGET_TICK -> {
                WidgetRenderer.refreshAllFromStore(context)
            }
            ACTION_WEEK_OFFSET -> {
                val appWidgetId = intent.getIntExtra(
                    AppWidgetManager.EXTRA_APPWIDGET_ID,
                    AppWidgetManager.INVALID_APPWIDGET_ID,
                )
                if (appWidgetId == AppWidgetManager.INVALID_APPWIDGET_ID) return
                val delta = intent.getIntExtra(EXTRA_WEEK_DELTA, 0)
                val reset = intent.getBooleanExtra(EXTRA_WEEK_RESET, false)
                WidgetStore.updateWeekOffset(context, appWidgetId, delta = delta, reset = reset)
                WidgetRenderer.renderWeekGrid(
                    context,
                    AppWidgetManager.getInstance(context),
                    appWidgetId,
                )
            }
            ACTION_TOGGLE_SCHEDULE -> {
                val accountKey = intent.getStringExtra(EXTRA_WIDGET_ACCOUNT_KEY)
                    ?.takeIf(String::isNotBlank) ?: return
                val taskId = intent.getStringExtra(EXTRA_WIDGET_TASK_ID)
                    ?.takeIf(String::isNotBlank) ?: return
                val dateText = intent.getStringExtra(EXTRA_WIDGET_DATE_TEXT)
                // 先在本地快照做乐观更新并立即重绘桌面，再异步通知 Dart 落盘。
                WidgetStore.optimisticToggleSchedule(context, accountKey, taskId)
                WidgetRenderer.refreshAllFromStore(context)
                forwardToDart(
                    context = context,
                    method = "toggleScheduleTask",
                    args = mapOf(
                        "accountKey" to accountKey,
                        "taskId" to taskId,
                        "dateText" to dateText,
                    ),
                    pending = goAsync(),
                )
            }
            ACTION_REFRESH_WIDGETS -> {
                WidgetRenderer.refreshAllFromStore(context)
                forwardToDart(
                    context = context,
                    method = "refreshWidgets",
                    args = null,
                    pending = goAsync(),
                )
            }
        }
    }

    private fun forwardToDart(
        context: Context,
        method: String,
        args: Any?,
        pending: PendingResult,
    ) {
        try {
            (context.applicationContext as HatuApplication)
                .widgetHost
                .deliver(method, args, pending::finish)
        } catch (error: Exception) {
            Log.e(TAG, "Unable to dispatch widget action to Dart: $method", error)
            pending.finish()
        }
    }

    private companion object {
        const val TAG = "WidgetActionReceiver"
    }
}
