package com.fireflyneko.hatucampushub

import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.Path
import android.graphics.Rect
import android.graphics.RectF
import kotlin.math.max
import kotlin.math.min
import kotlin.math.roundToInt
import kotlin.math.sqrt

/**
 * 离屏绘制桌面小组件圆角卡片背景（支持跟随主题 / 纯色 / 相册背景图与可读性遮罩），
 * 严格控制总像素规模避免超过 Binder IPC 限制。
 */
internal object WidgetBackdropRenderer {
    // 单张背景 Bitmap 严格控制在 <= 42,000 像素（<= 168 KB ARGB_8888），与网格叠加合计 < 850 KB。
    private const val MAX_TOTAL_PIXELS = 42_000
    private const val MAX_DECODE_PIXELS = 2_000_000L

    fun render(
        context: Context,
        widthPx: Int,
        heightPx: Int,
        cornerRadiusPx: Float,
        surfaceColor: Int,
        backgroundMode: String = WidgetInstancePrefs.BG_MODE_THEME,
        customBackgroundColor: Int = WidgetInstancePrefs.DEFAULT_CUSTOM_BG_COLOR,
        alpha: Float = 0.96f,
        scrimAlpha: Float = 0.0f,
        isDark: Boolean = false,
        backgroundImagePath: String? = null,
    ): Bitmap {
        val rawW = max(96, widthPx)
        val rawH = max(96, heightPx)
        val totalPixels = rawW.toLong() * rawH.toLong()
        val scale = if (totalPixels > MAX_TOTAL_PIXELS) {
            sqrt(MAX_TOTAL_PIXELS.toDouble() / totalPixels.toDouble()).toFloat()
        } else {
            1f
        }
        val w = max(64, (rawW * scale).roundToInt())
        val h = max(64, (rawH * scale).roundToInt())
        val radius = (cornerRadiusPx * scale).coerceIn(0f, min(w, h) / 2f)

        val bitmap = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(bitmap)
        val rect = RectF(0f, 0f, w.toFloat(), h.toFloat())
        val clipPath = Path().apply {
            addRoundRect(rect, radius, radius, Path.Direction.CW)
        }
        canvas.save()
        canvas.clipPath(clipPath)

        val clampedAlpha = (alpha.coerceIn(0.0f, 1.0f) * 255f).roundToInt()
        val effectiveBgColor = when (backgroundMode) {
            WidgetInstancePrefs.BG_MODE_COLOR -> customBackgroundColor
            else -> surfaceColor
        }

        val safeImagePath = if (backgroundMode == WidgetInstancePrefs.BG_MODE_IMAGE) {
            WidgetStore.sanitizeBackgroundPath(context, backgroundImagePath)
        } else {
            null
        }
        val drewImage = safeImagePath != null &&
            drawCenterCropImage(context, canvas, safeImagePath, w, h, clampedAlpha)

        if (!drewImage) {
            val fillPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                color = Color.argb(
                    clampedAlpha,
                    Color.red(effectiveBgColor),
                    Color.green(effectiveBgColor),
                    Color.blue(effectiveBgColor),
                )
                style = Paint.Style.FILL
            }
            canvas.drawRect(rect, fillPaint)
        }

        // 可读性遮罩（提升图片或鲜艳纯色背景上的文字对比度）
        val clampedScrim = (scrimAlpha.coerceIn(0.0f, 0.75f) * 255f).roundToInt()
        if (clampedScrim > 0) {
            val scrimColor = if (isDark || drewImage) Color.BLACK else Color.WHITE
            val scrimPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                color = Color.argb(
                    clampedScrim,
                    Color.red(scrimColor),
                    Color.green(scrimColor),
                    Color.blue(scrimColor),
                )
                style = Paint.Style.FILL
            }
            canvas.drawRect(rect, scrimPaint)
        }

        // 极细柔和内高光描边，确保深浅壁纸下卡片边缘清晰（全透明时不画边框）
        if (clampedAlpha > 16 || clampedScrim > 16) {
            val strokePaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                style = Paint.Style.STROKE
                strokeWidth = max(1f, 1.15f * scale)
                color = if (isDark || drewImage) 0x24FFFFFF else 0x14000000
            }
            val inset = strokePaint.strokeWidth / 2f
            canvas.drawRoundRect(
                RectF(inset, inset, w - inset, h - inset),
                max(0f, radius - inset),
                max(0f, radius - inset),
                strokePaint,
            )
        }
        canvas.restore()
        return bitmap
    }

    /**
     * 判断最终背景是否偏暗，用于在未设置自定义文字色时自动选择高对比度文字颜色。
     */
    fun isDarkBackdrop(
        prefs: WidgetInstancePrefs,
        systemDark: Boolean,
    ): Boolean = when (prefs.backgroundMode) {
        WidgetInstancePrefs.BG_MODE_COLOR -> {
            if (prefs.backgroundAlpha < 0.25f) {
                systemDark
            } else {
                isDarkColor(prefs.customBackgroundColor)
            }
        }
        WidgetInstancePrefs.BG_MODE_IMAGE -> {
            if (!prefs.backgroundImagePath.isNullOrBlank()) true else systemDark
        }
        else -> systemDark
    }

    fun isDarkColor(color: Int): Boolean {
        val r = Color.red(color) / 255.0
        val g = Color.green(color) / 255.0
        val b = Color.blue(color) / 255.0
        val luminance = 0.2126 * r + 0.7152 * g + 0.0722 * b
        return luminance < 0.52
    }

    private fun drawCenterCropImage(
        context: Context,
        canvas: Canvas,
        path: String,
        targetW: Int,
        targetH: Int,
        alpha: Int,
    ): Boolean {
        val safePath = WidgetStore.sanitizeBackgroundPath(context, path) ?: return false
        val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        BitmapFactory.decodeFile(safePath, bounds)
        if (bounds.outWidth <= 0 || bounds.outHeight <= 0) return false

        var sample = 1
        while (sample < (1 shl 20)) {
            val sampledW = max(1L, bounds.outWidth.toLong() / sample)
            val sampledH = max(1L, bounds.outHeight.toLong() / sample)
            val canHalveForCrop = bounds.outWidth.toLong() / sample > targetW * 2L &&
                bounds.outHeight.toLong() / sample > targetH * 2L
            val exceedsPixelBudget = sampledW * sampledH > MAX_DECODE_PIXELS
            if (!canHalveForCrop && !exceedsPixelBudget) break
            sample *= 2
        }
        val decoded = runCatching {
            BitmapFactory.decodeFile(safePath, BitmapFactory.Options().apply { inSampleSize = sample })
        }.getOrNull() ?: return false

        try {
            val srcW = decoded.width.toFloat()
            val srcH = decoded.height.toFloat()
            val targetRatio = targetW.toFloat() / targetH.toFloat()
            val srcRatio = srcW / srcH
            val srcRect = if (srcRatio > targetRatio) {
                val cropW = (srcH * targetRatio).roundToInt()
                val left = ((decoded.width - cropW) / 2).coerceAtLeast(0)
                Rect(left, 0, left + cropW, decoded.height)
            } else {
                val cropH = (srcW / targetRatio).roundToInt()
                val top = ((decoded.height - cropH) / 2).coerceAtLeast(0)
                Rect(0, top, decoded.width, top + cropH)
            }
            val paint = Paint(Paint.ANTI_ALIAS_FLAG or Paint.FILTER_BITMAP_FLAG).apply {
                this.alpha = alpha
            }
            canvas.drawBitmap(decoded, srcRect, Rect(0, 0, targetW, targetH), paint)
            return true
        } finally {
            decoded.recycle()
        }
    }
}
