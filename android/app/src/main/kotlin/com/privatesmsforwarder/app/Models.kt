package com.privatesmsforwarder.app

import org.json.JSONArray
import org.json.JSONObject

enum class ForwardingStatus(val wire: String) {
    QUEUED("queued"),
    SUBMITTED("submitted"),
    SENT("sent"),
    DELIVERED("delivered"),
    FAILED("failed"),
    SUPPRESSED("suppressed");

    companion object {
        fun fromWire(raw: String?): ForwardingStatus =
            entries.firstOrNull { it.wire.equals(raw, ignoreCase = true) } ?: QUEUED
    }
}

enum class SenderCategory(val wire: String) {
    ANY("any"),
    OTP("otp"),
    BANKING("banking"),
    DELIVERY("delivery"),
    PROMOTIONAL("promotional");

    companion object {
        fun fromWire(raw: String?): SenderCategory =
            entries.firstOrNull { it.wire.equals(raw, ignoreCase = true) } ?: ANY
    }
}

enum class RuleActionType(val wire: String) {
    FORWARD("forward"),
    BLOCK("block");

    companion object {
        fun fromWire(raw: String?): RuleActionType =
            if (raw.equals("block", ignoreCase = true)) BLOCK else FORWARD
    }
}

data class ForwardingProfile(
    val id: String,
    val name: String,
    val description: String = "",
    val enabled: Boolean = true,
) {
    fun toJson(): JSONObject = JSONObject().apply {
        put("id", id)
        put("name", name)
        put("description", description)
        put("enabled", enabled)
    }

    companion object {
        fun fromJson(obj: JSONObject): ForwardingProfile = ForwardingProfile(
            id = obj.optString("id"),
            name = obj.optString("name", "Default"),
            description = obj.optString("description", ""),
            enabled = obj.optBoolean("enabled", true),
        )
    }
}

data class Destination(
    val id: String,
    val name: String,
    val countryCode: String,
    val phoneNumber: String,
    val enabled: Boolean = true,
    val profileId: String = "personal",
) {
    val normalizedE164: String?
        get() = PhoneValidator.normalizeE164(phoneNumber, countryCode)

    fun toJson(): JSONObject = JSONObject().apply {
        put("id", id)
        put("name", name)
        put("countryCode", countryCode)
        put("phoneNumber", phoneNumber)
        put("enabled", enabled)
        put("profileId", profileId)
    }

    companion object {
        fun fromJson(obj: JSONObject): Destination = Destination(
            id = obj.optString("id"),
            name = obj.optString("name"),
            countryCode = obj.optString("countryCode", ""),
            phoneNumber = obj.optString("phoneNumber"),
            enabled = obj.optBoolean("enabled", true),
            profileId = obj.optString("profileId", "personal"),
        )
    }
}

data class ForwardingRule(
    val id: String,
    val name: String,
    val priority: Int,
    val enabled: Boolean = true,
    val profileId: String = "all",
    val senderFilter: String = "",
    val senderCategory: SenderCategory = SenderCategory.ANY,
    val includeKeywords: List<String> = emptyList(),
    val excludeKeywords: List<String> = emptyList(),
    val caseSensitive: Boolean = false,
    val actionType: RuleActionType = RuleActionType.FORWARD,
    val destinationIds: List<String> = emptyList(),
    val customFormatTemplate: String = "",
    val scheduleEnabled: Boolean = false,
    val scheduleStartMinutes: Int = 0,
    val scheduleEndMinutes: Int = 1439,
    val scheduleDays: List<Int> = listOf(1, 2, 3, 4, 5, 6, 7),
) {
    fun toJson(): JSONObject = JSONObject().apply {
        put("id", id)
        put("name", name)
        put("priority", priority)
        put("enabled", enabled)
        put("profileId", profileId)
        put("senderFilter", senderFilter)
        put("senderCategory", senderCategory.wire)
        put("includeKeywords", JSONArray(includeKeywords))
        put("excludeKeywords", JSONArray(excludeKeywords))
        put("caseSensitive", caseSensitive)
        put("actionType", actionType.wire)
        put("destinationIds", JSONArray(destinationIds))
        put("customFormatTemplate", customFormatTemplate)
        put("scheduleEnabled", scheduleEnabled)
        put("scheduleStartMinutes", scheduleStartMinutes)
        put("scheduleEndMinutes", scheduleEndMinutes)
        put("scheduleDays", JSONArray(scheduleDays))
    }

    companion object {
        fun fromJson(obj: JSONObject): ForwardingRule = ForwardingRule(
            id = obj.optString("id"),
            name = obj.optString("name", "Untitled Rule"),
            priority = obj.optInt("priority", 100),
            enabled = obj.optBoolean("enabled", true),
            profileId = obj.optString("profileId", "all"),
            senderFilter = obj.optString("senderFilter", ""),
            senderCategory = SenderCategory.fromWire(obj.optString("senderCategory")),
            includeKeywords = obj.optJSONArray("includeKeywords").toStringList(),
            excludeKeywords = obj.optJSONArray("excludeKeywords").toStringList(),
            caseSensitive = obj.optBoolean("caseSensitive", false),
            actionType = RuleActionType.fromWire(obj.optString("actionType")),
            destinationIds = obj.optJSONArray("destinationIds").toStringList(),
            customFormatTemplate = obj.optString("customFormatTemplate", ""),
            scheduleEnabled = obj.optBoolean("scheduleEnabled", false),
            scheduleStartMinutes = obj.optInt("scheduleStartMinutes", 0),
            scheduleEndMinutes = obj.optInt("scheduleEndMinutes", 1439),
            scheduleDays = obj.optJSONArray("scheduleDays").toIntList().ifEmpty { listOf(1, 2, 3, 4, 5, 6, 7) },
        )
    }
}

