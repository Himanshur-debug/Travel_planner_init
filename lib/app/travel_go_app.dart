import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/animations/motion.dart';
import '../core/theme/app_theme.dart';
import '../features/auth/presentation/auth_controller.dart';
import '../features/auth/presentation/auth_screen.dart';
import '../features/settings/presentation/settings_controller.dart';
import 'main_shell_screen.dart';

/// Root TravelGO MaterialApp supporting adaptive Android & iOS behavior,
/// animated transitions, Light/Dark themes, and Vault PIN lifecycle locking.
class TravelGoApp extends ConsumerStatefulWidget {
  const TravelGoApp({super.key});

  @override
  ConsumerState<TravelGoApp> createState() => _TravelGoAppState();
}

class _TravelGoAppState extends ConsumerState<TravelGoApp>
    with WidgetsBindingObserver {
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
    if (state == AppLifecycleState.paused) {
      ref.read(authControllerProvider.notifier).lockVault();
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
      home: AnimatedSwitcher(
        duration: const Duration(milliseconds: 350),
        child: _resolveHome(auth),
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
