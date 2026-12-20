package com.privatesmsforwarder.app

import android.Manifest
import android.content.Intent
import android.content.pm.PackageManager
import android.hardware.biometrics.BiometricPrompt
import android.net.Uri
import android.os.Build
import android.os.CancellationSignal
import android.os.Handler
import android.os.Looper
import android.os.PowerManager
import android.provider.Settings
import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import org.json.JSONArray
import org.json.JSONObject

class MainActivity : FlutterActivity() {
    companion object {
        private const val METHOD_CHANNEL = "com.privatesmsforwarder.app/bridge"
        private const val EVENT_CHANNEL = "com.privatesmsforwarder.app/events"
        private const val REQ_SMS_RECEIVE = 1001
        private const val REQ_SMS_SEND = 1002
        private const val REQ_NOTIFICATIONS = 1003
    }

    private val mainHandler = Handler(Looper.getMainLooper())
    private var eventSink: EventChannel.EventSink? = null
    private var pendingPermissionResult: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        ConfigRepository.ensureInitialized(applicationContext)
        NotificationHelper.ensureChannels(applicationContext)
        applySecureWindowFlag()

        EventChannel(flutterEngine.dartExecutor.binaryMessenger, EVENT_CHANNEL).setStreamHandler(
            object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    eventSink = events
                    ForwardingEngine.setStateChangedListener { pushEvent(it) }
                }

