package nl.bw20.last_launcher

import android.app.Activity
import android.content.pm.PackageManager
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.Executors

/**
 * A list in Tasks.org or OpenTasks, through [TaskProviders]: the
 * permission, reading and changing it off the main thread, and watching it.
 * The permission prompt answers through [onRequestPermissionsResult], which
 * `MainActivity` hands on.
 */
class TasksHandler(
    private val activity: Activity,
    private val onTasksChanged: () -> Unit,
) : ChannelHandler {
    private val taskProviders by lazy { TaskProviders(activity) }
    private val executor = Executors.newSingleThreadExecutor()

    // The tasks app's permission prompt answers through onRequestPermissionsResult.
    private var pendingPermission: MethodChannel.Result? = null

    override fun handle(call: MethodCall, result: MethodChannel.Result): Boolean {
        when (call.method) {
            "taskApps" -> result.success(taskProviders.installed())
            "requestTaskPermission" -> {
                val authority = call.required<String>("authority", result) ?: return true
                requestPermission(authority, result)
            }
            "taskLists" -> {
                val authority = call.required<String>("authority", result) ?: return true
                offMainThread(result) { taskProviders.lists(authority) }
            }
            "syncedTasks" -> {
                val authority = call.required<String>("authority", result) ?: return true
                val listId = call.required<String>("listId", result) ?: return true
                offMainThread(result) { taskProviders.tasks(authority, listId) }
            }
            "applyTaskChanges" -> {
                val authority = call.required<String>("authority", result) ?: return true
                val listId = call.required<String>("listId", result) ?: return true
                val changes = call.required<List<Map<String, Any?>>>("changes", result) ?: return true
                offMainThread(result) { taskProviders.apply(authority, listId, changes) }
            }
            "watchTasks" -> {
                taskProviders.watch(call.argument<String>("authority")) { onTasksChanged() }
                result.success(null)
            }
            else -> return false
        }
        return true
    }

    /** Stops watching and the thread the calls run on. */
    fun close() {
        taskProviders.watch(null) {}
        executor.shutdown()
    }

    /** Runs [run] off the main thread, since the tasks app may have to start
     * first, and answers [result] with its value on it: TASKS_UNAVAILABLE
     * when the tasks app is gone or the permission was taken back. */
    private fun offMainThread(result: MethodChannel.Result, run: () -> Any?) {
        executor.execute {
            val outcome = runCatching(run)
            activity.runOnUiThread {
                outcome.fold(
                    onSuccess = { result.success(it) },
                    onFailure = { result.error("TASKS_UNAVAILABLE", it.message, null) },
                )
            }
        }
    }

    /** Answers granted, denied, or blocked: denied for good, so Android no
     * longer asks and only the app's settings can allow it. */
    private fun requestPermission(authority: String, result: MethodChannel.Result) {
        val provider = taskProviders.provider(authority)
        if (taskProviders.isGranted(provider)) {
            result.success("granted")
            return
        }
        if (pendingPermission != null) {
            result.error("BUSY", "A permission prompt is already open", null)
            return
        }
        pendingPermission = result
        activity.requestPermissions(provider.permissions, REQUEST_PERMISSION)
    }

    /** Answers the waiting call; false when [requestCode] isn't this prompt's. */
    fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ): Boolean {
        if (requestCode != REQUEST_PERMISSION) return false
        val result = pendingPermission ?: return true
        pendingPermission = null
        // Empty when the prompt was interrupted, such as by pressing home:
        // nothing was decided, so it can be asked again.
        if (grantResults.isEmpty()) {
            result.success("denied")
            return true
        }
        val granted = grantResults.all { it == PackageManager.PERMISSION_GRANTED }
        // After a denial Android says whether it would still ask: when it
        // wouldn't, it answers at once from now on, without a prompt.
        val asksAgain = permissions.any { activity.shouldShowRequestPermissionRationale(it) }
        result.success(
            when {
                granted -> "granted"
                asksAgain -> "denied"
                else -> "blocked"
            },
        )
        return true
    }

    private companion object {
        const val REQUEST_PERMISSION = 4003
    }
}
