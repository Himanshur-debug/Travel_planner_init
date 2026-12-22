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

  Future<void> initialize() async {
    final restored = await _repository.restoreSession();
    final hasPin = await _repository.hasAppPin();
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
    state = state.copyWith(isLoading: true, clearError: true);
    final result = await _repository.login(email: email, password: password);
    if (result.isSuccess && result.user != null) {
      final hasPin = await _repository.hasAppPin();
      state = state.copyWith(
        user: result.user,
        isLoading: false,
        hasPinLock: hasPin,
        isVaultLocked: false,
        clearError: true,
      );
      return true;
    }
    state = state.copyWith(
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
    state = state.copyWith(isLoading: true, clearError: true);
    final result = await _repository.register(
      name: name,
      email: email,
      phone: phone,
      password: password,
    );
    if (result.isSuccess && result.user != null) {
      state = state.copyWith(
        user: result.user,
        isLoading: false,
        isVaultLocked: false,
        clearError: true,
      );
      return true;
    }
    state = state.copyWith(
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
    state = state.copyWith(isLoading: true, clearError: true);
    final demo = await _repository.signInDemo();
    state = state.copyWith(
      user: demo,
      isLoading: false,
      isVaultLocked: false,
      clearError: true,
    );
  }

  Future<void> logout() async {
    await _repository.logout();
    state = state.copyWith(
      clearUser: true,
      isVaultLocked: false,
      clearError: true,
    );
  }

  Future<String?> enablePinLock(String pin) async {
    final err = await _repository.setAppPin(pin);
    if (err != null) return err;
    state = state.copyWith(hasPinLock: true, isVaultLocked: false);
    return null;
  }

  Future<void> disablePinLock() async {
    await _repository.clearAppPin();
    state = state.copyWith(hasPinLock: false, isVaultLocked: false);
  }

  void lockVault() {
    if (state.hasPinLock && state.isAuthenticated) {
      state = state.copyWith(isVaultLocked: true);
    }
  }

  Future<bool> unlockWithPin(String pin) async {
    final valid = await _repository.verifyAppPin(pin);
    if (valid) {
      state = state.copyWith(isVaultLocked: false);
    }
    return valid;
  }

  void clearError() {
    state = state.copyWith(clearError: true);
  }
}

final authControllerProvider =
    StateNotifierProvider<AuthController, AuthState>((ref) {
  return AuthController(ref.watch(authRepositoryProvider));
});
