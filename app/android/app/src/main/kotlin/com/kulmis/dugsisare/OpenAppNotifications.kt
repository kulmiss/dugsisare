package com.kulmis.dugsisare

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent

/**
 * Android shows a push by itself only while the app is in the background. While the app is
 * open, this shows it, so students see the same notification either way.
 */
class OpenAppNotifications(private val context: Context) {
    private val manager = context.getSystemService(NotificationManager::class.java)

    /** High importance: slides in at the top with a sound. AndroidManifest.xml names it for Firebase. */
    fun createChannel() {
        manager.createNotificationChannel(
            NotificationChannel(
                context.getString(R.string.push_channel_id),
                context.getString(R.string.push_channel_name),
                NotificationManager.IMPORTANCE_HIGH,
            ),
        )
    }

    /** False when the student has turned notifications off, so nothing was shown. */
    fun show(messageId: String, title: String?, body: String?): Boolean {
        val channelId = context.getString(R.string.push_channel_id)
        val channel = manager.getNotificationChannel(channelId)
        if (!manager.areNotificationsEnabled() ||
            channel == null ||
            channel.importance == NotificationManager.IMPORTANCE_NONE
        ) {
            return false
        }
        // The Firebase plugin finds the message by this id, so a tap works exactly like a tap
        // on a notification that arrived in the background.
        val open = Intent(context, MainActivity::class.java)
            .addFlags(
                Intent.FLAG_ACTIVITY_NEW_TASK or
                    Intent.FLAG_ACTIVITY_CLEAR_TOP or
                    Intent.FLAG_ACTIVITY_SINGLE_TOP,
            )
            .putExtra("google.message_id", messageId)
        val id = messageId.hashCode()
        val tap = PendingIntent.getActivity(
            context,
            id,
            open,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        manager.notify(
            id,
            Notification.Builder(context, channelId)
                .setSmallIcon(R.drawable.ic_launcher_monochrome)
                .setColor(context.getColor(R.color.ic_launcher_background))
                .setContentTitle(title)
                .setContentText(body)
                .setStyle(Notification.BigTextStyle().bigText(body))
                .setContentIntent(tap)
                .setAutoCancel(true)
                .build(),
        )
        return true
    }
}
