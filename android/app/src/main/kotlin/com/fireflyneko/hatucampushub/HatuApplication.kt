package com.fireflyneko.hatucampushub

import android.app.Application
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.os.Build
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.FlutterEngineCache
import io.flutter.embedding.engine.dart.DartExecutor

class HatuApplication : Application() {
    internal val reminderHost by lazy { ReminderHost(this) }
    internal val libraryQrGalleryHost by lazy { LibraryQrGalleryHost(this) }
    internal val nativeBridgeHost by lazy { NativeBridgeHost(this) }
    internal val widgetHost by lazy { WidgetHost(this) }

    @Suppress("DEPRECATION")
    override fun onCreate() {
        super.onCreate()
        // 框架只向运行时注册的接收器发送 USER_UNLOCKED。
        val unlock = IntentFilter(Intent.ACTION_USER_UNLOCKED)
        if (Build.VERSION.SDK_INT >= 33) {
            registerReceiver(ReminderRecoveryReceiver(), unlock, Context.RECEIVER_NOT_EXPORTED)
        } else {
            registerReceiver(ReminderRecoveryReceiver(), unlock)
        }
    }

    internal fun sharedEngine(): FlutterEngine {
        val cache = FlutterEngineCache.getInstance()
        cache.get(ENGINE_ID)?.let { return it }
        return FlutterEngine(this).also { engine ->
            registerSecureStorageChannel(this, engine)
            reminderHost.bind(engine)
            libraryQrGalleryHost.bind(engine)
            nativeBridgeHost.bind(engine)
            widgetHost.bind(engine)
            cache.put(ENGINE_ID, engine)
            engine.dartExecutor.executeDartEntrypoint(DartExecutor.DartEntrypoint.createDefault())
        }
    }

    internal companion object {
        const val ENGINE_ID = "hatu-process-engine"
    }
}
