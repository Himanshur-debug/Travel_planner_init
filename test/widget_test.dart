import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:travel_go/app/travel_go_app.dart';
import 'package:travel_go/core/providers/app_providers.dart';
import 'package:travel_go/core/security/password_hasher.dart';
import 'package:travel_go/core/security/secure_vault_storage.dart';

void main() {
  ProviderScope buildTestApp() {
    final vault = InMemorySecureKeyValueStore();
    return ProviderScope(
      overrides: <Override>[
        secureVaultProvider.overrideWithValue(vault),
        passwordHasherProvider.overrideWithValue(
          const PasswordHasher(iterations: 1200),
        ),
      ],
      child: const TravelGoApp(),
    );
  }

  testWidgets('Auth screen supports Explorer Demo, tab state preservation, and all 4 tabs', (
    WidgetTester tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(buildTestApp());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));

    // Auth screen is shown initially
    expect(find.text('TravelGO'), findsOneWidget);
    expect(find.byKey(const Key('auth_demo_button')), findsOneWidget);

    // Enter Explorer Demo
    await tester.tap(find.byKey(const Key('auth_demo_button')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump(const Duration(milliseconds: 600));

    // Notes dashboard is rendered with starter notes
    expect(find.text('My Travel Journal'), findsOneWidget);
    expect(find.text('Kyoto Golden Loop'), findsOneWidget);

    // Switch to Expenses tab & Calculator sub-tab
    await tester.tap(find.byKey(const Key('nav_expenses')));
    await tester.pumpAndSettle(const Duration(milliseconds: 600));
    expect(find.text('Trip Finances'), findsOneWidget);

    await tester.tap(find.byKey(const Key('expenses_tab_calculator')));
    await tester.pumpAndSettle(const Duration(milliseconds: 400));
    expect(find.text('Protected Calculator'), findsOneWidget);

    // Clear and compute 7 + 8 = 15
    await tester.tap(find.byKey(const Key('calc_key_C')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('calc_key_7')));
    await tester.tap(find.byKey(const Key('calc_key_+')));
    await tester.tap(find.byKey(const Key('calc_key_8')));
    await tester.tap(find.byKey(const Key('calc_key_=')));
    await tester.pump();
    expect(find.text('= 15'), findsOneWidget);

    // Switch to Explore Maps tab and back to Expenses: IndexedStack preserves '= 15'
    await tester.tap(find.byKey(const Key('nav_explore')));
    await tester.pumpAndSettle(const Duration(milliseconds: 600));
    expect(find.text('Nearby Essentials'), findsOneWidget);
    expect(find.text('Hotels Nearby'), findsOneWidget);

    await tester.tap(find.byKey(const Key('nav_expenses')));
    await tester.pumpAndSettle(const Duration(milliseconds: 400));
    expect(find.text('= 15'), findsOneWidget);

    // Switch to Security & Settings tab
    await tester.tap(find.byKey(const Key('nav_settings')));
    await tester.pumpAndSettle(const Duration(milliseconds: 600));
    expect(find.text('Security Hardening Center'), findsOneWidget);
    expect(find.text('Vault PIN Lock'), findsOneWidget);
  });

  testWidgets('Creates a new travel note from Notes tab via NoteEditorScreen', (
    WidgetTester tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(buildTestApp());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));

    await tester.tap(find.byKey(const Key('auth_demo_button')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump(const Duration(milliseconds: 600));

    await tester.tap(find.byKey(const Key('add_note_fab')));
    await tester.pumpAndSettle(const Duration(milliseconds: 400));

    await tester.enterText(
      find.byKey(const Key('note_title_field')),
      'Udaipur Lake Palaces',
    );
    await tester.enterText(find.byKey(const Key('note_city_field')), 'Udaipur');
    await tester.enterText(
      find.byKey(const Key('note_body_field')),
      'Sunset boat ride across Lake Pichola and dinner at Ambrai.',
    );

    await tester.tap(find.byKey(const Key('note_save_button')));
    await tester.pumpAndSettle(const Duration(milliseconds: 500));

    expect(find.text('Udaipur Lake Palaces'), findsOneWidget);
  });
}
