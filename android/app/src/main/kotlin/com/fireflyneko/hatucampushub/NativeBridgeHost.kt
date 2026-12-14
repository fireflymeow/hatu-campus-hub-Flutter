package com.fireflyneko.hatucampushub

import android.Manifest
import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.ClipboardManager
import android.content.ContentResolver
import android.content.Intent
import android.content.pm.ApplicationInfo
import android.content.pm.PackageManager
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.ImageDecoder
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.provider.OpenableColumns
import android.speech.RecognitionListener
import android.speech.RecognizerIntent
import android.speech.SpeechRecognizer
import android.util.Base64
import android.util.Log
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.StandardMethodCodec
import java.io.ByteArrayOutputStream
import java.io.File
import java.io.RandomAccessFile
import java.nio.ByteBuffer
import java.nio.charset.CharacterCodingException
import java.nio.charset.Charset
import java.nio.charset.CodingErrorAction
import java.util.UUID
import java.util.concurrent.Executors

internal class NativeBridgeHost(private val app: HatuApplication) {
    private val main = Handler(Looper.getMainLooper())
    private val io = Executors.newSingleThreadExecutor()
    private var channel: MethodChannel? = null
    private var activity: MainActivity? = null
    private var pendingAvatarResult: MethodChannel.Result? = null
    private var pendingFontResult: MethodChannel.Result? = null
    private var pendingPluginFileResult: MethodChannel.Result? = null
    private var pendingSoulFileResult: MethodChannel.Result? = null
    private var pendingMemoryBackupResult: MethodChannel.Result? = null
    private var pendingSaveFileResult: MethodChannel.Result? = null
    private var pendingSaveFileBytes: ByteArray? = null
    private var pendingAiFileResult: MethodChannel.Result? = null
    private var pendingAiImageResult: MethodChannel.Result? = null
    private var pendingAiImageForAvatar = false
    private val micPermissionRequests = mutableListOf<MethodChannel.Result>()
    private var micPermissionActivity: MainActivity? = null
    private var speechRecognizer: SpeechRecognizer? = null
    private var speechSessionToken: Long = 0L
    private var speechFinalSent: Boolean = false
    private var pendingSpeechIntentResult: Boolean = false
    private var shareReady = false
    private val waitingShares = ArrayDeque<Map<String, Any?>>()

    fun bind(engine: FlutterEngine) {
        val messenger = engine.dartExecutor.binaryMessenger
        val boundChannel = MethodChannel(
            messenger,
            CHANNEL_NAME,
            StandardMethodCodec.INSTANCE,
            messenger.makeBackgroundTaskQueue(),
        )
        channel = boundChannel
        engine.addEngineLifecycleListener(object : FlutterEngine.EngineLifecycleListener {
            override fun onPreEngineRestart() {
                main.post {
                    shareReady = false
                    cancelPending()
                }
            }

            override fun onEngineWillDestroy() {
                main.post {
                    shareReady = false
                    cancelPending()
                    channel = null
                }
            }
        })
        boundChannel.setMethodCallHandler { call, result ->
            try {
                when (call.method) {
                    "pickAvatarImage" -> main.post { startPickAvatar(result) }
                    "pickAiFiles" -> main.post { startPickAiFiles(result) }
                    "pickAiImage" -> main.post { startPickAiImage(result) }
                    "pickAssistantAvatar" -> main.post { startPickAiImage(result, forAvatar = true) }
                    "readClipboardAvatar" -> io.execute { readClipboardAvatar(result) }
                    "pickFontFile" -> main.post { startPickFont(result) }
                    "pickPluginFile" -> main.post { startPickPluginFile(result) }
                    "pickSoulFile" -> main.post { startPickSoulFile(result) }
                    "pickMemoryBackupFile" -> main.post { startPickMemoryBackup(result) }
                    "saveTextFile" -> {
                        val args = call.arguments as? Map<*, *>
                        val fileName = args?.get("fileName") as? String ?: "export.txt"
                        val content = args?.get("content") as? String ?: ""
                        main.post { startSaveFile(fileName, "text/plain", content.toByteArray(Charsets.UTF_8), result) }
                    }
                    "saveBackupFile" -> {
                        val args = call.arguments as? Map<*, *>
                        val fileName = args?.get("fileName") as? String ?: "memory.hatubackup"
                        val content = args?.get("content") as? String ?: ""
                        main.post { startSaveFile(fileName, "application/octet-stream", content.toByteArray(Charsets.UTF_8), result) }
                    }
                    "savePngFile" -> {
                        val args = call.arguments as? Map<*, *>
                        val fileName = args?.get("fileName") as? String ?: "diagram.png"
                        val bytes = args?.get("bytes") as? ByteArray
                        if (bytes == null || bytes.isEmpty()) {
                            main.post { result.success(false) }
                        } else {
                            main.post { startSaveFile(fileName, "image/png", bytes, result) }
                        }
                    }
                    "listSystemFonts" -> io.execute { listSystemFonts(result) }
                    "listSupportedAbis" -> main.post { result.success(Build.SUPPORTED_ABIS.toList()) }
                    "getDeviceDiagnostics" -> main.post { result.success(deviceDiagnostics()) }
                    "launchPackage" -> {
                        val pkg = call.arguments as? String
                        if (pkg.isNullOrBlank()) {
                            main.post { result.success(false) }
                        } else {
                            main.post { result.success(launchPackage(pkg)) }
                        }
                    }
                    "requestMicrophonePermission" -> main.post { requestMicrophonePermission(result) }
                    "startSpeechRecognition" -> {
                        val args = call.arguments as? Map<*, *>
                        val locale = (args?.get("locale") as? String)?.trim().orEmpty().ifEmpty { "zh-CN" }
                        main.post { startSpeechRecognition(locale, result) }
                    }
                    "stopSpeechRecognition" -> main.post { stopSpeechRecognition(result) }
                    "cancelSpeechRecognition" -> main.post { cancelSpeechRecognition(result) }
                    "shareReady" -> main.post {
                        shareReady = true
                        result.success(null)
                        while (waitingShares.isNotEmpty()) {
                            sendShareToDart(waitingShares.removeFirst())
                        }
                    }
                    else -> main.post { result.notImplemented() }
                }
            } catch (error: Exception) {
                logError("NativeBridge call failed: ${call.method}", error)
                main.post { result.error("native_bridge_error", errorMessage(error), null) }
            }
        }
    }

    fun attach(activity: MainActivity) {
        this.activity = activity
    }

    fun detach(activity: MainActivity) {
        if (this.activity !== activity) {
            // 新实例先 attach 时旧实例的 detach 会被忽略，仍须结束它发起的权限请求。
            if (micPermissionActivity === activity && !activity.isChangingConfigurations) {
                finishMicPermissionRequests(false)
            }
            return
        }
        this.activity = null
        if (!activity.isChangingConfigurations) {
            cancelPending()
        }
    }

    fun onPermissionResult(requestCode: Int, grantResults: IntArray) {
        if (requestCode != REQUEST_RECORD_AUDIO) return
        val granted = grantResults.firstOrNull() == PackageManager.PERMISSION_GRANTED ||
            hasRecordAudioPermission()
        finishMicPermissionRequests(granted)
    }

    fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?): Boolean {
        return when (requestCode) {
            REQUEST_AVATAR -> {
                val result = pendingAvatarResult
                pendingAvatarResult = null
                if (result == null) return true
                val uri = if (resultCode == Activity.RESULT_OK) data?.data else null
                if (uri == null) {
                    result.success(null)
                } else {
                    io.execute { copyAvatar(uri, result) }
                }
                true
            }
            REQUEST_FONT -> {
                val result = pendingFontResult
                pendingFontResult = null
                if (result == null) return true
                val uri = if (resultCode == Activity.RESULT_OK) data?.data else null
                if (uri == null) {
                    result.success(null)
                } else {
                    io.execute { copyFont(uri, result) }
                }
                true
            }
            REQUEST_PLUGIN_FILE -> {
                val result = pendingPluginFileResult
                pendingPluginFileResult = null
                if (result == null) return true
                val uri = if (resultCode == Activity.RESULT_OK) data?.data else null
                if (uri == null) {
                    result.success(null)
                } else {
                    io.execute { readPluginText(uri, result) }
                }
                true
            }
            REQUEST_SOUL_FILE -> {
                val result = pendingSoulFileResult
                pendingSoulFileResult = null
                if (result == null) return true
                val uri = if (resultCode == Activity.RESULT_OK) data?.data else null
                if (uri == null) {
                    result.success(null)
                } else {
                    io.execute { readSoulText(uri, result) }
                }
                true
            }
            REQUEST_MEMORY_BACKUP -> {
                val result = pendingMemoryBackupResult
                pendingMemoryBackupResult = null
                if (result == null) return true
                val uri = if (resultCode == Activity.RESULT_OK) data?.data else null
                if (uri == null) {
                    result.success(null)
                } else {
                    io.execute { readMemoryBackupText(uri, result) }
                }
                true
            }
            REQUEST_SAVE_FILE -> {
                val result = pendingSaveFileResult
                val content = pendingSaveFileBytes
                pendingSaveFileResult = null
                pendingSaveFileBytes = null
                if (result == null) return true
                val uri = if (resultCode == Activity.RESULT_OK) data?.data else null
                if (uri == null || content == null) {
                    result.success(false)
                } else {
                    io.execute { writeFileUri(uri, content, result) }
                }
                true
            }
            REQUEST_AI_FILES -> {
                val result = pendingAiFileResult ?: return true
                val uris = data?.clipData?.let { clips ->
                    List(clips.itemCount) { clips.getItemAt(it).uri }
                } ?: listOfNotNull(data?.data)
                if (resultCode != Activity.RESULT_OK || uris.isEmpty()) {
                    pendingAiFileResult = null
                    result.success(null)
                } else if (uris.size > 5) {
                    pendingAiFileResult = null
                    result.error("too_many_files", null, null)
                } else {
                    io.execute { copyAiFiles(uris, result) }
                }
                return true
            }
            REQUEST_AI_IMAGE -> {
                val result = pendingAiImageResult
                val forAvatar = pendingAiImageForAvatar
                pendingAiImageResult = null
                pendingAiImageForAvatar = false
                if (result == null) return true
                val uri = if (resultCode == Activity.RESULT_OK) data?.data else null
                if (uri == null) {
                    result.success(null)
                } else {
                    io.execute {
                        if (forAvatar) readAssistantAvatar(uri, result) else copyAiImage(uri, result)
                    }
                }
                true
            }
            REQUEST_SPEECH_INTENT -> {
                val active = pendingSpeechIntentResult
                pendingSpeechIntentResult = false
                if (!active) return true
                if (resultCode != Activity.RESULT_OK) {
                    emitSpeechEvent(mapOf("kind" to "error", "errorCode" to "cancelled"))
                    return true
                }
                val text = data
                    ?.getStringArrayListExtra(RecognizerIntent.EXTRA_RESULTS)
                    ?.firstOrNull()
                    ?.trim()
                    .orEmpty()
                if (text.isNotEmpty()) {
                    emitSpeechEvent(mapOf("kind" to "final", "text" to text))
                } else {
                    emitSpeechEvent(mapOf("kind" to "error", "errorCode" to "no_match"))
                }
                true
            }
            else -> false
        }
    }

    private fun cancelPending() {
        pendingAiFileResult?.success(null)
        pendingAiFileResult = null
        io.execute { File(app.cacheDir, "ai_document_input").listFiles()?.forEach { it.delete() } }
        pendingAvatarResult?.success(null)
        pendingAvatarResult = null
        pendingFontResult?.success(null)
        pendingFontResult = null
        pendingPluginFileResult?.success(null)
        pendingPluginFileResult = null
        pendingSoulFileResult?.success(null)
        pendingSoulFileResult = null
        pendingMemoryBackupResult?.success(null)
        pendingMemoryBackupResult = null
        pendingSaveFileResult?.success(false)
        pendingSaveFileResult = null
        pendingSaveFileBytes = null
        pendingAiImageResult?.success(null)
        pendingAiImageResult = null
        pendingAiImageForAvatar = false
        finishMicPermissionRequests(false)
        speechSessionToken++
        speechFinalSent = false
        pendingSpeechIntentResult = false
        destroySpeechRecognizer()
    }

    private fun hasRecordAudioPermission(): Boolean =
        ContextCompat.checkSelfPermission(app, Manifest.permission.RECORD_AUDIO) ==
            PackageManager.PERMISSION_GRANTED

    private fun requestMicrophonePermission(result: MethodChannel.Result) {
        if (hasRecordAudioPermission()) {
            result.success(true)
            return
        }
        val current = activity
        if (current == null || current.isFinishing) {
            result.success(false)
            return
        }
        micPermissionRequests.add(result)
        micPermissionActivity = current
        if (micPermissionRequests.size == 1) {
            try {
                ActivityCompat.requestPermissions(
                    current,
                    arrayOf(Manifest.permission.RECORD_AUDIO),
                    REQUEST_RECORD_AUDIO,
                )
            } catch (error: Throwable) {
                // 异常必须立即答复并清空队列，避免与后续 onPermissionResult 抢答同一个 Result。
                logError("Microphone permission request failed", error)
                finishMicPermissionRequests(false)
            }
        }
    }

    private fun finishMicPermissionRequests(granted: Boolean) {
        val results = micPermissionRequests.toList()
        micPermissionRequests.clear()
        micPermissionActivity = null
        results.forEach { it.success(granted) }
    }

    private fun startSpeechRecognition(locale: String, result: MethodChannel.Result) {
        if (!hasRecordAudioPermission()) {
            result.error("permission_denied", null, null)
            return
        }
        speechSessionToken++
        val token = speechSessionToken
        speechFinalSent = false
        pendingSpeechIntentResult = false
        destroySpeechRecognizer()

        if (!SpeechRecognizer.isRecognitionAvailable(app)) {
            startSpeechIntentFallback(locale, result)
            return
        }

        val recognizer = try {
            SpeechRecognizer.createSpeechRecognizer(app)
        } catch (error: Exception) {
            logWarn("Failed to create SpeechRecognizer, falling back to intent", error)
            startSpeechIntentFallback(locale, result)
            return
        }
        speechRecognizer = recognizer
        recognizer.setRecognitionListener(object : RecognitionListener {
            override fun onReadyForSpeech(params: Bundle?) {
                runOnMain {
                    if (token != speechSessionToken) return@runOnMain
                    emitSpeechEvent(mapOf("kind" to "ready"))
                }
            }

            override fun onBeginningOfSpeech() = Unit

            override fun onRmsChanged(rmsdB: Float) {
                runOnMain {
                    if (token != speechSessionToken || speechFinalSent) return@runOnMain
                    val normalized = ((rmsdB + 2f) / 12f).coerceIn(0f, 1f).toDouble()
                    emitSpeechEvent(mapOf("kind" to "rms", "rms" to normalized))
                }
            }

            override fun onBufferReceived(buffer: ByteArray?) = Unit

            override fun onEndOfSpeech() = Unit

            override fun onError(error: Int) {
                runOnMain {
                    if (token != speechSessionToken || speechFinalSent) return@runOnMain
                    speechFinalSent = true
                    destroySpeechRecognizer()
                    emitSpeechEvent(
                        mapOf(
                            "kind" to "error",
                            "errorCode" to mapSpeechErrorCode(error),
                        ),
                    )
                }
            }

            override fun onResults(results: Bundle?) {
                runOnMain {
                    if (token != speechSessionToken || speechFinalSent) return@runOnMain
                    speechFinalSent = true
                    val text = results
                        ?.getStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION)
                        ?.firstOrNull()
                        ?.trim()
                        .orEmpty()
                    destroySpeechRecognizer()
                    if (text.isNotEmpty()) {
                        emitSpeechEvent(mapOf("kind" to "final", "text" to text))
                    } else {
                        emitSpeechEvent(mapOf("kind" to "error", "errorCode" to "no_match"))
                    }
                }
            }

            override fun onPartialResults(partialResults: Bundle?) {
                runOnMain {
                    if (token != speechSessionToken || speechFinalSent) return@runOnMain
                    val text = partialResults
                        ?.getStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION)
                        ?.firstOrNull()
                        ?.trim()
                        .orEmpty()
                    if (text.isNotEmpty()) {
                        emitSpeechEvent(mapOf("kind" to "partial", "text" to text))
                    }
                }
            }

            override fun onEvent(eventType: Int, params: Bundle?) = Unit
        })

        val intent = Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH).apply {
            putExtra(RecognizerIntent.EXTRA_LANGUAGE_MODEL, RecognizerIntent.LANGUAGE_MODEL_FREE_FORM)
            putExtra(RecognizerIntent.EXTRA_LANGUAGE, locale)
            putExtra(RecognizerIntent.EXTRA_PARTIAL_RESULTS, true)
            putExtra(RecognizerIntent.EXTRA_MAX_RESULTS, 1)
            putExtra(RecognizerIntent.EXTRA_CALLING_PACKAGE, app.packageName)
        }
        try {
            recognizer.startListening(intent)
            result.success(true)
        } catch (_: SecurityException) {
            destroySpeechRecognizer()
            result.error("permission_denied", null, null)
        } catch (error: Exception) {
            logWarn("SpeechRecognizer.startListening failed, falling back to intent", error)
            destroySpeechRecognizer()
            startSpeechIntentFallback(locale, result)
        }
    }

    private fun startSpeechIntentFallback(locale: String, result: MethodChannel.Result) {
        val current = activity
        if (current == null || current.isFinishing) {
            result.error("speech_unavailable", null, null)
            return
        }
        val intent = Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH).apply {
            putExtra(RecognizerIntent.EXTRA_LANGUAGE_MODEL, RecognizerIntent.LANGUAGE_MODEL_FREE_FORM)
            putExtra(RecognizerIntent.EXTRA_LANGUAGE, locale)
            putExtra(RecognizerIntent.EXTRA_MAX_RESULTS, 1)
            putExtra(RecognizerIntent.EXTRA_CALLING_PACKAGE, app.packageName)
        }
        try {
            pendingSpeechIntentResult = true
            @Suppress("DEPRECATION")
            current.startActivityForResult(intent, REQUEST_SPEECH_INTENT)
            result.success(true)
        } catch (_: ActivityNotFoundException) {
            pendingSpeechIntentResult = false
            result.error("speech_unavailable", null, null)
        } catch (error: Exception) {
            pendingSpeechIntentResult = false
            logError("Failed to start fallback speech intent", error)
            result.error("speech_unavailable", errorMessage(error), null)
        }
    }

    private fun stopSpeechRecognition(result: MethodChannel.Result) {
        runCatching { speechRecognizer?.stopListening() }
        result.success(null)
    }

    private fun cancelSpeechRecognition(result: MethodChannel.Result) {
        speechSessionToken++
        speechFinalSent = false
        pendingSpeechIntentResult = false
        destroySpeechRecognizer()
        result.success(null)
    }

    private fun destroySpeechRecognizer() {
        val current = speechRecognizer ?: return
        speechRecognizer = null
        runCatching { current.cancel() }
        runCatching { current.destroy() }
    }

    private fun emitSpeechEvent(payload: Map<String, Any>) {
        runOnMain {
            val activeChannel = channel ?: return@runOnMain
            try {
                activeChannel.invokeMethod("onSpeechEvent", payload)
            } catch (error: Exception) {
                logWarn("Failed to dispatch onSpeechEvent", error)
            }
        }
    }

    private fun runOnMain(block: () -> Unit) {
        if (Looper.myLooper() == Looper.getMainLooper()) {
            block()
        } else {
            main.post(block)
        }
    }

    private fun mapSpeechErrorCode(error: Int): String = when (error) {
        SpeechRecognizer.ERROR_NO_MATCH -> "no_match"
        SpeechRecognizer.ERROR_SPEECH_TIMEOUT -> "timeout"
        SpeechRecognizer.ERROR_AUDIO -> "audio"
        SpeechRecognizer.ERROR_NETWORK,
        SpeechRecognizer.ERROR_NETWORK_TIMEOUT,
        SpeechRecognizer.ERROR_SERVER,
        ERROR_SERVER_DISCONNECTED -> "network"
        SpeechRecognizer.ERROR_RECOGNIZER_BUSY -> "busy"
        SpeechRecognizer.ERROR_INSUFFICIENT_PERMISSIONS -> "permission_denied"
        SpeechRecognizer.ERROR_CLIENT -> "client"
        else -> "unavailable"
    }

    private fun startPickAvatar(result: MethodChannel.Result) {
        val current = activity
        if (current == null || current.isFinishing) {
            result.success(null)
            return
        }
        pendingAvatarResult?.success(null)
        pendingAvatarResult = result
        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
            addCategory(Intent.CATEGORY_OPENABLE)
            type = "image/*"
        }
        try {
            @Suppress("DEPRECATION")
            current.startActivityForResult(intent, REQUEST_AVATAR)
        } catch (error: Exception) {
            logError("Failed to open image picker", error)
            pendingAvatarResult = null
            result.success(null)
        }
    }

    fun handleShareIntent(intent: Intent) {
        val rawText = intent.getCharSequenceExtra(Intent.EXTRA_TEXT)?.toString()?.trim().orEmpty()
        val text = truncateShareText(rawText)
        val allUris = shareUris(intent).distinct()
        val uris = allUris.take(MAX_SHARE_ITEMS)
        val excessCount = (allUris.size - uris.size).coerceAtLeast(0)
        if (text.isEmpty() && uris.isEmpty()) return
        io.execute {
            val files = mutableListOf<Map<String, Any?>>()
            var failedCount = 0
            var tooLargeCount = 0
            val dir = File(app.cacheDir, "ai_shared_input").apply { mkdirs() }
            val cutoff = System.currentTimeMillis() - MAX_AI_CACHE_AGE_MILLIS
            dir.listFiles()?.forEach { file ->
                if (file.isFile && file.lastModified() < cutoff) {
                    runCatching { file.delete() }
                }
            }
            for (uri in uris) {
                when (val copied = copySharedUri(uri, dir)) {
                    is SharedCopyResult.Success -> files.add(copied.file)
                    SharedCopyResult.TooLarge -> tooLargeCount++
                    SharedCopyResult.Failed -> failedCount++
                }
            }
            if (files.isEmpty() &&
                text.isEmpty() &&
                failedCount == 0 &&
                tooLargeCount == 0 &&
                excessCount == 0
            ) {
                return@execute
            }
            val payload = mapOf<String, Any?>(
                "text" to text,
                "files" to files,
                "failedCount" to failedCount,
                "tooLargeCount" to tooLargeCount,
                "excessCount" to excessCount,
            )
            main.post { deliverShare(payload) }
        }
    }

    @Suppress("DEPRECATION")
    private fun shareUris(intent: Intent): List<Uri> {
        if (intent.action == Intent.ACTION_SEND) {
            val uri = if (Build.VERSION.SDK_INT >= 33) {
                intent.getParcelableExtra(Intent.EXTRA_STREAM, Uri::class.java)
            } else {
                intent.getParcelableExtra(Intent.EXTRA_STREAM)
            }
            return listOfNotNull(uri)
        }
        if (intent.action != Intent.ACTION_SEND_MULTIPLE) return emptyList()
        val values = if (Build.VERSION.SDK_INT >= 33) {
            intent.getParcelableArrayListExtra(Intent.EXTRA_STREAM, Uri::class.java)
        } else {
            intent.getParcelableArrayListExtra(Intent.EXTRA_STREAM)
        }
        return values?.filterNotNull() ?: emptyList()
    }

    private fun copySharedUri(uri: Uri, dir: File): SharedCopyResult {
        if (uri.scheme != ContentResolver.SCHEME_CONTENT) {
            return SharedCopyResult.Failed
        }
        var target: File? = null
        try {
            val displayName = queryDisplayName(uri)?.trim()?.takeIf { it.isNotEmpty() }
            val mimeType = resolveSharedMimeType(uri, displayName)
            val maxBytes = if (mimeType.startsWith("image/")) {
                MAX_AI_IMAGE_BYTES
            } else {
                MAX_SHARED_DOCUMENT_BYTES
            }
            val suffix = UUID.randomUUID().toString().take(8)
            val extension = extensionForSharedMimeType(mimeType)
            val output = File(dir, "share_${System.currentTimeMillis()}_$suffix.$extension")
            target = output
            var total = 0L
            app.contentResolver.openInputStream(uri)?.use { input ->
                output.outputStream().use { out ->
                    val buffer = ByteArray(32 * 1024)
                    while (true) {
                        val read = input.read(buffer)
                        if (read <= 0) break
                        total += read
                        if (total > maxBytes) {
                            runCatching { output.delete() }
                            return SharedCopyResult.TooLarge
                        }
                        out.write(buffer, 0, read)
                    }
                    out.flush()
                }
            } ?: return SharedCopyResult.Failed
            if (total <= 0L) {
                runCatching { output.delete() }
                return SharedCopyResult.Failed
            }
            return SharedCopyResult.Success(
                mapOf(
                    "path" to output.absolutePath,
                    "mimeType" to mimeType,
                    "name" to (displayName ?: output.name),
                    "sizeBytes" to total,
                ),
            )
        } catch (error: Exception) {
            logWarn("Failed to copy shared content", error)
            target?.let { runCatching { it.delete() } }
            return SharedCopyResult.Failed
        }
    }

    private fun resolveSharedMimeType(uri: Uri, displayName: String?): String {
        val raw = app.contentResolver.getType(uri)?.trim()?.lowercase()
        if (!raw.isNullOrEmpty() && raw != "*/*") {
            return if (raw == "image/jpg") "image/jpeg" else raw
        }
        val lowerName = displayName?.lowercase().orEmpty()
        if (lowerName.endsWith(".png") || lowerName.endsWith(".webp") ||
            lowerName.endsWith(".gif") || lowerName.endsWith(".heic") ||
            lowerName.endsWith(".heif") || lowerName.endsWith(".jpg") ||
            lowerName.endsWith(".jpeg")
        ) {
            return resolveImageMimeType(uri, displayName)
        }
        return raw ?: "application/octet-stream"
    }

    private fun extensionForSharedMimeType(mimeType: String): String = when {
        mimeType.startsWith("image/") -> extensionForMimeType(mimeType)
        mimeType.contains("pdf") -> "pdf"
        mimeType.contains("wordprocessingml") -> "docx"
        mimeType.contains("spreadsheetml") -> "xlsx"
        mimeType.contains("presentationml") -> "pptx"
        mimeType == "application/msword" -> "doc"
        mimeType.contains("ms-excel") -> "xls"
        mimeType.contains("ms-powerpoint") -> "ppt"
        mimeType.contains("json") -> "json"
        mimeType.contains("csv") -> "csv"
        mimeType.contains("html") -> "html"
        mimeType.contains("markdown") -> "md"
        mimeType.startsWith("text/") -> "txt"
        else -> "bin"
    }

    private fun deliverShare(payload: Map<String, Any?>) {
        if (Looper.myLooper() != Looper.getMainLooper()) {
            main.post { deliverShare(payload) }
            return
        }
        if (!shareReady) {
            waitingShares.addLast(payload)
            return
        }
        sendShareToDart(payload)
    }

    private fun sendShareToDart(payload: Map<String, Any?>) {
        try {
            channel?.invokeMethod("onSystemShare", payload)
        } catch (error: Exception) {
            logWarn("Unable to deliver shared content", error)
        }
    }

    private sealed interface SharedCopyResult {
        data class Success(val file: Map<String, Any?>) : SharedCopyResult
        data object TooLarge : SharedCopyResult
        data object Failed : SharedCopyResult
    }

    private fun startPickAiFiles(result: MethodChannel.Result) {
        val current = activity
        if (current == null || pendingAiFileResult != null) {
            result.success(null)
            return
        }
        pendingAiFileResult = result
        try {
            current.startActivityForResult(Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                addCategory(Intent.CATEGORY_OPENABLE)
                type = "*/*"
                putExtra(Intent.EXTRA_ALLOW_MULTIPLE, true)
            }, REQUEST_AI_FILES)
        } catch (error: Exception) {
            pendingAiFileResult = null
            result.error("picker_failed", null, null)
        }
    }

    private fun copyAiFiles(uris: List<Uri>, result: MethodChannel.Result) {
        val copied = mutableListOf<File>()
        try {
            val dir = File(app.cacheDir, "ai_document_input").apply { mkdirs() }
            val cutoff = System.currentTimeMillis() - MAX_AI_CACHE_AGE_MILLIS
            dir.listFiles()?.forEach { file ->
                if (file.isFile && file.lastModified() < cutoff) {
                    runCatching { file.delete() }
                }
            }
            val buffer = ByteArray(32 * 1024)
            val files = uris.map { uri ->
                check(uri.scheme == ContentResolver.SCHEME_CONTENT) { "invalid_uri_scheme" }
                val name = queryDisplayName(uri) ?: "document"
                val target = File.createTempFile("document_", ".tmp", dir).also { copied.add(it) }
                var size = 0
                val input = app.contentResolver.openInputStream(uri) ?: error("missing_stream")
                input.use {
                    target.outputStream().use { output ->
                        while (true) {
                            val read = input.read(buffer)
                            if (read < 0) break
                            size += read
                            check(size <= 20 * 1024 * 1024) { "file_too_large" }
                            output.write(buffer, 0, read)
                        }
                    }
                }
                mapOf("name" to name, "path" to target.absolutePath, "sizeBytes" to size)
            }
            main.post {
                if (pendingAiFileResult === result) {
                    pendingAiFileResult = null
                    result.success(files)
                } else {
                    io.execute { copied.forEach { it.delete() } }
                }
            }
        } catch (error: Exception) {
            copied.forEach { it.delete() }
            main.post {
                if (pendingAiFileResult === result) {
                    pendingAiFileResult = null
                    result.error(if (error.message == "file_too_large") "file_too_large" else "copy_failed", null, null)
                }
            }
        }
    }

    private fun startPickAiImage(result: MethodChannel.Result, forAvatar: Boolean = false) {
        val current = activity
        if (current == null || current.isFinishing) {
            result.success(null)
            return
        }
        pendingAiImageResult?.success(null)
        pendingAiImageResult = result
        pendingAiImageForAvatar = forAvatar
        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
            addCategory(Intent.CATEGORY_OPENABLE)
            type = "image/*"
        }
        try {
            @Suppress("DEPRECATION")
            current.startActivityForResult(intent, REQUEST_AI_IMAGE)
        } catch (error: Exception) {
            logError("Failed to open AI image picker", error)
            pendingAiImageResult = null
            pendingAiImageForAvatar = false
            result.success(null)
        }
    }

    private fun startPickFont(result: MethodChannel.Result) {
        val current = activity
        if (current == null || current.isFinishing) {
            result.success(null)
            return
        }
        pendingFontResult?.success(null)
        pendingFontResult = result
        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
            addCategory(Intent.CATEGORY_OPENABLE)
            type = "*/*"
            putExtra(
                Intent.EXTRA_MIME_TYPES,
                arrayOf(
                    "font/ttf",
                    "font/otf",
                    "font/collection",
                    "application/x-font-ttf",
                    "application/x-font-opentype",
                    "application/octet-stream",
                ),
            )
        }
        try {
            @Suppress("DEPRECATION")
            current.startActivityForResult(intent, REQUEST_FONT)
        } catch (error: Exception) {
            logError("Failed to open font picker", error)
            pendingFontResult = null
            result.success(null)
        }
    }

    private fun startPickPluginFile(result: MethodChannel.Result) {
        val current = activity
        if (current == null || current.isFinishing) {
            result.success(null)
            return
        }
        pendingPluginFileResult?.success(null)
        pendingPluginFileResult = result
        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
            addCategory(Intent.CATEGORY_OPENABLE)
            type = "*/*"
            putExtra(
                Intent.EXTRA_MIME_TYPES,
                arrayOf("application/json", "text/plain", "application/octet-stream"),
            )
        }
        try {
            @Suppress("DEPRECATION")
            current.startActivityForResult(intent, REQUEST_PLUGIN_FILE)
        } catch (error: Exception) {
            logError("Failed to open plugin file picker", error)
            pendingPluginFileResult = null
            result.success(null)
        }
    }

    private fun startPickSoulFile(result: MethodChannel.Result) {
        val current = activity
        if (current == null || current.isFinishing) {
            result.success(null)
            return
        }
        pendingSoulFileResult?.success(null)
        pendingSoulFileResult = result
        // 以 */* 兜底：不少文件提供方把 .md 报成 application/octet-stream，
        // 收窄 MIME 会让用户看不到可选文件；真实类型改由文件名后缀强校验。
        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
            addCategory(Intent.CATEGORY_OPENABLE)
            type = "*/*"
        }
        try {
            @Suppress("DEPRECATION")
            current.startActivityForResult(intent, REQUEST_SOUL_FILE)
        } catch (error: Exception) {
            logError("Failed to open soul file picker", error)
            pendingSoulFileResult = null
            result.success(null)
        }
    }

    private fun startPickMemoryBackup(result: MethodChannel.Result) {
        val current = activity
        if (current == null || current.isFinishing) {
            result.success(null)
            return
        }
        pendingMemoryBackupResult?.success(null)
        pendingMemoryBackupResult = result
        // 与 SOUL 导入一致：以 */* 兜底，真实类型由文件名后缀强校验。
        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
            addCategory(Intent.CATEGORY_OPENABLE)
            type = "*/*"
        }
        try {
            @Suppress("DEPRECATION")
            current.startActivityForResult(intent, REQUEST_MEMORY_BACKUP)
        } catch (error: Exception) {
            logError("Failed to open memory backup picker", error)
            pendingMemoryBackupResult = null
            result.success(null)
        }
    }

    private fun readMemoryBackupText(uri: Uri, result: MethodChannel.Result) {
        if (uri.scheme != ContentResolver.SCHEME_CONTENT) {
            main.post { result.error("invalid_uri", null, null) }
            return
        }
        val name = queryDisplayName(uri).orEmpty()
        val lowerName = name.lowercase()
        if (!lowerName.endsWith(".hatubackup") &&
            !lowerName.endsWith(".hatubackup.txt") &&
            !lowerName.endsWith(".json")
        ) {
            main.post { result.error("not_backup", null, null) }
            return
        }
        val bytes = try {
            app.contentResolver.openInputStream(uri)?.use { input ->
                val out = java.io.ByteArrayOutputStream()
                val buffer = ByteArray(8 * 1024)
                var total = 0L
                while (true) {
                    val read = input.read(buffer)
                    if (read <= 0) break
                    total += read
                    if (total > MAX_MEMORY_BACKUP_BYTES) {
                        main.post { result.error("file_too_large", null, null) }
                        return
                    }
                    out.write(buffer, 0, read)
                }
                out.toByteArray()
            }
        } catch (error: Exception) {
            logError("Failed to read memory backup", error)
            main.post { result.error("read_failed", errorMessage(error), null) }
            return
        }
        if (bytes == null) {
            main.post { result.error("read_failed", null, null) }
            return
        }
        val text = try {
            Charsets.UTF_8.newDecoder()
                .onMalformedInput(CodingErrorAction.REPORT)
                .onUnmappableCharacter(CodingErrorAction.REPORT)
                .decode(ByteBuffer.wrap(bytes))
                .toString()
        } catch (error: CharacterCodingException) {
            main.post { result.error("invalid_encoding", null, null) }
            return
        }
        main.post { result.success(text) }
    }

    private fun readSoulText(uri: Uri, result: MethodChannel.Result) {
        if (uri.scheme != ContentResolver.SCHEME_CONTENT) {
            main.post { result.error("invalid_uri", null, null) }
            return
        }
        val name = queryDisplayName(uri).orEmpty()
        val lowerName = name.lowercase()
        if (!lowerName.endsWith(".md") && !lowerName.endsWith(".markdown")) {
            main.post { result.error("not_markdown", null, null) }
            return
        }
        val bytes = try {
            // 读流硬上限：超限立即中止，绝不把越界内容读入内存。
            app.contentResolver.openInputStream(uri)?.use { input ->
                val out = java.io.ByteArrayOutputStream()
                val buffer = ByteArray(8 * 1024)
                var total = 0L
                while (true) {
                    val read = input.read(buffer)
                    if (read <= 0) break
                    total += read
                    if (total > MAX_SOUL_BYTES) {
                        main.post { result.error("file_too_large", null, null) }
                        return
                    }
                    out.write(buffer, 0, read)
                }
                out.toByteArray()
            }
        } catch (error: Exception) {
            logError("Failed to read soul file", error)
            main.post { result.error("read_failed", errorMessage(error), null) }
            return
        }
        if (bytes == null) {
            main.post { result.error("read_failed", null, null) }
            return
        }
        val text = try {
            Charsets.UTF_8.newDecoder()
                .onMalformedInput(CodingErrorAction.REPORT)
                .onUnmappableCharacter(CodingErrorAction.REPORT)
                .decode(ByteBuffer.wrap(bytes))
                .toString()
        } catch (error: CharacterCodingException) {
            main.post { result.error("invalid_encoding", null, null) }
            return
        }
        main.post { result.success(text) }
    }

    private fun startSaveFile(
        fileName: String,
        mimeType: String,
        content: ByteArray,
        result: MethodChannel.Result,
    ) {
        val current = activity
        if (current == null || current.isFinishing) {
            result.success(false)
            return
        }
        if (pendingSaveFileResult != null) {
            result.success(false)
            return
        }
        pendingSaveFileResult = result
        pendingSaveFileBytes = content
        val intent = Intent(Intent.ACTION_CREATE_DOCUMENT).apply {
            addCategory(Intent.CATEGORY_OPENABLE)
            type = mimeType
            putExtra(Intent.EXTRA_TITLE, fileName)
        }
        try {
            @Suppress("DEPRECATION")
            current.startActivityForResult(intent, REQUEST_SAVE_FILE)
        } catch (error: Exception) {
            logError("Failed to open save file picker", error)
            pendingSaveFileResult = null
            pendingSaveFileBytes = null
            result.success(false)
        }
    }

    private fun readPluginText(uri: Uri, result: MethodChannel.Result) {
        if (uri.scheme != ContentResolver.SCHEME_CONTENT) {
            main.post { result.error("invalid_uri", null, null) }
            return
        }
        try {
            val bytes = app.contentResolver.openInputStream(uri)?.use { input ->
                val out = java.io.ByteArrayOutputStream()
                val buffer = ByteArray(8 * 1024)
                var total = 0L
                while (true) {
                    val read = input.read(buffer)
                    if (read <= 0) break
                    total += read
                    if (total > MAX_PLUGIN_BYTES) {
                        main.post { result.error("file_too_large", null, null) }
                        return
                    }
                    out.write(buffer, 0, read)
                }
                out.toByteArray()
            }
            if (bytes == null) {
                main.post { result.success(null) }
                return
            }
            val text = try {
                Charsets.UTF_8.newDecoder()
                    .onMalformedInput(CodingErrorAction.REPORT)
                    .onUnmappableCharacter(CodingErrorAction.REPORT)
                    .decode(ByteBuffer.wrap(bytes))
                    .toString()
            } catch (_: CharacterCodingException) {
                main.post { result.error("invalid_encoding", null, null) }
                return
            }
            main.post { result.success(text) }
        } catch (error: Exception) {
            logError("Failed to read plugin file", error)
            main.post { result.error("read_failed", errorMessage(error), null) }
        }
    }

    private fun writeFileUri(uri: Uri, content: ByteArray, result: MethodChannel.Result) {
        if (uri.scheme != ContentResolver.SCHEME_CONTENT) {
            main.post { result.error("invalid_uri", null, null) }
            return
        }
        try {
            app.contentResolver.openOutputStream(uri, "wt")?.use { out ->
                out.write(content)
                out.flush()
            } ?: run {
                main.post { result.success(false) }
                return
            }
            main.post { result.success(true) }
        } catch (error: Exception) {
            logError("Failed to save file", error)
            main.post { result.success(false) }
        }
    }

    private fun copyAvatar(uri: Uri, result: MethodChannel.Result) {
        if (uri.scheme != ContentResolver.SCHEME_CONTENT) {
            main.post { result.error("invalid_avatar", null, null) }
            return
        }
        var target: File? = null
        try {
            val dir = File(app.filesDir, "profile_avatars").apply { mkdirs() }
            val ext = guessExtension(uri, fallback = "img")
            val output = File(dir, "avatar_${System.currentTimeMillis()}_${UUID.randomUUID().toString().take(8)}.$ext")
            target = output
            var total = 0L
            app.contentResolver.openInputStream(uri)?.use { input ->
                output.outputStream().use { out ->
                    val buffer = ByteArray(16 * 1024)
                    while (true) {
                        val read = input.read(buffer)
                        if (read <= 0) break
                        total += read
                        if (total > MAX_AVATAR_BYTES) {
                            runCatching { output.delete() }
                            main.post { result.error("file_too_large", null, null) }
                            return
                        }
                        out.write(buffer, 0, read)
                    }
                    out.flush()
                }
            } ?: run {
                runCatching { output.delete() }
                main.post { result.success(null) }
                return
            }
            if (total <= 0L || !isValidImageFile(output)) {
                runCatching { output.delete() }
                main.post { result.error("invalid_avatar", null, null) }
                return
            }
            dir.listFiles()?.forEach { file ->
                if (file.absolutePath != output.absolutePath) {
                    runCatching { file.delete() }
                }
            }
            main.post { result.success(output.absolutePath) }
        } catch (error: Exception) {
            target?.let { runCatching { it.delete() } }
            logError("Failed to copy avatar image", error)
            main.post { result.error("copy_failed", errorMessage(error), null) }
        }
    }

    private fun isValidImageFile(file: File): Boolean {
        val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        file.inputStream().use { BitmapFactory.decodeStream(it, null, bounds) }
        val mime = bounds.outMimeType?.lowercase().orEmpty()
        return bounds.outWidth > 0 && bounds.outHeight > 0 && mime.startsWith("image/")
    }

    private fun readAssistantAvatar(uri: Uri, result: MethodChannel.Result) {
        try {
            val encoded = avatarDataUrl(decodeAssistantAvatar(uri))
            main.post { result.success(encoded) }
        } catch (_: Exception) {
            main.post { result.error("invalid_avatar", null, null) }
        }
    }

    /** 系统剪贴板里的照片：不是图片或拿不到合法 content URI 时返回 null，由 Dart 侧提示并保留当前头像。 */
    private fun readClipboardAvatar(result: MethodChannel.Result) {
        try {
            val clip = app.getSystemService(ClipboardManager::class.java)?.primaryClip
            val uri = if (clip != null && clip.itemCount > 0 && clip.description.hasMimeType("image/*")) {
                clip.getItemAt(0).uri
            } else {
                null
            }
            if (uri == null || uri.scheme != ContentResolver.SCHEME_CONTENT) {
                main.post { result.success(null) }
                return
            }
            val encoded = runCatching { avatarDataUrl(decodeAssistantAvatar(uri)) }.getOrNull()
            main.post { result.success(encoded) }
        } catch (error: Exception) {
            logError("Failed to read clipboard avatar", error)
            main.post { result.success(null) }
        }
    }

    private fun decodeAssistantAvatar(uri: Uri): Bitmap {
        require(uri.scheme == ContentResolver.SCHEME_CONTENT) { "invalid_uri_scheme" }
        val resolver = app.contentResolver
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            val source = ImageDecoder.createSource(resolver, uri)
            ImageDecoder.decodeBitmap(source) { decoder, info, _ ->
                val longest = maxOf(info.size.width, info.size.height)
                val ratio = minOf(1.0, 192.0 / longest)
                decoder.allocator = ImageDecoder.ALLOCATOR_SOFTWARE
                decoder.setTargetSize(
                    (info.size.width * ratio).toInt().coerceAtLeast(1),
                    (info.size.height * ratio).toInt().coerceAtLeast(1),
                )
            }
        } else {
            val options = BitmapFactory.Options().apply { inJustDecodeBounds = true }
            resolver.openInputStream(uri)?.use { BitmapFactory.decodeStream(it, null, options) }
            val longest = maxOf(options.outWidth, options.outHeight)
            require(longest > 0)
            options.inJustDecodeBounds = false
            options.inSampleSize = 1
            while (longest / options.inSampleSize > 192) options.inSampleSize *= 2
            resolver.openInputStream(uri)?.use { BitmapFactory.decodeStream(it, null, options) }
                ?: error("Cannot decode avatar")
        }
    }

    private fun avatarDataUrl(bitmap: Bitmap): String {
        val encoded = try {
            val output = ByteArrayOutputStream()
            check(bitmap.compress(Bitmap.CompressFormat.JPEG, 85, output))
            Base64.encodeToString(output.toByteArray(), Base64.NO_WRAP)
        } finally {
            bitmap.recycle()
        }
        return "data:image/jpeg;base64,$encoded"
    }

    private fun copyAiImage(uri: Uri, result: MethodChannel.Result) {
        if (uri.scheme != ContentResolver.SCHEME_CONTENT) {
            main.post { result.error("invalid_image", null, null) }
            return
        }
        var target: File? = null
        try {
            val dir = File(app.cacheDir, "ai_attachments").apply { mkdirs() }
            val cutoff = System.currentTimeMillis() - MAX_AI_CACHE_AGE_MILLIS
            dir.listFiles()?.forEach { file ->
                if (file.isFile && file.lastModified() < cutoff) {
                    runCatching { file.delete() }
                }
            }
            val displayName = queryDisplayName(uri)?.trim()?.takeIf { it.isNotEmpty() }
            val mimeType = resolveImageMimeType(uri, displayName)
            val ext = extensionForMimeType(mimeType)
            val suffix = UUID.randomUUID().toString().take(8)
            val output = File(dir, "ai_${System.currentTimeMillis()}_$suffix.$ext")
            target = output
            var total = 0L
            app.contentResolver.openInputStream(uri)?.use { input ->
                output.outputStream().use { out ->
                    val buffer = ByteArray(16 * 1024)
                    while (true) {
                        val read = input.read(buffer)
                        if (read <= 0) break
                        total += read
                        if (total > MAX_AI_IMAGE_BYTES) {
                            runCatching { output.delete() }
                            main.post { result.error("file_too_large", null, null) }
                            return
                        }
                        out.write(buffer, 0, read)
                    }
                    out.flush()
                }
            } ?: run {
                runCatching { output.delete() }
                main.post { result.success(null) }
                return
            }
            if (total <= 0L || !isValidImageFile(output)) {
                runCatching { output.delete() }
                main.post { result.error("invalid_image", null, null) }
                return
            }
            val finalName = displayName ?: output.name
            main.post {
                result.success(
                    mapOf(
                        "path" to output.absolutePath,
                        "mimeType" to mimeType,
                        "name" to finalName,
                        "sizeBytes" to total,
                    ),
                )
            }
        } catch (error: Exception) {
            target?.let { runCatching { it.delete() } }
            logError("Failed to copy AI image", error)
            main.post { result.error("copy_failed", errorMessage(error), null) }
        }
    }

    private fun copyFont(uri: Uri, result: MethodChannel.Result) {
        if (uri.scheme != ContentResolver.SCHEME_CONTENT) {
            main.post { result.error("invalid_uri", null, null) }
            return
        }
        try {
            val rawName = queryDisplayName(uri) ?: "CustomFont.ttf"
            val dir = File(app.filesDir, "custom_fonts").apply { mkdirs() }
            val cleanBase = rawName.replace(Regex("[^A-Za-z0-9._\\-\\u4e00-\\u9fa5]"), "_")
            val target = File(dir, "font_${System.currentTimeMillis()}_$cleanBase")
            val header = ByteArray(4)
            var headerFilled = 0
            app.contentResolver.openInputStream(uri)?.use { input ->
                target.outputStream().use { out ->
                    val buffer = ByteArray(16 * 1024)
                    var total = 0L
                    while (true) {
                        val read = input.read(buffer)
                        if (read <= 0) break
                        if (headerFilled < 4) {
                            val need = minOf(4 - headerFilled, read)
                            System.arraycopy(buffer, 0, header, headerFilled, need)
                            headerFilled += need
                        }
                        total += read
                        if (total > MAX_FONT_BYTES) {
                            runCatching { target.delete() }
                            main.post { result.error("file_too_large", null, null) }
                            return
                        }
                        out.write(buffer, 0, read)
                    }
                    out.flush()
                }
            } ?: run {
                main.post { result.success(null) }
                return
            }
            if (!isValidFontHeader(header, headerFilled)) {
                runCatching { target.delete() }
                main.post { result.error("invalid_font", null, null) }
                return
            }
            // 删除旧的自定义字体文件，只保留当前字体避免膨胀。
            dir.listFiles()?.forEach { file ->
                if (file.absolutePath != target.absolutePath) {
                    runCatching { file.delete() }
                }
            }
            val displayFamily = rawName
                .replace(Regex("\\.(ttf|otf|ttc)$", RegexOption.IGNORE_CASE), "")
                .trim()
                .ifEmpty { "自定义字体" }
            main.post {
                result.success(
                    mapOf(
                        "family" to displayFamily,
                        "path" to target.absolutePath,
                    ),
                )
            }
        } catch (error: Exception) {
            logError("Failed to copy font file", error)
            main.post { result.error("copy_failed", errorMessage(error), null) }
        }
    }

    private fun isValidFontHeader(header: ByteArray, length: Int): Boolean {
        if (length < 4) return false
        val b0 = header[0].toInt() and 0xFF
        val b1 = header[1].toInt() and 0xFF
        val b2 = header[2].toInt() and 0xFF
        val b3 = header[3].toInt() and 0xFF
        // TrueType: 00 01 00 00, OpenType CFF: OTTO, Apple TrueType: true, TrueType Collection: ttcf
        val isTtf = b0 == 0x00 && b1 == 0x01 && b2 == 0x00 && b3 == 0x00
        val tag = String(header, Charsets.US_ASCII)
        return isTtf || tag == "OTTO" || tag == "true" || tag == "ttcf"
    }

    private fun queryDisplayName(uri: Uri): String? {
        return runCatching {
            app.contentResolver.query(uri, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null)
                ?.use { cursor ->
                    if (cursor.moveToFirst()) cursor.getString(0) else null
                }
        }.getOrNull()
    }

    private fun guessExtension(uri: Uri, fallback: String): String {
        val mime = app.contentResolver.getType(uri)?.lowercase() ?: ""
        return when {
            mime.contains("png") -> "png"
            mime.contains("webp") -> "webp"
            mime.contains("jpeg") || mime.contains("jpg") -> "jpg"
            else -> fallback
        }
    }

    private fun resolveImageMimeType(uri: Uri, displayName: String?): String {
        val raw = app.contentResolver.getType(uri)?.trim()?.lowercase()
        if (raw != null && raw.startsWith("image/") && raw != "image/*") {
            return if (raw == "image/jpg") "image/jpeg" else raw
        }
        val lowerName = displayName?.lowercase() ?: ""
        return when {
            lowerName.endsWith(".png") -> "image/png"
            lowerName.endsWith(".webp") -> "image/webp"
            lowerName.endsWith(".gif") -> "image/gif"
            lowerName.endsWith(".heic") -> "image/heic"
            lowerName.endsWith(".heif") -> "image/heif"
            else -> "image/jpeg"
        }
    }

    private fun extensionForMimeType(mimeType: String): String = when {
        mimeType.contains("png") -> "png"
        mimeType.contains("webp") -> "webp"
        mimeType.contains("gif") -> "gif"
        mimeType.contains("heic") -> "heic"
        mimeType.contains("heif") -> "heif"
        else -> "jpg"
    }

    private fun launchPackage(packageName: String): Boolean {
        if (packageName !in ALLOWED_LAUNCH_PACKAGES) {
            return false
        }
        return runCatching {
            val intent = app.packageManager.getLaunchIntentForPackage(packageName) ?: return false
            intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            app.startActivity(intent)
            true
        }.getOrElse { error ->
            logWarn("Failed to launch package $packageName", error)
            false
        }
    }

    private fun listSystemFonts(result: MethodChannel.Result) {
        val fonts = runCatching { scanInstalledFonts() }.getOrDefault(emptyList())
        main.post { result.success(fonts) }
    }

    private fun scanInstalledFonts(): List<Map<String, String>> {
        val dirs = listOf(
            File("/system/fonts"),
            File("/product/fonts"),
            File("/system_ext/fonts"),
            File("/odm/fonts"),
            File("/vendor/fonts"),
            File("/data/system/theme/fonts"),
        )
        val candidates = LinkedHashMap<String, File>()
        for (dir in dirs) {
            if (!dir.isDirectory || !dir.canRead()) continue
            val files = dir.listFiles() ?: continue
            for (file in files) {
                if (!file.isFile || !file.canRead()) continue
                val lower = file.name.lowercase()
                if (!lower.endsWith(".ttf") && !lower.endsWith(".otf")) continue
                if (lower.contains("emoji") ||
                    lower.contains("symbol") ||
                    lower.contains("clock") ||
                    lower.contains("math") ||
                    lower.contains("fallback")
                ) {
                    continue
                }
                val isRegular = lower.contains("regular") ||
                    (!lower.contains("bold") &&
                        !lower.contains("italic") &&
                        !lower.contains("light") &&
                        !lower.contains("thin") &&
                        !lower.contains("medium") &&
                        !lower.contains("black") &&
                        !lower.contains("condensed") &&
                        !lower.contains("heavy"))
                val family = readFontFamilyName(file) ?: cleanFileFontName(file.name)
                if (family.isBlank() || family.length > 48) continue
                val existing = candidates[family]
                if (existing == null || (isRegular && !existing.name.lowercase().contains("regular"))) {
                    candidates[family] = file
                }
            }
        }
        return candidates.entries
            .sortedWith(
                compareBy<Map.Entry<String, File>> { fontPriority(it.key) }
                    .thenBy { it.key.lowercase() },
            )
            .map { (family, file) ->
                mapOf(
                    "family" to family,
                    "path" to file.absolutePath,
                )
            }
    }

    private fun fontPriority(family: String): Int {
        val lower = family.lowercase()
        return when {
            lower.contains("oppo") ||
                lower.contains("oneplus") ||
                lower.contains("misans") ||
                lower.contains("miui") ||
                lower.contains("harmony") ||
                lower.contains("vivo") ||
                lower.contains("samsung") ||
                lower.contains("honor") ||
                lower.contains("flyme") -> 0
            lower.contains("noto sans cjk") ||
                lower.contains("source han") ||
                lower.contains("pingfang") ||
                lower.contains("heiti") ||
                lower.contains("songti") ||
                lower.contains("kaiti") ||
                lower.contains("cjk") -> 1
            lower.contains("roboto") || lower.contains("noto sans") -> 2
            else -> 3
        }
    }

    private fun cleanFileFontName(fileName: String): String {
        val base = fileName.replace(Regex("\\.(ttf|otf)$", RegexOption.IGNORE_CASE), "")
        return base
            .replace(Regex("-(Regular|VF|Variable|Static|Medium|Light)$", RegexOption.IGNORE_CASE), "")
            .replace('_', ' ')
            .replace('-', ' ')
            .replace(Regex("\\s+"), " ")
            .trim()
    }

    // 仅解析 TrueType/OpenType 单字体文件的 name 表（Name ID 1/16），开销极低。
    private fun readFontFamilyName(file: File): String? {
        return runCatching {
            RandomAccessFile(file, "r").use { raf ->
                if (raf.length() < 12) return null
                raf.skipBytes(4) // sfntVersion
                val numTables = raf.readUnsignedShort()
                raf.skipBytes(6)
                var nameTableOffset = -1L
                for (i in 0 until numTables) {
                    val tagBytes = ByteArray(4)
                    raf.readFully(tagBytes)
                    val tag = String(tagBytes, Charsets.US_ASCII)
                    raf.skipBytes(4) // checksum
                    val offset = raf.readInt().toLong() and 0xFFFFFFFFL
                    raf.skipBytes(4) // length
                    if (tag == "name") {
                        nameTableOffset = offset
                        break
                    }
                }
                if (nameTableOffset < 0) return null
                raf.seek(nameTableOffset)
                raf.readUnsignedShort() // format
                val count = raf.readUnsignedShort()
                val stringOffset = raf.readUnsignedShort()
                var bestName: String? = null
                var bestRank = Int.MAX_VALUE
                for (i in 0 until count) {
                    val platformId = raf.readUnsignedShort()
                    raf.readUnsignedShort() // encodingId
                    val languageId = raf.readUnsignedShort()
                    val nameId = raf.readUnsignedShort()
                    val length = raf.readUnsignedShort()
                    val offset = raf.readUnsignedShort()
                    if (nameId != 1 && nameId != 16) continue
                    if (length <= 0 || length > 256) continue
                    val rank = when {
                        nameId == 16 && platformId == 3 && (languageId == 0x0804 || languageId == 0x0409) -> 0
                        nameId == 1 && platformId == 3 && languageId == 0x0804 -> 1
                        nameId == 1 && platformId == 3 && languageId == 0x0409 -> 2
                        nameId == 16 && platformId == 3 -> 3
                        nameId == 1 && platformId == 3 -> 4
                        nameId == 1 && platformId == 1 -> 5
                        else -> continue
                    }
                    if (rank >= bestRank) continue
                    val pos = raf.filePointer
                    raf.seek(nameTableOffset + stringOffset + offset)
                    val bytes = ByteArray(length)
                    raf.readFully(bytes)
                    raf.seek(pos)
                    val decoded = when (platformId) {
                        3 -> String(bytes, Charset.forName("UTF-16BE"))
                        1 -> String(bytes, Charsets.UTF_8)
                        else -> null
                    }?.trim()
                    if (!decoded.isNullOrEmpty() && !decoded.startsWith(".")) {
                        bestName = decoded
                        bestRank = rank
                        if (rank == 0) break
                    }
                }
                bestName
            }
        }.getOrNull()
    }

    private fun deviceDiagnostics(): Map<String, Any?> {
        // 诊断桥只暴露白名单基础硬件与系统字段，严禁加入 fingerprint、serial 等可标识信息。
        return mapOf(
            "manufacturer" to Build.MANUFACTURER.orEmpty(),
            "brand" to Build.BRAND.orEmpty(),
            "model" to Build.MODEL.orEmpty(),
            "release" to Build.VERSION.RELEASE.orEmpty(),
            "sdkInt" to Build.VERSION.SDK_INT,
            "supportedAbis" to Build.SUPPORTED_ABIS.toList(),
        )
    }

    private fun truncateShareText(text: String): String {
        if (text.length <= MAX_SHARE_TEXT_CHARS) return text
        var end = MAX_SHARE_TEXT_CHARS
        if (Character.isHighSurrogate(text[end - 1])) {
            end--
        }
        return text.substring(0, end)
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

    private fun logWarn(message: String, error: Throwable) {
        if (isDebuggable()) {
            Log.w(TAG, message, error)
        } else {
            Log.w(TAG, "$message (${error::class.java.simpleName})")
        }
    }

    private fun errorMessage(error: Throwable): String? =
        if (isDebuggable()) error.message else null

    private companion object {
        const val TAG = "NativeBridgeHost"
        const val CHANNEL_NAME = "hatucampushub/native_bridge"
        val ALLOWED_LAUNCH_PACKAGES = setOf("com.tencent.mm")
        const val REQUEST_RECORD_AUDIO = 806
        const val REQUEST_AVATAR = 911
        const val REQUEST_FONT = 912
        const val REQUEST_PLUGIN_FILE = 913
        const val REQUEST_SAVE_FILE = 914
        const val REQUEST_AI_IMAGE = 915
        const val REQUEST_SPEECH_INTENT = 916
        const val REQUEST_SOUL_FILE = 917
        const val REQUEST_AI_FILES = 918
        const val REQUEST_MEMORY_BACKUP = 919
        const val ERROR_SERVER_DISCONNECTED = 11
        const val MAX_AVATAR_BYTES = 16L * 1024 * 1024
        const val MAX_FONT_BYTES = 40L * 1024 * 1024
        const val MAX_PLUGIN_BYTES = 2L * 1024 * 1024
        const val MAX_SOUL_BYTES = 64L * 1024
        const val MAX_MEMORY_BACKUP_BYTES = 8L * 1024 * 1024
        const val MAX_AI_IMAGE_BYTES = 8L * 1024 * 1024
        const val MAX_SHARED_DOCUMENT_BYTES = 20L * 1024 * 1024
        const val MAX_SHARE_ITEMS = 5
        const val MAX_SHARE_TEXT_CHARS = 65_536
        const val MAX_AI_CACHE_AGE_MILLIS = 24L * 60 * 60 * 1000
    }
}
