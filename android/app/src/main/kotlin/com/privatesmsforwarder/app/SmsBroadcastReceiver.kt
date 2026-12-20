package com.privatesmsforwarder.app

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.provider.Telephony

/**
 * Captures incoming SMS broadcasts directly from the Android telephony stack.
 * Manifest declares android:permission="android.permission.BROADCAST_SMS" so
 * unprivileged apps cannot spoof incoming SMS intents.
 */
class SmsBroadcastReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent?) {
        if (intent?.action != Telephony.Sms.Intents.SMS_RECEIVED_ACTION) return

        val messages = try {
            Telephony.Sms.Intents.getMessagesFromIntent(intent)
        } catch (_: Throwable) {
            null
        } ?: return
        if (messages.isEmpty()) return

        // Group multipart PDUs by originating address to avoid splitting long SMS messages.
        val grouped = LinkedHashMap<String, StringBuilder>()
        var timestampMs = System.currentTimeMillis()
        for (sms in messages) {
            val sender = sms.displayOriginatingAddress ?: sms.originatingAddress ?: "Unknown"
            val part = sms.displayMessageBody ?: sms.messageBody ?: ""
            if (sms.timestampMillis > 0L) {
                timestampMs = sms.timestampMillis
            }
            grouped.getOrPut(sender) { StringBuilder() }.append(part)
        }

        // Extract dual-SIM subscription ID without requesting READ_PHONE_STATE.
        val subId = intent.getIntExtra(
            "android.telephony.extra.SUBSCRIPTION_INDEX",
            intent.getIntExtra("subscription", -1),
        )

        val pendingResult = goAsync()
        ForwardingEngine.executeAsync {
            try {
                for ((sender, bodyBuilder) in grouped) {
                    val body = bodyBuilder.toString()
                    if (body.isNotBlank()) {
                        ForwardingEngine.processIncomingSms(
                            context = context.applicationContext,
                            rawSender = sender,
                            rawBody = body,
                            timestampMs = timestampMs,
                            incomingSubId = subId,
                        )
                    }
                }
            } finally {
                pendingResult.finish()
            }
        }
    }
}
