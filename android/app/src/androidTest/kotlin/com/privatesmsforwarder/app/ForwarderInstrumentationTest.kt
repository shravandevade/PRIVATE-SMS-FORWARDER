package com.privatesmsforwarder.app

import android.app.Instrumentation
import android.content.Context
import android.os.Bundle
import java.lang.reflect.Method

/**
 * Dependency-free Android instrumentation test suite for the offline SMS forwarder.
 */
class ForwarderInstrumentationTest : Instrumentation() {
    override fun onStart() {
        val ctx: Context = targetContext
        val methods: List<Method> = javaClass.declaredMethods
            .filter { it.name.startsWith("test") && it.parameterCount == 0 }
        var passed = 0
        val failures = mutableListOf<String>()

        for (m in methods) {
            try {
                m.invoke(this)
                passed += 1
            } catch (t: Throwable) {
                failures.add("${m.name}: ${t.cause?.message ?: t.message}")
            }
        }
        try {
            verifyKeystoreRoundTrip()
            passed += 1
        } catch (t: Throwable) {
            failures.add("verifyKeystoreRoundTrip: ${t.message}")
        }
        try {
            verifyDatabaseDedup(ctx)
            passed += 1
        } catch (t: Throwable) {
            failures.add("verifyDatabaseDedup: ${t.message}")
        }

        val bundle = Bundle().apply {
            putInt("passed", passed)
            putInt("failed", failures.size)
            putString("stream", "Passed: $passed, Failed: ${failures.size}\n${failures.joinToString("\n")}")
        }
        finish(if (failures.isEmpty()) 0 else 1, bundle)
    }

    fun testPhoneNormalization() {
        check(PhoneValidator.normalizeE164("+91 98765-43210") == "+919876543210")
        check(PhoneValidator.normalizeE164("9876543210", "+91") == "+919876543210")
        check(PhoneValidator.normalizeE164("00447911123456") == "+447911123456")
        check(PhoneValidator.normalizeE164("invalid") == null)
    }

    fun testRuleEngineOtpAndBlock() {
        val settings = AppSettings(masterEnabled = true, activeProfileId = "personal")
        val dest = Destination("d1", "Backup Phone", "+91", "9876543210", true, "personal")
        val rules = listOf(
            ForwardingRule("r1", "Block Promo", 10, true, "all", senderCategory = SenderCategory.PROMOTIONAL, actionType = RuleActionType.BLOCK),
            ForwardingRule("r2", "OTP Forward", 20, true, "all", senderCategory = SenderCategory.OTP, destinationIds = listOf("d1")),
        )
        val otpRes = LocalRuleEngine.evaluate("VM-BANK", "Your OTP is 482910", 1766200000000L, settings, rules, listOf(dest))
        check(otpRes.matched.size == 1)
        check(otpRes.matched[0].formattedMessage.contains("482910"))

        val promoRes = LocalRuleEngine.evaluate("AD-SHOP", "Flash sale 50% discount! Reply STOP to unsubscribe", 1766200000000L, settings, rules, listOf(dest))
        check(promoRes.matched.isEmpty())
        check(promoRes.blockedByRuleName == "Block Promo")
    }

    private fun verifyKeystoreRoundTrip() {
        val secret = "psf-secret-roundtrip-token"
        val enc = PrivacyPrefs.encrypt(secret)
        check(enc.startsWith("v1:") && !enc.contains(secret))
        check(PrivacyPrefs.decrypt(enc) == secret)
    }

    private fun verifyDatabaseDedup(ctx: Context) {
        val db = LocalDatabase.getInstance(ctx)
        val now = System.currentTimeMillis()
        val hash = PhoneValidator.computeDedupHash("TEST", "Body $now", now, 120)
        check(db.claimDedupHash(hash, now, 120))
        check(!db.claimDedupHash(hash, now + 1000L, 120))
    }
}
