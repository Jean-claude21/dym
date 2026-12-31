package africa.dym.dym_vendor

import android.content.Intent
import android.os.Build
import android.os.Bundle
import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * L'app passe au-dessus de l'écran verrouillé seulement pour un appel (spec 118) : à son arrivée
 * (notification plein écran), jusqu'à sa fin. Le reste du temps, le verrouillage la cache.
 */
class MainActivity : FlutterActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        if (isCall(intent)) showOverLock(true)
        super.onCreate(savedInstanceState)
    }

    override fun onNewIntent(intent: Intent) {
        if (isCall(intent)) showOverLock(true)
        super.onNewIntent(intent)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "dym/call_window")
            .setMethodCallHandler { call, result ->
                if (call.method != "set") {
                    result.notImplemented()
                } else {
                    val open = call.argument<Boolean>("open") == true
                    showOverLock(open)
                    keepScreenOn(open && call.argument<Boolean>("video") == true)
                    result.success(null)
                }
            }
    }

    private fun isCall(intent: Intent?): Boolean =
        intent?.getStringExtra("payload")?.contains("incoming_call") == true

    private fun showOverLock(on: Boolean) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O_MR1) {
            setShowWhenLocked(on)
            setTurnScreenOn(on)
        } else {
            @Suppress("DEPRECATION")
            val flags = WindowManager.LayoutParams.FLAG_SHOW_WHEN_LOCKED or
                WindowManager.LayoutParams.FLAG_TURN_SCREEN_ON
            if (on) window.addFlags(flags) else window.clearFlags(flags)
        }
    }

    private fun keepScreenOn(on: Boolean) {
        val flag = WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON
        if (on) window.addFlags(flag) else window.clearFlags(flag)
    }
}
