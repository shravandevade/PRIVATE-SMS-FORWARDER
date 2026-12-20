package com.privatesmsforwarder.app

import java.text.SimpleDateFormat
import java.util.Calendar
import java.util.Date
import java.util.Locale

/**
 * 100% local, deterministic SMS classification & forwarding rule engine.
 */
object LocalRuleEngine {
    data class MatchDecision(
        val destination: Destination,
        val rule: ForwardingRule,
        val formattedMessage: String,
    )

    data class EvaluationResult(
        val matched: List<MatchDecision>,
        val blockedByRuleName: String? = null,
        val suppressedReason: String? = null,
        val detectedCategories: List<String> = emptyList(),
    )

    private val otpKeywordRegex = Regex(
        "\\b(otp|one[\\s-]?time\\s+(password|passcode|pin|code)|verification\\s+code|security\\s+code|auth\\s+code|login\\s+code|2fa|passcode)\\b",
        RegexOption.IGNORE_CASE,
    )
    private val otpDigitsRegex = Regex("\\b\\d{4,8}\\b")

    private val bankingKeywordRegex = Regex(
        "\\b(debited|credited|a/c|account|txn|transaction|upi|neft|imps|rtgs|avl\\s*bal|available\\s+balance|card\\s+ending|withdrawn|spent\\s+on|bank|inr|usd|eur|rs\\.)\\b",
        RegexOption.IGNORE_CASE,
    )
    private val bankSenderRegex = Regex(
        "(bank|hdfc|icici|sbi|axis|kotak|citi|chase|hsbc|amex|bob|pnb|canara|yesbnk|indus|idfc|baroda|-bk\\b)",
        RegexOption.IGNORE_CASE,
    )

    private val deliveryKeywordRegex = Regex(
        "\\b(out\\s+for\\s+delivery|delivered|shipped|dispatched|tracking|awb|parcel|package|courier|consignment|order\\s+(id|no|#)|delivery\\s+agent|estimated\\s+delivery)\\b",
        RegexOption.IGNORE_CASE,
    )

    private val promoKeywordRegex = Regex(
        "\\b(unsubscribe|opt\\s*out|offer\\s+expires|limited\\s+time|promo\\s*code|coupon|flat\\s+\\d+%\\s*off|\\d+%\\s+discount|flash\\s+sale|mega\\s+sale|exclusive\\s+offer|win\\s+cash|lottery|pre-approved\\s+loan)\\b",
        RegexOption.IGNORE_CASE,
    )

    fun isOtpMessage(body: String): Boolean =
        otpKeywordRegex.containsMatchIn(body) && otpDigitsRegex.containsMatchIn(body)

    fun isBankingMessage(sender: String, body: String): Boolean =
        bankingKeywordRegex.containsMatchIn(body) || bankSenderRegex.containsMatchIn(sender)

    fun isDeliveryMessage(body: String): Boolean =
        deliveryKeywordRegex.containsMatchIn(body)

    fun isPromotionalMessage(body: String): Boolean =
        promoKeywordRegex.containsMatchIn(body)

    fun detectCategories(sender: String, body: String): List<String> {
        val list = mutableListOf<String>()
        if (isOtpMessage(body)) list.add("otp")
        if (isBankingMessage(sender, body)) list.add("banking")
        if (isDeliveryMessage(body)) list.add("delivery")
        if (isPromotionalMessage(body)) list.add("promotional")
        return list
    }

    fun isMinuteWithinWindow(minuteOfDay: Int, startMinute: Int, endMinute: Int): Boolean =
        if (startMinute <= endMinute) minuteOfDay in startMinute..endMinute
        else minuteOfDay >= startMinute || minuteOfDay <= endMinute

