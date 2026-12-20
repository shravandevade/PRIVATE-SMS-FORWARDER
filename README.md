<div align="center">

<!-- Geometric vector-style title banner via shields + crisp typography -->
<h1>🛡️ Private SMS Forwarder</h1>

<p><strong>Simple · 100% Offline · Privacy-First · Lightweight Android SMS Forwarder</strong></p>

<p>
  <img alt="Flutter 3.47.8" src="https://img.shields.io/badge/Flutter-3.47.8-3730A3?style=flat-square&logo=flutter&logoColor=white" />
  <img alt="Kotlin 2.4.0" src="https://img.shields.io/badge/Kotlin-2.4.0-4F46E5?style=flat-square&logo=kotlin&logoColor=white" />
  <img alt="Android 7.0+" src="https://img.shields.io/badge/Android-7.0%2B%20(API%2024%E2%80%9336)-2563EB?style=flat-square&logo=android&logoColor=white" />
  <img alt="Offline Only" src="https://img.shields.io/badge/Network-0%20INTERNET%20Permission-10B981?style=flat-square" />
  <img alt="Zero Trackers" src="https://img.shields.io/badge/Trackers-ZERO-10B981?style=flat-square" />
  <img alt="ARM64 APK" src="https://img.shields.io/badge/ARM64%20APK-8.00%20MB-7C3AED?style=flat-square" />
</p>

<p>
  Automatically forward incoming SMS messages to any mobile number in the background —<br/>
  with <strong>zero internet permission</strong>, <strong>zero backend servers</strong>, <strong>zero ads</strong>, and <strong>zero tracking SDKs</strong>.
</p>

<p>
  <a href="#-screenshots">Screenshots</a> •
  <a href="#-features">Features</a> •
  <a href="#-architecture">Architecture</a> •
  <a href="#-privacy--security">Privacy & Security</a> •
  <a href="#-apk-size--optimization">APK Size</a> •
  <a href="#-build--install">Build & Install</a> •
  <a href="#-troubleshooting">Troubleshooting</a>
</p>

</div>

---

## 📱 Screenshots

<div align="center">

<table>
  <tr>
    <td align="center" width="25%">
      <img src="docs/screenshots/03-dashboard.jpg" alt="Dashboard" width="210" /><br/>
      <sub><strong>Home Dashboard</strong><br/>Status hero, checklist &amp; KPIs</sub>
    </td>
    <td align="center" width="25%">
      <img src="docs/screenshots/04-rules.jpg" alt="Rules" width="210" /><br/>
      <sub><strong>Smart Rules</strong><br/>OTP, Bank, Delivery &amp; Block</sub>
    </td>
    <td align="center" width="25%">
      <img src="docs/screenshots/07-settings.jpg" alt="Settings" width="210" /><br/>
      <sub><strong>Settings &amp; Format</strong><br/>Dual-SIM &amp; live SMS preview</sub>
    </td>
    <td align="center" width="25%">
      <img src="docs/screenshots/08-privacy-center.jpg" alt="Privacy Center" width="210" /><br/>
      <sub><strong>Privacy Center</strong><br/>Zero INTERNET &amp; storage audit</sub>
    </td>
  </tr>
  <tr>
    <td align="center" width="25%">
      <img src="docs/screenshots/01-onboarding.jpg" alt="Onboarding" width="210" /><br/>
      <sub><strong>Onboarding</strong><br/>100% offline intro</sub>
    </td>
    <td align="center" width="25%">
      <img src="docs/screenshots/02-permissions.jpg" alt="Permissions" width="210" /><br/>
      <sub><strong>Permissions</strong><br/>Minimal SMS access only</sub>
    </td>
    <td align="center" width="25%">
      <img src="docs/screenshots/05-targets.jpg" alt="Targets" width="210" /><br/>
      <sub><strong>Targets</strong><br/>Double-CC safe numbers</sub>
    </td>
    <td align="center" width="25%">
      <img src="docs/screenshots/06-activity.jpg" alt="Activity & Queue" width="210" /><br/>
      <sub><strong>Activity &amp; Queue</strong><br/>Metadata log &amp; retry queue</sub>
    </td>
  </tr>
</table>

<sub><em>Captured on real Android hardware with status bar cropped. Originals remain untouched in <code>screenshots/</code>.</em></sub>

</div>

---

## ✨ Why Private SMS Forwarder?

Most SMS forwarder apps request internet access, contacts, cloud accounts, or analytics SDKs — turning sensitive OTPs and bank alerts into a privacy liability.

**Private SMS Forwarder** takes the opposite approach:

