import 'dart:convert';

import '../../../core/security/auth_rate_limiter.dart';
import '../../../core/security/input_validator.dart';
import '../../../core/security/password_hasher.dart';
import '../../../core/security/secure_id_generator.dart';
import '../../../core/security/secure_vault_storage.dart';
import '../domain/user_profile.dart';

/// Result returned by authentication operations.
class AuthResult {
  const AuthResult.success(this.user)
      : errorMessage = null,
        isSuccess = true;

  const AuthResult.failure(this.errorMessage)
      : user = null,
        isSuccess = false;

  final bool isSuccess;
  final UserProfile? user;
  final String? errorMessage;
}

/// Result returned by Vault PIN verification (supports lockout reporting).
class PinVerifyResult {
  const PinVerifyResult.success()
      : isValid = true,
        errorMessage = null;

  const PinVerifyResult.failure(this.errorMessage) : isValid = false;

  final bool isValid;
  final String? errorMessage;
}

/// Encrypted local authentication repository backed by PBKDF2-HMAC-SHA256
/// (offloaded to a background isolate) and hardware-backed Keystore/Keychain.
class AuthRepository {
  AuthRepository({
    required SecureKeyValueStore vault,
    PasswordHasher? hasher,
    AuthRateLimiter? rateLimiter,
  })  : _vault = vault,
        _hasher = hasher ?? const PasswordHasher(),
        _rateLimiter = rateLimiter ?? AuthRateLimiter(vault: vault);

  static const String _usersKey = 'travelgo_v2_accounts';
  static const String _sessionKey = 'travelgo_v2_active_session';

  static String _pinHashKeyFor(String userId) => 'travelgo_v2_pin_$userId';

  final SecureKeyValueStore _vault;
  final PasswordHasher _hasher;
  final AuthRateLimiter _rateLimiter;

