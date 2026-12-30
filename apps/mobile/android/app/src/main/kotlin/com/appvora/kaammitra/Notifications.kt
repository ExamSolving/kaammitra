package com.appvora.kaammitra

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.media.AudioAttributes
import android.media.RingtoneManager
import android.os.Build

/** The part of the messages that only Android can do. */
class Notifications(private val context: Context) {
    private val manager = context.getSystemService(NotificationManager::class.java)

    /**
     * People can silence each channel by itself in the phone's settings. Android
     * keeps their choice; calling this again only changes the names.
     */
    fun createChannels() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        // The IDs must match PushChannel in functions/src/core/push.ts.
        createChannel("jobs", R.string.channel_jobs, NotificationManager.IMPORTANCE_HIGH)
        createChannel("updates", R.string.channel_updates, NotificationManager.IMPORTANCE_HIGH)
        createChannel("news", R.string.channel_news, NotificationManager.IMPORTANCE_DEFAULT)
    }

    private fun createChannel(id: String, name: Int, importance: Int) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val channel = NotificationChannel(id, context.getString(name), importance)
        channel.enableVibration(true)
        channel.enableLights(true)
        channel.setShowBadge(true)
        manager.createNotificationChannel(channel)
    }

    /**
     * Shows a message while the app is open. Firebase does it only when the app
     * is in the background. False when messages of this app are switched off.
     */
    fun show(message: Map<String, String>): Boolean {
        if (!manager.areNotificationsEnabled()) return false
        val id = message["notificationId"].orEmpty()
        val body = message["body"].orEmpty()
        val open = Intent(context, MainActivity::class.java)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
        TAP_FIELDS.forEach { open.putExtra(EXTRA + it, message[it].orEmpty()) }
        val onTap = PendingIntent.getActivity(
            context,
            id.hashCode(),
            open,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        val notification = builder(message["channel"].orEmpty())
            .setSmallIcon(R.drawable.ic_notification)
            .setColor(context.getColor(R.color.brand_blue))
            .setContentTitle(message["title"])
            .setContentText(body)
            .setStyle(Notification.BigTextStyle().bigText(body))
            .setContentIntent(onTap)
            .setAutoCancel(true)
            .setShowWhen(true)
            .setVisibility(Notification.VISIBILITY_PRIVATE)
            .build()
        // The same tag and number as Firebase, so a message is never there twice.
        manager.notify(id, 0, notification)
        return true
    }

    private fun builder(channel: String): Notification.Builder {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            return Notification.Builder(context, channel)
        }
        @Suppress("DEPRECATION")
        return Notification.Builder(context)
            .setPriority(Notification.PRIORITY_HIGH)
            .setDefaults(Notification.DEFAULT_ALL)
    }

    /** What a tap on such a message says, or null for every other start. */
    fun takeTap(intent: Intent?): Map<String, String>? {
        val id = intent?.getStringExtra(EXTRA + "notificationId") ?: return null
        val isOld = intent.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY != 0
        val tap = TAP_FIELDS.associateWith { intent.getStringExtra(EXTRA + it).orEmpty() }
        // Turning the phone must not open the page once more.
        TAP_FIELDS.forEach { intent.removeExtra(EXTRA + it) }
        return if (isOld || id.isEmpty()) null else tap
    }

    /**
     * The usual message sound while the app is open. Silent when the phone is,
     * with "Do not disturb", and when messages of this app are switched off.
     */
    fun playSound() {
        val isQuiet = manager.currentInterruptionFilter != NotificationManager.INTERRUPTION_FILTER_ALL
        if (isQuiet || !manager.areNotificationsEnabled()) return
        val sound = RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION) ?: return
        val ringtone = RingtoneManager.getRingtone(context, sound) ?: return
        ringtone.audioAttributes = AudioAttributes.Builder()
            .setUsage(AudioAttributes.USAGE_NOTIFICATION)
            .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
            .build()
        ringtone.play()
    }

    /** Takes messages from the notification bar that were read or deleted in the app. */
    fun clear(ids: List<String>) {
        // Firebase shows each one with its ID as the tag and always the number 0.
        ids.forEach { manager.cancel(it, 0) }
    }

    private companion object {
        const val EXTRA = "kaammitra."
        val TAP_FIELDS = listOf("notificationId", "kind", "id")
    }
}
