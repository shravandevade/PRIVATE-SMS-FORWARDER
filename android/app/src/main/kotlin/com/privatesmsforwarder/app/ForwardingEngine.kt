package com.privatesmsforwarder.app

import android.app.job.JobInfo
import android.app.job.JobScheduler
import android.content.ComponentName
import android.content.Context
import android.os.Build
import java.util.Random
import java.util.UUID
import java.util.concurrent.Executors

/**
 * Pure offline SMS-to-SMS forwarding orchestration engine.
 * Shared by SmsBroadcastReceiver, ForwardRetryJobService, BootReceiver, and MainActivity.
 */
object ForwardingEngine {
    const val JOB_ID_SMS_RETRY = 4102
    private const val MAX_BACKOFF_SECONDS = 6 * 60 * 60L

    private val executor = Executors.newSingleThreadExecutor()
    private val jitterRandom = Random()

    @Volatile
    private var stateChangedListener: ((String) -> Unit)? = null

    fun setStateChangedListener(listener: ((String) -> Unit)?) {
        stateChangedListener = listener
    }

    private fun emitEvent(eventType: String) {
        try {
            stateChangedListener?.invoke(eventType)
        } catch (_: Throwable) {
            // UI may have detached.
        }
    }

    fun executeAsync(task: () -> Unit) {
        executor.execute(task)
    }

    fun processIncomingSms(
        context: Context,
        rawSender: String,
        rawBody: String,
        timestampMs: Long,
        incomingSubId: Int,
    ) {
        val appContext = context.applicationContext
        val db = LocalDatabase.getInstance(appContext)
        ConfigRepository.ensureInitialized(appContext)
        val settings = ConfigRepository.loadSettings(appContext)

        val sender = PhoneValidator.sanitizeSender(rawSender)
        val body = PhoneValidator.sanitizeText(rawBody, 4096)
        if (body.isEmpty()) return

        if (incomingSubId >= 0) db.recordObservedSim(incomingSubId, timestampMs)

        val dedupHash = PhoneValidator.computeDedupHash(sender, body, timestampMs, settings.duplicateWindowSeconds)
        if (!db.claimDedupHash(dedupHash, timestampMs, settings.duplicateWindowSeconds)) return

        val rules = ConfigRepository.loadRules(appContext)
        val destinations = ConfigRepository.loadDestinations(appContext)
        val eval = LocalRuleEngine.evaluate(sender, body, timestampMs, settings, rules, destinations)

        if (eval.blockedByRuleName != null) {
            db.upsertActivity(
                ActivityRecord(
                    id = "act_${UUID.randomUUID().toString().replace("-", "").take(12)}",
                    queueItemId = "",
                    timestampMs = timestampMs,
                    sender = sender,
                    destinationLabel = "Blocked",
                    destinationPhone = "",
                    ruleName = eval.blockedByRuleName,
                    status = ForwardingStatus.SUPPRESSED,
                    failureCode = "RULE_BLOCKED",
                    failureReason = eval.suppressedReason ?: "Blocked by rule",
                    contentPreview = "",
                ),
            )
            emitEvent("activity_updated")
            return
        }

        if (eval.matched.isEmpty()) {
            db.upsertActivity(
                ActivityRecord(
                    id = "act_${UUID.randomUUID().toString().replace("-", "").take(12)}",
                    queueItemId = "",
                    timestampMs = timestampMs,
                    sender = sender,
                    destinationLabel = "Skipped",
                    destinationPhone = "",
                    ruleName = if (settings.masterEnabled) "Unmatched" else "Paused",
                    status = ForwardingStatus.SUPPRESSED,
                    failureCode = "NO_MATCH",
                    failureReason = eval.suppressedReason ?: "No active rule linked to an enabled target",
                    contentPreview = "",
                ),
            )
            emitEvent("activity_updated")
            return
        }

        var needsRetry = false
        for (match in eval.matched) {
            val destPhone = match.destination.normalizedE164
            if (destPhone == null) {
                db.upsertActivity(
                    ActivityRecord(
                        id = "act_${UUID.randomUUID().toString().replace("-", "").take(12)}",
                        queueItemId = "",
                        timestampMs = timestampMs,
                        sender = sender,
                        destinationLabel = match.destination.name,
                        destinationPhone = match.destination.phoneNumber,
                        ruleName = match.rule.name,
                        status = ForwardingStatus.FAILED,
                        failureCode = "INVALID_RECIPIENT",
                        failureReason = "Destination phone number is not valid E.164.",
                    ),
                )
                continue
            }

            val idempotencyKey = PhoneValidator.computeIdempotencyKey(dedupHash, match.destination.id)
            val queueId = "q_${UUID.randomUUID().toString().replace("-", "").take(14)}"
            val item = QueueItem(
                id = queueId,
                idempotencyKey = idempotencyKey,
                dedupHash = dedupHash,
                sender = sender,
                content = body,
                receivedAtMs = timestampMs,
                incomingSubId = incomingSubId,
                destinationId = match.destination.id,
                destinationLabel = match.destination.name,
                destinationPhone = destPhone,
                ruleId = match.rule.id,
                ruleName = match.rule.name,
                formattedMessage = match.formattedMessage,
                status = ForwardingStatus.QUEUED,
                retryCount = 0,
                maxRetries = settings.maxRetries,
                lastAttemptMs = 0L,
                nextRetryMs = timestampMs,
                failureCode = "",
                failureReason = "",
                createdAtMs = System.currentTimeMillis(),
            )
            if (!db.insertQueueItem(item)) continue

            db.upsertActivity(
                ActivityRecord(
                    id = "act_${queueId.removePrefix("q_")}",
                    queueItemId = queueId,
                    timestampMs = timestampMs,
                    sender = sender,
                    destinationLabel = match.destination.name,
                    destinationPhone = destPhone,
                    ruleName = match.rule.name,
                    status = ForwardingStatus.QUEUED,
                    failureCode = "",
                    failureReason = "",
                    contentPreview = if (settings.storeCompletedContent) body.take(120) else "",
                ),
            )
            if (!attemptDispatch(appContext, db, settings, item)) needsRetry = true
        }

        if (needsRetry) scheduleRetryJobs(appContext)
        db.pruneOldRecords(settings.retentionDays)
        emitEvent("queue_updated")
    }

