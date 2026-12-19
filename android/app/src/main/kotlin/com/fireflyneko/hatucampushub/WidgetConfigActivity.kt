package com.fireflyneko.hatucampushub

import android.app.Activity
import android.appwidget.AppWidgetManager
import android.content.Intent
import android.net.Uri
import android.os.Bundle

/**
 * 系统桌面添加或长按配置小组件入口：
 * 先以当前/默认配置完成首次渲染并回传 RESULT_OK（避免用户中途返回导致桌面取消放置），
 * 再拉起 MainActivity 直达对应实例的 Flutter 实时编辑页。
 */
class WidgetConfigActivity : Activity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        val appWidgetId = intent?.getIntExtra(
            AppWidgetManager.EXTRA_APPWIDGET_ID,
            AppWidgetManager.INVALID_APPWIDGET_ID,
        ) ?: AppWidgetManager.INVALID_APPWIDGET_ID

        if (appWidgetId == AppWidgetManager.INVALID_APPWIDGET_ID || appWidgetId <= 0) {
            setResult(RESULT_CANCELED)
            finish()
            return
        }

        val widgetKind = WidgetRenderer.resolveWidgetKind(this, appWidgetId)
        val current = WidgetStore.readPrefs(this, appWidgetId)
        if (current.widgetKind.isBlank()) {
            WidgetStore.savePrefs(this, appWidgetId, current.copy(widgetKind = widgetKind))
        }
        WidgetRenderer.renderById(this, appWidgetId, widgetKind)

        setResult(
            RESULT_OK,
            Intent().putExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, appWidgetId),
        )

        val launch = Intent(this, MainActivity::class.java).apply {
            action = OPEN_WIDGET_TARGET
            data = Uri.parse("hatucampushub://widget/configure/$appWidgetId")
            putExtra(EXTRA_WIDGET_TARGET_TYPE, "configure_widget")
            putExtra(EXTRA_WIDGET_APP_WIDGET_ID, appWidgetId)
            putExtra(EXTRA_WIDGET_KIND, widgetKind)
            addFlags(
                Intent.FLAG_ACTIVITY_NEW_TASK or
                    Intent.FLAG_ACTIVITY_CLEAR_TOP or
                    Intent.FLAG_ACTIVITY_SINGLE_TOP,
            )
        }
        startActivity(launch)
        finish()
    }
}
