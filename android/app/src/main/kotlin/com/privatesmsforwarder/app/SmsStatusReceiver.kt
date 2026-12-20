package com.privatesmsforwarder.app

import android.app.Activity
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.telephony.SmsManager

/**
 * Non-exported receiver processing SENT and DELIVERED PendingIntents for multipart SMS.
 * Re-queues transient NO_SERVICE / RADIO_OFF failures with exponential backoff.
 */
class SmsStatusReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent?) {
        val action = intent?.action ?: return
        if (action != SmsSender.ACTION_SMS_SENT && action != SmsSender.ACTION_SMS_DELIVERED) return

        val queueItemId = intent.getStringExtra("queueItemId") ?: return
        val totalParts = intent.getIntExtra("totalParts", 1)
        val result = resultCode

        val pending = goAsync()
        ForwardingEngine.executeAsync {
            try {
                val appContext = context.applicationContext
                val db = LocalDatabase.getInstance(appContext)
                val tracker = SmsSender.getTracker(queueItemId, totalParts)

                if (action == SmsSender.ACTION_SMS_SENT) {
                    if (result == Activity.RESULT_OK) {
                        tracker.sentOk += 1
                        if (!tracker.failed && tracker.sentOk >= tracker.totalParts) {
                            db.updateQueueProgress(queueItemId, ForwardingStatus.SENT, 0, System.currentTimeMillis(), 0L, scrubContent = true)
                            db.updateActivityByQueueId(queueItemId, ForwardingStatus.SENT)
                            NotificationHelper.notifyStatus(appContext, "SMS forwarded", "Carrier accepted forwarded message.", false)
                            ForwardingEngine.notifyStatusChanged("activity_updated")
                        }
                    } else {
                        tracker.failed = true
                        val (code, reason) = mapSmsError(result)
                        val isTransient = result == SmsManager.RESULT_ERROR_NO_SERVICE ||
                            result == SmsManager.RESULT_ERROR_RADIO_OFF
                        val existing = db.getQueueItem(queueItemId)
                        val settings = ConfigRepository.loadSettings(appContext)
                        val nextAttempt = (existing?.retryCount ?: 0) + 1
                        val maxRetries = existing?.maxRetries ?: settings.maxRetries
                        val hasContent = existing != null &&
                            (existing.content.isNotEmpty() || existing.formattedMessage.isNotEmpty())
                        val now = System.currentTimeMillis()

                        if (isTransient && hasContent && nextAttempt < maxRetries) {
                            val delayMs = ForwardingEngine.computeBackoffMs(settings.initialBackoffSeconds, nextAttempt)
                            db.updateQueueProgress(queueItemId, ForwardingStatus.QUEUED, nextAttempt, now, now + delayMs, code, "$reason (will retry)")
                            db.updateActivityByQueueId(queueItemId, ForwardingStatus.QUEUED, code, "$reason (will retry)")
                            ForwardingEngine.scheduleRetryJobs(appContext)
                        } else {
                            db.updateQueueProgress(queueItemId, ForwardingStatus.FAILED, nextAttempt, now, 0L, code, reason, scrubContent = !isTransient)
                            db.updateActivityByQueueId(queueItemId, ForwardingStatus.FAILED, code, reason)
                            NotificationHelper.notifyStatus(appContext, "SMS send failed", reason, true)
                        }
                        ForwardingEngine.notifyStatusChanged("queue_updated")
                        SmsSender.removeTracker(queueItemId)
                    }
                } else if (action == SmsSender.ACTION_SMS_DELIVERED && result == Activity.RESULT_OK) {
                    tracker.deliveredOk += 1
                    if (tracker.deliveredOk >= tracker.totalParts) {
                        db.updateQueueProgress(queueItemId, ForwardingStatus.DELIVERED, 0, System.currentTimeMillis(), 0L, scrubContent = true)
                        db.updateActivityByQueueId(queueItemId, ForwardingStatus.DELIVERED)
                        ForwardingEngine.notifyStatusChanged("activity_updated")
                        SmsSender.removeTracker(queueItemId)
                    }
                }
            } finally {
                pending.finish()
            }
        }
    }

    private fun mapSmsError(resultCode: Int): Pair<String, String> = when (resultCode) {
        SmsManager.RESULT_ERROR_NO_SERVICE -> "NO_SERVICE" to "No cellular service available."
        SmsManager.RESULT_ERROR_NULL_PDU -> "NULL_PDU" to "Invalid SMS PDU."
        SmsManager.RESULT_ERROR_RADIO_OFF -> "RADIO_OFF" to "Cellular radio is off (airplane mode)."
        SmsManager.RESULT_ERROR_LIMIT_EXCEEDED -> "LIMIT_EXCEEDED" to "Android SMS sending limit exceeded."
        SmsManager.RESULT_ERROR_SHORT_CODE_NOT_ALLOWED -> "SHORT_CODE_BLOCKED" to "Short code destination not allowed."
        SmsManager.RESULT_ERROR_GENERIC_FAILURE -> "SMS_GENERIC_FAILURE" to "Carrier rejected SMS transmission."
        else -> "SMS_ERROR_$resultCode" to "SMS transmission failed (code $resultCode)."
    }
}
