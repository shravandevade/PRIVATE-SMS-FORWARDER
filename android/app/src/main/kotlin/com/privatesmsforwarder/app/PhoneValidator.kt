package com.privatesmsforwarder.app

import java.nio.charset.StandardCharsets
import java.security.MessageDigest
import java.util.Locale

/**
 * Pure Kotlin validation, sanitization, double-country-code healing, and dedup hashing.
 */
object PhoneValidator {
    private val e164Regex = Regex("^\\+[1-9]\\d{6,14}$")
    private val controlChars = Regex("[\\u0000-\\u0008\\u000B\\u000C\\u000E-\\u001F\\u007F]")
    private val multiWhitespace = Regex("\\s+")

    /**
     * Normalizes a phone number + optional country code into strict E.164 (+digits).
     * Automatically guards against accidentally doubled country codes (e.g. cc="+91" + "919876543210"
     * or already-stored "+91919876543210" -> "+919876543210").
     */
    fun normalizeE164(rawNumber: String, defaultCountryCode: String = ""): String? {
        val cleaned = rawNumber.replace(Regex("[\\s\\-().]"), "").trim()
        if (cleaned.isEmpty()) return null

        val cc = defaultCountryCode.filter { it.isDigit() }
        val candidate: String = when {
            cleaned.startsWith("+") -> {
                var digits = cleaned.substring(1).filter { it.isDigit() }
                digits = collapseDoubleCountryCode(digits, cc)
                "+$digits"
            }
            cleaned.startsWith("00") -> {
                var digits = cleaned.substring(2).filter { it.isDigit() }
                digits = collapseDoubleCountryCode(digits, cc)
                "+$digits"
            }
            cc.isNotEmpty() -> {
                var local = cleaned.trimStart('0').filter { it.isDigit() }
                if (local.isEmpty()) return null
                // Strip duplicate country code if user typed it inside the mobile number box too.
                if (local.startsWith(cc) && local.length > cc.length + 7 && local.length > 10) {
                    local = local.substring(cc.length)
                }
                val combined = collapseDoubleCountryCode("$cc$local", cc)
                "+$combined"
            }
            else -> "+${cleaned.filter { it.isDigit() }}"
        }

        return if (e164Regex.matches(candidate)) candidate else null
    }

    /**
     * If digits begin with the same country code twice and stripping one copy still yields
     * a realistic international length (e.g. 91919876543210 -> 919876543210), collapse it.
     */
    private fun collapseDoubleCountryCode(digits: String, explicitCc: String): String {
        if (explicitCc.isNotEmpty() && digits.startsWith(explicitCc + explicitCc)) {
            val stripped = digits.substring(explicitCc.length)
            if (stripped.length in (explicitCc.length + 8)..15) {
                return stripped
            }
        }
        // Also heal common 2-digit doubled prefix when no explicit country code is passed (e.g. +91919876543210).
        if (explicitCc.isEmpty() && digits.length >= 14) {
            val first2 = digits.substring(0, 2)
            val next2 = digits.substring(2, 4)
            if (first2 == next2 && digits.length - 2 in 11..13) {
                return digits.substring(2)
            }
        }
        return digits
    }

    fun isValidE164(rawNumber: String): Boolean = normalizeE164(rawNumber) != null

    fun sanitizeSender(rawSender: String): String {
        val trimmed = sanitizeText(rawSender, 64)
        return if (trimmed.isEmpty()) "Unknown" else trimmed
    }

    fun sanitizeText(raw: String, maxLength: Int = 4096): String {
        val cleaned = raw.replace(controlChars, "").trim()
        return if (cleaned.length <= maxLength) cleaned else cleaned.substring(0, maxLength)
    }

    fun sha256Hex(input: String): String {
        val digest = MessageDigest.getInstance("SHA-256").digest(input.toByteArray(StandardCharsets.UTF_8))
        val sb = StringBuilder(digest.size * 2)
        for (b in digest) {
            val v = b.toInt() and 0xFF
            sb.append(Character.forDigit(v ushr 4, 16))
            sb.append(Character.forDigit(v and 0x0F, 16))
        }
        return sb.toString()
    }

    fun computeDedupHash(sender: String, body: String, timestampMs: Long, windowSeconds: Int): String {
        val safeWindowMs = maxOf(1, windowSeconds) * 1000L
        val bucket = timestampMs / safeWindowMs
        val normalizedSender = sender.trim().lowercase(Locale.ROOT)
        val normalizedBody = body.trim().replace(multiWhitespace, " ").lowercase(Locale.ROOT)
        return sha256Hex("$normalizedSender|$normalizedBody|$bucket")
    }

    fun computeIdempotencyKey(dedupHash: String, destinationId: String): String {
        val safeDest = destinationId.replace(Regex("[^a-zA-Z0-9_-]"), "").take(24)
        return "psf_${dedupHash.take(24)}_$safeDest"
    }
}
