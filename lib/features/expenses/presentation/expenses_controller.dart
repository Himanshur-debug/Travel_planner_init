import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/app_providers.dart';
import '../../../core/security/input_validator.dart';
import '../../../core/security/secure_id_generator.dart';
import '../../../core/security/secure_vault_storage.dart';
import '../../auth/presentation/auth_controller.dart';
import '../domain/travel_expense.dart';

class ExpensesState {
  const ExpensesState({
    this.expenses = const <TravelExpense>[],
    this.budgetLimit = 45000,
    this.isLoaded = false,
  });

  final List<TravelExpense> expenses;
  final double budgetLimit;
  final bool isLoaded;

  BudgetSummary get summary => BudgetSummary.compute(
        expenses: expenses,
        budgetLimit: budgetLimit,
      );

  ExpensesState copyWith({
    List<TravelExpense>? expenses,
    double? budgetLimit,
    bool? isLoaded,
  }) {
    return ExpensesState(
      expenses: expenses ?? this.expenses,
      budgetLimit: budgetLimit ?? this.budgetLimit,
      isLoaded: isLoaded ?? this.isLoaded,
    );
  }
}

class ExpensesController extends StateNotifier<ExpensesState> {
  ExpensesController(
    this._vault, {
    required String? userId,
    bool isDemo = false,
    List<TravelExpense>? seedExpenses,
    double? seedBudget,
  })  : _userId = userId,
        _isDemo = isDemo,
        super(
          ExpensesState(
            expenses: seedExpenses ?? const <TravelExpense>[],
            budgetLimit: seedBudget ?? 45000,
          ),
        ) {
    if (seedExpenses != null) {
      state = state.copyWith(isLoaded: true);
    } else if (_userId != null && _userId.isNotEmpty) {
      Future<void>.microtask(load);
    } else {
      state = state.copyWith(isLoaded: true);
    }
  }

  final SecureKeyValueStore _vault;
  final String? _userId;
  final bool _isDemo;

  String? get _expensesKey => (_userId == null || _userId.isEmpty)
      ? null
      : 'travelgo_v2_expenses_$_userId';
  String? get _budgetKey => (_userId == null || _userId.isEmpty)
      ? null
      : 'travelgo_v2_budget_$_userId';

  Future<void> load() async {
    final expKey = _expensesKey;
    final budKey = _budgetKey;
    if (expKey == null || budKey == null) {
      if (mounted) {
        state = state.copyWith(expenses: const <TravelExpense>[], isLoaded: true);
      }
      return;
    }

    final rawExpenses = await _vault.read(expKey);
    final rawBudget = await _vault.read(budKey);
    if (!mounted) return;

    final parsedBudget = double.tryParse(rawBudget ?? '') ?? 45000;

    if (rawExpenses == null || rawExpenses.isEmpty) {
      final initial = _isDemo ? defaultStarterExpenses() : const <TravelExpense>[];
      state = state.copyWith(
        expenses: initial,
        budgetLimit: parsedBudget,
        isLoaded: true,
      );
      if (initial.isNotEmpty) {
        await _persist(initial, parsedBudget);
      }
      return;
    }

    try {
      final decoded = jsonDecode(rawExpenses);
      if (decoded is! List<dynamic>) {
        state = state.copyWith(
          expenses: const <TravelExpense>[],
          budgetLimit: parsedBudget,
          isLoaded: true,
        );
        return;
      }
      final loaded = decoded
          .whereType<Map<dynamic, dynamic>>()
          .map((e) => TravelExpense.fromJson(Map<String, dynamic>.from(e)))
          .toList()
        ..sort((a, b) => b.date.compareTo(a.date));
      state = state.copyWith(
        expenses: loaded,
        budgetLimit: parsedBudget,
        isLoaded: true,
      );
    } catch (_) {
      state = state.copyWith(
        expenses: const <TravelExpense>[],
        budgetLimit: parsedBudget,
        isLoaded: true,
      );
    }
  }

