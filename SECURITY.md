# Security Policy & Hardening Architecture — TravelGO v2.0

TravelGO v2.0 has been re-architected from the ground up following **OWASP MASVS (Mobile Application Security Verification Standard)** and current Android (API 36) / iOS security best practices.

## Key Security Upgrades from Legacy v1.0

| Legacy Risk (v1.0) | TravelGO v2.0 Remediation |
| --- | --- |
| Arbitrary JS execution via `rhino-android` (`ExpensCalcu.java`) | Replaced with [`SafeExpressionEvaluator`](lib/core/security/safe_expression_evaluator.dart) — pure-Dart recursive-descent parser with strict character allowlist, 128-char cap, 16-level nesting cap, overflow bounds, and division-by-zero guards. |
| Committed `app/google-services.json` and `Explorer2.0.zip` secrets | Removed from repository and blocked via `.gitignore` (`google-services.json`, `GoogleService-Info.plist`, `*.jks`, `key.properties`, `.env`). |
| Weak password rules (`<= 6` chars) & raw Firebase error leakage | Enforced 10+ char strong password policy (upper, lower, digit, symbol) with live strength meter, timing-equalized login checks, and generic auth failure messages preventing user enumeration. |
| No brute-force throttling | Implemented persisted [`AuthRateLimiter`](lib/core/security/auth_rate_limiter.dart) backed by encrypted vault storage with exponential lockout backoff (30s -> 300s) across login, password recovery, and Vault PIN attempts. |
| Plaintext/weak credential storage | Salted **PBKDF2-HMAC-SHA256** (100,000 rounds offloaded to background isolate, 16-byte `Random.secure()` salt, constant-time verification) stored inside hardware-backed **Android Keystore / EncryptedSharedPreferences** & **iOS Keychain** (`first_unlock_this_device`) with strict per-user key isolation. |
| `android:allowBackup="true"` & unencrypted traffic allowed | Set `android:allowBackup="false"`, `android:usesCleartextTraffic="false"`, explicit `backup_rules.xml` & `data_extraction_rules.xml`, and HTTPS-only `network_security_config.xml`. |
| Unnecessary `READ_EXTERNAL_STORAGE` permission | Removed unused dangerous permissions (least privilege). |
| Release builds unminified (`minifyEnabled false`, targetSdk 29) | Upgraded to **Android API 36**, enabled R8 code shrinking, obfuscation, resource shrinking, fail-fast release signing checks, and release log stripping (`proguard-rules.pro`). |
| Unencoded `geo:0,0?q=` map links | Replaced with [`SafeUriBuilder`](lib/core/security/input_validator.dart) enforcing strict URI query encoding, scheme & HTTPS host allowlisting (`www.google.com`, `maps.google.com`, `maps.apple.com`), and cross-platform Android/iOS Maps handoff. |
| No screen capture protection or app lock | Added fail-closed, per-user **Vault PIN Lock** (PBKDF2-hashed, current-PIN verification to disable, auto-locks on background), cross-platform app-switcher **Privacy Veil**, and Android **`FLAG_SECURE`** protection via `MainActivity.kt`. |

## iOS Security Controls

- Strict **App Transport Security (ATS)**: `NSAllowsArbitraryLoads = false` in `ios/Runner/Info.plist`.
- Hardware-backed **Keychain** storage scoped to `first_unlock_this_device`.
- Explicit `LSApplicationQueriesSchemes` allowlist (`https`, `maps`).
- App-switcher **Privacy Veil** overlay engaged on `inactive`/`hidden` lifecycle transitions.

## Reporting a Vulnerability

If you discover a security issue, please open a private security advisory on GitHub rather than a public issue, including reproduction steps and affected platform versions.
