package com.rgclabs.mainstnd

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.dart.DartExecutor
import io.flutter.embedding.engine.loader.FlutterLoader
import io.flutter.view.FlutterCallbackInformation
import io.flutter.plugins.GeneratedPluginRegistrant

// T-315: re-registers reminder schedules after reboot.
//
// Declared in AndroidManifest.xml (RECEIVE_BOOT_COMPLETED). Runs the
// headless Dart entry `reminderBootEntry` (see
// lib/features/reminders/data/boot_entry.dart) using the callback handle
// main() persists in SharedPreferences. No UI, no Firebase, no network:
// the Dart side replays the persisted Drift snapshot only.
//
// Missing/zero handle means boot restore stays dormant (fresh install
// that never launched, or data cleared) — never a crash.
class BootReceiver : BroadcastReceiver() {
    companion object {
        // Held statically so the engine is not GC'd while headless Dart
        // is still running. Replaced on every boot; the old engine is
        // destroyed first when present.
        private var engine: FlutterEngine? = null
    }

    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action != Intent.ACTION_BOOT_COMPLETED) return
        val handle = readCallbackHandle(context) ?: return
        if (handle == 0L) return
        val pending = goAsync()
        Thread {
            try {
                runHeadless(context.applicationContext, handle)
            } catch (_: Exception) {
                // Best-effort: foreground scheduling is unaffected.
            } finally {
                pending.finish()
            }
        }.start()
    }

    private fun readCallbackHandle(context: Context): Long? {
        // shared_preferences stores Dart key `reminder_boot_callback`
        // as `flutter.reminder_boot_callback` in FlutterSharedPreferences.
        // Older writes may live under the default prefs without prefix.
        try {
            val flutterPrefs = context.getSharedPreferences(
                "FlutterSharedPreferences",
                Context.MODE_PRIVATE,
            )
            val prefixed = flutterPrefs.getLong(
                "flutter.reminder_boot_callback",
                0L,
            )
            if (prefixed != 0L) return prefixed
        } catch (_: Exception) {
        }
        return try {
            val def = context.getSharedPreferences(
                context.packageName + "_preferences",
                Context.MODE_PRIVATE,
            )
            val raw = def.getLong("reminder_boot_callback", 0L)
            if (raw == 0L) null else raw
        } catch (_: Exception) {
            null
        }
    }

    private fun runHeadless(appContext: Context, handle: Long) {
        engine?.destroy()
        val loader = FlutterLoader()
        if (!loader.initialized()) {
            loader.startInitialization(appContext)
        }
        loader.ensureInitializationComplete(appContext, null)
        val newEngine = FlutterEngine(appContext)
        // Native plugin registration for the background isolate, so the
        // Dart entry stays free of widget/auth/network dependencies.
        GeneratedPluginRegistrant.registerWith(newEngine)
        engine = newEngine
        val info = FlutterCallbackInformation.lookupCallbackInformation(handle)
        val callback = DartExecutor.DartCallback(
            appContext.assets,
            loader.findAppBundlePath(),
            info,
        )
        newEngine.dartExecutor.executeDartCallback(callback)
    }
}