| Promise | How It Is Enforced |
| :--- | :--- |
| **100% Offline** | `INTERNET` and `ACCESS_NETWORK_STATE` are **absent** from the release manifest — verified with `aapt2`. |
| **Zero Tracking** | **0** third-party Dart runtime packages, **0** Firebase/Analytics/AdMob/Meta SDKs, **0** Google Play Services. |
| **Honest Scope** | Automatic background forwarding via personal WhatsApp is not possible without Meta's official Cloud API and a server backend — so WhatsApp API/relay code was intentionally removed to keep the app simple, honest, and offline. |
| **Encrypted at Rest** | Settings, rules, targets, and pending SMS queue bodies are encrypted with Android Keystore **AES-256-GCM**. |
| **No Lingering SMS Data** | Queued SMS bodies are **scrubbed immediately** after the carrier confirms `SENT OK`. |

---

## 🚀 Features

<table>
  <tr>
    <td width="50%" valign="top">
      <h3>📲 Automatic SMS Forwarding</h3>
      <ul>
        <li>Background reception via <code>BROADCAST_SMS</code>-protected <code>BroadcastReceiver</code></li>
        <li>Multipart &amp; long SMS reassembly and forwarding via <code>SmsManager</code></li>
        <li>International <strong>E.164 normalization</strong> with automatic double-country-code protection (e.g. <code>+91</code> + <code>919876543210</code> → <code>+919876543210</code>)</li>
        <li><strong>Dual-SIM routing</strong> using incoming <code>subscriptionId</code> — no <code>READ_PHONE_STATE</code> required</li>
        <li>Per-part carrier <code>SENT</code> &amp; <code>DELIVERED</code> status reports</li>
      </ul>
    </td>
    <td width="50%" valign="top">
      <h3>🧠 Smart Local Rule Engine</h3>
      <ul>
        <li>100% on-device classifiers: <strong>OTP</strong>, <strong>Banking</strong>, <strong>Delivery</strong> &amp; <strong>Promotional Block</strong></li>
        <li>Sender wildcard filters (<code>*BANK*</code>, <code>+9198*</code>), include/exclude keywords &amp; case sensitivity</li>
        <li>Drag-to-reorder priority rules &amp; custom message format templates</li>
        <li>Schedules &amp; overnight <strong>Quiet Hours</strong> with optional OTP bypass</li>
        <li>Built-in <strong>Rule Simulator</strong> backed by the real native Kotlin engine</li>
        <li>Auto-link <strong>&ldquo;Forward All SMS&rdquo;</strong> when adding your first target</li>
      </ul>
    </td>
  </tr>
  <tr>
    <td width="50%" valign="top">
      <h3>🔁 Persistent Offline Retry Queue</h3>
      <ul>
        <li>Encrypted SQLite queue survives process termination &amp; device reboot</li>
        <li>Auto-retries transient <code>NO_SERVICE</code> &amp; <code>RADIO_OFF</code> failures with exponential backoff via native <code>JobScheduler</code></li>
        <li><code>BootReceiver</code> re-schedules pending jobs after restart</li>
        <li>Deterministic SHA-256 deduplication prevents duplicate bursts</li>
        <li>Manual <strong>Retry Now</strong>, <strong>Retry All</strong> &amp; delete controls</li>
      </ul>
    </td>
    <td width="50%" valign="top">
      <h3>🎨 Modern Material 3 UI &amp; Security</h3>
      <ul>
        <li>Clean 5-tab navigation: <strong>Home</strong>, <strong>Rules</strong>, <strong>Targets</strong>, <strong>Activity</strong> &amp; <strong>Settings</strong></li>
        <li>Refined Indigo / Electric Blue / Obsidian palette with <strong>Light, Dark &amp; System</strong> themes + Android 12+ dynamic color</li>
        <li>Animated status Hero card, Setup Checklist &amp; live <strong><code>Will forward to:</code></strong> number preview</li>
        <li>Salted <strong>PBKDF2-HMAC-SHA256</strong> (120k iterations) PIN + framework <code>BiometricPrompt</code> lock with <code>FLAG_SECURE</code></li>
        <li>Multiple profiles, JSON config backup/restore &amp; one-tap <strong>Wipe All Data</strong></li>
      </ul>
    </td>
  </tr>
</table>

---

## 🏗️ Architecture

Lightweight Clean Architecture pairing a **zero-dependency Flutter Material 3 UI** with a **framework-only Kotlin native engine**:

```mermaid
flowchart LR
    A["Incoming SMS<br/>(Android Telephony)"] --> B["SmsBroadcastReceiver<br/>(BROADCAST_SMS guard)"]
    B --> C["LocalRuleEngine<br/>(OTP · Bank · Delivery · Block)"]
    C --> D["Encrypted SQLite Queue<br/>(Android Keystore AES-256-GCM)"]
    D --> E["SmsSender<br/>(Multipart · Dual-SIM)"]
    E --> F["SmsStatusReceiver<br/>(SENT / DELIVERED)"]
    F -- "NO_SERVICE / RADIO_OFF" --> G["ForwardRetryJobService<br/>(JobScheduler backoff)"]
    G --> E
    D <-. "MethodChannel / EventChannel" .-> H["Flutter Material 3 UI<br/>(0 third-party packages)"]
```

