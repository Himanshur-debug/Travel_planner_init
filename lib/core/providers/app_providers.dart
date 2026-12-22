import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/auth/data/auth_repository.dart';
import '../security/auth_rate_limiter.dart';
import '../security/password_hasher.dart';
import '../security/privacy_screen_service.dart';
import '../security/safe_expression_evaluator.dart';
import '../security/secure_vault_storage.dart';

final secureVaultProvider = Provider<SecureKeyValueStore>((ref) {
  return FlutterSecureKeyValueStore();
});

final passwordHasherProvider = Provider<PasswordHasher>((ref) {
  return const PasswordHasher();
});

final authRateLimiterProvider = Provider<AuthRateLimiter>((ref) {
  return AuthRateLimiter(vault: ref.watch(secureVaultProvider));
});

final safeExpressionEvaluatorProvider = Provider<SafeExpressionEvaluator>((ref) {
  return SafeExpressionEvaluator();
});

final privacyScreenServiceProvider = Provider<PrivacyScreenService>((ref) {
  return PrivacyScreenService();
});

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return AuthRepository(
    vault: ref.watch(secureVaultProvider),
    hasher: ref.watch(passwordHasherProvider),
    rateLimiter: ref.watch(authRateLimiterProvider),
  );
});
