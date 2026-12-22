import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:travel_go/core/security/password_hasher.dart';

void main() {
  group('PasswordHasher (PBKDF2-HMAC-SHA256)', () {
    const fastHasher = PasswordHasher(iterations: 2000);

    test('hashes with unique random salts and verifies matching password', () async {
      final hash1 = fastHasher.hash('Tr@velGo2026!');
      final hash2 = await fastHasher.hashAsync('Tr@velGo2026!');

      expect(hash1, isNot(equals(hash2)));
      expect(hash1.startsWith('pbkdf2_sha256\$2000\$'), isTrue);
      expect(fastHasher.verify('Tr@velGo2026!', hash1), isTrue);
      expect(await fastHasher.verifyAsync('Tr@velGo2026!', hash2), isTrue);
    });

    test('rejects wrong passwords, tampered hashes, and unbounded key lengths', () {
      final salt = Uint8List.fromList(List<int>.generate(16, (i) => i + 1));
      final encoded = fastHasher.hash('CorrectHorse!99', explicitSalt: salt);

      expect(fastHasher.verify('WrongPassword!99', encoded), isFalse);
      expect(fastHasher.verify('', encoded), isFalse);
      expect(fastHasher.verify('CorrectHorse!99', 'invalid-format'), isFalse);
      expect(
        fastHasher.verify('CorrectHorse!99', 'sha1\$2000\$abc\$def'),
        isFalse,
      );
      expect(
        fastHasher.verify('CorrectHorse!99', 'pbkdf2_sha256\$10\$abc\$def'),
        isFalse,
      );

      // Oversized key payload (DoS guard: > 64 bytes)
      final hugeKey = base64Encode(Uint8List(256));
      final validSalt = base64Encode(salt);
      expect(
        fastHasher.verify('CorrectHorse!99', 'pbkdf2_sha256\$2000\$$validSalt\$$hugeKey'),
        isFalse,
      );
    });

    test('throws when hashing empty secret', () {
      expect(() => fastHasher.hash(''), throwsArgumentError);
    });

    test('constantTimeEquals compares byte arrays accurately', () {
      expect(PasswordHasher.constantTimeEquals(<int>[1, 2, 3], <int>[1, 2, 3]), isTrue);
      expect(PasswordHasher.constantTimeEquals(<int>[1, 2, 3], <int>[1, 2, 4]), isFalse);
      expect(PasswordHasher.constantTimeEquals(<int>[1, 2], <int>[1, 2, 3]), isFalse);
    });
  });
}
