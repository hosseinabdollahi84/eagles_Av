package com.example.eagles

import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.provider.Telephony
import androidx.core.app.NotificationCompat
import io.flutter.FlutterInjector
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.dart.DartExecutor.DartEntrypoint
import io.flutter.plugin.common.MethodChannel

/**
 * Checks the links in a new text message and warns when one is dangerous. Nothing is opened
 * and nothing goes online: only the text of the address is judged.
 */
class MessageReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action != Telephony.Sms.Intents.SMS_RECEIVED_ACTION || !isTurnedOn(context)) return
        val parts = Telephony.Sms.Intents.getMessagesFromIntent(intent).orEmpty().filterNotNull()
        val body = parts.joinToString("") { it.messageBody.orEmpty() }
        if (!MessageReader.mayHaveLink(body)) return
        check(context.applicationContext, parts.first().originatingAddress.orEmpty(), body, goAsync())
    }

    /** Runs the same Dart rules as the app does, without showing anything. */
    private fun check(context: Context, sender: String, body: String, pending: PendingResult) {
        val main = Handler(Looper.getMainLooper())
        var engine: FlutterEngine? = null
        var isDone = false
        fun finish() {
            if (isDone) return
            isDone = true
            engine?.destroy()
            pending.finish()
        }
        // Android stops a receiver that takes too long.
        main.postDelayed(::finish, TIME_LIMIT)

        runCatching {
            val loader = FlutterInjector.instance().flutterLoader()
            loader.startInitialization(context)
            loader.ensureInitializationComplete(context, null)
            engine = FlutterEngine(context, null, false).apply {
                MethodChannel(dartExecutor.binaryMessenger, "eagles/incoming").setMethodCallHandler { call, result ->
                    when (call.method) {
                        "message" -> result.success(mapOf("sender" to sender, "body" to body))
                        "done" -> {
                            val title = call.argument<String>("title")
                            if (title != null) warn(context, title, call.argument<String>("text").orEmpty(), body)
                            result.success(null)
                            main.post(::finish)
                        }
                        else -> result.notImplemented()
                    }
                }
                dartExecutor.executeDartEntrypoint(
                    DartEntrypoint(loader.findAppBundlePath(), LIBRARY, "checkIncomingMessage"),
                )
            }
        }.onFailure { finish() }
    }

    private fun warn(context: Context, title: String, text: String, body: String) {
        val manager = context.getSystemService(NotificationManager::class.java)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            manager.createNotificationChannel(
                NotificationChannel(
                    CHANNEL, context.getString(R.string.channel_links), NotificationManager.IMPORTANCE_HIGH,
                ),
            )
        }
        val id = body.hashCode()
        val open = Intent(context, MainActivity::class.java)
            .setAction(Intent.ACTION_SEND)
            .setType("text/plain")
            .putExtra(Intent.EXTRA_TEXT, body)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP)
        manager.notify(
            id,
            NotificationCompat.Builder(context, CHANNEL)
                .setSmallIcon(R.drawable.ic_scope)
                .setColor(context.getColor(R.color.warning))
                .setContentTitle(title)
                .setContentText(text)
                .setStyle(NotificationCompat.BigTextStyle().bigText(text))
                .setPriority(NotificationCompat.PRIORITY_HIGH)
                .setAutoCancel(true)
                .setContentIntent(
                    PendingIntent.getActivity(
                        context, id, open, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
                    ),
                )
                .build(),
        )
    }

    /** Written by the Dart side through the shared_preferences plugin. */
    private fun isTurnedOn(context: Context) =
        context.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
            .getBoolean("flutter.watch_messages", false)

    private companion object {
        const val CHANNEL = "links"
        const val LIBRARY = "package:eagles/services/message_guard.dart"
        const val TIME_LIMIT = 9000L
    }
}
