package com.privatesmsforwarder.app

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

/**
 * Restores persistent offline queue JobScheduler tasks after device reboot or app update.
 * Does NOT re-send already-submitted messages; deduplication persists in SQLite.
 */
class BootReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent?) {
        val action = intent?.action ?: return
        if (action != Intent.ACTION_BOOT_COMPLETED && action != Intent.ACTION_MY_PACKAGE_REPLACED) return

        val pending = goAsync()
        ForwardingEngine.executeAsync {
            try {
                val appContext = context.applicationContext
                ConfigRepository.ensureInitialized(appContext)
                val settings = ConfigRepository.loadSettings(appContext)
                LocalDatabase.getInstance(appContext).pruneOldRecords(settings.retentionDays)
                ForwardingEngine.rescheduleAllPending(appContext)
            } finally {
                pending.finish()
            }
        }
    }
}
