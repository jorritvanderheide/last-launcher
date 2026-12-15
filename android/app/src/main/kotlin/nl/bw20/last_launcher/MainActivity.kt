package nl.bw20.last_launcher

import android.content.Intent
import android.graphics.Color
import android.os.Build
import android.os.Bundle
import android.view.WindowManager
import androidx.core.view.ViewCompat
import androidx.core.view.WindowInsetsCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * The launcher's one activity. It sets up the window, tells the Dart side
 * about the intents that reach it, and hands each method call to the
 * [ChannelHandler] for its concern.
 */
class MainActivity : FlutterActivity() {
    private val channel = "nl.bw20.last_launcher/apps"
    private var methodChannel: MethodChannel? = null
    private var pendingOpenSettings = false

    private val apps = AppsHandler(this)
    private val system = SystemHandler(this)
    private val files = FilesHandler(this)
    private val tasks = TasksHandler(this) {
        methodChannel?.invokeMethod("tasksChanged", null)
    }
    private val handlers = listOf(apps, system, files, tasks)

    // ------------------------------------------------------------------
    // Lifecycle
    // ------------------------------------------------------------------

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        // Window theme already sets windowTranslucentStatus / windowTranslucentNavigation.
        // Combined with FLAG_LAYOUT_NO_LIMITS the window owns the bar regions visually,
        // so there is no transient reveal or contrast scrim when bars are hidden.
        @Suppress("DEPRECATION")
        window.addFlags(WindowManager.LayoutParams.FLAG_LAYOUT_NO_LIMITS)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            window.isStatusBarContrastEnforced = false
            window.isNavigationBarContrastEnforced = false
        }
        @Suppress("DEPRECATION")
        window.statusBarColor = Color.TRANSPARENT
        @Suppress("DEPRECATION")
        window.navigationBarColor = Color.TRANSPARENT
        // Re-hide system bars whenever they reappear (soft IME dismiss, OEM
        // overlays, etc). Predictive back is disabled at the manifest level
        // so the back gesture never reveals bars to begin with.
        //
        // Skipped while the IME is showing: the keyboard brings the navigation
        // bar back with it, and changing window flags mid-IME-animation puts
        // this listener in the middle of the app drawer's keyboard handling
        // (see SearchFocusController) for no visible gain. The bars are hidden
        // again by the same listener once the IME goes away.
        ViewCompat.setOnApplyWindowInsetsListener(window.decorView) { v, insets ->
            if (system.fullscreenEnabled &&
                !isFinishing &&
                insets.isVisible(WindowInsetsCompat.Type.systemBars()) &&
                !insets.isVisible(WindowInsetsCompat.Type.ime())
            ) {
                v.post { if (!isFinishing) system.applyFullscreen() }
            }
            insets
        }
    }

    override fun onDestroy() {
        tasks.close()
        super.onDestroy()
    }

    override fun onResume() {
        super.onResume()
        system.applyFullscreen()
    }

    override fun onWindowFocusChanged(hasFocus: Boolean) {
        super.onWindowFocusChanged(hasFocus)
        if (hasFocus) system.applyFullscreen()
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        // Pressing home while this launcher is already the foreground task
        // arrives here rather than starting anything, so it is our only cue
        // that the user asked to be taken back to the home page.
        if (intent.action == Intent.ACTION_MAIN &&
            intent.hasCategory(Intent.CATEGORY_HOME)
        ) {
            methodChannel?.invokeMethod("goHome", null)
            return
        }
        if (intent.action == Intent.ACTION_APPLICATION_PREFERENCES) {
            // Set a fallback flag in case Flutter's handler isn't attached yet;
            // clear it once Dart acknowledges the direct invoke.
            pendingOpenSettings = true
            methodChannel?.invokeMethod(
                "openSettings",
                null,
                object : MethodChannel.Result {
                    override fun success(result: Any?) {
                        pendingOpenSettings = false
                    }
                    override fun error(code: String, msg: String?, details: Any?) {}
                    override fun notImplemented() {}
                },
            )
        }
    }

    // ------------------------------------------------------------------
    // Flutter MethodChannel
    // ------------------------------------------------------------------

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        methodChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channel)
        methodChannel?.setMethodCallHandler { call, result ->
            if (call.method == "consumePendingOpenSettings") {
                val consumed = pendingOpenSettings
                pendingOpenSettings = false
                result.success(consumed)
            } else if (handlers.none { it.handle(call, result) }) {
                result.notImplemented()
            }
        }

        // Capture any cold-start pending action for Flutter to consume.
        if (intent?.action == Intent.ACTION_APPLICATION_PREFERENCES) {
            pendingOpenSettings = true
        }
    }

    // ------------------------------------------------------------------
    // Answers from other activities
    // ------------------------------------------------------------------

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        @Suppress("DEPRECATION")
        super.onActivityResult(requestCode, resultCode, data)
        files.onActivityResult(requestCode, resultCode, data)
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        tasks.onRequestPermissionsResult(requestCode, permissions, grantResults)
    }
}
