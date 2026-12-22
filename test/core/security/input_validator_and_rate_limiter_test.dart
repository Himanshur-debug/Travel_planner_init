import 'package:flutter_test/flutter_test.dart';
import 'package:travel_go/core/security/auth_rate_limiter.dart';
import 'package:travel_go/core/security/input_validator.dart';
import 'package:travel_go/core/security/privacy_screen_service.dart';
import 'package:travel_go/core/security/secure_id_generator.dart';
import 'package:travel_go/core/security/secure_vault_storage.dart';

void main() {
  group('InputValidator & InputSanitizer', () {
    test('validates email addresses strictly', () {
      expect(InputValidator.validateEmail('aarav@travelgo.app'), isNull);
      expect(InputValidator.validateEmail('user+tag@sub.domain.co.in'), isNull);
      expect(InputValidator.validateEmail(''), isNotNull);
      expect(InputValidator.validateEmail('not-an-email'), isNotNull);
      expect(InputValidator.validateEmail('bad@domain'), isNotNull);
    });

    test('enforces strong password policy and computes strength score', () {
      final weak = InputValidator.evaluatePasswordStrength('abc123');
      expect(weak.isAcceptable, isFalse);
      expect(InputValidator.validateStrongPassword('abc123'), isNotNull);

      final strong = InputValidator.evaluatePasswordStrength('Kyoto#2026Trip!');
      expect(strong.isAcceptable, isTrue);
      expect(strong.score, 4);
      expect(strong.label, 'Strong');
      expect(InputValidator.validateStrongPassword('Kyoto#2026Trip!'), isNull);
    });

    test('validates phone numbers, amounts, expense descriptions, and PINs', () {
      expect(InputValidator.validatePhone('+91 98765 43210'), isNull);
      expect(InputValidator.validatePhone('123'), isNotNull);

      expect(InputValidator.validateAmount('1450.50'), isNull);
      expect(InputValidator.validateAmount('-25'), isNotNull);
      expect(InputValidator.validateAmount('0'), isNotNull);

      expect(InputValidator.validateExpenseDescription('Airport Metro'), isNull);
      expect(InputValidator.validateExpenseDescription(''), 'Expense description is required.');

      expect(InputValidator.validatePin('4829'), isNull);
      expect(InputValidator.validatePin('482910'), isNull);
      expect(InputValidator.validatePin('12ab'), isNotNull);
    });

    test('sanitizes control characters and enforces strict URI scheme & host allowlist', () {
      expect(
        InputSanitizer.sanitizeSingleLine('  Kyoto\x00\n  Trip\tGuide  '),
        'Kyoto Trip Guide',
      );

      final webUri = SafeUriBuilder.buildWebMapsSearchUri(
        query: 'Kyoto & Gion',
        categoryPrefix: 'restaurants nearby',
      );
      expect(webUri.scheme, 'https');
      expect(webUri.host, 'www.google.com');
      expect(SafeUriBuilder.isSafeLaunchUri(webUri), isTrue);

      final appleUri = SafeUriBuilder.buildAppleMapsUri(query: 'Kyoto');
      expect(SafeUriBuilder.isSafeLaunchUri(appleUri), isTrue);

      final geoUri = SafeUriBuilder.buildGeoMapsUri(query: 'Goa');
      expect(geoUri.scheme, 'geo');
      expect(SafeUriBuilder.isSafeLaunchUri(geoUri), isTrue);

      // Untrusted HTTPS hosts, userInfo credentials, and disallowed schemes rejected
      expect(
        SafeUriBuilder.isSafeLaunchUri(Uri.parse('https://evil.example.com/maps')),
        isFalse,
      );
      expect(
        SafeUriBuilder.isSafeLaunchUri(Uri.parse('https://user:pass@www.google.com/maps')),
        isFalse,
      );
      expect(
        SafeUriBuilder.isSafeLaunchUri(Uri.parse('javascript:alert(1)')),
        isFalse,
      );
      expect(
        SafeUriBuilder.isSafeLaunchUri(Uri.parse('file:///etc/passwd')),
        isFalse,
      );
    });

    test('redacts emails in SecureLogger and generates RFC4122 v4 UUIDs', () {
      expect(
        SecureLogger.redact('Auth failed for user@example.com on device'),
        'Auth failed for [REDACTED_EMAIL] on device',
      );

      final id1 = SecureIdGenerator.v4();
      final id2 = SecureIdGenerator.v4();
      final uuidV4 = RegExp(
        r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
      );
      expect(uuidV4.hasMatch(id1), isTrue);
      expect(id1, isNot(equals(id2)));
    });
  });

  group('AuthRateLimiter brute-force protection & persistence', () {
    test('locks out with exponential backoff and persists across restarts', () async {
      final vault = InMemorySecureKeyValueStore();
      var now = DateTime.utc(2026, 12, 22, 12, 0, 0);

      final limiter1 = AuthRateLimiter(
        maxAttempts: 3,
        baseLockoutSeconds: 30,
        maxLockoutSeconds: 120,
        clock: () => now,
        vault: vault,
      );

      expect(await limiter1.recordFailurePersisted('user@test.com'), isNull);
      expect(await limiter1.recordFailurePersisted('user@test.com'), isNull);
      expect(limiter1.isLocked('user@test.com'), isFalse);

      // 3rd failure triggers 30s lockout
      final firstLock = await limiter1.recordFailurePersisted('user@test.com');
      expect(firstLock, const Duration(seconds: 30));

      // Simulate app restart with a fresh AuthRateLimiter hydrating from vault
      final limiter2 = AuthRateLimiter(
        maxAttempts: 3,
        baseLockoutSeconds: 30,
        maxLockoutSeconds: 120,
        clock: () => now,
        vault: vault,
      );
      await limiter2.hydrate();
      expect(limiter2.isLocked('USER@TEST.COM'), isTrue);

      // Advance 31 seconds -> unlocked
      now = now.add(const Duration(seconds: 31));
      expect(limiter2.isLocked('user@test.com'), isFalse);

      // 4th failure doubles lockout to 60s
      final secondLock = await limiter2.recordFailurePersisted('user@test.com');
      expect(secondLock, const Duration(seconds: 60));

      // Success clears lockout
      await limiter2.recordSuccessPersisted('user@test.com');
      expect(limiter2.isLocked('user@test.com'), isFalse);
      expect(limiter2.failureCount('user@test.com'), 0);
    });
  });
}
