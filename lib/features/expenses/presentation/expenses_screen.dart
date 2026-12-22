import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/animations/motion.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/security/input_validator.dart';
import '../../../core/theme/app_theme.dart';
import '../../settings/presentation/settings_controller.dart';
import '../domain/travel_expense.dart';
import 'expenses_controller.dart';

/// Travel Budget Tracker & Protected Calculator (upgrades legacy ExpensCalcu).
class ExpensesScreen extends ConsumerStatefulWidget {
  const ExpensesScreen({super.key, this.initialTab = 0});

  /// 0 = Budget & Expenses, 1 = Calculator
  final int initialTab;

  @override
  ConsumerState<ExpensesScreen> createState() => _ExpensesScreenState();
}

class _ExpensesScreenState extends ConsumerState<ExpensesScreen> {
  late int _subTab;

  // Protected Calculator state
  String _expression = '1450+320×2';
  String _result = '2090';
  String? _calcError;
  bool _justEvaluated = false;
  final List<String> _history = <String>['2400 ÷ 3 = 800', '1850 + 18% = 2183'];

  static const Set<String> _binaryOps = <String>{'+', '-', '×', '÷', '*', '/'};

  @override
  void initState() {
    super.initState();
    _subTab = widget.initialTab;
    _recomputeLivePreview();
  }

  void _recomputeLivePreview() {
    if (_expression.trim().isEmpty) {
      _result = '0';
      _calcError = null;
      return;
    }
    final evaluator = ref.read(safeExpressionEvaluatorProvider);
    try {
      final val = evaluator.evaluate(_expression);
      _result = evaluator.formatResult(val);
      _calcError = null;
    } on FormatException {
      _calcError = null;
    }
  }

  String _nextParenToken() {
    var openCount = 0;
    for (var i = 0; i < _expression.length; i++) {
      if (_expression[i] == '(') openCount++;
      if (_expression[i] == ')') openCount--;
    }
    if (openCount <= 0 || _expression.isEmpty) {
      return '(';
    }
    final last = _expression[_expression.length - 1];
    if (_binaryOps.contains(last) || last == '(') {
      return '(';
    }
    return ')';
  }

  void _onCalcKey(String key) {
    final evaluator = ref.read(safeExpressionEvaluatorProvider);
    setState(() {
      _calcError = null;
      if (key == 'C') {
        _expression = '';
        _result = '0';
        _justEvaluated = false;
        return;
      }
      if (key == '⌫') {
        _justEvaluated = false;
        if (_expression.isNotEmpty) {
          _expression = _expression.substring(0, _expression.length - 1);
        }
        _recomputeLivePreview();
        return;
      }
      if (key == '( )') {
        if (_justEvaluated) {
          _expression = '';
          _justEvaluated = false;
        }
        if (_expression.length < 64) {
          _expression += _nextParenToken();
          _recomputeLivePreview();
        }
        return;
      }
      if (key == '=') {
        try {
          final val = evaluator.evaluate(_expression);
          final formatted = evaluator.formatResult(val);
          if (_expression.isNotEmpty) {
            _history.insert(0, '$_expression = $formatted');
            if (_history.length > 5) _history.removeLast();
          }
          _result = formatted;
          _expression = formatted;
          _justEvaluated = true;
        } on FormatException catch (e) {
          _calcError = e.message;
        }
        return;
      }

      final isDigitOrDot =
          RegExp(r'^[0-9.]$').hasMatch(key);
      if (_justEvaluated && isDigitOrDot) {
        _expression = key == '.' ? '0.' : key;
        _justEvaluated = false;
        _recomputeLivePreview();
        return;
      }

      _justEvaluated = false;
      if (_expression.length < 64) {
        _expression += key;
        _recomputeLivePreview();
      }
    });
  }

