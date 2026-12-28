package com.example.eagles

import android.Manifest
import android.accessibilityservice.AccessibilityServiceInfo
import android.app.AppOpsManager
import android.app.KeyguardManager
import android.app.admin.DevicePolicyManager
import android.content.Context
import android.content.Intent
import android.content.pm.ApplicationInfo
import android.content.pm.PackageInfo
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.provider.Settings
import android.provider.Telephony
import android.view.accessibility.AccessibilityManager
import java.io.File

/** Looks at the phone's own protection and at what its apps are allowed to do right now. */
class PhoneInspector(private val context: Context) {
    private val packages: PackageManager = context.packageManager

    fun status(): Map<String, Any?> = mapOf(
        "screenLock" to context.getSystemService(KeyguardManager::class.java).isDeviceSecure,
        "usbDebugging" to isOn(Settings.Global.ADB_ENABLED),
        "developerOptions" to isOn(Settings.Global.DEVELOPMENT_SETTINGS_ENABLED),
        "patch" to Build.VERSION.SECURITY_PATCH,
        "android" to Build.VERSION.RELEASE,
        "rooted" to isRooted(),
    )

    /** Apps the user installed, with the time each one last changed. */
    fun changes(): Map<String, Long> = userApps(0)
        .filter { it.packageName != context.packageName }
        .associate { it.packageName to it.lastUpdateTime }

    /** Every installed app that holds a sensitive access, granted and not just requested. This app too. */
    fun access(): List<Map<String, Any>> {
        val screenReaders = context.getSystemService(AccessibilityManager::class.java)
            .getEnabledAccessibilityServiceList(AccessibilityServiceInfo.FEEDBACK_ALL_MASK)
            .mapTo(mutableSetOf()) { it.resolveInfo.serviceInfo.packageName }
        val admins = context.getSystemService(DevicePolicyManager::class.java)
            .activeAdmins.orEmpty().mapTo(mutableSetOf()) { it.packageName }
        val listeners = Settings.Secure.getString(context.contentResolver, "enabled_notification_listeners")
            .orEmpty().split(':').mapTo(mutableSetOf()) { it.substringBefore('/') }
        val smsApp = runCatching { Telephony.Sms.getDefaultSmsPackage(context) }.getOrNull()

        return userApps(PackageManager.GET_PERMISSIONS).mapNotNull { info ->
            val app = info.applicationInfo ?: return@mapNotNull null
            val kinds = buildSet {
                if (info.packageName in screenReaders) add("screen")
                if (info.packageName in admins) add("admin")
                if (info.packageName in listeners) add("notifications")
                if (drawsOverApps(info, app)) add("overlay")
                granted(info).mapNotNullTo(this) { groups[it] }
            }
            if (kinds.isEmpty()) return@mapNotNull null
            mapOf(
                "packageName" to info.packageName,
                "name" to app.loadLabel(packages).toString(),
                "isSmsApp" to (info.packageName == smsApp),
                "isThisApp" to (info.packageName == context.packageName),
                "kinds" to kinds.toList(),
            )
        }
    }

    /** Opens the settings screen where the user can change [kind]. */
    fun openSettings(kind: String, packageName: String?) {
        val action = when (kind) {
            "screen" -> Settings.ACTION_ACCESSIBILITY_SETTINGS
            "admin", "lock" -> Settings.ACTION_SECURITY_SETTINGS
            "notifications" -> Settings.ACTION_NOTIFICATION_LISTENER_SETTINGS
            "developer" -> Settings.ACTION_APPLICATION_DEVELOPMENT_SETTINGS
            "update" -> "android.settings.SYSTEM_UPDATE_SETTINGS"
            else -> Settings.ACTION_APPLICATION_DETAILS_SETTINGS
        }
        val intent = Intent(action).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        if (action == Settings.ACTION_APPLICATION_DETAILS_SETTINGS) {
            intent.data = Uri.fromParts("package", packageName ?: context.packageName, null)
        }
        // Some phones leave a settings screen out. The main one always exists.
        runCatching { context.startActivity(intent) }.onFailure {
            context.startActivity(Intent(Settings.ACTION_SETTINGS).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
        }
    }

    fun share(text: String) {
        val send = Intent(Intent.ACTION_SEND).setType("text/plain").putExtra(Intent.EXTRA_TEXT, text)
        context.startActivity(Intent.createChooser(send, null).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
    }

    private fun userApps(flags: Int): List<PackageInfo> = packages.getInstalledPackages(flags).filter { info ->
        val app = info.applicationInfo
        app != null && app.flags and ApplicationInfo.FLAG_SYSTEM == 0
    }

    private fun granted(info: PackageInfo): List<String> {
        val flags = info.requestedPermissionsFlags ?: return emptyList()
        return info.requestedPermissions.orEmpty().filterIndexed { index, _ ->
            flags[index] and PackageInfo.REQUESTED_PERMISSION_GRANTED != 0
        }
    }

    @Suppress("DEPRECATION")
    private fun drawsOverApps(info: PackageInfo, app: ApplicationInfo): Boolean {
        if (info.requestedPermissions?.contains(Manifest.permission.SYSTEM_ALERT_WINDOW) != true) return false
        val ops = context.getSystemService(AppOpsManager::class.java)
        return runCatching {
            ops.checkOpNoThrow(AppOpsManager.OPSTR_SYSTEM_ALERT_WINDOW, app.uid, info.packageName) ==
                AppOpsManager.MODE_ALLOWED
        }.getOrDefault(false)
    }

    private fun isOn(setting: String): Boolean =
        runCatching { Settings.Global.getInt(context.contentResolver, setting, 0) == 1 }.getOrDefault(false)

    private fun isRooted(): Boolean =
        Build.TAGS?.contains("test-keys") == true || suPaths.any { runCatching { File(it).exists() }.getOrDefault(false) }

    private companion object {
        val suPaths = listOf(
            "/system/bin/su",
            "/system/xbin/su",
            "/sbin/su",
            "/vendor/bin/su",
            "/data/local/bin/su",
            "/data/local/xbin/su",
            "/system/app/Superuser.apk",
        )

        val groups = mapOf(
            Manifest.permission.READ_SMS to "sms",
            Manifest.permission.RECEIVE_SMS to "sms",
            Manifest.permission.READ_CALL_LOG to "calls",
            Manifest.permission.RECORD_AUDIO to "microphone",
            Manifest.permission.CAMERA to "camera",
            Manifest.permission.ACCESS_FINE_LOCATION to "location",
            Manifest.permission.ACCESS_COARSE_LOCATION to "location",
            Manifest.permission.READ_CONTACTS to "contacts",
        )
    }
}
