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
        rateLimiter: AuthRateLimiter(maxAttempts: 3, baseLockoutSeconds: 30),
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

    test('supports password reset via phone verification and salted PIN lock', () async {
      await repo.register(
        name: 'Rohan Verma',
        email: 'rohan@travelgo.app',
        phone: '+91 90000 11111',
        password: 'OldPassword#2026',
      );

      final wrongPhone = await repo.resetPassword(
        email: 'rohan@travelgo.app',
        phone: '+91 99999 00000',
        newPassword: 'NewPassword#2026',
      );
      expect(wrongPhone.isSuccess, isFalse);

      final resetOk = await repo.resetPassword(
        email: 'rohan@travelgo.app',
        phone: '+91 90000 11111',
        newPassword: 'NewPassword#2026',
      );
      expect(resetOk.isSuccess, isTrue);

      final loginWithNew = await repo.login(
        email: 'rohan@travelgo.app',
        password: 'NewPassword#2026',
      );
      expect(loginWithNew.isSuccess, isTrue);

      expect(await repo.setAppPin('2468'), isNull);
      expect(await repo.hasAppPin(), isTrue);
      expect(await repo.verifyAppPin('2468'), isTrue);
      expect(await repo.verifyAppPin('1111'), isFalse);

      await repo.clearAppPin();
      expect(await repo.hasAppPin(), isFalse);
    });
  });

  group('NotesController state management', () {
    test('creates, filters, pins, toggles checklists, and restores notes', () async {
      final vault = InMemorySecureKeyValueStore();
      final controller = NotesController(
        vault,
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

  group('ExpensesController & BudgetSummary', () {
    test('computes totals, over-budget detection, and currency formatting', () async {
      final vault = InMemorySecureKeyValueStore();
      final controller = ExpensesController(
        vault,
        seedExpenses: ExpensesController.defaultStarterExpenses(),
        seedBudget: 45000,
      );

      final initialTotal = controller.state.summary.totalSpent;
      expect(initialTotal, closeTo(32950, 1e-6));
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
      expect(CurrencyOption.eur.format(980), '€980');
    });
  });
}
