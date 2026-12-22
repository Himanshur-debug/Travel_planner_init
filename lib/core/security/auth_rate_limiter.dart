import 'dart:convert';

import 'secure_vault_storage.dart';

/// Brute-force protection with exponential lockout backoff and optional
/// encrypted persistence across app restarts.
class AuthRateLimiter {
  AuthRateLimiter({
    this.maxAttempts = 5,
    this.baseLockoutSeconds = 30,
    this.maxLockoutSeconds = 300,
    DateTime Function()? clock,
    SecureKeyValueStore? vault,
  })  : _clock = clock ?? DateTime.now,
        _vault = vault;

  static const String _storageKey = 'travelgo_v2_rate_limits';

  final int maxAttempts;
  final int baseLockoutSeconds;
  final int maxLockoutSeconds;
  final DateTime Function() _clock;
  final SecureKeyValueStore? _vault;

  final Map<String, _AttemptRecord> _records = <String, _AttemptRecord>{};
  bool _hydrated = false;

  String _normalizeKey(String key) => key.trim().toLowerCase();

  /// Loads persisted lockout records from encrypted storage (idempotent).
  Future<void> hydrate() async {
    if (_hydrated || _vault == null) {
      _hydrated = true;
      return;
    }
    _hydrated = true;
    final raw = await _vault.read(_storageKey);
    if (raw == null || raw.isEmpty) return;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return;
      final now = _clock().toUtc();
      for (final entry in decoded.entries) {
        if (entry.value is! Map) continue;
        final map = Map<String, dynamic>.from(entry.value as Map<dynamic, dynamic>);
        final failures = (map['failures'] as num?)?.toInt() ?? 0;
        final lockedStr = map['lockedUntil'] as String?;
        final lockedUntil =
            lockedStr == null ? null : DateTime.tryParse(lockedStr)?.toUtc();
        // Preserve active lockouts and retain failure count after cooldown so
        // exponential backoff continues escalating until a successful login.
        if (lockedUntil != null && lockedUntil.isAfter(now)) {
          _records[entry.key] = _AttemptRecord(
            failures: failures,
            lockedUntil: lockedUntil,
          );
        } else if (failures > 0) {
          _records[entry.key] = _AttemptRecord(failures: failures);
        }
      }
    } catch (_) {
      // Corrupt state: reset cleanly without crashing authentication.
      _records.clear();
    }
  }

  /// Returns the remaining lockout duration if [key] is currently locked out,
  /// or `null` if authentication attempts are permitted.
  Duration? remainingLockout(String key) {
    final record = _records[_normalizeKey(key)];
    if (record == null || record.lockedUntil == null) {
      return null;
    }
    final remaining = record.lockedUntil!.difference(_clock().toUtc());
    if (remaining <= Duration.zero) {
      return null;
    }
    return remaining;
  }

  bool isLocked(String key) => remainingLockout(key) != null;

  /// Records a failed authentication attempt and applies exponential lockout
  /// once [maxAttempts] consecutive failures are reached.
  Duration? recordFailure(String key) {
    final normalized = _normalizeKey(key);
    final current = _records[normalized] ?? const _AttemptRecord();
    final failures = current.failures + 1;

    DateTime? lockedUntil = current.lockedUntil;
    if (failures >= maxAttempts) {
      final multiplier = 1 << ((failures - maxAttempts).clamp(0, 6));
      final seconds = (baseLockoutSeconds * multiplier).clamp(
        baseLockoutSeconds,
        maxLockoutSeconds,
      );
      lockedUntil = _clock().toUtc().add(Duration(seconds: seconds));
    }

    _records[normalized] = _AttemptRecord(
      failures: failures,
      lockedUntil: lockedUntil,
    );
    return remainingLockout(normalized);
  }

  /// Records a failure and persists lockout state to encrypted storage.
  Future<Duration?> recordFailurePersisted(String key) async {
    await hydrate();
    final duration = recordFailure(key);
    await _persist();
    return duration;
  }

  /// Clears failure history after a successful authentication.
  void recordSuccess(String key) {
    _records.remove(_normalizeKey(key));
  }

  /// Clears failure history and persists the updated state.
  Future<void> recordSuccessPersisted(String key) async {
    await hydrate();
    recordSuccess(key);
    await _persist();
  }

  int failureCount(String key) => _records[_normalizeKey(key)]?.failures ?? 0;

  Future<void> _persist() async {
    if (_vault == null) return;
    final payload = <String, dynamic>{};
    for (final entry in _records.entries) {
      payload[entry.key] = <String, dynamic>{
        'failures': entry.value.failures,
        if (entry.value.lockedUntil != null)
          'lockedUntil': entry.value.lockedUntil!.toUtc().toIso8601String(),
      };
    }
    await _vault.write(_storageKey, jsonEncode(payload));
  }
}

class _AttemptRecord {
  const _AttemptRecord({this.failures = 0, this.lockedUntil});

  final int failures;
  final DateTime? lockedUntil;
}
