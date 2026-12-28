package com.example.eagles

import android.content.Context
import android.content.pm.ApplicationInfo
import android.content.pm.PackageInfo
import android.content.pm.PackageManager
import android.graphics.Bitmap
import android.graphics.Canvas
import android.os.Build
import android.provider.Telephony
import java.io.ByteArrayInputStream
import java.io.ByteArrayOutputStream
import java.io.File
import java.security.cert.CertificateFactory
import java.security.cert.X509Certificate

/** Everything the scan needs from Android's package manager. */
class ApkInspector(private val context: Context) {
    private val packages: PackageManager = context.packageManager

    /** The installed base APK and its splits. They are readable in place, no copy needed. */
    fun locate(packageName: String): Map<String, Any> {
        val app = packages.getApplicationInfo(packageName, 0)
        return mapOf(
            "path" to app.sourceDir,
            "splits" to (app.splitSourceDirs?.toList() ?: emptyList<String>()),
        )
    }

    fun manifest(path: String, installedPackage: String?): Map<String, Any?>? {
        val info = (if (installedPackage != null) installedInfo(installedPackage) else archiveInfo(path)) ?: return null
        val app = info.applicationInfo ?: return null
        if (installedPackage == null) {
            app.sourceDir = path
            app.publicSourceDir = path
        }

        val bindings = buildSet {
            info.services?.forEach { service -> service.permission?.let(::add) }
            info.receivers?.forEach { receiver -> receiver.permission?.let(::add) }
        }

        return mapOf(
            "appName" to app.loadLabel(packages).toString(),
            "packageName" to info.packageName,
            "version" to (info.versionName ?: ""),
            "permissions" to (info.requestedPermissions?.toList() ?: emptyList<String>()),
            "bindings" to bindings.toList(),
            "targetSdk" to app.targetSdkVersion,
            "debuggable" to (app.flags and ApplicationInfo.FLAG_DEBUGGABLE != 0),
            "system" to (installedPackage != null && app.flags and ApplicationInfo.FLAG_SYSTEM != 0),
            "signer" to signer(info),
            "installer" to installedPackage?.let(::installerOf),
            "launchable" to installedPackage?.let { packages.getLaunchIntentForPackage(it) != null },
            "smsApp" to (installedPackage != null && installedPackage == defaultSmsApp()),
            "icon" to runCatching { icon(app) }.getOrNull(),
        )
    }

    private fun installedInfo(packageName: String): PackageInfo =
        // The component lists of very large apps can overflow the binder buffer.
        runCatching { packages.getPackageInfo(packageName, DETAILS or COMPONENTS) }
            .getOrElse { packages.getPackageInfo(packageName, DETAILS) }

    private fun archiveInfo(path: String): PackageInfo? =
        if (!File(path).exists()) null
        else packages.getPackageArchiveInfo(path, DETAILS or COMPONENTS)
            ?: packages.getPackageArchiveInfo(path, PackageManager.GET_PERMISSIONS)

    private fun defaultSmsApp(): String? = runCatching { Telephony.Sms.getDefaultSmsPackage(context) }.getOrNull()

    @Suppress("DEPRECATION")
    private fun signer(info: PackageInfo): String? {
        // GET_SIGNING_CERTIFICATES returns nothing for APK files on several Android versions.
        val raw = info.signatures?.firstOrNull()?.toByteArray() ?: return null
        return runCatching {
            val certificate = CertificateFactory.getInstance("X.509")
                .generateCertificate(ByteArrayInputStream(raw)) as X509Certificate
            certificate.subjectX500Principal.name
        }.getOrNull()
    }

    @Suppress("DEPRECATION")
    private fun installerOf(packageName: String): String? = runCatching {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            packages.getInstallSourceInfo(packageName).installingPackageName
        } else {
            packages.getInstallerPackageName(packageName)
        }
    }.getOrNull()

    private fun icon(app: ApplicationInfo): ByteArray {
        val drawable = app.loadIcon(packages)
        val bitmap = Bitmap.createBitmap(ICON_SIZE, ICON_SIZE, Bitmap.Config.ARGB_8888)
        drawable.setBounds(0, 0, ICON_SIZE, ICON_SIZE)
        drawable.draw(Canvas(bitmap))
        return ByteArrayOutputStream().use { out ->
            bitmap.compress(Bitmap.CompressFormat.PNG, 100, out)
            bitmap.recycle()
            out.toByteArray()
        }
    }

    @Suppress("DEPRECATION")
    private companion object {
        const val ICON_SIZE = 144
        const val DETAILS = PackageManager.GET_PERMISSIONS or PackageManager.GET_SIGNATURES
        const val COMPONENTS = PackageManager.GET_SERVICES or PackageManager.GET_RECEIVERS or
            PackageManager.MATCH_DISABLED_COMPONENTS
    }
}