    private fun attemptDispatch(
        context: Context,
        db: LocalDatabase,
        settings: AppSettings,
        item: QueueItem,
    ): Boolean {
        val now = System.currentTimeMillis()
        val res = SmsSender.sendMultipartSms(
            context = context,
            queueItemId = item.id,
            destinationE164 = item.destinationPhone,
            messageText = item.formattedMessage,
            settings = settings,
            incomingSubId = item.incomingSubId,
        )
        if (res.accepted) {
            // Encrypted SMS content is scrubbed once SmsStatusReceiver confirms SENT OK.
            db.updateQueueProgress(item.id, ForwardingStatus.SUBMITTED, item.retryCount, now, 0L)
            db.updateActivityByQueueId(item.id, ForwardingStatus.SUBMITTED, scrubPreview = !settings.storeCompletedContent)
            return true
        }

        val nextAttempt = item.retryCount + 1
        val canRetry = res.retryable && nextAttempt < item.maxRetries
        if (canRetry) {
            val delayMs = computeBackoffMs(settings.initialBackoffSeconds, nextAttempt)
            db.updateQueueProgress(item.id, ForwardingStatus.QUEUED, nextAttempt, now, now + delayMs, res.errorCode, res.errorReason)
            db.updateActivityByQueueId(item.id, ForwardingStatus.QUEUED, res.errorCode, res.errorReason)
            return false
        }

        db.updateQueueProgress(item.id, ForwardingStatus.FAILED, nextAttempt, now, 0L, res.errorCode, res.errorReason, scrubContent = !res.retryable)
        db.updateActivityByQueueId(item.id, ForwardingStatus.FAILED, res.errorCode, res.errorReason, scrubPreview = !settings.storeCompletedContent)
        NotificationHelper.notifyStatus(context, "SMS forwarding failed", "${item.destinationLabel}: ${res.errorReason}", true)
        return true
    }

    fun computeBackoffMs(initialSeconds: Int, attempt: Int): Long {
        val base = maxOf(10, initialSeconds).toLong()
        val rawSeconds = minOf(MAX_BACKOFF_SECONDS, base shl attempt.coerceIn(0, 10))
        return rawSeconds * 1000L + (jitterRandom.nextInt(5) * 1000L)
    }

