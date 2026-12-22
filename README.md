# TravelGO 2.0 — Cross-Platform Travel Planner (Android & iOS)

TravelGO 2.0 is a major architectural, UI/UX, and security overhaul of the original Android Java travel planner into an industry-standard **Flutter (Android + iOS)** application built with Clean Feature-First Architecture, Riverpod state management, custom animations, and OWASP MASVS security hardening.

## Highlights

- **Cross-Platform Framework (Android + iOS)**: Single Flutter 3.50 / Dart 3.14 codebase with full `android/` (Gradle Kotlin DSL, API 35, R8/ProGuard) and `ios/` (Xcode Runner, Swift `AppDelegate` & `SceneDelegate`, ATS hardened) projects.
- **Security Hardening**:
  - Salted **PBKDF2-HMAC-SHA256** (100,000 iterations) + constant-time verification
  - Hardware-backed **Android Keystore / iOS Keychain** storage via `flutter_secure_storage`
  - **Zero-Eval Safe Calculator** (`SafeExpressionEvaluator`) eliminating `rhino-android` JS injection
  - **Brute-Force Rate Limiter** with exponential lockout backoff
  - **Vault PIN Lock** + Android **Privacy Shield (`FLAG_SECURE`)** toggle
  - `allowBackup="false"`, HTTPS-only `network_security_config.xml`, strict iOS ATS, and least-privilege permissions
- **Modern Animated UI**:
  - Editorial Light & Dark Material 3 themes with bundled `Ubuntu` typography
  - Staggered spring entrances, tactile `ScaleBounceTap` micro-interactions, animated TravelGO compass brand mark, `Hero` transitions, animated circular budget ring, and animated category breakdown donut chart
- **Upgraded Travel Features**:
  - **Travel Journal & City Notes**: 2-column masonry layout, search, category pills, color themes, pinning, interactive packing/itinerary checklists, and undo delete
  - **Trip Finances & Safe Calculator**: Budget progress meter, multi-currency (`₹ INR`, `$ USD`, `€ EUR`, `£ GBP`, `¥ JPY`), category breakdown chart, and 1-tap "Log as Trip Expense" from the calculator
  - **Explore & Nearby Discovery**: Safe URL-encoded Google Maps / Apple Maps deep links for Hotels, Restaurants, Tourist Spots, Airports, Hospitals, and Cafés + curated city guides

## Project Structure

```text
lib/
├── app/                         # Root app shell & floating animated navigation
├── core/
│   ├── animations/              # StaggeredEntrance, ScaleBounceTap, CompassLogo, Charts
│   ├── providers/               # Riverpod dependency injection providers
│   ├── security/                # PBKDF2 hasher, SafeExpressionEvaluator, Validator, RateLimiter, Vault
│   └── theme/                   # Light & Dark editorial design tokens
└── features/
    ├── auth/                    # Encrypted local vault auth, password recovery, PIN lock
    ├── notes/                   # Travel journal, search/filters, rich checklist editor
    ├── expenses/                # Budget analytics, expense feed, zero-eval safe calculator
    ├── explore/                 # Places around & safe native maps discovery
    └── settings/                # Security Hardening Center, theme, currency, summary export
test/
├── core/security/               # Crypto, safe parser, input validation & rate limiter tests
├── features/                    # Repository, controller & budget analytics unit tests
├── screenshots/                 # High-DPI golden screenshot capture harness
└── widget_test.dart             # End-to-end Flutter widget interaction tests
```

## Getting Started

```bash
# Install dependencies
flutter pub get

# Static analysis (strict Dart lints)
flutter analyze

# Run unit & widget tests
flutter test --exclude-tags screenshots

# Build Android release APK
flutter build apk --release

# Build iOS release (on macOS with Xcode)
flutter build ios --release
```

## Release Signing (Android)

Create `android/key.properties` (never committed — excluded by `.gitignore`):

```properties
storePassword=<your-store-password>
keyPassword=<your-key-password>
keyAlias=<your-key-alias>
storeFile=<path-to-keystore.jks>
```

Then run `flutter build apk --release` or `flutter build appbundle --release`.
