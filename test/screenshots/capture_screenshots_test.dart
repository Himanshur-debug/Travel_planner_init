@Tags(<String>['screenshots'])
library;

import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:travel_go/app/main_shell_screen.dart';
import 'package:travel_go/core/providers/app_providers.dart';
import 'package:travel_go/core/security/password_hasher.dart';
import 'package:travel_go/core/security/secure_vault_storage.dart';
import 'package:travel_go/core/theme/app_theme.dart';
import 'package:travel_go/features/auth/presentation/auth_controller.dart';
import 'package:travel_go/features/auth/presentation/auth_screen.dart';
import 'package:travel_go/features/notes/presentation/note_editor_screen.dart';
import 'package:travel_go/features/notes/presentation/notes_controller.dart';
import 'package:travel_go/features/settings/presentation/settings_controller.dart';

Future<void> _loadRealFonts() async {
  SharedPreferences.setMockInitialValues(<String, Object>{});

  final ubuntuLoader = FontLoader('Ubuntu');
  for (final file in <String>[
    'assets/fonts/ubuntu_light.ttf',
    'assets/fonts/ubuntu.ttf',
    'assets/fonts/ubuntu_medium.ttf',
    'assets/fonts/ubuntu_bold.ttf',
  ]) {
    final bytes = await File(file).readAsBytes();
    ubuntuLoader.addFont(Future<ByteData>.value(ByteData.sublistView(bytes)));
  }
  await ubuntuLoader.load();

  final iconsFile = File(
    '/opt/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
  );
  if (iconsFile.existsSync()) {
    final bytes = await iconsFile.readAsBytes();
    final iconLoader = FontLoader('MaterialIcons')
      ..addFont(Future<ByteData>.value(ByteData.sublistView(bytes)));
    await iconLoader.load();
  }
}

void _configurePhoneViewport(WidgetTester tester) {
  tester.view.physicalSize = const Size(1170, 2532);
  tester.view.devicePixelRatio = 3.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
}

Future<ProviderContainer> _seedSignedInVault(
  InMemorySecureKeyValueStore vault,
) async {
  final container = ProviderContainer(
    overrides: <Override>[
      secureVaultProvider.overrideWithValue(vault),
      passwordHasherProvider.overrideWithValue(
        const PasswordHasher(iterations: 1200),
      ),
    ],
  );
  await container.read(authControllerProvider.notifier).signInDemo();
  return container;
}

void main() {
  setUpAll(_loadRealFonts);

  testWidgets('01 - Login & Encrypted Vault Auth Screen', (tester) async {
    _configurePhoneViewport(tester);
    final vault = InMemorySecureKeyValueStore();

    await tester.pumpWidget(
      ProviderScope(
        overrides: <Override>[
          secureVaultProvider.overrideWithValue(vault),
          passwordHasherProvider.overrideWithValue(
            const PasswordHasher(iterations: 1200),
          ),
        ],
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light(),
          home: const AuthScreen(animateLogo: false),
        ),
      ),
    );
    await tester.pumpAndSettle(const Duration(milliseconds: 500));

    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('../../docs/screenshots/01_login_auth.png'),
    );
  });

  testWidgets('02 - Travel Journal & City Notes Screen', (tester) async {
    _configurePhoneViewport(tester);
    final vault = InMemorySecureKeyValueStore();
    final container = await _seedSignedInVault(vault);
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light(),
          home: const MainShellScreen(initialIndex: 0),
        ),
      ),
    );
    await tester.pumpAndSettle(const Duration(milliseconds: 500));

    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('../../docs/screenshots/02_travel_notes.png'),
    );
  });

  testWidgets('03 - Rich Note Editor Screen', (tester) async {
    _configurePhoneViewport(tester);
    final vault = InMemorySecureKeyValueStore();
    final container = await _seedSignedInVault(vault);
    addTearDown(container.dispose);

    final sampleNote = NotesController.defaultStarterNotes().first;

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light(),
          home: NoteEditorScreen(existingNote: sampleNote),
        ),
      ),
    );
    await tester.pumpAndSettle(const Duration(milliseconds: 500));

    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('../../docs/screenshots/03_note_editor.png'),
    );
  });

  testWidgets('04 - Trip Budget & Expense Analytics Screen', (tester) async {
    _configurePhoneViewport(tester);
    final vault = InMemorySecureKeyValueStore();
    final container = await _seedSignedInVault(vault);
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light(),
          home: const MainShellScreen(initialIndex: 1, initialExpensesSubTab: 0),
        ),
      ),
    );
    await tester.pumpAndSettle(const Duration(milliseconds: 600));

    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('../../docs/screenshots/04_trip_budget.png'),
    );
  });

  testWidgets('05 - Zero-Eval Safe Expense Calculator Screen', (tester) async {
    _configurePhoneViewport(tester);
    final vault = InMemorySecureKeyValueStore();
    final container = await _seedSignedInVault(vault);
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light(),
          home: const MainShellScreen(initialIndex: 1, initialExpensesSubTab: 1),
        ),
      ),
    );
    await tester.pumpAndSettle(const Duration(milliseconds: 500));

    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('../../docs/screenshots/05_safe_calculator.png'),
    );
  });

  testWidgets('06 - Explore Places Around & Safe Maps Screen', (tester) async {
    _configurePhoneViewport(tester);
    final vault = InMemorySecureKeyValueStore();
    final container = await _seedSignedInVault(vault);
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light(),
          home: const MainShellScreen(initialIndex: 2),
        ),
      ),
    );
    await tester.pumpAndSettle(const Duration(milliseconds: 500));

    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('../../docs/screenshots/06_explore_maps.png'),
    );
  });

  testWidgets('07 - Security Hardening Center & Settings (Dark Mode)', (
    tester,
  ) async {
    _configurePhoneViewport(tester);
    final vault = InMemorySecureKeyValueStore();
    final container = await _seedSignedInVault(vault);
    addTearDown(container.dispose);

    await tester.runAsync(() async {
      await container
          .read(settingsControllerProvider.notifier)
          .setThemeMode(ThemeMode.dark);
      await container
          .read(authControllerProvider.notifier)
          .enablePinLock('2468');
    });

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light(),
          darkTheme: AppTheme.dark(),
          themeMode: ThemeMode.dark,
          home: const MainShellScreen(initialIndex: 3),
        ),
      ),
    );
    await tester.pumpAndSettle(const Duration(milliseconds: 500));

    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('../../docs/screenshots/07_security_settings_dark.png'),
    );
  });
}