    fun evaluate(
        sender: String,
        body: String,
        timestampMs: Long,
        settings: AppSettings,
        rules: List<ForwardingRule>,
        destinations: List<Destination>,
        ignoreGlobalEnabled: Boolean = false,
    ): EvaluationResult {
        val categories = detectCategories(sender, body)
        if (!ignoreGlobalEnabled && (settings.emergencyStop || !settings.masterEnabled)) {
            return EvaluationResult(
                matched = emptyList(),
                suppressedReason = if (settings.emergencyStop) "Emergency stop active" else "Forwarding is paused",
                detectedCategories = categories,
            )
        }

        val cal = Calendar.getInstance().apply { timeInMillis = timestampMs }
        val minuteOfDay = cal.get(Calendar.HOUR_OF_DAY) * 60 + cal.get(Calendar.MINUTE)
        val isoDayOfWeek = when (cal.get(Calendar.DAY_OF_WEEK)) {
            Calendar.MONDAY -> 1
            Calendar.TUESDAY -> 2
            Calendar.WEDNESDAY -> 3
            Calendar.THURSDAY -> 4
            Calendar.FRIDAY -> 5
            Calendar.SATURDAY -> 6
            else -> 7
        }

        if (!ignoreGlobalEnabled && settings.quietHoursEnabled) {
            val inQuiet = isMinuteWithinWindow(minuteOfDay, settings.quietHoursStartMinutes, settings.quietHoursEndMinutes)
            val otpBypass = settings.quietHoursAllowOtp && categories.contains("otp")
            if (inQuiet && !otpBypass) {
                return EvaluationResult(
                    matched = emptyList(),
                    suppressedReason = "Quiet hours active",
                    detectedCategories = categories,
                )
            }
        }

        val destById = destinations.associateBy { it.id }
        val sortedRules = rules
            .filter { it.enabled }
            .filter { it.profileId == "all" || it.profileId.isBlank() || it.profileId == settings.activeProfileId }
            .sortedBy { it.priority }

        val matches = mutableListOf<MatchDecision>()
        val seenDestIds = mutableSetOf<String>()

        for (rule in sortedRules) {
            if (!matchesSchedule(rule, minuteOfDay, isoDayOfWeek)) continue
            if (!matchesRuleConditions(rule, sender, body, categories)) continue

            if (rule.actionType == RuleActionType.BLOCK) {
                return EvaluationResult(
                    matched = emptyList(),
                    blockedByRuleName = rule.name,
                    suppressedReason = "Blocked by rule: ${rule.name}",
                    detectedCategories = categories,
                )
            }

            val formatted = formatMessage(sender, body, timestampMs, settings, rule)
            for (destId in rule.destinationIds) {
                val dest = destById[destId] ?: continue
                if (!dest.enabled) continue
                if (seenDestIds.add(dest.id)) {
                    matches.add(MatchDecision(dest, rule, formatted))
                }
            }
        }

        return EvaluationResult(
            matched = matches,
            suppressedReason = if (matches.isEmpty()) "No active rule matched a destination" else null,
            detectedCategories = categories,
        )
    }

    private fun matchesSchedule(rule: ForwardingRule, minuteOfDay: Int, isoDayOfWeek: Int): Boolean {
        if (!rule.scheduleEnabled) return true
        if (!rule.scheduleDays.contains(isoDayOfWeek)) return false
        return isMinuteWithinWindow(minuteOfDay, rule.scheduleStartMinutes, rule.scheduleEndMinutes)
    }

    private fun matchesRuleConditions(
        rule: ForwardingRule,
        sender: String,
        body: String,
        categories: List<String>,
    ): Boolean {
        if (rule.senderCategory != SenderCategory.ANY && !categories.contains(rule.senderCategory.wire)) {
            return false
        }
        if (rule.senderFilter.isNotBlank()) {
            val patterns = rule.senderFilter.split(",").map { it.trim() }.filter { it.isNotEmpty() }
            val senderMatched = patterns.any { pattern ->
                if (pattern.contains('*')) {
                    val escaped = Regex.escape(pattern).replace("\\*", ".*")
                    val opts = if (rule.caseSensitive) emptySet() else setOf(RegexOption.IGNORE_CASE)
                    Regex("^$escaped$", opts).containsMatchIn(sender)
                } else {
                    sender.contains(pattern, ignoreCase = !rule.caseSensitive)
                }
            }
            if (!senderMatched) return false
        }
        if (rule.includeKeywords.isNotEmpty()) {
            if (rule.includeKeywords.none { it.isNotBlank() && body.contains(it, ignoreCase = !rule.caseSensitive) }) {
                return false
            }
        }
        if (rule.excludeKeywords.isNotEmpty()) {
            if (rule.excludeKeywords.any { it.isNotBlank() && body.contains(it, ignoreCase = !rule.caseSensitive) }) {
                return false
            }
        }
        return true
    }

    fun formatDate(timestampMs: Long): String =
        SimpleDateFormat("dd MMMM yyyy", Locale.ENGLISH).format(Date(timestampMs))

    fun formatTime(timestampMs: Long): String =
        SimpleDateFormat("hh:mm a", Locale.ENGLISH).format(Date(timestampMs))

    fun formatMessage(
        sender: String,
        body: String,
        timestampMs: Long,
        settings: AppSettings,
        rule: ForwardingRule? = null,
    ): String {
        val dateStr = formatDate(timestampMs)
        val timeStr = formatTime(timestampMs)
        val safePrefix = settings.customPrefix.ifBlank { "PRIVATE SMS FORWARDER" }

        val customTemplate = rule?.customFormatTemplate?.trim().orEmpty()
        if (customTemplate.isNotEmpty()) {
            return customTemplate
                .replace("{prefix}", safePrefix)
                .replace("{sender}", sender)
                .replace("{date}", dateStr)
                .replace("{time}", timeStr)
                .replace("{message}", body)
                .replace("{rule}", rule?.name ?: "")
                .trim()
        }

        val sections = mutableListOf<String>()
        sections.add(safePrefix)
        if (settings.includeSender) sections.add("From: $sender")
        if (settings.includeDateTime) sections.add("$dateStr, $timeStr")
        if (settings.includeContent) sections.add(body)
        return sections.joinToString("\n\n")
    }
}