### Project Layout

```text
PRIVATE-SMS-FORWARDER/
├── lib/                                  # Flutter Clean Architecture (0 runtime deps)
│   ├── application/app_controller.dart   # State controller & live event sync
│   ├── data/native_bridge.dart           # MethodChannel / EventChannel repository
│   ├── domain/
│   │   ├── models.dart                   # Immutable models (Settings, Rules, Targets, Queue)
│   │   └── validators.dart               # E.164 normalization, double-CC guard & formatting
│   └── presentation/
│       ├── theme/app_theme.dart          # Material 3 Light/Dark + Android 12+ dynamic colors
│       ├── widgets/status_widgets.dart   # BrandBadge, InitialAvatar, KPI cards, StatusPills
│       └── screens/                      # Onboarding, Lock, Home, Rules, Targets,
│                                         # Activity/Queue, Settings & Privacy Center
├── android/app/src/main/kotlin/com/privatesmsforwarder/app/
│   ├── SmsBroadcastReceiver.kt           # Multipart SMS PDU capture (BROADCAST_SMS)
│   ├── SmsSender.kt                      # Multipart + Dual-SIM SmsManager dispatch
│   ├── SmsStatusReceiver.kt              # SENT/DELIVERED tracking & transient auto-retry
│   ├── ForwardingEngine.kt               # Orchestration, dedup & JobScheduler backoff
│   ├── ForwardRetryJobService.kt         # Persisted background retry worker
│   ├── BootReceiver.kt                   # Post-reboot queue restoration
│   ├── LocalRuleEngine.kt                # Deterministic local SMS classifier & matcher
│   ├── LocalDatabase.kt                  # AES-256-GCM encrypted SQLite storage
│   ├── PrivacyPrefs.kt                   # Android Keystore 256-bit key wrapper
│   ├── ConfigRepository.kt               # Settings, rules, profiles & PBKDF2 PIN lock
│   ├── PhoneValidator.kt                 # E.164 validation & auto-healing
│   ├── NotificationHelper.kt             # Privacy-safe alerts (no SMS body text)
│   └── MainActivity.kt                   # Flutter bridge, BiometricPrompt & FLAG_SECURE
├── test/                                 # Unit, widget & full multi-screen integration tests
└── docs/                                 # Privacy, Security Audit & Final Audit Report
```

---

## 🔒 Privacy & Security

| Permission | Declared | Purpose |
| :--- | :---: | :--- |
| `RECEIVE_SMS` | Yes | Capture incoming SMS broadcasts locally |
| `SEND_SMS` | Yes | Forward matching SMS via your SIM card |
| `POST_NOTIFICATIONS` | Yes | Optional failure alerts *(no SMS body shown on lock screen)* |
| `RECEIVE_BOOT_COMPLETED` | Yes | Re-schedule pending retry jobs after reboot |
| `USE_BIOMETRIC` | Yes | Optional framework `BiometricPrompt` unlock |
| `INTERNET` / `ACCESS_NETWORK_STATE` | **NO** | Physically absent from release APK |
| `READ_CONTACTS` / `READ_SMS` / `READ_PHONE_STATE` | **NO** | Intentionally avoided |
| Location / Camera / Mic / Accessibility / Overlay | **NO** | Intentionally avoided |

- **Backup disabled**: `android:allowBackup="false"`, `android:fullBackupContent="false"`, and `data_extraction_rules.xml` exclude all domains.
- **No SMS logging**: Zero log statements print SMS contents or phone numbers.
- **Verified APK binary**: `apksigner` confirms valid v2 signature; `classes.dex` scan shows **0** WhatsApp, Graph API, Firebase, Analytics, or AdMob matches.

> **Honest limitation**: No ordinary Android app can block access to SMS messages by the Android OS itself, the device manufacturer, the mobile carrier, or privileged/rooted system apps.

---

## 📦 APK Size & Optimization

Applied optimizations: **compressed native libraries** (`useLegacyPackaging = true`, 16 KB page-size compatible on Android 15/16), **R8 full mode**, **resource shrinking**, `localeFilters = ["en"]`, excluded Kotlin builtins & `DebugProbesKt.bin`, **zero third-party packages**, and **99.3% Material Icons tree-shaking** (`1.64 MB → 10.7 KB`).

