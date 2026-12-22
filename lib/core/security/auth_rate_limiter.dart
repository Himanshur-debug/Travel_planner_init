/// Brute-force protection with exponential lockout backoff for authentication.
class AuthRateLimiter {
  AuthRateLimiter({
    this.maxAttempts = 5,
    this.baseLockoutSeconds = 30,
    this.maxLockoutSeconds = 300,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  final int maxAttempts;
  final int baseLockoutSeconds;
  final int maxLockoutSeconds;
  final DateTime Function() _clock;

  final Map<String, _AttemptRecord> _records = <String, _AttemptRecord>{};

  String _normalizeKey(String key) => key.trim().toLowerCase();

  /// Returns the remaining lockout duration if [key] is currently locked out,
  /// or `null` if authentication attempts are permitted.
  Duration? remainingLockout(String key) {
    final record = _records[_normalizeKey(key)];
    if (record == null || record.lockedUntil == null) {
      return null;
    }
    final remaining = record.lockedUntil!.difference(_clock());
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
      lockedUntil = _clock().add(Duration(seconds: seconds));
    }

    _records[normalized] = _AttemptRecord(
      failures: failures,
      lockedUntil: lockedUntil,
    );
    return remainingLockout(normalized);
  }

  /// Clears failure history after a successful authentication.
  void recordSuccess(String key) {
    _records.remove(_normalizeKey(key));
  }

  int failureCount(String key) => _records[_normalizeKey(key)]?.failures ?? 0;
}

class _AttemptRecord {
  const _AttemptRecord({this.failures = 0, this.lockedUntil});

  final int failures;
  final DateTime? lockedUntil;
}
