# Security Audit & Threat Model

## 1. Dependencies

- **Flutter runtime (`pubspec.yaml`)**: `flutter` SDK only (`0` third-party packages).
- **Android native (`android/app/build.gradle.kts`)**: Zero added external libraries (framework APIs only).

## 2. Exported Component Guards

| Component | `exported` | Guard |
| :--- | :--- | :--- |
| `MainActivity` | `true` | Launcher activity |
| `SmsBroadcastReceiver` | `true` | `android:permission="android.permission.BROADCAST_SMS"` |
| `SmsStatusReceiver` | `false` | Internal-only explicit `PendingIntent` with `FLAG_IMMUTABLE` |
| `BootReceiver` | `true` | `android:permission="android.permission.RECEIVE_BOOT_COMPLETED"` |
| `ForwardRetryJobService` | `false` | `android:permission="android.permission.BIND_JOB_SERVICE"` |

## 3. Data & Attack-Surface Minimization

- **Zero network attack surface**: `INTERNET` and `ACCESS_NETWORK_STATE` are completely absent from the release manifest. All WhatsApp API, HTTP client, and backend relay code has been removed.
- **No logging of SMS content or phone numbers**.
- **Strict E.164 phone validation** and control-char stripping on all inputs.
- **Persistent SHA-256 deduplication** prevents duplicate SMS bursts and post-reboot replays.
- **App Lock**: Salted PBKDF2-HMAC-SHA256 PIN + framework `BiometricPrompt` + `FLAG_SECURE` Recents protection.
- **Cloud backups disabled**: `allowBackup="false"` and `data_extraction_rules.xml`.

## 4. Signing Note

Local verification builds use the debug keystore; configure a private release keystore before public distribution.
