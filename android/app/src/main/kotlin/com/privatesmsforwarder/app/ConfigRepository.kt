package com.privatesmsforwarder.app

import android.content.Context
import android.util.Base64
import org.json.JSONArray
import org.json.JSONObject
import java.security.MessageDigest
import java.util.UUID
import javax.crypto.SecretKeyFactory
import javax.crypto.spec.PBEKeySpec

/**
 * Single source of truth for encrypted offline configuration, destinations, rules, profiles,
 * and salted PBKDF2-HMAC-SHA256 app-lock PIN verification.
 */
object ConfigRepository {
    private const val KEY_SETTINGS = "settings_json"
    private const val KEY_DESTINATIONS = "destinations_json"
    private const val KEY_RULES = "rules_json"
    private const val KEY_PROFILES = "profiles_json"
    private const val KEY_PIN_RECORD = "pin_pbkdf2_v1"
    private const val PBKDF2_ITERATIONS = 120_000

    @Synchronized
    fun loadSettings(context: Context): AppSettings {
        val raw = PrivacyPrefs.getDecrypted(context, KEY_SETTINGS)
        if (raw.isEmpty()) return AppSettings()
        return try {
            AppSettings.fromJson(JSONObject(raw))
        } catch (_: Throwable) {
            AppSettings()
        }
    }

    @Synchronized
    fun saveSettings(context: Context, settings: AppSettings) {
        PrivacyPrefs.putEncrypted(context, KEY_SETTINGS, settings.toJson().toString())
    }

    @Synchronized
    fun loadProfiles(context: Context): List<ForwardingProfile> {
        val raw = PrivacyPrefs.getDecrypted(context, KEY_PROFILES)
        if (raw.isEmpty()) return defaultProfiles()
        return try {
            val arr = JSONArray(raw)
            (0 until arr.length()).map { ForwardingProfile.fromJson(arr.getJSONObject(it)) }
                .ifEmpty { defaultProfiles() }
        } catch (_: Throwable) {
            defaultProfiles()
        }
    }

    @Synchronized
    fun saveProfiles(context: Context, profiles: List<ForwardingProfile>) {
        val arr = JSONArray()
        profiles.forEach { arr.put(it.toJson()) }
        PrivacyPrefs.putEncrypted(context, KEY_PROFILES, arr.toString())
    }

    @Synchronized
    fun loadDestinations(context: Context): List<Destination> {
        val raw = PrivacyPrefs.getDecrypted(context, KEY_DESTINATIONS)
        if (raw.isEmpty()) return emptyList()
        return try {
            val arr = JSONArray(raw)
            (0 until arr.length()).map { objIdx ->
                val d = Destination.fromJson(arr.getJSONObject(objIdx))
                // Heal any previously saved double-country-code numbers transparently.
                val healed = PhoneValidator.normalizeE164(d.phoneNumber, d.countryCode)
                if (healed != null && healed != d.phoneNumber) d.copy(phoneNumber = healed) else d
            }
        } catch (_: Throwable) {
            emptyList()
        }
    }

    @Synchronized
    fun saveDestinations(context: Context, destinations: List<Destination>) {
        val arr = JSONArray()
        destinations.forEach { arr.put(it.toJson()) }
        PrivacyPrefs.putEncrypted(context, KEY_DESTINATIONS, arr.toString())
    }

    @Synchronized
    fun loadRules(context: Context): List<ForwardingRule> {
        val raw = PrivacyPrefs.getDecrypted(context, KEY_RULES)
        if (raw.isEmpty()) return defaultRules()
        return try {
            val arr = JSONArray(raw)
            (0 until arr.length()).map { ForwardingRule.fromJson(arr.getJSONObject(it)) }
                .sortedBy { it.priority }
        } catch (_: Throwable) {
            defaultRules()
        }
    }

    @Synchronized
    fun saveRules(context: Context, rules: List<ForwardingRule>) {
        val arr = JSONArray()
        rules.sortedBy { it.priority }.forEachIndexed { idx, r ->
            arr.put(r.copy(priority = (idx + 1) * 10).toJson())
        }
        PrivacyPrefs.putEncrypted(context, KEY_RULES, arr.toString())
    }

    fun hasPinConfigured(context: Context): Boolean =
        PrivacyPrefs.getDecrypted(context, KEY_PIN_RECORD).isNotEmpty()

    fun setPin(context: Context, pin: String): Boolean {
        if (!pin.matches(Regex("^\\d{4,8}$"))) return false
        val salt = PrivacyPrefs.randomBytes(16)
        val hash = pbkdf2(pin, salt)
        val encoded = "${Base64.encodeToString(salt, Base64.NO_WRAP)}:${Base64.encodeToString(hash, Base64.NO_WRAP)}"
        PrivacyPrefs.putEncrypted(context, KEY_PIN_RECORD, encoded)
        return true
    }

