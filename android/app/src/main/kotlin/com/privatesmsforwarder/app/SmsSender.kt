package com.privatesmsforwarder.app

import android.Manifest
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import android.telephony.SmsManager
import java.util.concurrent.ConcurrentHashMap

/**
 * Native SMS-to-SMS forwarding engine supporting:
 * - International E.164 phone numbers
 * - Multipart / long SMS splitting
 * - Dual SIM routing without requesting READ_PHONE_STATE
 * - Per-part SENT and DELIVERED status reports
 */
object SmsSender {
    const val ACTION_SMS_SENT = "com.privatesmsforwarder.app.SMS_SENT"
    const val ACTION_SMS_DELIVERED = "com.privatesmsforwarder.app.SMS_DELIVERED"

    data class PartTracker(val totalParts: Int, var sentOk: Int = 0, var deliveredOk: Int = 0, var failed: Boolean = false)
    private val partTrackers = ConcurrentHashMap<String, PartTracker>()

    data class SendResult(
        val accepted: Boolean,
        val retryable: Boolean = false,
        val errorCode: String = "",
        val errorReason: String = "",
        val partsCount: Int = 0,
    )

    fun hasPermission(context: Context): Boolean =
        context.checkSelfPermission(Manifest.permission.SEND_SMS) == PackageManager.PERMISSION_GRANTED

    private fun resolveSmsManager(context: Context, settings: AppSettings, incomingSubId: Int): SmsManager {
        val targetSubId = when (settings.defaultSimMode) {
            "same_as_received" -> if (incomingSubId >= 0) incomingSubId else SmsManager.getDefaultSmsSubscriptionId()
            "sub_id" -> if (settings.defaultSimSubId >= 0) settings.defaultSimSubId else SmsManager.getDefaultSmsSubscriptionId()
            else -> SmsManager.getDefaultSmsSubscriptionId()
        }

        return try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                val base = context.getSystemService(SmsManager::class.java)
                if (targetSubId >= 0) base.createForSubscriptionId(targetSubId) else base
            } else {
                @Suppress("DEPRECATION")
                if (targetSubId >= 0) SmsManager.getSmsManagerForSubscriptionId(targetSubId) else SmsManager.getDefault()
            }
        } catch (_: Throwable) {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                context.getSystemService(SmsManager::class.java)
            } else {
                @Suppress("DEPRECATION")
                SmsManager.getDefault()
            }
        }
    }

    fun sendMultipartSms(
        context: Context,
        queueItemId: String,
        destinationE164: String,
        messageText: String,
        settings: AppSettings,
        incomingSubId: Int,
        explicitSubId: Int? = null,
    ): SendResult {
        if (!hasPermission(context)) {
            return SendResult(
                accepted = false,
                retryable = false,
                errorCode = "PERMISSION_DENIED",
                errorReason = "SEND_SMS permission is not granted.",
            )
        }
        val normalized = PhoneValidator.normalizeE164(destinationE164)
            ?: return SendResult(
                accepted = false,
                retryable = false,
                errorCode = "INVALID_RECIPIENT",
                errorReason = "Invalid destination SMS phone number.",
            )
        val cleanText = PhoneValidator.sanitizeText(messageText, 1600)
        if (cleanText.isEmpty()) {
            return SendResult(
                accepted = false,
                retryable = false,
                errorCode = "EMPTY_MESSAGE",
                errorReason = "SMS body cannot be empty.",
            )
        }

        val effectiveSettings = if (explicitSubId != null && explicitSubId >= 0) {
            settings.copy(defaultSimMode = "sub_id", defaultSimSubId = explicitSubId)
        } else {
            settings
        }

        return try {
            val smsManager = resolveSmsManager(context, effectiveSettings, incomingSubId)
            val parts = smsManager.divideMessage(cleanText)
            val totalParts = maxOf(1, parts.size)
            partTrackers[queueItemId] = PartTracker(totalParts)

            val sentIntents = ArrayList<PendingIntent>(totalParts)
            val deliveredIntents = ArrayList<PendingIntent>(totalParts)
            val flags = PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE

            for (idx in 0 until totalParts) {
                val reqBase = ((queueItemId.hashCode() and 0x00FFFFFF) * 31) + (idx * 2)
                val sentIntent = Intent(ACTION_SMS_SENT).apply {
                    setClass(context, SmsStatusReceiver::class.java)
                    setPackage(context.packageName)
                    putExtra("queueItemId", queueItemId)
                    putExtra("partIndex", idx)
                    putExtra("totalParts", totalParts)
                }
                val deliveredIntent = Intent(ACTION_SMS_DELIVERED).apply {
                    setClass(context, SmsStatusReceiver::class.java)
                    setPackage(context.packageName)
                    putExtra("queueItemId", queueItemId)
                    putExtra("partIndex", idx)
                    putExtra("totalParts", totalParts)
                }
                sentIntents.add(PendingIntent.getBroadcast(context, reqBase, sentIntent, flags))
                deliveredIntents.add(PendingIntent.getBroadcast(context, reqBase + 1, deliveredIntent, flags))
            }

            if (totalParts == 1) {
                smsManager.sendTextMessage(normalized, null, parts[0], sentIntents[0], deliveredIntents[0])
            } else {
                smsManager.sendMultipartTextMessage(normalized, null, parts, sentIntents, deliveredIntents)
            }
            SendResult(accepted = true, partsCount = totalParts)
        } catch (se: SecurityException) {
            SendResult(
                accepted = false,
                retryable = false,
                errorCode = "SECURITY_ERROR",
                errorReason = "Android denied SMS transmission permission.",
            )
        } catch (t: Throwable) {
            SendResult(
                accepted = false,
                retryable = true,
                errorCode = "SMS_DISPATCH_ERROR",
                errorReason = t.message?.take(140) ?: "Failed to submit SMS to radio.",
            )
        }
    }

    fun getTracker(queueItemId: String, totalParts: Int): PartTracker =
        partTrackers.computeIfAbsent(queueItemId) { PartTracker(maxOf(1, totalParts)) }

    fun removeTracker(queueItemId: String) {
        partTrackers.remove(queueItemId)
    }
}
