package com.pawkeys.keyboard.otp

import android.app.Notification
import android.content.ComponentName
import android.content.Context
import android.os.SystemClock
import android.provider.Settings
import android.service.notification.NotificationListenerService
import android.service.notification.StatusBarNotification
import com.pawkeys.keyboard.engine.OtpDetector

/** The latest one-time code, kept in memory only and forgotten after [TTL_MS]. */
object OtpStore {
    data class Otp(val code: String, val from: String, val time: Long)

    private const val TTL_MS = 5 * 60 * 1000L
    private var latest: Otp? = null
    var onChanged: (() -> Unit)? = null

    val current: Otp?
        get() = latest?.takeIf { SystemClock.elapsedRealtime() - it.time < TTL_MS }

    fun offer(code: String, from: String) {
        latest = Otp(code, from, SystemClock.elapsedRealtime())
        onChanged?.invoke()
    }

    /** Pasted or dismissed: a code is only offered once. */
    fun clear() {
        latest = null
        onChanged?.invoke()
    }

    fun isAccessGranted(context: Context): Boolean {
        val enabled = Settings.Secure.getString(context.contentResolver, "enabled_notification_listeners") ?: return false
        val me = ComponentName(context, OtpListener::class.java).flattenToString()
        return enabled.split(':').any { it == me }
    }
}

/**
 * With the user's permission (Notification access), watches new notifications
 * for one-time codes so the keyboard can offer them. Only the code is kept, in
 * memory, for a few minutes; message text is never stored or sent anywhere.
 */
class OtpListener : NotificationListenerService() {
    override fun onNotificationPosted(sbn: StatusBarNotification) {
        if (sbn.packageName == packageName) return
        val extras = sbn.notification.extras ?: return
        val text = listOfNotNull(
            extras.getCharSequence(Notification.EXTRA_TITLE),
            extras.getCharSequence(Notification.EXTRA_TEXT),
            extras.getCharSequence(Notification.EXTRA_BIG_TEXT),
        ).joinToString(" ")
        val code = OtpDetector.find(text) ?: return
        val app = runCatching {
            packageManager.getApplicationLabel(packageManager.getApplicationInfo(sbn.packageName, 0)).toString()
        }.getOrDefault("Messages")
        OtpStore.offer(code, app)
    }
}
