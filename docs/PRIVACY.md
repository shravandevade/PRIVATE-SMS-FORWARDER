# Privacy Policy & Architecture

**Private SMS Forwarder** is **100% offline**, zero-tracking, and zero-account.

## What This App NEVER Includes

- **No `INTERNET` or `ACCESS_NETWORK_STATE` permission** in release builds
- No Google Analytics, Firebase, Crashlytics, FCM, AdMob, or Meta/Facebook SDKs
- No Google Play Services dependencies
- No third-party Dart runtime packages (Flutter SDK only)
- No accounts, registration, telemetry, or cloud sync

## Permissions Declared (`AndroidManifest.xml`)

| Permission | Purpose | Runtime Prompt |
| :--- | :--- | :--- |
| `RECEIVE_SMS` | Captures incoming SMS broadcasts locally | Yes |
| `SEND_SMS` | Forwards matching SMS via your SIM card | Yes |
| `POST_NOTIFICATIONS` | Optional failure alerts (no SMS body on lock screen) | Yes (Android 13+) |
| `RECEIVE_BOOT_COMPLETED` | Re-schedules pending retry jobs after reboot | No (normal) |
| `USE_BIOMETRIC` | Optional framework `BiometricPrompt` unlock | No (normal) |

### Intentionally Avoided

`INTERNET`, `ACCESS_NETWORK_STATE`, `READ_CONTACTS`, `READ_SMS`, `READ_PHONE_STATE`, Location, Camera, Microphone, Accessibility, Notification Listener, Overlay, Device Admin.

## Local Storage & Data Retention

- **Configuration & PIN**: Encrypted with hardware-backed Android Keystore `AES/GCM/NoPadding` (256-bit) in `MODE_PRIVATE` preferences. PIN uses salted `PBKDF2WithHmacSHA256` (120,000 iterations).
- **Pending queue**: SMS content is AES-256-GCM encrypted in SQLite while queued and **scrubbed immediately** once the carrier confirms `SENT OK` (or upon deletion).
- **Activity history**: Metadata only by default (`storeCompletedContent = false`). Auto-pruned after configured retention period (default 14 days).
- **Android Cloud Backup**: Disabled (`allowBackup="false"`, `fullBackupContent="false"`, `data_extraction_rules.xml` excludes all domains).

## Honest Platform Limitations

No ordinary Android app can block access to SMS messages by the Android OS, device manufacturer, mobile carrier, or privileged/rooted apps.