    fun verifyPin(context: Context, pin: String): Boolean {
        val record = PrivacyPrefs.getDecrypted(context, KEY_PIN_RECORD)
        if (record.isEmpty()) return false
        val sep = record.indexOf(':')
        if (sep <= 0) return false
        return try {
            val salt = Base64.decode(record.substring(0, sep), Base64.NO_WRAP)
            val expected = Base64.decode(record.substring(sep + 1), Base64.NO_WRAP)
            MessageDigest.isEqual(expected, pbkdf2(pin, salt))
        } catch (_: Throwable) {
            false
        }
    }

    fun clearPin(context: Context) {
        PrivacyPrefs.putEncrypted(context, KEY_PIN_RECORD, "")
        val s = loadSettings(context)
        saveSettings(context, s.copy(appLockEnabled = false, biometricEnabled = false))
    }

    private fun pbkdf2(pin: String, salt: ByteArray): ByteArray {
        val spec = PBEKeySpec(pin.toCharArray(), salt, PBKDF2_ITERATIONS, 256)
        return SecretKeyFactory.getInstance("PBKDF2WithHmacSHA256").generateSecret(spec).encoded
    }

    fun exportConfigJson(context: Context): String {
        val root = JSONObject().apply {
            put("schemaVersion", 2)
            put("exportedAtMs", System.currentTimeMillis())
            put("settings", loadSettings(context).toJson())
            put("profiles", JSONArray().apply { loadProfiles(context).forEach { put(it.toJson()) } })
            put("destinations", JSONArray().apply { loadDestinations(context).forEach { put(it.toJson()) } })
            put("rules", JSONArray().apply { loadRules(context).forEach { put(it.toJson()) } })
        }
        return root.toString(2)
    }

    fun importConfigJson(context: Context, rawJson: String): JSONObject {
        val root = JSONObject(rawJson)
        val importedSettings = root.optJSONObject("settings")?.let { AppSettings.fromJson(it) }
            ?: loadSettings(context)
        val profiles = root.optJSONArray("profiles")?.let { arr ->
            (0 until arr.length()).map { ForwardingProfile.fromJson(arr.getJSONObject(it)) }
        } ?: loadProfiles(context)
        val destinations = root.optJSONArray("destinations")?.let { arr ->
            (0 until arr.length()).map { Destination.fromJson(arr.getJSONObject(it)) }
                .filter { it.id.isNotBlank() && it.normalizedE164 != null }
        } ?: loadDestinations(context)
        val rules = root.optJSONArray("rules")?.let { arr ->
            (0 until arr.length()).map { ForwardingRule.fromJson(arr.getJSONObject(it)) }
                .filter { it.id.isNotBlank() }
        } ?: loadRules(context)

        saveSettings(context, importedSettings)
        saveProfiles(context, profiles.ifEmpty { defaultProfiles() })
        saveDestinations(context, destinations)
        saveRules(context, rules)

        return JSONObject().apply {
            put("profilesCount", profiles.size)
            put("destinationsCount", destinations.size)
            put("rulesCount", rules.size)
        }
    }

    fun ensureInitialized(context: Context) {
        if (PrivacyPrefs.getDecrypted(context, KEY_PROFILES).isEmpty()) {
            saveProfiles(context, defaultProfiles())
        }
        if (PrivacyPrefs.getDecrypted(context, KEY_RULES).isEmpty()) {
            saveRules(context, defaultRules())
        }
    }

    fun newId(prefix: String): String = "${prefix}_${UUID.randomUUID().toString().replace("-", "").take(12)}"

    fun defaultProfiles(): List<ForwardingProfile> = listOf(
        ForwardingProfile("personal", "Personal", "Everyday OTPs & personal alerts"),
        ForwardingProfile("business", "Business", "Work & client SMS routing"),
        ForwardingProfile("banking", "Banking", "Financial & transaction alerts only"),
    )

    fun defaultRules(): List<ForwardingRule> = listOf(
        ForwardingRule(
            id = "rule_block_promo",
            name = "Block Promotional SMS",
            priority = 10,
            enabled = true,
            senderCategory = SenderCategory.PROMOTIONAL,
            actionType = RuleActionType.BLOCK,
        ),
        ForwardingRule(
            id = "rule_otp",
            name = "Forward OTP Alerts",
            priority = 20,
            enabled = false,
            senderCategory = SenderCategory.OTP,
        ),
        ForwardingRule(
            id = "rule_banking",
            name = "Forward Banking Alerts",
            priority = 30,
            enabled = false,
            senderCategory = SenderCategory.BANKING,
        ),
        ForwardingRule(
            id = "rule_delivery",
            name = "Forward Delivery Updates",
            priority = 40,
            enabled = false,
            senderCategory = SenderCategory.DELIVERY,
        ),
    )
}