    fun processPendingQueue(context: Context, forceAllDue: Boolean = false): Boolean {
        val appContext = context.applicationContext
        val db = LocalDatabase.getInstance(appContext)
        val settings = ConfigRepository.loadSettings(appContext)
        if (settings.emergencyStop) return false

        val dueItems = db.getDueRetryItems(if (forceAllDue) Long.MAX_VALUE else System.currentTimeMillis())
        var anyNeedsMoreRetry = false
        for (item in dueItems) {
            if (!attemptDispatch(appContext, db, settings, item)) anyNeedsMoreRetry = true
        }
        if (db.getNextDueRetryTimeMs() != null) {
            scheduleRetryJobs(appContext)
            anyNeedsMoreRetry = true
        }
        if (dueItems.isNotEmpty()) emitEvent("queue_updated")
        return anyNeedsMoreRetry
    }

    fun manualRetryItem(context: Context, queueItemId: String): Boolean {
        val appContext = context.applicationContext
        val db = LocalDatabase.getInstance(appContext)
        val settings = ConfigRepository.loadSettings(appContext)
        val item = db.getQueueItem(queueItemId) ?: return false
        if (item.content.isEmpty() && item.formattedMessage.isEmpty()) return false
        val resetItem = item.copy(status = ForwardingStatus.QUEUED, nextRetryMs = 0L)
        db.updateQueueProgress(item.id, ForwardingStatus.QUEUED, item.retryCount, System.currentTimeMillis(), 0L)
        val done = attemptDispatch(appContext, db, settings, resetItem)
        if (!done) scheduleRetryJobs(appContext)
        emitEvent("queue_updated")
        return done
    }

    fun deleteQueueItem(context: Context, queueItemId: String) {
        LocalDatabase.getInstance(context.applicationContext).deleteQueueItem(queueItemId)
        emitEvent("queue_updated")
    }

    fun sendTestSms(context: Context, rawPhone: String, countryCode: String, subId: Int?): SmsSender.SendResult {
        val appContext = context.applicationContext
        val settings = ConfigRepository.loadSettings(appContext)
        val normalized = PhoneValidator.normalizeE164(rawPhone, countryCode)
            ?: return SmsSender.SendResult(
                accepted = false,
                errorCode = "INVALID_RECIPIENT",
                errorReason = "Enter a valid mobile number with country code.",
            )
        val now = System.currentTimeMillis()
        val queueId = "test_sms_$now"
        val db = LocalDatabase.getInstance(appContext)
        db.upsertActivity(
            ActivityRecord(
                id = "act_$queueId",
                queueItemId = queueId,
                timestampMs = now,
                sender = "TEST-SYSTEM",
                destinationLabel = "Test SMS",
                destinationPhone = normalized,
                ruleName = "Manual Test",
                status = ForwardingStatus.QUEUED,
                failureCode = "",
                failureReason = "",
            ),
        )
        val body = "${settings.customPrefix.ifBlank { "PRIVATE SMS FORWARDER" }}: Test SMS forwarding message."
        val res = SmsSender.sendMultipartSms(appContext, queueId, normalized, body, settings, -1, subId)
        db.updateActivityByQueueId(
            queueItemId = queueId,
            status = if (res.accepted) ForwardingStatus.SUBMITTED else ForwardingStatus.FAILED,
            failureCode = res.errorCode,
            failureReason = res.errorReason,
        )
        emitEvent("activity_updated")
        return res
    }

    fun scheduleRetryJobs(context: Context) {
        val appContext = context.applicationContext
        val scheduler = appContext.getSystemService(JobScheduler::class.java) ?: return
        val nextDueMs = LocalDatabase.getInstance(appContext).getNextDueRetryTimeMs() ?: run {
            scheduler.cancel(JOB_ID_SMS_RETRY)
            return
        }
        val delayMs = maxOf(5_000L, nextDueMs - System.currentTimeMillis())
        val builder = JobInfo.Builder(JOB_ID_SMS_RETRY, ComponentName(appContext, ForwardRetryJobService::class.java))
            .setMinimumLatency(delayMs)
            .setPersisted(true)
            .setRequiredNetworkType(JobInfo.NETWORK_TYPE_NONE)
            .setBackoffCriteria(30_000L, JobInfo.BACKOFF_POLICY_EXPONENTIAL)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            builder.setRequiresBatteryNotLow(false)
        }
        try {
            scheduler.schedule(builder.build())
        } catch (_: Throwable) {
            // Ignore OEM scheduler caps.
        }
    }

    fun rescheduleAllPending(context: Context) = scheduleRetryJobs(context)

    fun notifyStatusChanged(eventType: String) = emitEvent(eventType)
}
