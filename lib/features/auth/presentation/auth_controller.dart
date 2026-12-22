import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/app_providers.dart';
import '../data/auth_repository.dart';
import '../domain/user_profile.dart';

class AuthState {
  const AuthState({
    this.user,
    this.isInitialized = false,
    this.isLoading = false,
    this.hasPinLock = false,
    this.isVaultLocked = false,
    this.errorMessage,
  });

  final UserProfile? user;
  final bool isInitialized;
  final bool isLoading;
  final bool hasPinLock;
  final bool isVaultLocked;
  final String? errorMessage;

  bool get isAuthenticated => user != null;

  AuthState copyWith({
    UserProfile? user,
    bool clearUser = false,
    bool? isInitialized,
    bool? isLoading,
    bool? hasPinLock,
    bool? isVaultLocked,
    String? errorMessage,
    bool clearError = false,
  }) {
    return AuthState(
      user: clearUser ? null : (user ?? this.user),
      isInitialized: isInitialized ?? this.isInitialized,
      isLoading: isLoading ?? this.isLoading,
      hasPinLock: hasPinLock ?? this.hasPinLock,
      isVaultLocked: isVaultLocked ?? this.isVaultLocked,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

class AuthController extends StateNotifier<AuthState> {
  AuthController(this._repository) : super(const AuthState()) {
    Future<void>.microtask(initialize);
  }

  final AuthRepository _repository;
  int _sessionEpoch = 0;

  Future<void> initialize() async {
    final epoch = _sessionEpoch;
    final restored = await _repository.restoreSession();
    if (!mounted || epoch != _sessionEpoch) return;

    final hasPin =
        restored != null ? await _repository.hasAppPin(restored.id) : false;
    if (!mounted || epoch != _sessionEpoch) return;

    state = state.copyWith(
      user: restored,
      clearUser: restored == null,
      hasPinLock: hasPin,
      isVaultLocked: restored != null && hasPin,
      isInitialized: true,
      clearError: true,
    );
  }

  Future<bool> login({
    required String email,
    required String password,
  }) async {
    final epoch = ++_sessionEpoch;
    state = state.copyWith(isLoading: true, clearError: true);
    final result = await _repository.login(email: email, password: password);
    if (!mounted || epoch != _sessionEpoch) return false;

    if (result.isSuccess && result.user != null) {
      final hasPin = await _repository.hasAppPin(result.user!.id);
      if (!mounted || epoch != _sessionEpoch) return false;
      state = state.copyWith(
        user: result.user,
        isInitialized: true,
        isLoading: false,
        hasPinLock: hasPin,
        isVaultLocked: false,
        clearError: true,
      );
      return true;
    }
    state = state.copyWith(
      isInitialized: true,
      isLoading: false,
      errorMessage: result.errorMessage,
    );
    return false;
  }

  Future<bool> register({
    required String name,
    required String email,
    required String phone,
    required String password,
  }) async {
    final epoch = ++_sessionEpoch;
    state = state.copyWith(isLoading: true, clearError: true);
    final result = await _repository.register(
      name: name,
      email: email,
      phone: phone,
      password: password,
    );
    if (!mounted || epoch != _sessionEpoch) return false;

    if (result.isSuccess && result.user != null) {
      final hasPin = await _repository.hasAppPin(result.user!.id);
      if (!mounted || epoch != _sessionEpoch) return false;
      state = state.copyWith(
        user: result.user,
        isInitialized: true,
        isLoading: false,
        hasPinLock: hasPin,
        isVaultLocked: false,
        clearError: true,
      );
      return true;
    }
    state = state.copyWith(
      isInitialized: true,
      isLoading: false,
      errorMessage: result.errorMessage,
    );
    return false;
  }

  Future<String?> resetPassword({
    required String email,
    required String phone,
    required String newPassword,
  }) async {
    final result = await _repository.resetPassword(
      email: email,
      phone: phone,
      newPassword: newPassword,
    );
    return result.isSuccess ? null : result.errorMessage;
  }

  Future<void> signInDemo() async {
    final epoch = ++_sessionEpoch;
    state = state.copyWith(isLoading: true, clearError: true);
    final demo = await _repository.signInDemo();
    if (!mounted || epoch != _sessionEpoch) return;

    final hasPin = await _repository.hasAppPin(demo.id);
    if (!mounted || epoch != _sessionEpoch) return;

    state = state.copyWith(
      user: demo,
      isInitialized: true,
      isLoading: false,
      hasPinLock: hasPin,
      isVaultLocked: false,
      clearError: true,
    );
  }

  Future<void> logout() async {
    ++_sessionEpoch;
    await _repository.logout();
    if (!mounted) return;
    state = state.copyWith(
      clearUser: true,
      isInitialized: true,
      hasPinLock: false,
      isVaultLocked: false,
      clearError: true,
    );
  }

  Future<String?> enablePinLock(String pin) async {
    final userId = state.user?.id;
    if (userId == null || userId.isEmpty) return 'Sign in to enable PIN lock.';
    final err = await _repository.setAppPin(userId, pin);
    if (!mounted) return err;
    if (err != null) return err;
    state = state.copyWith(hasPinLock: true, isVaultLocked: false);
    return null;
  }

  Future<PinVerifyResult> disablePinLockWithVerification(String currentPin) async {
    final userId = state.user?.id;
    if (userId == null || userId.isEmpty) {
      return const PinVerifyResult.failure('No active session.');
    }
    final check = await _repository.verifyAppPin(userId, currentPin);
    if (!mounted) return check;
    if (!check.isValid) return check;
    await _repository.clearAppPin(userId);
    if (!mounted) return check;
    state = state.copyWith(hasPinLock: false, isVaultLocked: false);
    return const PinVerifyResult.success();
  }

  void lockVault() {
    if (state.hasPinLock && state.isAuthenticated && !state.isVaultLocked) {
      state = state.copyWith(isVaultLocked: true);
    }
  }

  Future<PinVerifyResult> unlockWithPin(String pin) async {
    final userId = state.user?.id;
    if (userId == null || userId.isEmpty) {
      return const PinVerifyResult.failure('No active session.');
    }
    final result = await _repository.verifyAppPin(userId, pin);
    if (!mounted) return result;
    if (result.isValid) {
      state = state.copyWith(isVaultLocked: false);
    }
    return result;
  }

  void clearError() {
    state = state.copyWith(clearError: true);
  }
}

final authControllerProvider =
    StateNotifierProvider<AuthController, AuthState>((ref) {
  return AuthController(ref.watch(authRepositoryProvider));
});
