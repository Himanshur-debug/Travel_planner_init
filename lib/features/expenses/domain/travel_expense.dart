import 'package:material_ui/material_ui.dart';

/// Expense categories tailored to travel budgets.
enum ExpenseCategory {
  transport('Transport', Icons.flight_takeoff_rounded, Color(0xFF0B6E75)),
  stay('Stay', Icons.hotel_rounded, Color(0xFFE86A33)),
  food('Food', Icons.restaurant_rounded, Color(0xFFE9A944)),
  activities('Activities', Icons.local_activity_rounded, Color(0xFF6B5CE7)),
  shopping('Shopping', Icons.shopping_bag_rounded, Color(0xFF2B7CD3)),
  medical('Health & Safety', Icons.medical_services_rounded, Color(0xFF2E8B57));

  const ExpenseCategory(this.label, this.icon, this.color);
  final String label;
  final IconData icon;
  final Color color;
}

/// Immutable travel expense record.
class TravelExpense {
  const TravelExpense({
    required this.id,
    required this.title,
    required this.category,
    required this.amount,
    required this.city,
    required this.date,
    this.remarks = '',
  });

  final String id;
  final String title;
  final ExpenseCategory category;
  final double amount;
  final String city;
  final DateTime date;
  final String remarks;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'title': title,
        'category': category.name,
        'amount': amount,
        'city': city,
        'date': date.toIso8601String(),
        'remarks': remarks,
      };

  factory TravelExpense.fromJson(Map<String, dynamic> json) {
    final catName = json['category'] as String? ?? ExpenseCategory.food.name;
    final category = ExpenseCategory.values.firstWhere(
      (e) => e.name == catName,
      orElse: () => ExpenseCategory.food,
    );
    return TravelExpense(
      id: json['id'] as String? ?? '',
      title: json['title'] as String? ?? '',
      category: category,
      amount: (json['amount'] as num?)?.toDouble() ?? 0,
      city: json['city'] as String? ?? '',
      date: DateTime.tryParse(json['date'] as String? ?? '') ?? DateTime.now(),
      remarks: json['remarks'] as String? ?? '',
    );
  }
}

/// Pure computed trip budget analytics.
class BudgetSummary {
  const BudgetSummary({
    required this.totalSpent,
    required this.budgetLimit,
    required this.categoryTotals,
  });

  final double totalSpent;
  final double budgetLimit;
  final Map<ExpenseCategory, double> categoryTotals;

  double get remaining => budgetLimit - totalSpent;
  bool get isOverBudget => budgetLimit > 0 && totalSpent > budgetLimit;
  double get progressRatio =>
      budgetLimit <= 0 ? 0 : (totalSpent / budgetLimit).clamp(0.0, 1.5);
  int get usedPercent =>
      budgetLimit <= 0 ? 0 : ((totalSpent / budgetLimit) * 100).round();

  static BudgetSummary compute({
    required List<TravelExpense> expenses,
    required double budgetLimit,
  }) {
    var total = 0.0;
    final totals = <ExpenseCategory, double>{};
    for (final expense in expenses) {
      total += expense.amount;
      totals[expense.category] = (totals[expense.category] ?? 0) + expense.amount;
    }
    return BudgetSummary(
      totalSpent: total,
      budgetLimit: budgetLimit,
      categoryTotals: totals,
    );
  }
}

/// Supported display currencies.
enum CurrencyOption {
  inr('INR', '₹', 'Indian Rupee'),
  usd('USD', r'$', 'US Dollar'),
  eur('EUR', '€', 'Euro'),
  gbp('GBP', '£', 'British Pound'),
  jpy('JPY', '¥', 'Japanese Yen');

  const CurrencyOption(this.code, this.symbol, this.name);
  final String code;
  final String symbol;
  final String name;

  String format(double amount) {
    final isWhole = amount == amount.truncateToDouble() || this == jpy;
    final formattedNumber = isWhole
        ? _groupThousands(amount.round().toString())
        : '${_groupThousands(amount.truncate().toString())}.${(amount.abs() - amount.abs().truncate()).toStringAsFixed(2).substring(2)}';
    final sign = amount < 0 ? '-' : '';
    return '$sign$symbol${formattedNumber.replaceFirst('-', '')}';
  }

  static String _groupThousands(String intPart) {
    final negative = intPart.startsWith('-');
    final digits = negative ? intPart.substring(1) : intPart;
    final buf = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      if (i > 0 && (digits.length - i) % 3 == 0) {
        buf.write(',');
      }
      buf.write(digits[i]);
    }
    return negative ? '-$buf' : buf.toString();
  }
}
