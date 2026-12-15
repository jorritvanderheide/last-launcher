package nl.bw20.last_launcher

import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.Context
import android.content.Intent
import android.content.pm.LauncherApps
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.Process
import android.os.UserHandle
import android.os.UserManager
import android.provider.Settings
import android.app.SearchManager
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/**
 * The apps of every profile and their pinned shortcuts: listing them,
 * opening them, App info, the apps a search prefix can hand off to, and the
 * default-launcher role.
 */
class AppsHandler(private val activity: Activity) : ChannelHandler {
    private val packageManager get() = activity.packageManager

    override fun handle(call: MethodCall, result: MethodChannel.Result): Boolean {
        when (call.method) {
            "getInstalledApps" -> result.success(installedApps())
            "launchApp" -> {
                val packageName = call.required<String>("packageName", result) ?: return true
                val isWork = call.argument<Boolean>("isWorkApp") ?: false
                val shortcutId = call.argument<String>("shortcutId")
                result.success(
                    if (shortcutId != null) {
                        launchShortcut(packageName, shortcutId, isWork)
                    } else {
                        launchApp(packageName, isWork)
                    },
                )
            }
            "openAppInfo" -> {
                val packageName = call.required<String>("packageName", result) ?: return true
                try {
                    openAppInfo(packageName)
                    result.success(null)
                } catch (e: Exception) {
                    result.error("OPEN_APP_INFO_FAILED", e.message ?: "Unable to open app info", null)
                }
            }
            "openOwnAppInfo" -> {
                openAppInfo(activity.packageName)
                result.success(null)
            }
            "removeShortcut" -> {
                val packageName = call.required<String>("packageName", result) ?: return true
                val shortcutId = call.required<String>("shortcutId", result) ?: return true
                removeShortcut(packageName, shortcutId, call.argument<Boolean>("isWorkApp") ?: false)
                result.success(null)
            }
            "hasWorkProfile" -> result.success(profiles().any { it != Process.myUserHandle() })
            "openLink" -> {
                val uri = call.required<String>("uri", result) ?: return true
                result.success(openLink(uri, call.argument<String>("package")))
            }
            "appsForLink" -> {
                val uri = call.required<String>("uri", result) ?: return true
                result.success(appsFor(Intent(Intent.ACTION_VIEW, Uri.parse(uri))))
            }
            "appsWithSearch" -> result.success(appsFor(Intent(Intent.ACTION_SEARCH)))
            "searchInApp" -> {
                val pkg = call.required<String>("package", result) ?: return true
                val query = call.required<String>("query", result) ?: return true
                result.success(searchInApp(pkg, query))
            }
            "isDefaultLauncher" -> result.success(isDefaultLauncher())
            "requestDefaultLauncher" -> {
                requestDefaultLauncher()
                result.success(null)
            }
            else -> return false
        }
        return true
    }

    private fun launcherApps() =
        activity.getSystemService(Context.LAUNCHER_APPS_SERVICE) as LauncherApps?

    private fun userManager() = activity.getSystemService(Context.USER_SERVICE) as UserManager?

    private fun profiles(): List<UserHandle> =
        userManager()?.userProfiles ?: listOf(Process.myUserHandle())

    // ------------------------------------------------------------------
    // Listing and launching
    // ------------------------------------------------------------------

    private fun installedApps(): List<Map<String, Any?>> {
        val launcherApps = launcherApps() ?: return emptyList()
        val userManager = userManager()
        val currentUser = Process.myUserHandle()
        val result = mutableListOf<Map<String, Any?>>()

        for (profile in profiles()) {
            val isWork = profile != currentUser
            if (isWork && Build.VERSION.SDK_INT >= Build.VERSION_CODES.N &&
                userManager?.isQuietModeEnabled(profile) == true) continue
            for (activityInfo in launcherApps.getActivityList(null, profile)) {
                val packageName = activityInfo.applicationInfo.packageName
                if (packageName == activity.packageName) continue
                result.add(
                    mapOf(
                        "packageName" to packageName,
                        "label" to (activityInfo.label?.toString() ?: ""),
                        "isWorkApp" to isWork,
                    ),
                )
            }
            result.addAll(pinnedShortcuts(launcherApps, profile, isWork))
        }
        return result
    }

    /** Opens the app; false when it isn't there, or won't start. */
    private fun launchApp(targetPackageName: String, useWorkProfile: Boolean): Boolean {
        if (!useWorkProfile) {
            val intent = packageManager.getLaunchIntentForPackage(targetPackageName)
            if (intent != null) {
                intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                if (!startIfPossible(intent)) return false
                @Suppress("DEPRECATION")
                activity.overridePendingTransition(0, 0)
                return true
            }
            // Not in the personal profile: a pin from before work profiles
            // were supported carries no work flag, so try the work profile.
        }
        return launchInOtherProfile(targetPackageName)
    }

    private fun launchInOtherProfile(targetPackageName: String): Boolean {
        val launcherApps = launcherApps() ?: return false
        val profiles = userManager()?.userProfiles ?: return false
        for (profile in profiles) {
            if (profile == Process.myUserHandle()) continue
            val activityList = launcherApps.getActivityList(targetPackageName, profile)
            if (activityList.isNotEmpty()) {
                return try {
                    launcherApps.startMainActivity(activityList[0].componentName, profile, null, null)
                    true
                } catch (_: Exception) {
                    // A locked or paused profile, or an activity gone since listing.
                    false
                }
            }
        }
        return false
    }