                override fun onCancel(arguments: Any?) {
                    ForwardingEngine.setStateChangedListener(null)
                    eventSink = null
                }
            },
        )

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, METHOD_CHANNEL)
            .setMethodCallHandler { call, result -> handleMethodCall(call, result) }
    }

    override fun onDestroy() {
        ForwardingEngine.setStateChangedListener(null)
        super.onDestroy()
    }

    private fun pushEvent(type: String) {
        mainHandler.post { eventSink?.success(type) }
    }

    private fun applySecureWindowFlag() {
        if (ConfigRepository.loadSettings(applicationContext).appLockEnabled) {
            window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
        } else {
            window.clearFlags(WindowManager.LayoutParams.FLAG_SECURE)
        }
    }

    private fun handleMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "getBootstrapState" -> ForwardingEngine.executeAsync {
                val json = buildBootstrapStateJson().toString()
                mainHandler.post { result.success(json) }
            }
            "saveSettings" -> {
                val raw = call.argument<String>("json") ?: "{}"
                ForwardingEngine.executeAsync {
                    val parsed = AppSettings.fromJson(JSONObject(raw))
                    ConfigRepository.saveSettings(applicationContext, parsed)
                    mainHandler.post {
                        applySecureWindowFlag()
                        result.success(parsed.toJson().toString())
                    }
                }
            }
            "setEmergencyStop" -> {
                val active = call.argument<Boolean>("active") ?: true
                ForwardingEngine.executeAsync {
                    val current = ConfigRepository.loadSettings(applicationContext)
                    ConfigRepository.saveSettings(
                        applicationContext,
                        current.copy(emergencyStop = active, masterEnabled = if (active) false else current.masterEnabled),
                    )
                    mainHandler.post { result.success(true) }
                }
            }
            "saveDestination" -> {
                val raw = call.argument<String>("json") ?: "{}"
                ForwardingEngine.executeAsync {
                    val incoming = Destination.fromJson(JSONObject(raw))
                    val clean = incoming.copy(id = incoming.id.ifBlank { ConfigRepository.newId("dst") })
                    if (clean.normalizedE164 == null) {
                        mainHandler.post { result.error("INVALID_PHONE", "Enter a valid international phone number.", null) }
                        return@executeAsync
                    }
                    val list = ConfigRepository.loadDestinations(applicationContext).toMutableList()
                    val idx = list.indexOfFirst { it.id == clean.id }
                    if (idx >= 0) list[idx] = clean else list.add(clean)
                    ConfigRepository.saveDestinations(applicationContext, list)
                    mainHandler.post { result.success(clean.toJson().toString()) }
                }
            }
            "deleteDestination" -> {
                val id = call.argument<String>("id") ?: ""
                ForwardingEngine.executeAsync {
                    ConfigRepository.saveDestinations(
                        applicationContext,
                        ConfigRepository.loadDestinations(applicationContext).filterNot { it.id == id },
                    )
                    val rules = ConfigRepository.loadRules(applicationContext).map {
                        it.copy(destinationIds = it.destinationIds.filterNot { d -> d == id })
                    }
                    ConfigRepository.saveRules(applicationContext, rules)
                    mainHandler.post { result.success(true) }
                }
            }
            "saveRule" -> {
                val raw = call.argument<String>("json") ?: "{}"
                ForwardingEngine.executeAsync {
                    val incoming = ForwardingRule.fromJson(JSONObject(raw))
                    val list = ConfigRepository.loadRules(applicationContext).toMutableList()
                    val clean = incoming.copy(id = incoming.id.ifBlank { ConfigRepository.newId("rule") })
                    val idx = list.indexOfFirst { it.id == clean.id }
                    if (idx >= 0) list[idx] = clean else list.add(clean.copy(priority = (list.size + 1) * 10))
                    ConfigRepository.saveRules(applicationContext, list)
                    mainHandler.post { result.success(clean.toJson().toString()) }
                }
            }
            "deleteRule" -> {
                val id = call.argument<String>("id") ?: ""
                ForwardingEngine.executeAsync {
                    ConfigRepository.saveRules(
                        applicationContext,
                        ConfigRepository.loadRules(applicationContext).filterNot { it.id == id },
                    )
                    mainHandler.post { result.success(true) }
                }
            }
            "reorderRules" -> {
                val orderedIds = call.argument<List<String>>("ids") ?: emptyList()
                ForwardingEngine.executeAsync {
                    val byId = ConfigRepository.loadRules(applicationContext).associateBy { it.id }
                    val reordered = mutableListOf<ForwardingRule>()
                    orderedIds.forEachIndexed { idx, id ->
                        byId[id]?.let { reordered.add(it.copy(priority = (idx + 1) * 10)) }
                    }
                    byId.values.filterNot { orderedIds.contains(it.id) }.forEach {
                        reordered.add(it.copy(priority = (reordered.size + 1) * 10))
                    }
                    ConfigRepository.saveRules(applicationContext, reordered)
                    mainHandler.post { result.success(true) }
                }
            }
            "saveProfile" -> {
                val raw = call.argument<String>("json") ?: "{}"
                ForwardingEngine.executeAsync {
                    val incoming = ForwardingProfile.fromJson(JSONObject(raw))
                    val clean = incoming.copy(id = incoming.id.ifBlank { ConfigRepository.newId("prof") })
                    val list = ConfigRepository.loadProfiles(applicationContext).toMutableList()
                    val idx = list.indexOfFirst { it.id == clean.id }
                    if (idx >= 0) list[idx] = clean else list.add(clean)
                    ConfigRepository.saveProfiles(applicationContext, list)
                    mainHandler.post { result.success(clean.toJson().toString()) }
                }
            }
            "deleteProfile" -> {
                val id = call.argument<String>("id") ?: ""
                ForwardingEngine.executeAsync {
                    val list = ConfigRepository.loadProfiles(applicationContext).filterNot { it.id == id }
                    if (list.isNotEmpty()) {
                        ConfigRepository.saveProfiles(applicationContext, list)
                        val s = ConfigRepository.loadSettings(applicationContext)
                        if (s.activeProfileId == id) {
                            ConfigRepository.saveSettings(applicationContext, s.copy(activeProfileId = list.first().id))
                        }
                    }
                    mainHandler.post { result.success(true) }
                }
            }
            "simulateRule" -> {
                val sender = call.argument<String>("sender") ?: ""
                val body = call.argument<String>("body") ?: ""
                val timestampMs = call.argument<Long>("timestampMs") ?: System.currentTimeMillis()
                ForwardingEngine.executeAsync {
                    val eval = LocalRuleEngine.evaluate(
                        sender = PhoneValidator.sanitizeSender(sender),
                        body = PhoneValidator.sanitizeText(body, 4096),
                        timestampMs = timestampMs,
                        settings = ConfigRepository.loadSettings(applicationContext),
                        rules = ConfigRepository.loadRules(applicationContext),
                        destinations = ConfigRepository.loadDestinations(applicationContext),
                        ignoreGlobalEnabled = true,
                    )
                    val matchedArr = JSONArray()
                    eval.matched.forEach { m ->
                        matchedArr.put(
                            JSONObject().apply {
                                put("ruleName", m.rule.name)
                                put("destinationName", m.destination.name)
                                put("destinationPhone", m.destination.phoneNumber)
                                put("formattedMessage", m.formattedMessage)
                            },
                        )
                    }
                    val resp = JSONObject().apply {
                        put("detectedCategories", JSONArray(eval.detectedCategories))
                        put("blockedByRuleName", eval.blockedByRuleName ?: JSONObject.NULL)
                        put("suppressedReason", eval.suppressedReason ?: JSONObject.NULL)
                        put("matches", matchedArr)
                    }
                    mainHandler.post { result.success(resp.toString()) }
                }
            }
            "retryQueueItem" -> {
                val id = call.argument<String>("id") ?: ""
                ForwardingEngine.executeAsync {
                    val ok = ForwardingEngine.manualRetryItem(applicationContext, id)
                    mainHandler.post { result.success(ok) }
                }
            }
            "retryAllQueue" -> ForwardingEngine.executeAsync {
                ForwardingEngine.processPendingQueue(applicationContext, forceAllDue = true)
                mainHandler.post { result.success(true) }
            }
            "deleteQueueItem" -> {
                val id = call.argument<String>("id") ?: ""
                ForwardingEngine.executeAsync {
                    ForwardingEngine.deleteQueueItem(applicationContext, id)
                    mainHandler.post { result.success(true) }
                }
            }
            "testSmsMessage" -> {
                val phone = call.argument<String>("phoneNumber") ?: ""
                val cc = call.argument<String>("countryCode") ?: ""
                val subId = call.argument<Int>("subId")
                ForwardingEngine.executeAsync {
                    val res = ForwardingEngine.sendTestSms(applicationContext, phone, cc, subId)
                    val json = JSONObject().apply {
                        put("ok", res.accepted)
                        put("partsCount", res.partsCount)
                        put("errorCode", res.errorCode)
                        put("errorReason", res.errorReason)
                    }
                    mainHandler.post { result.success(json.toString()) }
                }
            }
            "requestPermission" -> requestRuntimePermission(call.argument<String>("permission") ?: "", result)
            "openAppSettings" -> {
                try {
                    startActivity(Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS).apply {
                        data = Uri.fromParts("package", packageName, null)
                    })
                    result.success(true)
                } catch (_: Throwable) {
                    result.success(false)
                }
            }
            "openBatteryOptimizationSettings" -> {
                try {
                    startActivity(Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS))
                    result.success(true)
                } catch (_: Throwable) {
                    result.success(false)
                }
            }
            "setPin" -> {
                val pin = call.argument<String>("pin") ?: ""
                ForwardingEngine.executeAsync {
                    val ok = ConfigRepository.setPin(applicationContext, pin)
                    if (ok) {
                        val s = ConfigRepository.loadSettings(applicationContext)
                        ConfigRepository.saveSettings(applicationContext, s.copy(appLockEnabled = true))
                    }
                    mainHandler.post {
                        applySecureWindowFlag()
                        result.success(ok)
                    }
                }
            }
            "verifyPin" -> {
                val pin = call.argument<String>("pin") ?: ""
                ForwardingEngine.executeAsync {
                    val ok = ConfigRepository.verifyPin(applicationContext, pin)
                    mainHandler.post { result.success(ok) }
                }
            }
            "clearPin" -> ForwardingEngine.executeAsync {
                ConfigRepository.clearPin(applicationContext)
                mainHandler.post {
                    applySecureWindowFlag()
                    result.success(true)
                }
            }
            "authenticateBiometric" -> triggerBiometricPrompt(result)
            "exportConfig" -> ForwardingEngine.executeAsync {
                val json = ConfigRepository.exportConfigJson(applicationContext)
                mainHandler.post { result.success(json) }
            }
            "importConfig" -> {
                val raw = call.argument<String>("json") ?: ""
                ForwardingEngine.executeAsync {
                    try {
                        val summary = ConfigRepository.importConfigJson(applicationContext, raw)
                        mainHandler.post {
                            applySecureWindowFlag()
                            result.success(summary.toString())
                        }
                    } catch (_: Throwable) {
                        mainHandler.post { result.error("INVALID_CONFIG", "Invalid configuration JSON backup.", null) }
                    }
                }
            }
            "runRetentionCleanup" -> ForwardingEngine.executeAsync {
                val s = ConfigRepository.loadSettings(applicationContext)
                val deleted = LocalDatabase.getInstance(applicationContext).pruneOldRecords(s.retentionDays)
                mainHandler.post { result.success(deleted) }
            }
            "clearActivityHistory" -> ForwardingEngine.executeAsync {
                LocalDatabase.getInstance(applicationContext).clearActivityHistory()
                mainHandler.post { result.success(true) }
            }
            "wipeAllData" -> ForwardingEngine.executeAsync {
                LocalDatabase.getInstance(applicationContext).wipeAllData()
                PrivacyPrefs.clearAll(applicationContext)
                ConfigRepository.ensureInitialized(applicationContext)
                mainHandler.post {
                    applySecureWindowFlag()
                    result.success(true)
                }
            }
            else -> result.notImplemented()
        }
    }

    private fun requestRuntimePermission(which: String, result: MethodChannel.Result) {
        val (perm, reqCode) = when (which) {
            "smsReceive" -> Manifest.permission.RECEIVE_SMS to REQ_SMS_RECEIVE
            "smsSend" -> Manifest.permission.SEND_SMS to REQ_SMS_SEND
            "notifications" -> {
                if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) {
                    result.success(true)
                    return
                }
                Manifest.permission.POST_NOTIFICATIONS to REQ_NOTIFICATIONS
            }
            else -> {
                result.success(false)
                return
            }
        }
        if (checkSelfPermission(perm) == PackageManager.PERMISSION_GRANTED) {
            result.success(true)
            return
        }
        pendingPermissionResult?.success(false)
        pendingPermissionResult = result
        requestPermissions(arrayOf(perm), reqCode)
    }

    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<out String>, grantResults: IntArray) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        val granted = grantResults.isNotEmpty() && grantResults[0] == PackageManager.PERMISSION_GRANTED
        pendingPermissionResult?.success(granted)
        pendingPermissionResult = null
        pushEvent("permissions_changed")
    }

    private fun triggerBiometricPrompt(result: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.P) {
            result.success(false)
            return
        }
        try {
            BiometricPrompt.Builder(this)
                .setTitle("Unlock Private SMS Forwarder")
                .setSubtitle("Verify your identity to access forwarding settings")
                .setNegativeButton("Use PIN", mainExecutor) { _, _ -> result.success(false) }
                .build()
                .authenticate(
                    CancellationSignal(),
                    mainExecutor,
                    object : BiometricPrompt.AuthenticationCallback() {
                        override fun onAuthenticationSucceeded(authResult: BiometricPrompt.AuthenticationResult?) {
                            result.success(true)
                        }

                        override fun onAuthenticationError(errorCode: Int, errString: CharSequence?) {
                            result.success(false)
                        }
                    },
                )
        } catch (_: Throwable) {
            result.success(false)
        }
    }

    private fun buildBootstrapStateJson(): JSONObject {
        val db = LocalDatabase.getInstance(applicationContext)
        val pm = getSystemService(PowerManager::class.java)
        val permissions = JSONObject().apply {
            put("receiveSms", checkSelfPermission(Manifest.permission.RECEIVE_SMS) == PackageManager.PERMISSION_GRANTED)
            put("sendSms", checkSelfPermission(Manifest.permission.SEND_SMS) == PackageManager.PERMISSION_GRANTED)
            put(
                "notifications",
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                    checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) == PackageManager.PERMISSION_GRANTED
                } else {
                    true
                },
            )
            put("biometricAvailable", Build.VERSION.SDK_INT >= Build.VERSION_CODES.P)
        }
        val dynamicColors = JSONObject().apply {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                put("available", true)
                put("primary", getColor(android.R.color.system_accent1_600))
                put("tertiary", getColor(android.R.color.system_accent3_500))
            } else {
                put("available", false)
            }
        }
        return JSONObject().apply {
            put("settings", ConfigRepository.loadSettings(applicationContext).toJson())
            put("hasPin", ConfigRepository.hasPinConfigured(applicationContext))
            put("profiles", JSONArray().apply { ConfigRepository.loadProfiles(applicationContext).forEach { put(it.toJson()) } })
            put("destinations", JSONArray().apply { ConfigRepository.loadDestinations(applicationContext).forEach { put(it.toJson()) } })
            put("rules", JSONArray().apply { ConfigRepository.loadRules(applicationContext).forEach { put(it.toJson()) } })
            put("queue", JSONArray().apply { db.getPendingAndFailedQueue(200).forEach { put(it.toJson()) } })
            put("activities", JSONArray().apply { db.getActivityRecords(250).forEach { put(it.toJson()) } })
            put("stats", db.getStatistics())
            put("observedSims", JSONArray(db.getObservedSims()))
            put("permissions", permissions)
            put("dynamicColors", dynamicColors)
            put("isIgnoringBatteryOptimizations", pm?.isIgnoringBatteryOptimizations(packageName) ?: false)
            put("deviceManufacturer", Build.MANUFACTURER ?: "Android")
            put("databaseSizeBytes", db.getDatabaseSizeBytes())
            put("prefsSizeBytes", PrivacyPrefs.getRawSizeBytes(applicationContext))
        }
    }
}
