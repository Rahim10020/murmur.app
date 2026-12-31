package com.murmur.app

import android.content.Intent
import android.content.pm.ShortcutInfo
import android.content.pm.ShortcutManager
import android.graphics.drawable.Icon
import android.os.Build
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * Transmet à Flutter la demande de capture d'un raccourci (appui long sur
 * l'icône ou tuile). Côté Dart : `lib/shared/services/launch_actions.dart`.
 */
class MainActivity : FlutterActivity() {
    private var channel: MethodChannel? = null

    /** Demande reçue avant que Flutter soit prêt à l'entendre. */
    private var recordRequested = false

    override fun onCreate(savedInstanceState: Bundle?) {
        // Une activité recréée garde son ancien intent : ne pas rouvrir le micro.
        // Un retour depuis les apps récentes non plus.
        val fromRecents = intent.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY != 0
        if (savedInstanceState == null && !fromRecents) {
            recordRequested = intent.action == ACTION_RECORD
        }
        super.onCreate(savedInstanceState)
        publishRecordShortcut()
    }

    /**
     * Raccourci publié par le code et non en XML : Android ferme l'app avant
     * d'ouvrir un raccourci XML, ce qui effacerait une capture en cours.
     */
    private fun publishRecordShortcut() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.N_MR1) return
        val shortcut = ShortcutInfo.Builder(this, "record")
            .setShortLabel(getString(R.string.record_short))
            .setLongLabel(getString(R.string.record_long))
            .setIcon(Icon.createWithResource(this, R.drawable.ic_shortcut_record))
            .setIntent(Intent(this, MainActivity::class.java).setAction(ACTION_RECORD))
            .build()
        try {
            getSystemService(ShortcutManager::class.java)?.dynamicShortcuts = listOf(shortcut)
        } catch (_: IllegalStateException) {
            // Téléphone verrouillé ou limite atteinte : réessayé au prochain lancement.
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL).apply {
            setMethodCallHandler { call, result ->
                if (call.method == "takeRecordRequest") {
                    result.success(recordRequested)
                    recordRequested = false
                } else {
                    result.notImplemented()
                }
            }
        }
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        channel?.setMethodCallHandler(null)
        channel = null
        super.cleanUpFlutterEngine(flutterEngine)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        if (intent.action != ACTION_RECORD) return
        recordRequested = true
        channel?.invokeMethod(
            "record",
            null,
            object : MethodChannel.Result {
                override fun success(result: Any?) {
                    recordRequested = false
                }

                // Flutter démarre encore : il lira la demande avec
                // takeRecordRequest.
                override fun error(code: String, message: String?, details: Any?) = Unit

                override fun notImplemented() = Unit
            },
        )
    }

    companion object {
        const val ACTION_RECORD = "com.murmur.app.action.RECORD"
        private const val CHANNEL = "com.murmur.app/launch"
    }
}
