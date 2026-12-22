import 'package:flutter_test/flutter_test.dart';
import 'package:travel_go/core/security/auth_rate_limiter.dart';
import 'package:travel_go/core/security/password_hasher.dart';
import 'package:travel_go/core/security/secure_vault_storage.dart';
import 'package:travel_go/features/auth/data/auth_repository.dart';
import 'package:travel_go/features/expenses/domain/travel_expense.dart';
import 'package:travel_go/features/expenses/presentation/expenses_controller.dart';
import 'package:travel_go/features/notes/domain/travel_note.dart';
import 'package:travel_go/features/notes/presentation/notes_controller.dart';

void main() {
  group('AuthRepository encrypted vault lifecycle', () {
    late InMemorySecureKeyValueStore vault;
    late AuthRepository repo;

    setUp(() {
      vault = InMemorySecureKeyValueStore();
      repo = AuthRepository(
        vault: vault,
        hasher: const PasswordHasher(iterations: 1500),
        rateLimiter: AuthRateLimiter(
          maxAttempts: 3,
          baseLockoutSeconds: 30,
          vault: vault,
        ),
      );
    });

    test('registers, restores session, logs out, and logs back in securely', () async {
      final reg = await repo.register(
        name: 'Meera Nair',
        email: 'meera@travelgo.app',
        phone: '+91 98111 22334',
        password: 'StrongPassword#2026',
      );
      expect(reg.isSuccess, isTrue);
      expect(reg.user?.name, 'Meera Nair');

      final restored = await repo.restoreSession();
      expect(restored?.email, 'meera@travelgo.app');

      await repo.logout();
      expect(await repo.restoreSession(), isNull);

      final badLogin = await repo.login(
        email: 'meera@travelgo.app',
        password: 'WrongPassword#2026',
      );
      expect(badLogin.isSuccess, isFalse);

      final goodLogin = await repo.login(
        email: 'MEERA@travelgo.app',
        password: 'StrongPassword#2026',
      );
      expect(goodLogin.isSuccess, isTrue);
      expect(goodLogin.user?.initials, 'MN');
    });

    test('rate-limits password reset and fails closed on missing or brute-forced per-user PIN', () async {
      final reg = await repo.register(
        name: 'Rohan Verma',
        email: 'rohan@travelgo.app',
        phone: '+91 90000 11111',
        password: 'OldPassword#2026',
      );
      final userId = reg.user!.id;

      // Fail closed when no PIN has been set yet
      final missingPin = await repo.verifyAppPin(userId, '2468');
      expect(missingPin.isValid, isFalse);

      // Brute-forcing password reset phone verification locks out after 3 failures
      for (var i = 0; i < 3; i++) {
        final badReset = await repo.resetPassword(
          email: 'rohan@travelgo.app',
          phone: '+91 99999 0000$i',
          newPassword: 'NewPassword#2026',
        );
        expect(badReset.isSuccess, isFalse);
      }
      final lockedReset = await repo.resetPassword(
        email: 'rohan@travelgo.app',
        phone: '+91 90000 11111',
        newPassword: 'NewPassword#2026',
      );
      expect(lockedReset.isSuccess, isFalse);
      expect(lockedReset.errorMessage, contains('Too many recovery attempts'));

      // Per-user PIN enable, verify, rate-limit, and clear
      expect(await repo.setAppPin(userId, '2468'), isNull);
      expect(await repo.hasAppPin(userId), isTrue);
      expect(await repo.hasAppPin('other-user-id'), isFalse);
      expect((await repo.verifyAppPin(userId, '2468')).isValid, isTrue);

      for (var i = 0; i < 3; i++) {
        expect((await repo.verifyAppPin(userId, '0000')).isValid, isFalse);
      }
      final lockedPin = await repo.verifyAppPin(userId, '2468');
      expect(lockedPin.isValid, isFalse);
      expect(lockedPin.errorMessage, contains('Too many incorrect PIN attempts'));

      await repo.clearAppPin(userId);
      expect(await repo.hasAppPin(userId), isFalse);
    });
  });

  group('NotesController & ExpensesController per-user isolation', () {
    test('isolates notes and expenses strictly per userId in encrypted vault', () async {
      final vault = InMemorySecureKeyValueStore();

      final userANotes = NotesController(vault, userId: 'user-a');
      await userANotes.load();
      await userANotes.saveNote(
        title: 'Private Honeymoon Budget',
        subtitle: 'Secret itinerary',
        city: 'Santorini',
        body: 'Confidential booking details',
        category: NoteCategory.stay,
        colorIndex: 0,
      );

      final userBNotes = NotesController(vault, userId: 'user-b');
      await userBNotes.load();
      expect(userBNotes.state.notes, isEmpty);

      final userAExpenses = ExpensesController(vault, userId: 'user-a');
      await userAExpenses.load();
      await userAExpenses.addExpense(
        title: 'Private Villa',
        category: ExpenseCategory.stay,
        amount: 25000,
        city: 'Santorini',
      );

      final userBExpenses = ExpensesController(vault, userId: 'user-b');
      await userBExpenses.load();
      expect(userBExpenses.state.expenses, isEmpty);
    });

    test('creates, filters, pins, toggles checklists, and restores notes', () async {
      final vault = InMemorySecureKeyValueStore();
      final controller = NotesController(
        vault,
        userId: 'demo-explorer-v2',
        isDemo: true,
        seedNotes: NotesController.defaultStarterNotes(),
      );

      final initialCount = controller.state.notes.length;
      final created = await controller.saveNote(
        title: 'Ladakh Bike Route',
        subtitle: 'Manali to Leh passes',
        city: 'Leh',
        body: 'Carry oxygen cans and acclimatize in Leh for 48 hours.',
        category: NoteCategory.itinerary,
        colorIndex: 4,
        checklist: const <NoteChecklistItem>[
          NoteChecklistItem(id: 'item-1', text: 'Inner line permit'),
        ],
      );

      expect(controller.state.notes.length, initialCount + 1);

      controller.setSearchQuery('Ladakh');
      expect(controller.state.filteredNotes.length, 1);
      expect(controller.state.filteredNotes.first.id, created.id);

      await controller.toggleChecklistItem(created.id, 'item-1');
      expect(controller.state.filteredNotes.first.completedChecklistCount, 1);

      final removed = await controller.deleteNote(created.id);
      expect(removed?.id, created.id);
      expect(controller.state.notes.length, initialCount);

      await controller.restoreNote(removed!);
      expect(controller.state.notes.length, initialCount + 1);
    });
  });

  group('BudgetSummary & CurrencyOption formatting', () {
    test('computes totals, over-budget detection, and exact rounding', () async {
      final vault = InMemorySecureKeyValueStore();
      final controller = ExpensesController(
        vault,
        userId: 'demo-explorer-v2',
        isDemo: true,
        seedExpenses: ExpensesController.defaultStarterExpenses(),
        seedBudget: 45000,
      );

      expect(controller.state.summary.totalSpent, closeTo(32950, 1e-6));
      expect(controller.state.summary.isOverBudget, isFalse);

      await controller.addExpense(
        title: 'Helicopter Alpine Tour',
        category: ExpenseCategory.activities,
        amount: 20000,
        city: 'Zermatt',
      );
      expect(controller.state.summary.isOverBudget, isTrue);
      expect(controller.state.summary.totalSpent, closeTo(52950, 1e-6));

      expect(CurrencyOption.inr.format(32950), '₹32,950');
      expect(CurrencyOption.usd.format(1240.5), r'$1,240.50');
      expect(CurrencyOption.usd.format(1.999), r'$2');
      expect(CurrencyOption.eur.format(980), '€980');
      expect(CurrencyOption.inr.format(double.nan), '₹0');
    });
  });
}
