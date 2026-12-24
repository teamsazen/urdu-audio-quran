package com.sazen.urdu.audio.quran.transcribed.shamshad.ali.khan

import android.content.Intent
import android.provider.Settings
import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

// AudioServiceActivity keeps playback alive in the background and on the lock screen.
class MainActivity : AudioServiceActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // Opens this app's own notification settings (Settings in the app).
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "app/system_settings").setMethodCallHandler { call, result ->
            if (call.method != "notifications") return@setMethodCallHandler result.notImplemented()
            val intent = Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS)
                .putExtra(Settings.EXTRA_APP_PACKAGE, packageName)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            try {
                startActivity(intent)
                result.success(true)
            } catch (e: Exception) {
                result.success(false)
            }
        }
    }
}