data class AppSettings(
    val masterEnabled: Boolean = false,
    val emergencyStop: Boolean = false,
    val customPrefix: String = "PRIVATE SMS FORWARDER",
    val includeSender: Boolean = true,
    val includeDateTime: Boolean = true,
    val includeContent: Boolean = true,
    val defaultSimMode: String = "same_as_received",
    val defaultSimSubId: Int = -1,
    val maxRetries: Int = 5,
    val initialBackoffSeconds: Int = 30,
    val quietHoursEnabled: Boolean = false,
    val quietHoursStartMinutes: Int = 23 * 60,
    val quietHoursEndMinutes: Int = 7 * 60,
    val quietHoursAllowOtp: Boolean = true,
    val retentionDays: Int = 14,
    val storeCompletedContent: Boolean = false,
    val duplicateWindowSeconds: Int = 120,
    val notificationsEnabled: Boolean = true,
    val notifyOnSuccess: Boolean = false,
    val notifyOnFailure: Boolean = true,
    val themeMode: String = "system",
    val useDynamicColor: Boolean = true,
    val appLockEnabled: Boolean = false,
    val biometricEnabled: Boolean = false,
    val onboardingCompleted: Boolean = false,
    val activeProfileId: String = "personal",
) {
    fun toJson(): JSONObject = JSONObject().apply {
        put("masterEnabled", masterEnabled)
        put("emergencyStop", emergencyStop)
        put("customPrefix", customPrefix)
        put("includeSender", includeSender)
        put("includeDateTime", includeDateTime)
        put("includeContent", includeContent)
        put("defaultSimMode", defaultSimMode)
        put("defaultSimSubId", defaultSimSubId)
        put("maxRetries", maxRetries)
        put("initialBackoffSeconds", initialBackoffSeconds)
        put("quietHoursEnabled", quietHoursEnabled)
        put("quietHoursStartMinutes", quietHoursStartMinutes)
        put("quietHoursEndMinutes", quietHoursEndMinutes)
        put("quietHoursAllowOtp", quietHoursAllowOtp)
        put("retentionDays", retentionDays)
        put("storeCompletedContent", storeCompletedContent)
        put("duplicateWindowSeconds", duplicateWindowSeconds)
        put("notificationsEnabled", notificationsEnabled)
        put("notifyOnSuccess", notifyOnSuccess)
        put("notifyOnFailure", notifyOnFailure)
        put("themeMode", themeMode)
        put("useDynamicColor", useDynamicColor)
        put("appLockEnabled", appLockEnabled)
        put("biometricEnabled", biometricEnabled)
        put("onboardingCompleted", onboardingCompleted)
        put("activeProfileId", activeProfileId)
    }

    companion object {
        fun fromJson(obj: JSONObject): AppSettings = AppSettings(
            masterEnabled = obj.optBoolean("masterEnabled", false),
            emergencyStop = obj.optBoolean("emergencyStop", false),
            customPrefix = obj.optString("customPrefix", "PRIVATE SMS FORWARDER").trim(),
            includeSender = obj.optBoolean("includeSender", true),
            includeDateTime = obj.optBoolean("includeDateTime", true),
            includeContent = obj.optBoolean("includeContent", true),
            defaultSimMode = obj.optString("defaultSimMode", "same_as_received"),
            defaultSimSubId = obj.optInt("defaultSimSubId", -1),
            maxRetries = obj.optInt("maxRetries", 5).coerceIn(1, 10),
            initialBackoffSeconds = obj.optInt("initialBackoffSeconds", 30).coerceIn(10, 3600),
            quietHoursEnabled = obj.optBoolean("quietHoursEnabled", false),
            quietHoursStartMinutes = obj.optInt("quietHoursStartMinutes", 23 * 60).coerceIn(0, 1439),
            quietHoursEndMinutes = obj.optInt("quietHoursEndMinutes", 7 * 60).coerceIn(0, 1439),
            quietHoursAllowOtp = obj.optBoolean("quietHoursAllowOtp", true),
            retentionDays = obj.optInt("retentionDays", 14).coerceIn(1, 365),
            storeCompletedContent = obj.optBoolean("storeCompletedContent", false),
            duplicateWindowSeconds = obj.optInt("duplicateWindowSeconds", 120).coerceIn(10, 3600),
            notificationsEnabled = obj.optBoolean("notificationsEnabled", true),
            notifyOnSuccess = obj.optBoolean("notifyOnSuccess", false),
            notifyOnFailure = obj.optBoolean("notifyOnFailure", true),
            themeMode = obj.optString("themeMode", "system"),
            useDynamicColor = obj.optBoolean("useDynamicColor", true),
            appLockEnabled = obj.optBoolean("appLockEnabled", false),
            biometricEnabled = obj.optBoolean("biometricEnabled", false),
            onboardingCompleted = obj.optBoolean("onboardingCompleted", false),
            activeProfileId = obj.optString("activeProfileId", "personal"),
        )
    }
}

