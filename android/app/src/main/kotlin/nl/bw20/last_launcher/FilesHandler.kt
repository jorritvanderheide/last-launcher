package nl.bw20.last_launcher

import android.app.Activity
import android.content.Intent
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/**
 * Saving and opening a backup, through the system file picker, so no
 * storage permission is needed. The picker answers through
 * [onActivityResult], which `MainActivity` hands on.
 */
class FilesHandler(private val activity: Activity) : ChannelHandler {
    // The file picker answers through onActivityResult; this is who's waiting.
    private var pendingResult: MethodChannel.Result? = null
    private var pendingContent: String? = null

    override fun handle(call: MethodCall, result: MethodChannel.Result): Boolean {
        when (call.method) {
            "saveBackup" -> {
                val fileName = call.required<String>("fileName", result) ?: return true
                val content = call.required<String>("content", result) ?: return true
                saveBackup(fileName, content, result)
            }
            "openBackup" -> openBackup(result)
            else -> return false
        }
        return true
    }

    private fun saveBackup(fileName: String, content: String, result: MethodChannel.Result) {
        if (!claimResult(result)) return
        pendingContent = content
        val intent = Intent(Intent.ACTION_CREATE_DOCUMENT)
            .addCategory(Intent.CATEGORY_OPENABLE)
            .setType("application/json")
            .putExtra(Intent.EXTRA_TITLE, fileName)
        @Suppress("DEPRECATION")
        activity.startActivityForResult(intent, REQUEST_SAVE)
    }

    private fun openBackup(result: MethodChannel.Result) {
        if (!claimResult(result)) return
        // Some file managers label .json files as plain text or generic data.
        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT)
            .addCategory(Intent.CATEGORY_OPENABLE)
            .setType("*/*")
            .putExtra(
                Intent.EXTRA_MIME_TYPES,
                arrayOf("application/json", "text/plain", "application/octet-stream"),
            )
        @Suppress("DEPRECATION")
        activity.startActivityForResult(intent, REQUEST_OPEN)
    }

    private fun claimResult(result: MethodChannel.Result): Boolean {
        if (pendingResult != null) {
            result.error("BUSY", "A file picker is already open", null)
            return false
        }
        pendingResult = result
        return true
    }

    /** Answers the waiting call; false when [requestCode] isn't a picker's. */
    fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?): Boolean {
        if (requestCode != REQUEST_SAVE && requestCode != REQUEST_OPEN) return false
        val result = pendingResult ?: return true
        val content = pendingContent
        pendingResult = null
        pendingContent = null

        val uri = data?.data
        if (resultCode != Activity.RESULT_OK || uri == null) {
            // Cancelled: saving reports false, opening reports no file.
            result.success(if (requestCode == REQUEST_SAVE) false else null)
            return true
        }
        try {
            if (requestCode == REQUEST_SAVE) {
                val stream = activity.contentResolver.openOutputStream(uri, "wt")
                    ?: throw java.io.IOException("Could not open $uri for writing")
                stream.use { it.write(content!!.toByteArray(Charsets.UTF_8)) }
                result.success(true)
            } else {
                val stream = activity.contentResolver.openInputStream(uri)
                    ?: throw java.io.IOException("Could not open $uri for reading")
                result.success(stream.use { it.readBytes().toString(Charsets.UTF_8) })
            }
        } catch (e: Exception) {
            result.error("FILE_FAILED", e.message ?: "File access failed", null)
        }
        return true
    }

    private companion object {
        const val REQUEST_SAVE = 4001
        const val REQUEST_OPEN = 4002
    }
}
