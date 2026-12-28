package com.example.eagles

import android.Manifest
import android.content.Context
import android.content.pm.PackageManager
import android.os.Build
import android.provider.Telephony

/** Reads text messages from the inbox. They never leave the phone. */
class MessageReader(private val context: Context) {
    val isAllowed get() = context.checkSelfPermission(Manifest.permission.READ_SMS) == PackageManager.PERMISSION_GRANTED

    /** The newest messages that may carry a link, at most [limit] of them. */
    fun withLinks(limit: Int): List<Map<String, Any?>> {
        val columns = arrayOf(Telephony.Sms.ADDRESS, Telephony.Sms.BODY, Telephony.Sms.DATE)
        val found = mutableListOf<Map<String, Any?>>()
        context.contentResolver.query(
            Telephony.Sms.Inbox.CONTENT_URI, columns, null, null, "${Telephony.Sms.DATE} DESC",
        )?.use { rows ->
            while (rows.moveToNext() && found.size < limit) {
                val body = rows.getString(1) ?: continue
                if (mayHaveLink(body)) {
                    found.add(mapOf("sender" to rows.getString(0), "body" to body, "date" to rows.getLong(2)))
                }
            }
        }
        return found
    }

    companion object {
        /** Everything [withLinks] and the live check need, asked for only when the user turns them on. */
        val permissions = buildList {
            add(Manifest.permission.READ_SMS)
            add(Manifest.permission.RECEIVE_SMS)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) add(Manifest.permission.POST_NOTIFICATIONS)
        }.toTypedArray()

        private val linkHint = Regex("""[A-Za-z0-9]\.[A-Za-z]{2,}|https?://""", RegexOption.IGNORE_CASE)

        /** A quick look, so ordinary messages cost nothing. The real check happens in Dart. */
        fun mayHaveLink(body: String) = linkHint.containsMatchIn(body)
    }
}