  Future<UserProfile?> restoreSession() async {
    await _rateLimiter.hydrate();
    final raw = await _vault.read(_sessionKey);
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) {
        await _vault.delete(_sessionKey);
        return null;
      }
      return UserProfile.fromJson(decoded);
    } catch (_) {
      await _vault.delete(_sessionKey);
      return null;
    }
  }

  Future<AuthResult> register({
    required String name,
    required String email,
    required String phone,
    required String password,
  }) async {
    await _rateLimiter.hydrate();

    final nameErr = InputValidator.validateName(name);
    if (nameErr != null) return AuthResult.failure(nameErr);

    final emailErr = InputValidator.validateEmail(email);
    if (emailErr != null) return AuthResult.failure(emailErr);

    final phoneErr = InputValidator.validatePhone(phone);
    if (phoneErr != null) return AuthResult.failure(phoneErr);

    final passErr = InputValidator.validateStrongPassword(password);
    if (passErr != null) return AuthResult.failure(passErr);

    final cleanName = InputSanitizer.sanitizeSingleLine(name, maxLength: 80);
    final normalizedEmail = email.trim().toLowerCase();
    final cleanPhone = InputSanitizer.sanitizeSingleLine(phone, maxLength: 20);

    final accounts = await _loadAccounts();
    if (accounts.containsKey(normalizedEmail)) {
      return const AuthResult.failure(
        'Unable to create account with those details. Try signing in instead.',
      );
    }

    final user = UserProfile(
      id: SecureIdGenerator.v4(),
      name: cleanName,
      email: normalizedEmail,
      phone: cleanPhone,
      createdAt: DateTime.now().toUtc(),
    );

    final passwordHash = await _hasher.hashAsync(password);
    accounts[normalizedEmail] = <String, dynamic>{
      'profile': user.toJson(),
      'passwordHash': passwordHash,
    };

    await _saveAccounts(accounts);
    await _vault.write(_sessionKey, user.toJsonString());
    return AuthResult.success(user);
  }

  Future<AuthResult> login({
    required String email,
    required String password,
  }) async {
    await _rateLimiter.hydrate();

    final emailErr = InputValidator.validateEmail(email);
    if (emailErr != null) return AuthResult.failure(emailErr);

    final passErr = InputValidator.validateLoginPassword(password);
    if (passErr != null) return AuthResult.failure(passErr);

    final normalizedEmail = email.trim().toLowerCase();
    final loginRateKey = 'login:$normalizedEmail';
    final remainingLock = _rateLimiter.remainingLockout(loginRateKey);
    if (remainingLock != null) {
      return AuthResult.failure(
        'Too many failed attempts. Try again in ${remainingLock.inSeconds}s.',
      );
    }

    final accounts = await _loadAccounts();
    final record = accounts[normalizedEmail];

    // Generic error message prevents account enumeration.
    const genericFailure =
        'Invalid email or password. Please verify your credentials.';

    if (record == null) {
      // Equalize timing by performing a full PBKDF2 verification against a dummy hash.
      await _hasher.verifyAsync(password, _hasher.createTimingDummyHash());
      final lockout = await _rateLimiter.recordFailurePersisted(loginRateKey);
      if (lockout != null) {
        return AuthResult.failure(
          'Too many failed attempts. Try again in ${lockout.inSeconds}s.',
        );
      }
      return const AuthResult.failure(genericFailure);
    }

    final storedHash = record['passwordHash'] as String? ?? '';
    final valid = await _hasher.verifyAsync(password, storedHash);
    if (!valid) {
      final lockout = await _rateLimiter.recordFailurePersisted(loginRateKey);
      if (lockout != null) {
        return AuthResult.failure(
          'Too many failed attempts. Account temporarily locked for ${lockout.inSeconds}s.',
        );
      }
      return const AuthResult.failure(genericFailure);
    }

    await _rateLimiter.recordSuccessPersisted(loginRateKey);
    final rawProfile = record['profile'];
    if (rawProfile is! Map) {
      return const AuthResult.failure(genericFailure);
    }
    final user = UserProfile.fromJson(
      Map<String, dynamic>.from(rawProfile),
    );
    await _vault.write(_sessionKey, user.toJsonString());
    return AuthResult.success(user);
  }

  Future<AuthResult> resetPassword({
    required String email,
    required String phone,
    required String newPassword,
  }) async {
    await _rateLimiter.hydrate();

    final emailErr = InputValidator.validateEmail(email);
    if (emailErr != null) return AuthResult.failure(emailErr);

    final phoneErr = InputValidator.validatePhone(phone);
    if (phoneErr != null) return AuthResult.failure(phoneErr);

    final passErr = InputValidator.validateStrongPassword(newPassword);
    if (passErr != null) return AuthResult.failure(passErr);

    final normalizedEmail = email.trim().toLowerCase();
    final resetRateKey = 'reset:$normalizedEmail';
    final remainingLock = _rateLimiter.remainingLockout(resetRateKey);
    if (remainingLock != null) {
      return AuthResult.failure(
        'Too many recovery attempts. Try again in ${remainingLock.inSeconds}s.',
      );
    }

    const genericMismatch =
        'Verification details did not match an account on this device.';

    final accounts = await _loadAccounts();
    final record = accounts[normalizedEmail];
    if (record == null || record['profile'] is! Map) {
      final lockout = await _rateLimiter.recordFailurePersisted(resetRateKey);
      if (lockout != null) {
        return AuthResult.failure(
          'Too many recovery attempts. Try again in ${lockout.inSeconds}s.',
        );
      }
      return const AuthResult.failure(genericMismatch);
    }

    final profile = UserProfile.fromJson(
      Map<String, dynamic>.from(record['profile'] as Map<dynamic, dynamic>),
    );
    final storedDigits = profile.phone.replaceAll(RegExp(r'[^0-9]'), '');
    final suppliedDigits = phone.replaceAll(RegExp(r'[^0-9]'), '');
    if (!PasswordHasher.constantTimeEquals(
      utf8.encode(storedDigits),
      utf8.encode(suppliedDigits),
    )) {
      final lockout = await _rateLimiter.recordFailurePersisted(resetRateKey);
      if (lockout != null) {
        return AuthResult.failure(
          'Too many recovery attempts. Try again in ${lockout.inSeconds}s.',
        );
      }
      return const AuthResult.failure(genericMismatch);
    }

    record['passwordHash'] = await _hasher.hashAsync(newPassword);
    accounts[normalizedEmail] = record;
    await _saveAccounts(accounts);
    await _rateLimiter.recordSuccessPersisted(resetRateKey);
    return AuthResult.success(profile);
  }

  Future<UserProfile> signInDemo() async {
    final demoUser = UserProfile(
      id: 'demo-explorer-v2',
      name: 'Aarav Sharma',
      email: 'explorer@travelgo.app',
      phone: '+91 98765 43210',
      createdAt: DateTime(2026, 1, 15),
      isDemo: true,
    );
    await _vault.write(_sessionKey, demoUser.toJsonString());
    return demoUser;
  }

  Future<void> logout() async {
    await _vault.delete(_sessionKey);
  }

  Future<bool> hasAppPin(String userId) async {
    if (userId.isEmpty) return false;
    final hash = await _vault.read(_pinHashKeyFor(userId));
    return hash != null && hash.isNotEmpty;
  }

  Future<String?> setAppPin(String userId, String pin) async {
    if (userId.isEmpty) return 'No active account.';
    final err = InputValidator.validatePin(pin);
    if (err != null) return err;
    final hashed = await _hasher.hashAsync(pin.trim());
    await _vault.write(_pinHashKeyFor(userId), hashed);
    await _rateLimiter.recordSuccessPersisted('pin:$userId');
    return null;
  }

  /// Verifies a user's Vault PIN with rate limiting and fail-closed semantics.
  Future<PinVerifyResult> verifyAppPin(String userId, String pin) async {
    await _rateLimiter.hydrate();
    if (userId.isEmpty) {
      return const PinVerifyResult.failure('Unable to verify PIN.');
    }

    final pinRateKey = 'pin:$userId';
    final remainingLock = _rateLimiter.remainingLockout(pinRateKey);
    if (remainingLock != null) {
      return PinVerifyResult.failure(
        'Too many incorrect PIN attempts. Try again in ${remainingLock.inSeconds}s.',
      );
    }

    final storedHash = await _vault.read(_pinHashKeyFor(userId));
    // Fail closed if PIN hash is missing or unreadable.
    if (storedHash == null || storedHash.isEmpty) {
      return const PinVerifyResult.failure(
        'Vault PIN could not be verified. Please sign in again.',
      );
    }

    final valid = await _hasher.verifyAsync(pin.trim(), storedHash);
    if (!valid) {
      final lockout = await _rateLimiter.recordFailurePersisted(pinRateKey);
      if (lockout != null) {
        return PinVerifyResult.failure(
          'Too many incorrect PIN attempts. Locked for ${lockout.inSeconds}s.',
        );
      }
      return const PinVerifyResult.failure('Incorrect PIN. Please try again.');
    }

    await _rateLimiter.recordSuccessPersisted(pinRateKey);
    return const PinVerifyResult.success();
  }

  Future<void> clearAppPin(String userId) async {
    if (userId.isEmpty) return;
    await _vault.delete(_pinHashKeyFor(userId));
    await _rateLimiter.recordSuccessPersisted('pin:$userId');
  }

  Future<Map<String, Map<String, dynamic>>> _loadAccounts() async {
    final raw = await _vault.read(_usersKey);
    if (raw == null || raw.isEmpty) return <String, Map<String, dynamic>>{};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) {
        return <String, Map<String, dynamic>>{};
      }
      final result = <String, Map<String, dynamic>>{};
      for (final entry in decoded.entries) {
        if (entry.value is Map) {
          result[entry.key] =
              Map<String, dynamic>.from(entry.value as Map<dynamic, dynamic>);
        }
      }
      return result;
    } catch (_) {
      return <String, Map<String, dynamic>>{};
    }
  }

  Future<void> _saveAccounts(
    Map<String, Map<String, dynamic>> accounts,
  ) async {
    await _vault.write(_usersKey, jsonEncode(accounts));
  }
}