  String _spokenLabelForCalcKey(String key) {
    switch (key) {
      case 'C':
        return 'Clear expression';
      case '( )':
        return 'Parentheses';
      case '%':
        return 'Percent';
      case '÷':
        return 'Divide';
      case '×':
        return 'Multiply';
      case '-':
        return 'Subtract';
      case '+':
        return 'Add';
      case '=':
        return 'Equals';
      case '⌫':
        return 'Backspace';
      case '.':
        return 'Decimal point';
      default:
        return key;
    }
  }

  Future<void> _showBudgetDialog(double currentLimit, CurrencyOption currency) async {
    final controller = TextEditingController(text: currentLimit.round().toString());
    final formKey = GlobalKey<FormState>();

    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog.adaptive(
        title: const Text('Update Trip Budget'),
        content: Form(
          key: formKey,
          child: TextFormField(
            controller: controller,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              labelText: 'Budget Limit (${currency.code})',
              prefixText: '${currency.symbol} ',
            ),
            validator: InputValidator.validateAmount,
          ),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () async {
              if (!(formKey.currentState?.validate() ?? false)) return;
              final parsed = double.parse(controller.text.replaceAll(',', '').trim());
              await ref
                  .read(expensesControllerProvider.notifier)
                  .updateBudgetLimit(parsed);
              if (ctx.mounted) Navigator.of(ctx).pop();
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
    controller.dispose();
  }

  Future<void> showAddExpenseSheet({double? prefilledAmount}) async {
    final titleCtrl = TextEditingController();
    final amountCtrl = TextEditingController(
      text: prefilledAmount != null && prefilledAmount > 0
          ? prefilledAmount.toStringAsFixed(
              prefilledAmount == prefilledAmount.truncateToDouble() ? 0 : 2,
            )
          : '',
    );
    final cityCtrl = TextEditingController();
    final remarksCtrl = TextEditingController();
    var category = ExpenseCategory.food;
    var saving = false;
    final formKey = GlobalKey<FormState>();
    final currency = ref.read(settingsControllerProvider).currency;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            return Padding(
              padding: EdgeInsets.fromLTRB(
                20,
                4,
                20,
                MediaQuery.of(ctx).viewInsets.bottom + 24,
              ),
              child: Form(
                key: formKey,
                child: SingleChildScrollView(
                  keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      Text(
                        'Log Travel Expense',
                        style: Theme.of(ctx).textTheme.titleLarge,
                      ),
                      const SizedBox(height: 14),
                      TextFormField(
                        key: const Key('expense_title_field'),
                        controller: titleCtrl,
                        textInputAction: TextInputAction.next,
                        decoration: const InputDecoration(
                          labelText: 'Description',
                          hintText: 'e.g., Airport Metro & Dinner',
                          prefixIcon: Icon(Icons.receipt_long_outlined),
                        ),
                        validator: InputValidator.validateExpenseDescription,
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: TextFormField(
                              key: const Key('expense_amount_field'),
                              controller: amountCtrl,
                              textInputAction: TextInputAction.next,
                              keyboardType: const TextInputType.numberWithOptions(
                                decimal: true,
                              ),
                              decoration: InputDecoration(
                                labelText: 'Amount (${currency.code})',
                                prefixText: '${currency.symbol} ',
                              ),
                              validator: InputValidator.validateAmount,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: TextFormField(
                              controller: cityCtrl,
                              textInputAction: TextInputAction.next,
                              decoration: const InputDecoration(
                                labelText: 'City',
                                hintText: 'e.g., Kyoto',
                                prefixIcon: Icon(Icons.place_outlined),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Text(
                        'Category',
                        style: Theme.of(ctx).textTheme.labelMedium,
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: ExpenseCategory.values.map((cat) {
                          final selected = cat == category;
                          return ChoiceChip(
                            showCheckmark: false,
                            avatar: Icon(
                              cat.icon,
                              size: 15,
                              color: selected ? Colors.white : cat.color,
                            ),
                            label: Text(cat.label),
                            selected: selected,
                            selectedColor: cat.color,
                            labelStyle: TextStyle(
                              fontFamily: 'Ubuntu',
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: selected
                                  ? Colors.white
                                  : Theme.of(ctx).colorScheme.onSurface,
                            ),
                            onSelected: (_) =>
                                setSheetState(() => category = cat),
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: remarksCtrl,
                        textInputAction: TextInputAction.done,
                        decoration: const InputDecoration(
                          labelText: 'Remarks (optional)',
                          hintText: 'Split with group, paid via card...',
                          prefixIcon: Icon(Icons.notes_rounded),
                        ),
                      ),
                      const SizedBox(height: 18),
                      FilledButton.icon(
                        key: const Key('expense_submit_button'),
                        onPressed: saving
                            ? null
                            : () async {
                                if (!(formKey.currentState?.validate() ?? false)) {
                                  return;
                                }
                                setSheetState(() => saving = true);
                                try {
                                  final amount = double.parse(
                                    amountCtrl.text.replaceAll(',', '').trim(),
                                  );
                                  await ref
                                      .read(expensesControllerProvider.notifier)
                                      .addExpense(
                                        title: titleCtrl.text,
                                        category: category,
                                        amount: amount,
                                        city: cityCtrl.text,
                                        remarks: remarksCtrl.text,
                                      );
                                  if (ctx.mounted) {
                                    Navigator.of(ctx).pop();
                                    setState(() => _subTab = 0);
                                  }
                                } finally {
                                  if (ctx.mounted) {
                                    setSheetState(() => saving = false);
                                  }
                                }
                              },
                        icon: saving
                            ? SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Theme.of(ctx).colorScheme.onPrimary,
                                ),
                              )
                            : const Icon(Icons.check_rounded),
                        label: const Text('Save Expense'),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );

    titleCtrl.dispose();
    amountCtrl.dispose();
    cityCtrl.dispose();
    remarksCtrl.dispose();
  }

  Future<void> _deleteExpenseWithUndo(TravelExpense exp) async {
    final removed = await ref
        .read(expensesControllerProvider.notifier)
        .deleteExpense(exp.id);
    if (removed != null && mounted) {
      ScaffoldMessenger.of(context).clearSnackBars();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Removed "${removed.title}"'),
          action: SnackBarAction(
            label: 'Undo',
            onPressed: () {
              ref
                  .read(expensesControllerProvider.notifier)
                  .restoreExpense(removed);
            },
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final expensesState = ref.watch(expensesControllerProvider);
    final currency = ref.watch(settingsControllerProvider).currency;
    final theme = Theme.of(context);
    final reduceMotion = MediaQuery.disableAnimationsOf(context);

    return Column(
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 10),
          child: Row(
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text('Trip Finances', style: theme.textTheme.headlineMedium),
                    Text(
                      'Budget tracker & smart trip calculator',
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              FilledButton.tonalIcon(
                onPressed: () => showAddExpenseSheet(),
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('Add'),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18),
          child: Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: theme.colorScheme.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: theme.colorScheme.outline),
            ),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: _SubTabPill(
                    key: const Key('expenses_tab_budget'),
                    icon: Icons.pie_chart_outline_rounded,
                    label: 'Trip Budget',
                    selected: _subTab == 0,
                    onTap: () => setState(() => _subTab = 0),
                  ),
                ),
                Expanded(
                  child: _SubTabPill(
                    key: const Key('expenses_tab_calculator'),
                    icon: Icons.calculate_outlined,
                    label: 'Calculator',
                    selected: _subTab == 1,
                    onTap: () => setState(() => _subTab = 1),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Expanded(
          child: AnimatedSwitcher(
            duration: reduceMotion
                ? Duration.zero
                : const Duration(milliseconds: 280),
            switchInCurve: Curves.easeOutCubic,
            switchOutCurve: Curves.easeInCubic,
            child: _subTab == 0
                ? _buildBudgetDashboard(expensesState, currency, theme)
                : _buildSafeCalculator(currency, theme),
          ),
        ),
      ],
    );
  }

  Widget _buildBudgetDashboard(
    ExpensesState expensesState,
    CurrencyOption currency,
    ThemeData theme,
  ) {
    final summary = expensesState.summary;
    final segments = summary.categoryTotals.entries
        .map(
          (e) => DonutSegment(
            label: e.key.label,
            value: e.value,
            color: e.key.color,
          ),
        )
        .toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final bottomClearance = MediaQuery.paddingOf(context).bottom + 116;

    return ListView(
      key: const ValueKey<String>('budget_view'),
      physics: const BouncingScrollPhysics(
        parent: AlwaysScrollableScrollPhysics(),
      ),
      padding: EdgeInsets.fromLTRB(18, 2, 18, bottomClearance),
      children: <Widget>[
        StaggeredEntrance(
          index: 0,
          child: TopographicHeroBackdrop(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          'Total Trip Spend',
                          style: TextStyle(
                            fontFamily: 'Ubuntu',
                            fontSize: 13,
                            color: Colors.white.withValues(alpha: 0.8),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          currency.format(summary.totalSpent),
                          style: const TextStyle(
                            fontFamily: 'Ubuntu',
                            fontSize: 28,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.5,
                            color: Colors.white,
                            fontFeatures: <FontFeature>[
                              FontFeature.tabularFigures(),
                            ],
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          summary.isOverBudget
                              ? 'Over budget by ${currency.format(summary.remaining.abs())}'
                              : '${currency.format(summary.remaining)} remaining of ${currency.format(summary.budgetLimit)}',
                          style: TextStyle(
                            fontFamily: 'Ubuntu',
                            fontSize: 12.5,
                            fontWeight: FontWeight.w500,
                            color: summary.isOverBudget
                                ? const Color(0xFFFFB4A2)
                                : Colors.white.withValues(alpha: 0.88),
                          ),
                        ),
                        const SizedBox(height: 10),
                        Semantics(
                          button: true,
                          label: 'Edit trip budget cap',
                          excludeSemantics: true,
                          child: Material(
                            color: Colors.white.withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(12),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(12),
                              onTap: () => _showBudgetDialog(
                                summary.budgetLimit,
                                currency,
                              ),
                              child: Container(
                                constraints: const BoxConstraints(minHeight: 44),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 10,
                                ),
                                child: const Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: <Widget>[
                                    Icon(
                                      Icons.tune_rounded,
                                      size: 15,
                                      color: Colors.white,
                                    ),
                                    SizedBox(width: 6),
                                    Flexible(
                                      child: Text(
                                        'Edit Budget Cap',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontFamily: 'Ubuntu',
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w600,
                                          color: Colors.white,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  AnimatedBudgetRing(
                    progress: summary.progressRatio,
                    centerLabel: '${summary.usedPercent}%',
                    centerSublabel: 'used',
                    isOverBudget: summary.isOverBudget,
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 14),
        StaggeredEntrance(
          index: 1,
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    'Spending Breakdown',
                    style: theme.textTheme.titleMedium,
                  ),
                  const SizedBox(height: 14),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: <Widget>[
                      AnimatedExpenseDonut(
                        segments: segments,
                        centerTitle: '${expensesState.expenses.length}',
                        centerSubtitle: 'entries',
                        size: 120,
                      ),
                      const SizedBox(width: 18),
                      Expanded(
                        child: segments.isEmpty
                            ? Text(
                                'No expenses logged yet. Add your first trip expense to see a category breakdown.',
                                style: theme.textTheme.bodySmall,
                              )
                            : Column(
                                children: segments.map((seg) {
                                  final pct = summary.totalSpent <= 0
                                      ? 0
                                      : ((seg.value / summary.totalSpent) * 100)
                                          .round();
                                  return Padding(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 3.5,
                                    ),
                                    child: Row(
                                      children: <Widget>[
                                        Container(
                                          width: 10,
                                          height: 10,
                                          decoration: BoxDecoration(
                                            color: seg.color,
                                            shape: BoxShape.circle,
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Text(
                                            seg.label,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: theme.textTheme.bodySmall
                                                ?.copyWith(
                                              color:
                                                  theme.colorScheme.onSurface,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ),
                                        Text(
                                          '${currency.format(seg.value)} ($pct%)',
                                          style: theme.textTheme.labelSmall
                                              ?.copyWith(
                                            fontFeatures: const <FontFeature>[
                                              FontFeature.tabularFigures(),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                  );
                                }).toList(),
                              ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: <Widget>[
            Flexible(
              child: Text(
                'Recent Expenses',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleMedium,
              ),
            ),
            if (expensesState.expenses.isNotEmpty) ...<Widget>[
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  'Swipe or tap trash',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.right,
                  style: theme.textTheme.labelSmall,
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 10),
        if (expensesState.expenses.isEmpty)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                children: <Widget>[
                  Icon(
                    Icons.receipt_long_outlined,
                    size: 42,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'No expenses recorded yet',
                    style: theme.textTheme.titleMedium,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Log stays, transport, or meals to track your trip budget in real time.',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodySmall,
                  ),
                  const SizedBox(height: 14),
                  FilledButton.icon(
                    onPressed: () => showAddExpenseSheet(),
                    icon: const Icon(Icons.add_rounded, size: 18),
                    label: const Text('Add First Expense'),
                  ),
                ],
              ),
            ),
          )
        else
          ...expensesState.expenses.asMap().entries.map((entry) {
            final idx = entry.key;
            final exp = entry.value;
            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: StaggeredEntrance(
                index: idx + 2,
                child: Dismissible(
                  key: ValueKey<String>(exp.id),
                  direction: DismissDirection.endToStart,
                  background: Container(
                    alignment: Alignment.centerRight,
                    padding: const EdgeInsets.only(right: 20),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.error,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: const Icon(
                      Icons.delete_outline_rounded,
                      color: Colors.white,
                    ),
                  ),
                  onDismissed: (_) => _deleteExpenseWithUndo(exp),
                  child: Card(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(14, 12, 6, 12),
                      child: Row(
                        children: <Widget>[
                          Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              color: exp.category.color.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Icon(
                              exp.category.icon,
                              color: exp.category.color,
                              size: 22,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  exp.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.titleSmall,
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${exp.category.label}${exp.city.isNotEmpty ? ' • ${exp.city}' : ''} • ${DateFormat('MMM d').format(exp.date)}',
                                  style: theme.textTheme.labelSmall,
                                ),
                                if (exp.remarks.isNotEmpty) ...<Widget>[
                                  const SizedBox(height: 2),
                                  Text(
                                    exp.remarks,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: theme.textTheme.bodySmall,
                                  ),
                                ],
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            currency.format(exp.amount),
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                              fontFeatures: const <FontFeature>[
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                          IconButton(
                            tooltip: 'Delete ${exp.title}',
                            icon: Icon(
                              Icons.delete_outline_rounded,
                              size: 19,
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                            onPressed: () => _deleteExpenseWithUndo(exp),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            );
          }),
      ],
    );
  }

  Widget _buildSafeCalculator(CurrencyOption currency, ThemeData theme) {
    final parsedResult = double.tryParse(_result);
    const keys = <List<String>>[
      <String>['C', '( )', '%', '÷'],
      <String>['7', '8', '9', '×'],
      <String>['4', '5', '6', '-'],
      <String>['1', '2', '3', '+'],
      <String>['0', '.', '⌫', '='],
    ];
    final bottomClearance = MediaQuery.paddingOf(context).bottom + 116;

    return ListView(
      key: const ValueKey<String>('calculator_view'),
      padding: EdgeInsets.fromLTRB(18, 2, 18, bottomClearance),
      children: <Widget>[
        Card(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Flexible(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.alpineSage.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            Icon(
                              Icons.verified_user_rounded,
                              size: 13,
                              color: AppColors.alpineSage,
                            ),
                            SizedBox(width: 4),
                            Flexible(
                              child: Text(
                                'Protected Calculator',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontFamily: 'Ubuntu',
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.alpineSage,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (_history.isNotEmpty) ...<Widget>[
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          _history.first,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.right,
                          style: theme.textTheme.labelSmall,
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 16),
                Text(
                  _expression.isEmpty ? '0' : _expression,
                  key: const Key('calc_expression_text'),
                  textAlign: TextAlign.right,
                  style: theme.textTheme.headlineSmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                    fontFeatures: const <FontFeature>[
                      FontFeature.tabularFigures(),
                    ],
                  ),
                ),
                const SizedBox(height: 6),
                Semantics(
                  liveRegion: true,
                  child: Text(
                    _calcError ?? '= $_result',
                    key: const Key('calc_result_text'),
                    textAlign: TextAlign.right,
                    style: theme.textTheme.displaySmall?.copyWith(
                      color: _calcError != null
                          ? theme.colorScheme.error
                          : theme.colorScheme.primary,
                      fontSize: _calcError != null ? 16 : 32,
                      fontFeatures: const <FontFeature>[
                        FontFeature.tabularFigures(),
                      ],
                    ),
                  ),
                ),
                if (parsedResult != null && parsedResult > 0) ...<Widget>[
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.tonalIcon(
                      onPressed: () =>
                          showAddExpenseSheet(prefilledAmount: parsedResult),
                      icon: const Icon(Icons.add_card_rounded, size: 18),
                      label: Text(
                        'Log ${currency.format(parsedResult)} as Trip Expense',
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        ...keys.map((row) {
          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Row(
              children: row.asMap().entries.map((entry) {
                final label = entry.value;
                final isOperator =
                    const <String>{'÷', '×', '-', '+'}.contains(label);
                final isEquals = label == '=';
                final isAction =
                    const <String>{'C', '( )', '%', '⌫'}.contains(label);

                Color bg = theme.colorScheme.surface;
                Color fg = theme.colorScheme.onSurface;
                if (isEquals) {
                  bg = AppColors.sunsetCoral;
                  fg = Colors.white;
                } else if (isOperator) {
                  bg = theme.colorScheme.primary;
                  fg = theme.colorScheme.onPrimary;
                } else if (isAction) {
                  bg = theme.colorScheme.surfaceContainerHighest;
                  fg = theme.colorScheme.primary;
                }

                return Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(
                      right: entry.key < row.length - 1 ? 10 : 0,
                    ),
                    child: ScaleBounceTap(
                      pressedScale: 0.93,
                      semanticLabel: _spokenLabelForCalcKey(label),
                      excludeSemantics: true,
                      onTap: () => _onCalcKey(label),
                      child: Container(
                        key: Key('calc_key_$label'),
                        height: 58,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: bg,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: isEquals || isOperator
                                ? Colors.transparent
                                : theme.colorScheme.outline,
                          ),
                        ),
                        child: label == '⌫'
                            ? Icon(
                                Icons.backspace_outlined,
                                size: 22,
                                color: fg,
                              )
                            : Text(
                                label,
                                style: TextStyle(
                                  fontFamily: 'Ubuntu',
                                  fontSize: 20,
                                  fontWeight: FontWeight.w700,
                                  color: fg,
                                ),
                              ),
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          );
        }),
      ],
    );
  }
}

class _SubTabPill extends StatelessWidget {
  const _SubTabPill({
    super.key,
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      excludeSemantics: true,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: AnimatedContainer(
            duration: reduceMotion
                ? Duration.zero
                : const Duration(milliseconds: 220),
            constraints: const BoxConstraints(minHeight: 44),
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
            decoration: BoxDecoration(
              color: selected ? theme.colorScheme.primary : Colors.transparent,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                Icon(
                  icon,
                  size: 17,
                  color: selected
                      ? theme.colorScheme.onPrimary
                      : theme.colorScheme.onSurfaceVariant,
                ),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: 'Ubuntu',
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: selected
                          ? theme.colorScheme.onPrimary
                          : theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
