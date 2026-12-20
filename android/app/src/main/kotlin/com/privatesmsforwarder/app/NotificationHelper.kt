package com.privatesmsforwarder.app

import android.Manifest
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build

/**
 * Privacy-safe notifications using framework NotificationManager (zero androidx bloat).
 * Never displays raw SMS message content on lock screen notifications.
 */
object NotificationHelper {
    private const val CHANNEL_STATUS = "psf_status"
    private const val CHANNEL_ERRORS = "psf_errors"

    fun ensureChannels(context: Context) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val manager = context.getSystemService(NotificationManager::class.java) ?: return
        manager.createNotificationChannel(
            NotificationChannel(
                CHANNEL_STATUS,
                "Forwarding Status",
                NotificationManager.IMPORTANCE_LOW,
            ).apply {
                description = "Optional notifications when SMS forwarding succeeds."
                lockscreenVisibility = Notification.VISIBILITY_PRIVATE
            },
        )
        manager.createNotificationChannel(
            NotificationChannel(
                CHANNEL_ERRORS,
                "Forwarding Alerts",
                NotificationManager.IMPORTANCE_DEFAULT,
            ).apply {
                description = "Alerts when SMS forwarding fails or requires attention."
                lockscreenVisibility = Notification.VISIBILITY_PRIVATE
            },
        )
    }

    private fun canNotify(context: Context): Boolean {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            return context.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) ==
                PackageManager.PERMISSION_GRANTED
        }
        return true
    }

    fun notifyStatus(context: Context, title: String, body: String, isError: Boolean) {
        val settings = ConfigRepository.loadSettings(context)
        if (!settings.notificationsEnabled) return
        if (isError && !settings.notifyOnFailure) return
        if (!isError && !settings.notifyOnSuccess) return
        if (!canNotify(context)) return

        ensureChannels(context)
        val manager = context.getSystemService(NotificationManager::class.java) ?: return
        val launchIntent = Intent(context, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
        }
        val pi = PendingIntent.getActivity(
            context,
            if (isError) 201 else 200,
            launchIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )

        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(context, if (isError) CHANNEL_ERRORS else CHANNEL_STATUS)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(context)
        }

        builder
            .setSmallIcon(android.R.drawable.stat_notify_chat)
            .setContentTitle(title)
            .setContentText(body)
            .setContentIntent(pi)
            .setAutoCancel(true)
            .setVisibility(Notification.VISIBILITY_PRIVATE)

        val notificationId = (System.currentTimeMillis() and 0x7FFF).toInt() + if (isError) 5000 else 1000
        manager.notify(notificationId, builder.build())
    }
}