    private fun openAppInfo(targetPackageName: String) {
        val intent = Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS).apply {
            data = Uri.fromParts("package", targetPackageName, null)
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        }
        activity.startActivity(intent)
    }

    // ------------------------------------------------------------------
    // Pinned shortcuts (installed web apps, website shortcuts, ...)
    // ------------------------------------------------------------------

    /**
     * Shortcuts pinned to this launcher, listed like apps. Only the default
     * launcher may read them, so this is empty until it is one.
     */
    private fun pinnedShortcuts(
        launcherApps: LauncherApps,
        profile: UserHandle,
        isWork: Boolean,
    ): List<Map<String, Any?>> {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.N_MR1) return emptyList()
        if (!launcherApps.hasShortcutHostPermission()) return emptyList()
        val query = LauncherApps.ShortcutQuery()
            .setQueryFlags(LauncherApps.ShortcutQuery.FLAG_MATCH_PINNED)
        val shortcuts = try {
            launcherApps.getShortcuts(query, profile)
        } catch (_: Exception) {
            // A locked profile or a lost default-launcher role.
            null
        } ?: return emptyList()
        return shortcuts.mapNotNull { shortcut ->
            if (!shortcut.isEnabled) return@mapNotNull null
            val label = (shortcut.shortLabel ?: shortcut.longLabel)?.toString()
            if (label.isNullOrBlank()) return@mapNotNull null
            mapOf(
                "packageName" to shortcut.`package`,
                "label" to label,
                "isWorkApp" to isWork,
                "shortcutId" to shortcut.id,
            )
        }
    }

    private fun launchShortcut(packageName: String, shortcutId: String, isWork: Boolean): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.N_MR1) return false
        val launcherApps = launcherApps() ?: return false
        val user = profileFor(isWork) ?: return false
        return try {
            launcherApps.startShortcut(packageName, shortcutId, null, null, user)
            true
        } catch (_: Exception) {
            // The shortcut was disabled or removed by its app since listing.
            false
        }
    }

    /** Unpins one shortcut: pinning is per package, so re-pin the others. */
    private fun removeShortcut(packageName: String, shortcutId: String, isWork: Boolean) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.N_MR1) return
        val launcherApps = launcherApps() ?: return
        if (!launcherApps.hasShortcutHostPermission()) return
        val user = profileFor(isWork) ?: return
        val query = LauncherApps.ShortcutQuery()
            .setPackage(packageName)
            .setQueryFlags(LauncherApps.ShortcutQuery.FLAG_MATCH_PINNED)
        try {
            val remaining = launcherApps.getShortcuts(query, user)
                ?.map { it.id }
                ?.filter { it != shortcutId }
                ?: return
            launcherApps.pinShortcuts(packageName, remaining, user)
        } catch (_: Exception) {
            // Nothing to unpin if the profile is locked or the role was lost.
        }
    }

    private fun profileFor(isWork: Boolean): UserHandle? {
        val currentUser = Process.myUserHandle()
        if (!isWork) return currentUser
        val userManager = userManager() ?: return null
        return userManager.userProfiles.firstOrNull { it != currentUser }
    }

    // ------------------------------------------------------------------
    // Search prefix actions
    // ------------------------------------------------------------------

    /** Opens [uri] like any link, in [pkg] if given. False if nothing can. */
    private fun openLink(uri: String, pkg: String?): Boolean {
        val intent = Intent(Intent.ACTION_VIEW, Uri.parse(uri))
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        if (pkg != null) intent.setPackage(pkg)
        return startIfPossible(intent)
    }

    /** Hands [query] to [pkg]'s own search. False if it has none. */
    private fun searchInApp(pkg: String, query: String): Boolean {
        val intent = Intent(Intent.ACTION_SEARCH)
            .setPackage(pkg)
            .putExtra(SearchManager.QUERY, query)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        return startIfPossible(intent)
    }

    /**
     * The apps that can handle [intent], by name, for the pickers in the
     * prefix editor. Personal profile only: other profiles' apps can't be
     * started this way.
     */
    private fun appsFor(intent: Intent): List<Map<String, String>> {
        @Suppress("DEPRECATION")
        val resolved = packageManager.queryIntentActivities(
            intent,
            PackageManager.MATCH_DEFAULT_ONLY,
        )
        return resolved
            .map { it.activityInfo.applicationInfo }
            .filter { it.packageName != activity.packageName }
            .distinctBy { it.packageName }
            .map { mapOf("packageName" to it.packageName, "label" to it.loadLabel(packageManager).toString()) }
            .sortedBy { it.getValue("label").lowercase() }
    }

    private fun startIfPossible(intent: Intent): Boolean = try {
        activity.startActivity(intent)
        true
    } catch (_: ActivityNotFoundException) {
        false
    } catch (_: SecurityException) {
        false
    }

    // ------------------------------------------------------------------
    // Default-launcher role
    // ------------------------------------------------------------------

    private fun isDefaultLauncher(): Boolean {
        val intent = Intent(Intent.ACTION_MAIN).apply {
            addCategory(Intent.CATEGORY_HOME)
        }
        val resolved = packageManager.resolveActivity(intent, 0) ?: return false
        return resolved.activityInfo.packageName == activity.packageName
    }

    private fun requestDefaultLauncher() {
        // ROLE_HOME is declared requestable=false in the platform role config,
        // so RoleManager.createRequestRoleIntent(ROLE_HOME) opens an activity
        // that finishes immediately. ACTION_HOME_SETTINGS reliably opens the
        // system "Default home app" picker on every Android version.
        val intent = Intent(Settings.ACTION_HOME_SETTINGS)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        try {
            activity.startActivity(intent)
        } catch (_: Exception) {
            // No-op if the device exposes no home-app settings screen.
        }
    }
}