  Future<TravelExpense> addExpense({
    required String title,
    required ExpenseCategory category,
    required double amount,
    required String city,
    String remarks = '',
  }) async {
    final expense = TravelExpense(
      id: SecureIdGenerator.v4(),
      title: InputSanitizer.sanitizeSingleLine(title, maxLength: 100),
      category: category,
      amount: amount,
      city: InputSanitizer.sanitizeSingleLine(city, maxLength: 60),
      date: DateTime.now(),
      remarks: InputSanitizer.sanitizeSingleLine(remarks, maxLength: 200),
    );
    final updated = <TravelExpense>[expense, ...state.expenses];
    state = state.copyWith(expenses: updated);
    await _persist(updated, state.budgetLimit);
    return expense;
  }

  Future<TravelExpense?> deleteExpense(String id) async {
    final idx = state.expenses.indexWhere((e) => e.id == id);
    if (idx < 0) return null;
    final removed = state.expenses[idx];
    final updated = List<TravelExpense>.from(state.expenses)..removeAt(idx);
    state = state.copyWith(expenses: updated);
    await _persist(updated, state.budgetLimit);
    return removed;
  }

  Future<void> restoreExpense(TravelExpense expense) async {
    final updated = <TravelExpense>[expense, ...state.expenses]
      ..sort((a, b) => b.date.compareTo(a.date));
    state = state.copyWith(expenses: updated);
    await _persist(updated, state.budgetLimit);
  }

  Future<void> updateBudgetLimit(double limit) async {
    if (!limit.isFinite || limit <= 0) return;
    state = state.copyWith(budgetLimit: limit);
    await _persist(state.expenses, limit);
  }

  Future<void> resetDemoExpenses() async {
    final starter = defaultStarterExpenses();
    state = state.copyWith(expenses: starter, budgetLimit: 45000);
    await _persist(starter, 45000);
  }

  Future<void> _persist(List<TravelExpense> expenses, double budget) async {
    final expKey = _expensesKey;
    final budKey = _budgetKey;
    if (expKey == null || budKey == null) return;
    await _vault.write(
      expKey,
      jsonEncode(expenses.map((e) => e.toJson()).toList()),
    );
    await _vault.write(budKey, budget.toString());
  }

  static List<TravelExpense> defaultStarterExpenses() {
    final now = DateTime(2026, 12, 22, 11, 0);
    return <TravelExpense>[
      TravelExpense(
        id: 'exp-1',
        title: 'Boutique Ryokan Stay (2 Nights)',
        category: ExpenseCategory.stay,
        amount: 14800,
        city: 'Kyoto',
        date: now,
        remarks: 'Includes breakfast & private onsen access',
      ),
      TravelExpense(
        id: 'exp-2',
        title: 'Shinkansen & Airport Express',
        category: ExpenseCategory.transport,
        amount: 8450,
        city: 'Kyoto',
        date: now.subtract(const Duration(hours: 5)),
        remarks: 'Reserved round-trip rail pass',
      ),
      TravelExpense(
        id: 'exp-3',
        title: 'Gion Kaiseki & Matcha Tasting',
        category: ExpenseCategory.food,
        amount: 4650,
        city: 'Kyoto',
        date: now.subtract(const Duration(days: 1)),
        remarks: 'Dinner for two + Nishiki market snacks',
      ),
      TravelExpense(
        id: 'exp-4',
        title: 'Temple Passes & River Cruise',
        category: ExpenseCategory.activities,
        amount: 2900,
        city: 'Kyoto',
        date: now.subtract(const Duration(days: 1, hours: 6)),
        remarks: 'Kiyomizu-dera + Arashiyama boat',
      ),
      TravelExpense(
        id: 'exp-5',
        title: 'Handcrafted Ceramic Souvenirs',
        category: ExpenseCategory.shopping,
        amount: 2150,
        city: 'Kyoto',
        date: now.subtract(const Duration(days: 2)),
        remarks: 'Matcha bowl set from Higashiyama',
      ),
    ];
  }
}

final expensesControllerProvider =
    StateNotifierProvider<ExpensesController, ExpensesState>((ref) {
  final user = ref.watch(authControllerProvider.select((s) => s.user));
  return ExpensesController(
    ref.watch(secureVaultProvider),
    userId: user?.id,
    isDemo: user?.isDemo ?? false,
  );
});
