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

/// Encrypted local authentication repository backed by PBKDF2-HMAC-SHA256
/// and hardware-backed Keystore/Keychain storage.
class AuthRepository {
  AuthRepository({
    required SecureKeyValueStore vault,
    PasswordHasher? hasher,
    AuthRateLimiter? rateLimiter,
  })  : _vault = vault,
        _hasher = hasher ?? const PasswordHasher(),
        _rateLimiter = rateLimiter ?? AuthRateLimiter();

  static const String _usersKey = 'travelgo_v2_accounts';
  static const String _sessionKey = 'travelgo_v2_active_session';
  static const String _pinHashKey = 'travelgo_v2_app_pin_hash';

  final SecureKeyValueStore _vault;
  final PasswordHasher _hasher;
  final AuthRateLimiter _rateLimiter;

  Future<UserProfile?> restoreSession() async {
    final raw = await _vault.read(_sessionKey);
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      return UserProfile.fromJson(decoded);
    } on FormatException {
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

    final passwordHash = _hasher.hash(password);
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
    final emailErr = InputValidator.validateEmail(email);
    if (emailErr != null) return AuthResult.failure(emailErr);

    final passErr = InputValidator.validateLoginPassword(password);
    if (passErr != null) return AuthResult.failure(passErr);

    final normalizedEmail = email.trim().toLowerCase();
    final remainingLock = _rateLimiter.remainingLockout(normalizedEmail);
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
      _rateLimiter.recordFailure(normalizedEmail);
      return const AuthResult.failure(genericFailure);
    }

    final storedHash = record['passwordHash'] as String? ?? '';
    final valid = _hasher.verify(password, storedHash);
    if (!valid) {
      final lockout = _rateLimiter.recordFailure(normalizedEmail);
      if (lockout != null) {
        return AuthResult.failure(
          'Too many failed attempts. Account temporarily locked for ${lockout.inSeconds}s.',
        );
      }
      return const AuthResult.failure(genericFailure);
    }

    _rateLimiter.recordSuccess(normalizedEmail);
    final profileMap = record['profile'] as Map<String, dynamic>;
    final user = UserProfile.fromJson(profileMap);
    await _vault.write(_sessionKey, user.toJsonString());
    return AuthResult.success(user);
  }

  Future<AuthResult> resetPassword({
    required String email,
    required String phone,
    required String newPassword,
  }) async {
    final emailErr = InputValidator.validateEmail(email);
    if (emailErr != null) return AuthResult.failure(emailErr);

    final phoneErr = InputValidator.validatePhone(phone);
    if (phoneErr != null) return AuthResult.failure(phoneErr);

    final passErr = InputValidator.validateStrongPassword(newPassword);
    if (passErr != null) return AuthResult.failure(passErr);

    final normalizedEmail = email.trim().toLowerCase();
    final accounts = await _loadAccounts();
    final record = accounts[normalizedEmail];
    if (record == null) {
      return const AuthResult.failure(
        'Verification details did not match an account on this device.',
      );
    }

    final profile = UserProfile.fromJson(
      record['profile'] as Map<String, dynamic>,
    );
    final storedDigits = profile.phone.replaceAll(RegExp(r'[^0-9]'), '');
    final suppliedDigits = phone.replaceAll(RegExp(r'[^0-9]'), '');
    if (!PasswordHasher.constantTimeEquals(
      utf8.encode(storedDigits),
      utf8.encode(suppliedDigits),
    )) {
      return const AuthResult.failure(
        'Verification details did not match an account on this device.',
      );
    }

    record['passwordHash'] = _hasher.hash(newPassword);
    accounts[normalizedEmail] = record;
    await _saveAccounts(accounts);
    _rateLimiter.recordSuccess(normalizedEmail);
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

  Future<bool> hasAppPin() async {
    final hash = await _vault.read(_pinHashKey);
    return hash != null && hash.isNotEmpty;
  }

  Future<String?> setAppPin(String pin) async {
    final err = InputValidator.validatePin(pin);
    if (err != null) return err;
    final hashed = _hasher.hash(pin.trim());
    await _vault.write(_pinHashKey, hashed);
    return null;
  }

  Future<bool> verifyAppPin(String pin) async {
    final storedHash = await _vault.read(_pinHashKey);
    if (storedHash == null || storedHash.isEmpty) return true;
    return _hasher.verify(pin.trim(), storedHash);
  }

  Future<void> clearAppPin() async {
    await _vault.delete(_pinHashKey);
  }

  Future<Map<String, Map<String, dynamic>>> _loadAccounts() async {
    final raw = await _vault.read(_usersKey);
    if (raw == null || raw.isEmpty) return <String, Map<String, dynamic>>{};
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      return decoded.map(
        (key, value) => MapEntry<String, Map<String, dynamic>>(
          key,
          Map<String, dynamic>.from(value as Map<dynamic, dynamic>),
        ),
      );
    } on FormatException {
      return <String, Map<String, dynamic>>{};
    }
  }

  Future<void> _saveAccounts(
    Map<String, Map<String, dynamic>> accounts,
  ) async {
    await _vault.write(_usersKey, jsonEncode(accounts));
  }
}
