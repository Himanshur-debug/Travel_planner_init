import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/providers/app_providers.dart';
import '../../../core/security/privacy_screen_service.dart';
import '../../expenses/domain/travel_expense.dart';

class SettingsState {
  const SettingsState({
    this.themeMode = ThemeMode.light,
    this.currency = CurrencyOption.inr,
    this.privacyShieldEnabled = false,
  });

  final ThemeMode themeMode;
  final CurrencyOption currency;
  final bool privacyShieldEnabled;

  SettingsState copyWith({
    ThemeMode? themeMode,
    CurrencyOption? currency,
    bool? privacyShieldEnabled,
  }) {
    return SettingsState(
      themeMode: themeMode ?? this.themeMode,
      currency: currency ?? this.currency,
      privacyShieldEnabled: privacyShieldEnabled ?? this.privacyShieldEnabled,
    );
  }
}

class SettingsController extends StateNotifier<SettingsState> {
  SettingsController(
    this._privacyService, {
    bool autoLoad = true,
  }) : super(const SettingsState()) {
    if (autoLoad) {
      Future<void>.microtask(load);
    }
  }

  static const String _themeKey = 'travelgo_theme_mode';
  static const String _currencyKey = 'travelgo_currency';
  static const String _privacyKey = 'travelgo_privacy_shield';

  final PrivacyScreenService _privacyService;

  Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final themeName = prefs.getString(_themeKey);
      final currencyCode = prefs.getString(_currencyKey);
      final privacy = prefs.getBool(_privacyKey) ?? false;

      final mode = ThemeMode.values.firstWhere(
        (m) => m.name == themeName,
        orElse: () => ThemeMode.light,
      );
      final currency = CurrencyOption.values.firstWhere(
        (c) => c.code == currencyCode,
        orElse: () => CurrencyOption.inr,
      );

      if (!mounted) return;
      state = state.copyWith(
        themeMode: mode,
        currency: currency,
        privacyShieldEnabled: privacy,
      );
      if (privacy) {
        await _privacyService.setPrivacyShieldEnabled(true);
      }
    } catch (_) {
      // Fallback cleanly in widget test environments without SharedPreferences channel.
    }
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    state = state.copyWith(themeMode: mode);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_themeKey, mode.name);
    } catch (_) {}
  }

  Future<void> setCurrency(CurrencyOption currency) async {
    state = state.copyWith(currency: currency);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_currencyKey, currency.code);
    } catch (_) {}
  }

  Future<void> setPrivacyShield(bool enabled) async {
    state = state.copyWith(privacyShieldEnabled: enabled);
    await _privacyService.setPrivacyShieldEnabled(enabled);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_privacyKey, enabled);
    } catch (_) {}
  }
}

final settingsControllerProvider =
    StateNotifierProvider<SettingsController, SettingsState>((ref) {
  return SettingsController(ref.watch(privacyScreenServiceProvider));
});
