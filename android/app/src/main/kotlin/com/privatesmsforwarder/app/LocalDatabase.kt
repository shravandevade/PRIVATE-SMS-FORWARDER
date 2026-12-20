package com.privatesmsforwarder.app

import android.content.ContentValues
import android.content.Context
import android.database.Cursor
import android.database.sqlite.SQLiteDatabase
import android.database.sqlite.SQLiteOpenHelper
import org.json.JSONObject
import java.io.File

/**
 * Lightweight native SQLiteOpenHelper storage for offline SMS forwarding:
 * - Persistent encrypted queue (AES-256-GCM while pending; scrubbed on SENT OK)
 * - Activity history (retains NO SMS content by default once completed)
 * - Deduplication hash table (survives process termination and reboot)
 * - Observed incoming SIM subscription IDs (zero READ_PHONE_STATE needed)
 */
class LocalDatabase private constructor(private val appContext: Context) :
    SQLiteOpenHelper(appContext, DB_NAME, null, DB_VERSION) {

    override fun onCreate(db: SQLiteDatabase) {
        db.execSQL(
            """
            CREATE TABLE queue_items (
                id TEXT PRIMARY KEY,
                idempotency_key TEXT UNIQUE NOT NULL,
                dedup_hash TEXT NOT NULL,
                sender_enc TEXT NOT NULL,
                content_enc TEXT NOT NULL,
                received_at_ms INTEGER NOT NULL,
                incoming_sub_id INTEGER NOT NULL,
                destination_id TEXT NOT NULL,
                destination_label TEXT NOT NULL,
                destination_phone_enc TEXT NOT NULL,
                rule_id TEXT NOT NULL,
                rule_name TEXT NOT NULL,
                formatted_enc TEXT NOT NULL,
                status TEXT NOT NULL,
                retry_count INTEGER NOT NULL,
                max_retries INTEGER NOT NULL,
                last_attempt_ms INTEGER NOT NULL,
                next_retry_ms INTEGER NOT NULL,
                failure_code TEXT NOT NULL,
                failure_reason TEXT NOT NULL,
                created_at_ms INTEGER NOT NULL
            )
            """.trimIndent(),
        )
        db.execSQL("CREATE INDEX idx_queue_status_retry ON queue_items(status, next_retry_ms)")

        db.execSQL(
            """
            CREATE TABLE activity_records (
                id TEXT PRIMARY KEY,
                queue_item_id TEXT NOT NULL,
                timestamp_ms INTEGER NOT NULL,
                sender_enc TEXT NOT NULL,
                destination_label TEXT NOT NULL,
                destination_phone_enc TEXT NOT NULL,
                rule_name TEXT NOT NULL,
                status TEXT NOT NULL,
                failure_code TEXT NOT NULL,
                failure_reason TEXT NOT NULL,
                content_preview_enc TEXT NOT NULL
            )
            """.trimIndent(),
        )
        db.execSQL("CREATE INDEX idx_activity_ts ON activity_records(timestamp_ms DESC)")
        db.execSQL("CREATE INDEX idx_activity_queue_id ON activity_records(queue_item_id)")

        db.execSQL(
            """
            CREATE TABLE seen_dedup_hashes (
                dedup_hash TEXT PRIMARY KEY,
                expires_at_ms INTEGER NOT NULL
            )
            """.trimIndent(),
        )

        db.execSQL(
            """
            CREATE TABLE observed_sims (
                sub_id INTEGER PRIMARY KEY,
                last_seen_ms INTEGER NOT NULL
            )
            """.trimIndent(),
        )
    }

    override fun onUpgrade(db: SQLiteDatabase, oldVersion: Int, newVersion: Int) {
        if (oldVersion < 2) {
            db.execSQL("DROP TABLE IF EXISTS queue_items")
            db.execSQL("DROP TABLE IF EXISTS activity_records")
            db.execSQL("DROP TABLE IF EXISTS seen_dedup_hashes")
            db.execSQL("DROP TABLE IF EXISTS observed_sims")
            onCreate(db)
        }
    }

    private fun enc(value: String): String = if (value.isEmpty()) "" else PrivacyPrefs.encrypt(value)
    private fun dec(value: String?): String = if (value.isNullOrEmpty()) "" else PrivacyPrefs.decrypt(value)

    @Synchronized
    fun claimDedupHash(dedupHash: String, nowMs: Long, windowSeconds: Int): Boolean {
        val db = writableDatabase
        db.delete("seen_dedup_hashes", "expires_at_ms < ?", arrayOf(nowMs.toString()))
        val exists = db.rawQuery(
            "SELECT 1 FROM seen_dedup_hashes WHERE dedup_hash = ? LIMIT 1",
            arrayOf(dedupHash),
        ).use { it.moveToFirst() }
        if (exists) return false

        val values = ContentValues().apply {
            put("dedup_hash", dedupHash)
            put("expires_at_ms", nowMs + maxOf(10, windowSeconds) * 1000L)
        }
        db.insertWithOnConflict("seen_dedup_hashes", null, values, SQLiteDatabase.CONFLICT_IGNORE)
        return true
    }

    @Synchronized
    fun recordObservedSim(subId: Int, nowMs: Long = System.currentTimeMillis()) {
        if (subId < 0) return
        val values = ContentValues().apply {
            put("sub_id", subId)
            put("last_seen_ms", nowMs)
        }
        writableDatabase.insertWithOnConflict("observed_sims", null, values, SQLiteDatabase.CONFLICT_REPLACE)
    }

    @Synchronized
    fun getObservedSims(): List<Int> {
        val out = mutableListOf<Int>()
        readableDatabase.rawQuery("SELECT sub_id FROM observed_sims ORDER BY sub_id ASC", null).use { c ->
            while (c.moveToNext()) out.add(c.getInt(0))
        }
        return out
    }

    @Synchronized
    fun insertQueueItem(item: QueueItem): Boolean {
        val values = ContentValues().apply {
            put("id", item.id)
            put("idempotency_key", item.idempotencyKey)
            put("dedup_hash", item.dedupHash)
            put("sender_enc", enc(item.sender))
            put("content_enc", enc(item.content))
            put("received_at_ms", item.receivedAtMs)
            put("incoming_sub_id", item.incomingSubId)
            put("destination_id", item.destinationId)
            put("destination_label", item.destinationLabel)
            put("destination_phone_enc", enc(item.destinationPhone))
            put("rule_id", item.ruleId)
            put("rule_name", item.ruleName)
            put("formatted_enc", enc(item.formattedMessage))
            put("status", item.status.wire)
            put("retry_count", item.retryCount)
            put("max_retries", item.maxRetries)
            put("last_attempt_ms", item.lastAttemptMs)
            put("next_retry_ms", item.nextRetryMs)
            put("failure_code", item.failureCode)
            put("failure_reason", item.failureReason)
            put("created_at_ms", item.createdAtMs)
        }
        return writableDatabase.insertWithOnConflict("queue_items", null, values, SQLiteDatabase.CONFLICT_IGNORE) != -1L
    }

    @Synchronized
    fun getQueueItem(id: String): QueueItem? =
        readableDatabase.rawQuery("SELECT * FROM queue_items WHERE id = ? LIMIT 1", arrayOf(id)).use { c ->
            if (c.moveToFirst()) readQueueItem(c) else null
        }

    @Synchronized
    fun getPendingAndFailedQueue(limit: Int = 200): List<QueueItem> {
        val out = mutableListOf<QueueItem>()
        readableDatabase.rawQuery(
            "SELECT * FROM queue_items WHERE status IN ('queued','failed') ORDER BY created_at_ms DESC LIMIT ?",
            arrayOf(limit.toString()),
        ).use { c ->
            while (c.moveToNext()) out.add(readQueueItem(c))
        }
        return out
    }

    @Synchronized
    fun getDueRetryItems(nowMs: Long): List<QueueItem> {
        val out = mutableListOf<QueueItem>()
        readableDatabase.rawQuery(
            "SELECT * FROM queue_items WHERE status = 'queued' AND next_retry_ms <= ? ORDER BY created_at_ms ASC LIMIT 50",
            arrayOf(nowMs.toString()),
        ).use { c ->
            while (c.moveToNext()) out.add(readQueueItem(c))
        }
        return out
    }

    @Synchronized
    fun getNextDueRetryTimeMs(): Long? =
        readableDatabase.rawQuery(
            "SELECT MIN(next_retry_ms) FROM queue_items WHERE status = 'queued'",
            null,
        ).use { c -> if (c.moveToFirst() && !c.isNull(0)) c.getLong(0) else null }

    @Synchronized
    fun updateQueueProgress(
        id: String,
        status: ForwardingStatus,
        retryCount: Int,
        lastAttemptMs: Long,
        nextRetryMs: Long,
        failureCode: String = "",
        failureReason: String = "",
        scrubContent: Boolean = false,
    ) {
        val values = ContentValues().apply {
            put("status", status.wire)
            put("retry_count", retryCount)
            put("last_attempt_ms", lastAttemptMs)
            put("next_retry_ms", nextRetryMs)
            put("failure_code", failureCode)
            put("failure_reason", failureReason)
            if (scrubContent) {
                put("content_enc", "")
                put("formatted_enc", "")
            }
        }
        writableDatabase.update("queue_items", values, "id = ?", arrayOf(id))
    }

    @Synchronized
    fun deleteQueueItem(id: String) {
        writableDatabase.delete("queue_items", "id = ?", arrayOf(id))
    }

    @Synchronized
    fun upsertActivity(record: ActivityRecord) {
        val values = ContentValues().apply {
            put("id", record.id)
            put("queue_item_id", record.queueItemId)
            put("timestamp_ms", record.timestampMs)
            put("sender_enc", enc(record.sender))
            put("destination_label", record.destinationLabel)
            put("destination_phone_enc", enc(record.destinationPhone))
            put("rule_name", record.ruleName)
            put("status", record.status.wire)
            put("failure_code", record.failureCode)
            put("failure_reason", record.failureReason)
            put("content_preview_enc", enc(record.contentPreview))
        }
        writableDatabase.insertWithOnConflict("activity_records", null, values, SQLiteDatabase.CONFLICT_REPLACE)
    }

    @Synchronized
    fun updateActivityByQueueId(
        queueItemId: String,
        status: ForwardingStatus,
        failureCode: String = "",
        failureReason: String = "",
        scrubPreview: Boolean = false,
    ) {
        val values = ContentValues().apply {
            put("status", status.wire)
            put("failure_code", failureCode)
            put("failure_reason", failureReason)
            if (scrubPreview) put("content_preview_enc", "")
        }
        writableDatabase.update("activity_records", values, "queue_item_id = ?", arrayOf(queueItemId))
    }

    @Synchronized
    fun getActivityRecords(limit: Int = 200): List<ActivityRecord> {
        val out = mutableListOf<ActivityRecord>()
        readableDatabase.rawQuery(
            "SELECT * FROM activity_records ORDER BY timestamp_ms DESC LIMIT ?",
            arrayOf(limit.toString()),
        ).use { c ->
            while (c.moveToNext()) out.add(readActivity(c))
        }
        return out
    }

    @Synchronized
    fun getStatistics(): JSONObject {
        var queued = 0
        var submitted = 0
        var sent = 0
        var delivered = 0
        var failed = 0
        var suppressed = 0
        var lastActivityMs = 0L

        readableDatabase.rawQuery("SELECT status, COUNT(*) FROM activity_records GROUP BY status", null).use { c ->
            while (c.moveToNext()) {
                when (ForwardingStatus.fromWire(c.getString(0))) {
                    ForwardingStatus.QUEUED -> queued = c.getInt(1)
                    ForwardingStatus.SUBMITTED -> submitted = c.getInt(1)
                    ForwardingStatus.SENT -> sent = c.getInt(1)
                    ForwardingStatus.DELIVERED -> delivered = c.getInt(1)
                    ForwardingStatus.FAILED -> failed = c.getInt(1)
                    ForwardingStatus.SUPPRESSED -> suppressed = c.getInt(1)
                }
            }
        }

        val pendingQueueCount = readableDatabase.rawQuery(
            "SELECT COUNT(*) FROM queue_items WHERE status = 'queued'",
            null,
        ).use { c -> if (c.moveToFirst()) c.getInt(0) else 0 }

        val failedQueueCount = readableDatabase.rawQuery(
            "SELECT COUNT(*) FROM queue_items WHERE status = 'failed'",
            null,
        ).use { c -> if (c.moveToFirst()) c.getInt(0) else 0 }

        readableDatabase.rawQuery("SELECT MAX(timestamp_ms) FROM activity_records", null).use { c ->
            if (c.moveToFirst()) lastActivityMs = c.getLong(0)
        }

        return JSONObject().apply {
            put("queued", queued)
            put("submitted", submitted)
            put("sent", sent)
            put("delivered", delivered)
            put("failed", failed)
            put("suppressed", suppressed)
            put("totalAccepted", submitted + sent + delivered)
            put("pendingQueueCount", pendingQueueCount)
            put("failedQueueCount", failedQueueCount)
            put("lastActivityMs", lastActivityMs)
        }
    }

    @Synchronized
    fun pruneOldRecords(retentionDays: Int, nowMs: Long = System.currentTimeMillis()): Int {
        val cutoff = nowMs - maxOf(1, retentionDays) * 24L * 60L * 60L * 1000L
        val db = writableDatabase
        val removed = db.delete("activity_records", "timestamp_ms < ? AND status != 'queued'", arrayOf(cutoff.toString()))
        db.delete("queue_items", "created_at_ms < ? AND status IN ('submitted','sent','delivered','suppressed')", arrayOf(cutoff.toString()))
        db.delete("seen_dedup_hashes", "expires_at_ms < ?", arrayOf(nowMs.toString()))
        return removed
    }

    @Synchronized
    fun clearActivityHistory() {
        writableDatabase.delete("activity_records", null, null)
    }

    @Synchronized
    fun wipeAllData() {
        val db = writableDatabase
        db.delete("queue_items", null, null)
        db.delete("activity_records", null, null)
        db.delete("seen_dedup_hashes", null, null)
        db.delete("observed_sims", null, null)
    }

    fun getDatabaseSizeBytes(): Long {
        val file: File = appContext.getDatabasePath(DB_NAME)
        return if (file.exists()) file.length() else 0L
    }

    private fun readQueueItem(c: Cursor): QueueItem = QueueItem(
        id = c.getString(c.getColumnIndexOrThrow("id")),
        idempotencyKey = c.getString(c.getColumnIndexOrThrow("idempotency_key")),
        dedupHash = c.getString(c.getColumnIndexOrThrow("dedup_hash")),
        sender = dec(c.getString(c.getColumnIndexOrThrow("sender_enc"))),
        content = dec(c.getString(c.getColumnIndexOrThrow("content_enc"))),
        receivedAtMs = c.getLong(c.getColumnIndexOrThrow("received_at_ms")),
        incomingSubId = c.getInt(c.getColumnIndexOrThrow("incoming_sub_id")),
        destinationId = c.getString(c.getColumnIndexOrThrow("destination_id")),
        destinationLabel = c.getString(c.getColumnIndexOrThrow("destination_label")),
        destinationPhone = dec(c.getString(c.getColumnIndexOrThrow("destination_phone_enc"))),
        ruleId = c.getString(c.getColumnIndexOrThrow("rule_id")),
        ruleName = c.getString(c.getColumnIndexOrThrow("rule_name")),
        formattedMessage = dec(c.getString(c.getColumnIndexOrThrow("formatted_enc"))),
        status = ForwardingStatus.fromWire(c.getString(c.getColumnIndexOrThrow("status"))),
        retryCount = c.getInt(c.getColumnIndexOrThrow("retry_count")),
        maxRetries = c.getInt(c.getColumnIndexOrThrow("max_retries")),
        lastAttemptMs = c.getLong(c.getColumnIndexOrThrow("last_attempt_ms")),
        nextRetryMs = c.getLong(c.getColumnIndexOrThrow("next_retry_ms")),
        failureCode = c.getString(c.getColumnIndexOrThrow("failure_code")),
        failureReason = c.getString(c.getColumnIndexOrThrow("failure_reason")),
        createdAtMs = c.getLong(c.getColumnIndexOrThrow("created_at_ms")),
    )

    private fun readActivity(c: Cursor): ActivityRecord = ActivityRecord(
        id = c.getString(c.getColumnIndexOrThrow("id")),
        queueItemId = c.getString(c.getColumnIndexOrThrow("queue_item_id")),
        timestampMs = c.getLong(c.getColumnIndexOrThrow("timestamp_ms")),
        sender = dec(c.getString(c.getColumnIndexOrThrow("sender_enc"))),
        destinationLabel = c.getString(c.getColumnIndexOrThrow("destination_label")),
        destinationPhone = dec(c.getString(c.getColumnIndexOrThrow("destination_phone_enc"))),
        ruleName = c.getString(c.getColumnIndexOrThrow("rule_name")),
        status = ForwardingStatus.fromWire(c.getString(c.getColumnIndexOrThrow("status"))),
        failureCode = c.getString(c.getColumnIndexOrThrow("failure_code")),
        failureReason = c.getString(c.getColumnIndexOrThrow("failure_reason")),
        contentPreview = dec(c.getString(c.getColumnIndexOrThrow("content_preview_enc"))),
    )

    companion object {
        private const val DB_NAME = "private_sms_forwarder.db"
        private const val DB_VERSION = 2

        @Volatile
        private var instance: LocalDatabase? = null

        fun getInstance(context: Context): LocalDatabase {
            instance?.let { return it }
            return synchronized(this) {
                instance ?: LocalDatabase(context.applicationContext).also { instance = it }
            }
        }
    }
}
