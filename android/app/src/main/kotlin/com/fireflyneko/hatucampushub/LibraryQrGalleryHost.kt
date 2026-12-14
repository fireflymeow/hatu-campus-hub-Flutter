package com.fireflyneko.hatucampushub

import android.Manifest
import android.content.ContentValues
import android.content.pm.ApplicationInfo
import android.content.pm.PackageManager
import android.media.MediaScannerConnection
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.os.Handler
import android.os.Looper
import android.provider.MediaStore
import android.util.Log
import androidx.core.content.ContextCompat
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.StandardMethodCodec
import java.io.File
import java.util.UUID
import java.util.concurrent.ConcurrentHashMap

internal class LibraryQrGalleryHost(private val app: HatuApplication) {
    private sealed interface PendingRecord {
        data class MediaStoreEntry(val uri: Uri) : PendingRecord
        data class LegacyFile(val staging: File, val target: File) : PendingRecord
    }

    private val main = Handler(Looper.getMainLooper())
    private val pending = ConcurrentHashMap<String, PendingRecord>()
    private var activity: MainActivity? = null
    private val permissionRequests = mutableListOf<MethodChannel.Result>()
    private var permissionActivity: MainActivity? = null

    fun bind(engine: FlutterEngine) {
        val messenger = engine.dartExecutor.binaryMessenger
        val channel = MethodChannel(
            messenger,
            CHANNEL_NAME,
            StandardMethodCodec.INSTANCE,
            messenger.makeBackgroundTaskQueue(),
        )
        engine.addEngineLifecycleListener(object : FlutterEngine.EngineLifecycleListener {
            override fun onPreEngineRestart() = cleanupAllPending()
            override fun onEngineWillDestroy() = cleanupAllPending()
        })
        channel.setMethodCallHandler { call, result ->
            try {
                when (call.method) {
                    "requestStoragePermission" -> main.post {
                        try {
                            requestStoragePermission(result)
                        } catch (_: SecurityException) {
                            result.error("permission_denied", null, null)
                        } catch (error: Exception) {
                            logError("Library QR permission request failed", error)
                            result.error("gallery_failure", null, null)
                        }
                    }
                    "stageQr" -> {
                        val bytes = call.arguments as? ByteArray
                        if (bytes == null || bytes.isEmpty()) {
                            result.error("empty_qr", null, null)
                        } else {
                            stageQr(bytes, result)
                        }
                    }
                    "publishQr" -> {
                        val token = call.arguments as? String
                        if (token.isNullOrEmpty()) {
                            result.error("missing_token", null, null)
                        } else {
                            publishQr(token, result)
                        }
                    }
                    "removeQr" -> {
                        val token = call.arguments as? String
                        if (!token.isNullOrEmpty()) {
                            pending.remove(token)?.let(::deleteRecord)
                        }
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            } catch (_: SecurityException) {
                result.error("permission_denied", null, null)
            } catch (error: Exception) {
                logError("Library QR gallery method failed: ${call.method}", error)
                result.error("gallery_failure", null, null)
            }
        }
    }

    fun attach(activity: MainActivity) {
        this.activity = activity
    }

    fun detach(activity: MainActivity) {
        if (this.activity !== activity) {
            if (permissionActivity === activity && !activity.isChangingConfigurations) {
                finishPermissionRequests(false)
            }
            return
        }
        this.activity = null
        if (!activity.isChangingConfigurations) finishPermissionRequests(false)
    }

    fun onPermissionResult(requestCode: Int, grantResults: IntArray) {
        if (requestCode != STORAGE_REQUEST) return
        finishPermissionRequests(grantResults.firstOrNull() == PackageManager.PERMISSION_GRANTED)
    }

    private fun hasLegacyStoragePermission(): Boolean =
        Build.VERSION.SDK_INT >= 29 ||
            ContextCompat.checkSelfPermission(
                app,
                Manifest.permission.WRITE_EXTERNAL_STORAGE,
            ) == PackageManager.PERMISSION_GRANTED

    private fun requestStoragePermission(result: MethodChannel.Result) {
        if (hasLegacyStoragePermission()) {
            result.success(true)
            return
        }
        val current = activity
        if (current == null || current.isFinishing) {
            result.success(false)
            return
        }
        permissionRequests.add(result)
        permissionActivity = current
        if (permissionRequests.size == 1) {
            try {
                current.requestPermissions(
                    arrayOf(Manifest.permission.WRITE_EXTERNAL_STORAGE),
                    STORAGE_REQUEST,
                )
            } catch (error: Throwable) {
                // 任何异常都必须在这里答复并移出列表，冒泡出去会和后续 onPermissionResult
                // 抢答同一个 Result，或让等待中的请求永远不回调。
                logError("Library QR legacy storage permission request failed", error)
                finishPermissionRequests(false)
            }
        }
    }

    private fun finishPermissionRequests(granted: Boolean) {
        val results = permissionRequests.toList()
        permissionRequests.clear()
        permissionActivity = null
        results.forEach { it.success(granted) }
    }

    private fun stageQr(bytes: ByteArray, result: MethodChannel.Result) {
        if (bytes.size > MAX_QR_BYTES) {
            result.error("qr_too_large", null, null)
            return
        }
        if (!isValidPng(bytes)) {
            result.error("invalid_qr_image", null, null)
            return
        }
        val token = UUID.randomUUID().toString()
        val fileName = "library_qr_$token.png"
        if (Build.VERSION.SDK_INT >= 29) {
            val resolver = app.contentResolver
            val values = ContentValues().apply {
                put(MediaStore.Images.Media.DISPLAY_NAME, fileName)
                put(MediaStore.Images.Media.MIME_TYPE, MIME_PNG)
                put(MediaStore.Images.Media.RELATIVE_PATH, GALLERY_SUBDIR)
                put(MediaStore.Images.Media.IS_PENDING, 1)
                // 进程在发布前被杀时，系统按到期时间回收孤立的 pending 行。
                put(
                    MediaStore.Images.Media.DATE_EXPIRES,
                    System.currentTimeMillis() / 1000 + PENDING_EXPIRY_SECONDS,
                )
            }
            val uri = resolver.insert(MediaStore.Images.Media.EXTERNAL_CONTENT_URI, values)
            if (uri == null) {
                result.error("stage_failed", null, null)
                return
            }
            try {
                val stream = checkNotNull(resolver.openOutputStream(uri, "w"))
                stream.use { out ->
                    out.write(bytes)
                    out.flush()
                }
                pending[token] = PendingRecord.MediaStoreEntry(uri)
                result.success(token)
            } catch (error: Exception) {
                runCatching { resolver.delete(uri, null, null) }
                throw error
            }
        } else {
            if (!hasLegacyStoragePermission()) {
                result.error("permission_denied", null, null)
                return
            }
            @Suppress("DEPRECATION")
            val directory = File(
                Environment.getExternalStoragePublicDirectory(Environment.DIRECTORY_PICTURES),
                ALBUM_NAME,
            )
            check(directory.isDirectory || directory.mkdirs()) { "Unable to create gallery directory" }
            val staging = File(directory, ".$fileName.tmp")
            val target = File(directory, fileName)
            try {
                staging.outputStream().use { out ->
                    out.write(bytes)
                    out.flush()
                }
                check(staging.length() == bytes.size.toLong()) { "Incomplete QR image write" }
                pending[token] = PendingRecord.LegacyFile(staging, target)
                result.success(token)
            } catch (error: Exception) {
                runCatching { staging.delete() }
                throw error
            }
        }
    }

    private fun publishQr(token: String, result: MethodChannel.Result) {
        val record = pending.remove(token)
        if (record == null) {
            result.error("unknown_token", null, null)
            return
        }
        try {
            when (record) {
                is PendingRecord.MediaStoreEntry -> {
                    if (Build.VERSION.SDK_INT < 29) {
                        deleteRecord(record)
                        result.error("publish_failed", null, null)
                        return
                    }
                    val resolver = app.contentResolver
                    val updated = resolver.update(
                        record.uri,
                        ContentValues().apply { put(MediaStore.Images.Media.IS_PENDING, 0) },
                        null,
                        null,
                    )
                    check(updated == 1) { "MediaStore publish failed" }
                    result.success(true)
                }
                is PendingRecord.LegacyFile -> {
                    check(record.staging.exists() && record.staging.length() > 0) { "Staged QR missing" }
                    check(record.staging.renameTo(record.target)) { "Failed to publish QR file" }
                    check(record.target.length() > 0) { "Published QR file is empty" }
                    MediaScannerConnection.scanFile(
                        app,
                        arrayOf(record.target.absolutePath),
                        arrayOf(MIME_PNG),
                        null,
                    )
                    result.success(true)
                }
            }
        } catch (error: Exception) {
            deleteRecord(record)
            throw error
        }
    }

    private fun deleteRecord(record: PendingRecord) {
        when (record) {
            is PendingRecord.MediaStoreEntry ->
                runCatching { app.contentResolver.delete(record.uri, null, null) }
            is PendingRecord.LegacyFile -> {
                runCatching { if (record.staging.exists()) record.staging.delete() }
                runCatching { if (record.target.exists()) record.target.delete() }
            }
        }
    }

    private fun cleanupAllPending() {
        val entries = pending.values.toList()
        pending.clear()
        entries.forEach(::deleteRecord)
    }

    private fun isValidPng(bytes: ByteArray): Boolean {
        if (bytes.size < PNG_SIGNATURE.size) return false
        for (index in PNG_SIGNATURE.indices) {
            if (bytes[index] != PNG_SIGNATURE[index]) return false
        }
        return true
    }

    private fun isDebuggable(): Boolean =
        (app.applicationInfo.flags and ApplicationInfo.FLAG_DEBUGGABLE) != 0

    private fun logError(message: String, error: Throwable) {
        if (isDebuggable()) {
            Log.e(TAG, message, error)
        } else {
            Log.e(TAG, "$message (${error::class.java.simpleName})")
        }
    }

    private companion object {
        const val TAG = "LibraryQrGalleryHost"
        const val CHANNEL_NAME = "hatucampushub/library_qr_gallery"
        const val MIME_PNG = "image/png"
        const val ALBUM_NAME = "湖应通"
        const val GALLERY_SUBDIR = "Pictures/湖应通"
        const val STORAGE_REQUEST = 805
        const val PENDING_EXPIRY_SECONDS = 24 * 60 * 60L
        const val MAX_QR_BYTES = 8 * 1024 * 1024
        val PNG_SIGNATURE = byteArrayOf(
            0x89.toByte(),
            0x50,
            0x4E,
            0x47,
            0x0D,
            0x0A,
            0x1A,
            0x0A,
        )
    }
}
