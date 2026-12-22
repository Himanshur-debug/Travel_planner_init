import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/animations/motion.dart';
import '../core/theme/app_theme.dart';
import '../features/auth/presentation/auth_controller.dart';
import '../features/auth/presentation/auth_screen.dart';
import '../features/settings/presentation/settings_controller.dart';
import 'main_shell_screen.dart';

/// Root TravelGO MaterialApp supporting adaptive Android & iOS behavior,
/// reduced-motion transitions, Light/Dark status-bar sync, iOS/Android
/// app-switcher privacy veil, and Vault PIN lifecycle locking.
class TravelGoApp extends ConsumerStatefulWidget {
  const TravelGoApp({super.key});

  @override
  ConsumerState<TravelGoApp> createState() => _TravelGoAppState();
}

class _TravelGoAppState extends ConsumerState<TravelGoApp>
    with WidgetsBindingObserver {
  bool _showPrivacyVeil = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final auth = ref.read(authControllerProvider);
    final settings = ref.read(settingsControllerProvider);
    final needsProtection =
        auth.isAuthenticated && (settings.privacyShieldEnabled || auth.hasPinLock);

    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.paused) {
      if (needsProtection && !_showPrivacyVeil) {
        setState(() => _showPrivacyVeil = true);
      }
      if (state == AppLifecycleState.hidden || state == AppLifecycleState.paused) {
        ref.read(authControllerProvider.notifier).lockVault();
      }
    } else if (state == AppLifecycleState.resumed) {
      if (_showPrivacyVeil) {
        setState(() => _showPrivacyVeil = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsControllerProvider);
    final auth = ref.watch(authControllerProvider);

    return MaterialApp(
      title: 'TravelGO',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: settings.themeMode,
      builder: (context, child) {
        final isDark = Theme.of(context).brightness == Brightness.dark;
        final overlayStyle = isDark
            ? SystemUiOverlayStyle.light.copyWith(
                statusBarColor: Colors.transparent,
                systemNavigationBarColor: AppColors.darkBg,
                systemNavigationBarIconBrightness: Brightness.light,
              )
            : SystemUiOverlayStyle.dark.copyWith(
                statusBarColor: Colors.transparent,
                systemNavigationBarColor: AppColors.lightBg,
                systemNavigationBarIconBrightness: Brightness.dark,
              );
        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: overlayStyle,
          child: Stack(
            children: <Widget>[
              if (child != null) child,
              if (_showPrivacyVeil) const _PrivacyVeilOverlay(),
            ],
          ),
        );
      },
      home: Builder(
        builder: (context) {
          final reduceMotion = MediaQuery.disableAnimationsOf(context);
          return AnimatedSwitcher(
            duration: reduceMotion
                ? Duration.zero
                : const Duration(milliseconds: 350),
            child: _resolveHome(auth),
          );
        },
      ),
    );
  }

  Widget _resolveHome(AuthState auth) {
    if (!auth.isInitialized) {
      return const _SplashScreen(key: ValueKey<String>('splash'));
    }
    if (!auth.isAuthenticated) {
      return const AuthScreen(key: ValueKey<String>('auth'));
    }
    if (auth.isVaultLocked) {
      return const PinLockOverlay(key: ValueKey<String>('pin_lock'));
    }
    return const MainShellScreen(key: ValueKey<String>('main_shell'));
  }
}

class _PrivacyVeilOverlay extends StatelessWidget {
  const _PrivacyVeilOverlay();

  @override
  Widget build(BuildContext context) {
    return const Positioned.fill(
      child: ColoredBox(
        color: AppColors.deepOcean,
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              AnimatedCompassLogo(size: 76, animate: false),
              SizedBox(height: 16),
              Text(
                'TravelGO',
                style: TextStyle(
                  fontFamily: 'Ubuntu',
                  fontSize: 24,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                  decoration: TextDecoration.none,
                ),
              ),
              SizedBox(height: 6),
              Text(
                'Privacy Shield Active',
                style: TextStyle(
                  fontFamily: 'Ubuntu',
                  fontSize: 13,
                  color: Colors.white70,
                  decoration: TextDecoration.none,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SplashScreen extends StatelessWidget {
  const _SplashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            AnimatedCompassLogo(size: 86),
            SizedBox(height: 18),
            Text(
              'TravelGO',
              style: TextStyle(
                fontFamily: 'Ubuntu',
                fontSize: 28,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.5,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