| Artifact | Size | Bytes | Notes |
| :--- | ---: | ---: | :--- |
| `app-arm64-v8a-release.apk` | **`8.00 MB`** | `8,383,730` | Recommended for modern Android phones *(down from 17.47 MB)* |
| `app-armeabi-v7a-release.apk` | **`7.50 MB`** | `7,868,470` | 32-bit ARM devices *(down from 14.98 MB)* |
| `app-x86_64-release.apk` | **`8.18 MB`** | `8,572,916` | x86_64 emulators & devices *(down from 18.91 MB)* |
| `app-release.aab` | **`48.75 MB`** | `51,120,274` | Multi-ABI Android App Bundle *(contains all 3 ABIs)* |

<details>
<summary><strong>Why is a Flutter APK ~8 MB instead of &lt; 2 MB?</strong></summary>

Inside the ARM64 APK, **92.7% (`7.40 MB`)** is the Flutter engine (`libflutter.so`, 5.23 MB compressed) and Dart/Material 3 AOT runtime (`libapp.so`, 2.17 MB compressed). All custom Kotlin code, Dart UI, manifest, resources, and tree-shaken icons add only **~0.58 MB** compressed. Dropping below 1–2 MB requires replacing Flutter with a pure native Kotlin UI.

</details>

---

## 🛠️ Build & Install

### Prerequisites

- **Flutter** `3.47+` (stable)
- **OpenJDK** `17`
- **Android SDK** (`compileSdk 36`, `minSdk 24`)

### Commands

```bash
# 1. Fetch SDK references (0 third-party runtime packages)
flutter pub get

# 2. Static analysis & full test suite (unit, widget & multi-screen flow)
flutter analyze
flutter test

# 3. Build optimized split-per-ABI release APKs
flutter build apk --release --split-per-abi

# 4. Build Android App Bundle (AAB)
flutter build appbundle --release
```

> **Windows JDK tip**: If `flutter build apk` warns about an outdated `JAVA_HOME`, update Flutter's configured JDK path:
> ```powershell
> flutter config --jdk-dir "C:\Program Files\Microsoft\jdk-17.0.21.103-hotspot"
> ```

### Install on Android

```powershell
adb install -r build\app\outputs\apk\release\app-arm64-v8a-release.apk
```

---

## ⚡ Quick Start

1. Open **Private SMS Forwarder** and complete the 2-step onboarding (grant **Receive SMS** & **Send SMS**).
2. Go to **Targets → Add Target**, choose your country code chip (e.g. `+91`), enter **only local digits** (e.g. `9876543210`), confirm the green **`Will forward to:`** preview, and keep **Forward all incoming SMS here** enabled.
3. Tap **Test** on your target to confirm carrier SMS delivery.
4. Switch the **Home** hero toggle **ON** — incoming SMS messages now forward automatically in the background.

---

## 🩺 Troubleshooting

- **Dual-SIM phone not sending**: If Android's SMS SIM preference is set to *"Ask every time"*, pick a default SMS SIM in Android Settings or select an observed SIM under **Settings → Dual SIM**.
- **Delayed or skipped in background**: Set battery usage for **Private SMS Forwarder** to **Unrestricted** (see manufacturer-specific tips in **Settings → Background Reliability**). Note that **force-stopping** the app halts background SMS reception until you manually reopen it.
- **SMS skipped in Activity tab**: Unmatched or paused SMS messages log a lightweight `Blocked` (`NO_MATCH`) entry so you can verify broadcast delivery and check active rules or Quiet Hours.
- **Carrier charges**: Forwarded SMS messages use your SIM card's SMS plan and are subject to Android's per-app SMS rate limits.

---

## ✅ Verification Status

- `flutter analyze` — **0 issues**
- `flutter test` — **7/7 passed** *(E.164 & double-country-code regressions, state controller, onboarding, Privacy Center, Activity/Queue, and full multi-screen user flow)*
- `assembleRelease` — **passed** *(split-per-ABI APKs signed & verified with `apksigner`)*
- `aapt2 dump permissions` — **confirmed 0 `INTERNET` and 0 `ACCESS_NETWORK_STATE`**
- **Hardware testing note**: No device/emulator was attached in the build environment; live cellular SMS, Dual-SIM switching, reboot restoration, and `ForwarderInstrumentationTest.kt` should be verified on a real Android phone.

---

## 📚 Documentation

- [`docs/PRIVACY.md`](docs/PRIVACY.md) — Data handling, permissions & storage lifecycle
- [`docs/SECURITY_AUDIT.md`](docs/SECURITY_AUDIT.md) — Exported component guards & threat model
- [`docs/FINAL_AUDIT_REPORT.md`](docs/FINAL_AUDIT_REPORT.md) — Complete build metrics, binary audit & validation checklist

<div align="center">
  <br/>
  <sub>Built with privacy first — no accounts, no cloud, no tracking.</sub>
</div>
