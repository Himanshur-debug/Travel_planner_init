import 'dart:convert';
import 'dart:isolate';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

/// Cryptographic password hashing and verification using PBKDF2-HMAC-SHA256.
///
/// Format: `pbkdf2_sha256$<iterations>$<base64Salt>$<base64Key>`
class PasswordHasher {
  const PasswordHasher({
    this.iterations = defaultIterations,
    this.saltLength = defaultSaltLength,
    this.keyLength = defaultKeyLength,
  });

  static const String algorithmId = 'pbkdf2_sha256';
  static const int defaultIterations = 100000;
  static const int defaultSaltLength = 16;
  static const int defaultKeyLength = 32;
  static const int minSaltLength = 8;
  static const int maxSaltLength = 64;
  static const int minKeyLength = 16;
  static const int maxKeyLength = 64;

  final int iterations;
  final int saltLength;
  final int keyLength;

  /// Generates a cryptographically secure random salt using [Random.secure].
  Uint8List generateSalt([int? length]) {
    final secureRandom = Random.secure();
    final size = length ?? saltLength;
    return Uint8List.fromList(
      List<int>.generate(size, (_) => secureRandom.nextInt(256)),
    );
  }

  /// Synchronously hashes [secret] with a fresh random salt (or [explicitSalt]).
  String hash(String secret, {Uint8List? explicitSalt}) {
    if (secret.isEmpty) {
      throw ArgumentError.value(secret, 'secret', 'Secret must not be empty.');
    }
    final salt = explicitSalt ?? generateSalt();
    return _hashInternal(secret, salt, iterations, keyLength);
  }

  /// Offloads PBKDF2 derivation to a background isolate so the UI stays fluid.
  Future<String> hashAsync(String secret, {Uint8List? explicitSalt}) {
    if (secret.isEmpty) {
      throw ArgumentError.value(secret, 'secret', 'Secret must not be empty.');
    }
    final salt = explicitSalt ?? generateSalt();
    final iters = iterations;
    final kLen = keyLength;
    if (iters < 10000) {
      return Future<String>.value(_hashInternal(secret, salt, iters, kLen));
    }
    return Isolate.run(() => _hashInternal(secret, salt, iters, kLen));
  }

  /// Synchronously verifies [secret] against an encoded PBKDF2 hash in constant time.
  bool verify(String secret, String encodedHash) {
    return _verifyInternal(secret, encodedHash);
  }

  /// Offloads PBKDF2 verification to a background isolate so login never janks UI.
  Future<bool> verifyAsync(String secret, String encodedHash) {
    if (secret.isEmpty || encodedHash.isEmpty) {
      return Future<bool>.value(false);
    }
    if (iterations < 10000) {
      return Future<bool>.value(_verifyInternal(secret, encodedHash));
    }
    return Isolate.run(() => _verifyInternal(secret, encodedHash));
  }

  /// Returns a valid dummy PBKDF2 hash with this hasher's iteration count, used
  /// to equalize timing when a login targets an unregistered account.
  String createTimingDummyHash() {
    final dummySalt = Uint8List.fromList(List<int>.filled(saltLength, 0x5a));
    final dummyKey = Uint8List.fromList(List<int>.filled(keyLength, 0xa5));
    return '$algorithmId\$$iterations\$${base64Encode(dummySalt)}\$${base64Encode(dummyKey)}';
  }

  /// Compares two byte sequences in constant time to prevent timing attacks.
  static bool constantTimeEquals(List<int> a, List<int> b) {
    if (a.length != b.length) {
      return false;
    }
    var diff = 0;
    for (var i = 0; i < a.length; i++) {
      diff |= a[i] ^ b[i];
    }
    return diff == 0;
  }

  static String _hashInternal(
    String secret,
    Uint8List salt,
    int iterations,
    int keyLength,
  ) {
    final derived = _pbkdf2HmacSha256(
      password: Uint8List.fromList(utf8.encode(secret)),
      salt: salt,
      iterations: iterations,
      keyLength: keyLength,
    );
    return '$algorithmId\$$iterations\$${base64Encode(salt)}\$${base64Encode(derived)}';
  }

  static bool _verifyInternal(String secret, String encodedHash) {
    if (secret.isEmpty || encodedHash.isEmpty) {
      return false;
    }
    final parts = encodedHash.split(r'$');
    if (parts.length != 4 || parts[0] != algorithmId) {
      return false;
    }

    final parsedIterations = int.tryParse(parts[1]);
    if (parsedIterations == null ||
        parsedIterations < 1000 ||
        parsedIterations > 1000000) {
      return false;
    }

    try {
      final salt = base64Decode(parts[2]);
      final expectedKey = base64Decode(parts[3]);
      if (salt.length < minSaltLength ||
          salt.length > maxSaltLength ||
          expectedKey.length < minKeyLength ||
          expectedKey.length > maxKeyLength) {
        return false;
      }

      final actualKey = _pbkdf2HmacSha256(
        password: Uint8List.fromList(utf8.encode(secret)),
        salt: Uint8List.fromList(salt),
        iterations: parsedIterations,
        keyLength: expectedKey.length,
      );
      return constantTimeEquals(actualKey, expectedKey);
    } on FormatException {
      return false;
    }
  }

  static Uint8List _pbkdf2HmacSha256({
    required Uint8List password,
    required Uint8List salt,
    required int iterations,
    required int keyLength,
  }) {
    final hmac = Hmac(sha256, password);
    const hashLength = 32; // SHA-256 digest size in bytes
    final numBlocks = (keyLength + hashLength - 1) ~/ hashLength;
    final output = Uint8List(numBlocks * hashLength);

    for (var blockIndex = 1; blockIndex <= numBlocks; blockIndex++) {
      final saltWithIndex = Uint8List(salt.length + 4)
        ..setRange(0, salt.length, salt)
        ..[salt.length] = (blockIndex >> 24) & 0xff
        ..[salt.length + 1] = (blockIndex >> 16) & 0xff
        ..[salt.length + 2] = (blockIndex >> 8) & 0xff
        ..[salt.length + 3] = blockIndex & 0xff;

      var u = Uint8List.fromList(hmac.convert(saltWithIndex).bytes);
      final t = Uint8List.fromList(u);

      for (var iter = 1; iter < iterations; iter++) {
        u = Uint8List.fromList(hmac.convert(u).bytes);
        for (var j = 0; j < hashLength; j++) {
          t[j] ^= u[j];
        }
      }

      output.setRange(
        (blockIndex - 1) * hashLength,
        blockIndex * hashLength,
        t,
      );
    }

    return Uint8List.sublistView(output, 0, keyLength);
  }
}
