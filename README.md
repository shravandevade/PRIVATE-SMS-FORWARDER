# Private SMS Forwarder

A simple, privacy-first, **100% offline** Flutter + Kotlin Android application that receives incoming SMS messages and automatically forwards them to one or more user-configured mobile numbers in the background.

Because automatic background SMS forwarding through personal WhatsApp is **not possible without an official WhatsApp Business Cloud API & server backend**, WhatsApp integration has been completely removed to keep the app simple, honest, tiny, and 100% offline.

- **Zero `INTERNET` permission** — physically incapable of network calls.
- **Zero `ACCESS_NETWORK_STATE`, `READ_CONTACTS`, `READ_SMS`, or `READ_PHONE_STATE`**.
- **Zero analytics, zero ads, zero tracking, zero Google Play Services**.
- **Zero third-party Dart runtime packages**.

## Features

- **Automatic background SMS-to-SMS forwarding** (`SmsBroadcastReceiver` protected by `BROADCAST_SMS`, multipart/long SMS support via `SmsManager`, Dual-SIM routing without `READ_PHONE_STATE`, and `SENT`/`DELIVERED` carrier status reports).
- **Encrypted offline retry queue** (Android Keystore AES-256-GCM SQLite storage + persisted `JobScheduler` with exponential backoff on transient `NO_SERVICE`/`RADIO_OFF` failures + `BootReceiver` restoration).
- **Smart local rule engine & simulator**: On-device OTP, Banking, Delivery, and Promotional detection; sender wildcards, include/exclude keywords, case sensitivity, drag-reorder priority, schedules, quiet hours (with OTP bypass), custom templates, and multiple profiles (`Personal`, `Business`, `Banking`, plus custom).
- **Modern Material 3 UI**: Clean 5-tab layout (`Home`, `Rules`, `Targets`, `Activity`, `Settings`), light/dark/system themes, Android 12+ dynamic colors, simple 2-step onboarding, and Privacy Center.
- **Security & Backup**: Optional salted `PBKDF2WithHmacSHA256` PIN + `BiometricPrompt` lock with `FLAG_SECURE`, `allowBackup="false"`, automatic retention cleanup, JSON config export/import, and one-tap data wipe.

## Build & Install

Prerequisites: Flutter 3.47+ (stable), OpenJDK 17, Android SDK.

```bash
# 1. Resolve dependencies (0 third-party runtime packages)
flutter pub get

# 2. Analyze & run Flutter tests (unit, widget & full multi-screen flow)
flutter analyze
flutter test

# 3. Build optimized split-per-ABI release APKs (compressed native libs + R8 full mode)
flutter build apk --release --split-per-abi

# 4. Build Android App Bundle (AAB)
flutter build appbundle --release
```

Install the ARM64 APK:
```bash
adb install -r build/app/outputs/apk/release/app-arm64-v8a-release.apk
```

## Known Platform Limitations

- **APK Size**: Even with compressed native libraries (`useLegacyPackaging = true`), R8 full mode, resource shrinking, and 99.2% icon tree-shaking, a Flutter APK includes `libflutter.so` and `libapp.so` (~7–8 MB floor for ARM64). Achieving <2 MB requires dropping Flutter for a pure native Kotlin app.
- **Android Force-Stop**: Force-stopping the app halts background SMS reception and retry jobs until reopened manually.
- **OS / Carrier Visibility**: No ordinary Android app can block SMS access by Android itself, the OEM, the carrier, or privileged/rooted apps.
- **Carrier Rates**: Forwarded SMS messages use your cellular SIM plan.

## Documentation

- [`docs/PRIVACY.md`](docs/PRIVACY.md)
- [`docs/SECURITY_AUDIT.md`](docs/SECURITY_AUDIT.md)
- [`docs/FINAL_AUDIT_REPORT.md`](docs/FINAL_AUDIT_REPORT.md)