data class QueueItem(
    val id: String,
    val idempotencyKey: String,
    val dedupHash: String,
    val sender: String,
    val content: String,
    val receivedAtMs: Long,
    val incomingSubId: Int,
    val destinationId: String,
    val destinationLabel: String,
    val destinationPhone: String,
    val ruleId: String,
    val ruleName: String,
    val formattedMessage: String,
    val status: ForwardingStatus,
    val retryCount: Int,
    val maxRetries: Int,
    val lastAttemptMs: Long,
    val nextRetryMs: Long,
    val failureCode: String,
    val failureReason: String,
    val createdAtMs: Long,
) {
    fun toJson(): JSONObject = JSONObject().apply {
        put("id", id)
        put("sender", sender)
        put("receivedAtMs", receivedAtMs)
        put("destinationLabel", destinationLabel)
        put("destinationPhone", destinationPhone)
        put("ruleName", ruleName)
        put("status", status.wire)
        put("retryCount", retryCount)
        put("maxRetries", maxRetries)
        put("lastAttemptMs", lastAttemptMs)
        put("nextRetryMs", nextRetryMs)
        put("failureCode", failureCode)
        put("failureReason", failureReason)
        put("createdAtMs", createdAtMs)
        put("hasContent", content.isNotEmpty() || formattedMessage.isNotEmpty())
    }
}

data class ActivityRecord(
    val id: String,
    val queueItemId: String,
    val timestampMs: Long,
    val sender: String,
    val destinationLabel: String,
    val destinationPhone: String,
    val ruleName: String,
    val status: ForwardingStatus,
    val failureCode: String,
    val failureReason: String,
    val contentPreview: String = "",
) {
    fun toJson(): JSONObject = JSONObject().apply {
        put("id", id)
        put("timestampMs", timestampMs)
        put("sender", sender)
        put("destinationLabel", destinationLabel)
        put("destinationPhone", destinationPhone)
        put("ruleName", ruleName)
        put("status", status.wire)
        put("failureCode", failureCode)
        put("failureReason", failureReason)
        put("contentPreview", contentPreview)
    }
}

fun JSONArray?.toStringList(): List<String> {
    if (this == null) return emptyList()
    val out = ArrayList<String>(length())
    for (i in 0 until length()) {
        val v = optString(i).trim()
        if (v.isNotEmpty()) out.add(v)
    }
    return out
}

fun JSONArray?.toIntList(): List<Int> {
    if (this == null) return emptyList()
    val out = ArrayList<Int>(length())
    for (i in 0 until length()) out.add(optInt(i))
    return out
}
