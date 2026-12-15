package nl.bw20.last_launcher

import android.app.Activity
import android.content.Intent
import android.os.Build
import android.provider.Settings
import android.view.View
import android.view.WindowInsets
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/**
 * What the launcher asks of the system around it: hiding the status bar,
 * the Material You accent, the quick settings, and locking the screen
 * through the accessibility service.
 */
class SystemHandler(private val activity: Activity) : ChannelHandler {
    /** Whether the system bars are to be hidden; `MainActivity` re-applies it. */
    var fullscreenEnabled = false
        private set

    override fun handle(call: MethodCall, result: MethodChannel.Result): Boolean {
        when (call.method) {
            "setFullscreen" -> {
                fullscreenEnabled = call.argument<Boolean>("enabled") ?: false
                activity.runOnUiThread { applyFullscreen() }
                result.success(null)
            }
            "getAccentColors" -> result.success(accentColors())
            "expandQuickSettings" -> {
                expandQuickSettings()
                result.success(null)
            }
            "lockScreen" -> result.success(LockAccessibilityService.instance?.lockScreen() ?: false)
            "openAccessibilitySettings" -> {
                if (LockAccessibilityService.instance == null) {
                    activity.startActivity(Intent(Settings.ACTION_ACCESSIBILITY_SETTINGS))
                }
                result.success(null)
            }
            "isAccessibilityServiceEnabled" -> result.success(LockAccessibilityService.instance != null)
            else -> return false
        }
        return true
    }

    fun applyFullscreen() {
        val window = activity.window
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            val controller = window.insetsController ?: return
            if (fullscreenEnabled) {
                controller.hide(WindowInsets.Type.systemBars())
            } else {
                controller.show(WindowInsets.Type.systemBars())
            }
        } else {
            @Suppress("DEPRECATION")
            window.decorView.systemUiVisibility = if (fullscreenEnabled) {
                View.SYSTEM_UI_FLAG_IMMERSIVE or
                    View.SYSTEM_UI_FLAG_FULLSCREEN or
                    View.SYSTEM_UI_FLAG_HIDE_NAVIGATION
            } else {
                0
            }
        }
    }

    /**
     * The system's Material You accent in the tones the launcher draws with:
     * text on dark and on light backgrounds, and a mid tone to tint the
     * backgrounds themselves. Null before Android 12, which has no accent.
     */
    private fun accentColors(): Map<String, Long>? {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S) return null
        // Masked so ARGB arrives in Dart as a positive int, as Color expects.
        fun tone(id: Int) = activity.getColor(id).toLong() and 0xFFFFFFFFL
        return mapOf(
            "onDark" to tone(android.R.color.system_accent1_200),
            "onLight" to tone(android.R.color.system_accent1_700),
            "tint" to tone(android.R.color.system_accent1_500),
        )
    }

    @Suppress("WrongConstant")
    private fun expandQuickSettings() {
        val statusBarService = activity.getSystemService("statusbar") ?: return
        try {
            statusBarService.javaClass.getMethod("expandNotificationsPanel").invoke(statusBarService)
        } catch (_: Exception) {
            // Silently fail
        }
    }
}
