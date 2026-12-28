package com.example.eagles

import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.provider.OpenableColumns
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.util.concurrent.ExecutorService
import java.util.concurrent.Executors

class MainActivity : FlutterActivity() {
    private val main = Handler(Looper.getMainLooper())
    private val inspector by lazy { ApkInspector(applicationContext) }
    private val messages by lazy { MessageReader(applicationContext) }
    private val phone by lazy { PhoneInspector(applicationContext) }
    private lateinit var worker: ExecutorService
    private var channel: MethodChannel? = null
    private var sharedApk: Uri? = null
    private var sharedText: String? = null
    private var permissionAnswer: MethodChannel.Result? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        // A recreated activity still holds the old intent, which was already handled.
        if (savedInstanceState == null) {
            sharedApk = apkFrom(intent)
            sharedText = textFrom(intent)
        }
        super.onCreate(savedInstanceState)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        sharedApk = apkFrom(intent)
        sharedText = textFrom(intent)
        if (sharedApk != null || sharedText != null) channel?.invokeMethod("shared", null)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        worker = Executors.newFixedThreadPool(2)
        channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "eagles/apk").apply {
            setMethodCallHandler { call, result ->
                when (call.method) {
                    "locate" -> inBackground(result) { inspector.locate(call.required("packageName")) }
                    "fingerprint" -> inBackground(result) { ApkScanner.fingerprint(call.required("path")) }
                    "manifest" -> inBackground(result) {
                        inspector.manifest(call.required("path"), call.argument("packageName"))
                    }
                    "links" -> inBackground(result) { ApkScanner.links(call.required("paths")) }
                    "code" -> inBackground(result) { ApkScanner.code(call.required("paths")) }
                    "takeSharedApk" -> inBackground(result) { takeSharedApk() }
                    "takeSharedText" -> result.success(sharedText.also { sharedText = null })
                    "messagesAllowed" -> result.success(messages.isAllowed)
                    "allowMessages" -> askForMessages(result)
                    "messages" -> inBackground(result) { messages.withLinks(call.required("limit")) }
                    "phone" -> inBackground(result) { phone.status() }
                    "access" -> inBackground(result) { phone.access() }
                    "changes" -> inBackground(result) { phone.changes() }
                    "openSettings" -> inBackground(result) {
                        phone.openSettings(call.required("kind"), call.argument("packageName"))
                        null
                    }
                    "share" -> inBackground(result) {
                        phone.share(call.required("text"))
                        null
                    }
                    else -> result.notImplemented()
                }
            }
        }
    }

    private fun askForMessages(result: MethodChannel.Result) {
        permissionAnswer?.success(false)
        permissionAnswer = result
        requestPermissions(MessageReader.permissions, MESSAGES_REQUEST)
    }

    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<out String>, grantResults: IntArray) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode != MESSAGES_REQUEST) return
        permissionAnswer?.success(messages.isAllowed)
        permissionAnswer = null
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        channel?.setMethodCallHandler(null)
        channel = null
        worker.shutdownNow()
        super.cleanUpFlutterEngine(flutterEngine)
    }

    /** Does the work off the main thread and always answers, also when it fails. */
    private fun inBackground(result: MethodChannel.Result, work: () -> Any?) {
        worker.execute {
            val outcome = runCatching(work)
            main.post {
                outcome.fold(
                    onSuccess = result::success,
                    onFailure = { result.error("apk", it.message ?: it.javaClass.simpleName, null) },
                )
            }
        }
    }

    private fun <T> MethodCall.required(name: String): T =
        argument<T>(name) ?: throw IllegalArgumentException("Missing argument: $name")

    @Suppress("DEPRECATION")
    private fun apkFrom(intent: Intent?): Uri? = when (intent?.action) {
        Intent.ACTION_VIEW -> intent.data
        Intent.ACTION_SEND ->
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                intent.getParcelableExtra(Intent.EXTRA_STREAM, Uri::class.java)
            } else {
                intent.getParcelableExtra(Intent.EXTRA_STREAM)
            }
        else -> null
    }?.takeIf { it.scheme == "content" }

    private fun textFrom(intent: Intent?): String? =
        if (intent?.action == Intent.ACTION_SEND && intent.type == "text/plain") {
            intent.getStringExtra(Intent.EXTRA_TEXT)
        } else {
            null
        }

    /** Copies the APK another app shared with us, because the scan needs a real file. */
    private fun takeSharedApk(): Map<String, String>? {
        val uri = sharedApk ?: return null
        sharedApk = null
        val target = File(cacheDir, "shared.apk")
        contentResolver.openInputStream(uri)?.use { input ->
            target.outputStream().use { input.copyTo(it) }
        } ?: return null
        val name = contentResolver.query(uri, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null)?.use {
            if (it.moveToFirst()) it.getString(0) else null
        }
        return mapOf("path" to target.absolutePath, "name" to (name ?: "Shared APK"))
    }

    private companion object {
        const val MESSAGES_REQUEST = 71
    }
}
