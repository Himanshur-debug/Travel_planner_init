/// Safe, zero-eval recursive-descent arithmetic expression evaluator.
///
/// Replaces legacy Rhino JavaScript evaluation (`rhino-android`) to eliminate
/// arbitrary code execution risks while supporting standard calculator syntax:
/// `+`, `-`, `*`, `/`, `×`, `÷`, `%` (including intuitive `A + B%` / `A - B%`
/// additive percentages), implicit multiplication (`2(3+4)`), decimals,
/// unary signs, and parentheses.
class SafeExpressionEvaluator {
  static const int maxExpressionLength = 128;
  static const int maxNestingDepth = 16;

  /// Upper magnitude bound ensuring formatted results never switch to
  /// scientific notation (`e+`) that would fail round-trip parsing.
  static const double maxMagnitude = 1e12;

  static final RegExp _allowedChars = RegExp(r'^[0-9+\-*/×÷().%\s]+$');

  /// Evaluates [expression] safely and returns a finite, bounded [double].
  /// Throws [FormatException] on invalid syntax, injection attempts,
  /// excessive length/depth, overflow, or division by zero.
  double evaluate(String expression) {
    final trimmed = expression.trim();
    if (trimmed.isEmpty) {
      throw const FormatException('Expression cannot be empty.');
    }
    if (trimmed.length > maxExpressionLength) {
      throw const FormatException('Expression exceeds maximum allowed length.');
    }
    if (!_allowedChars.hasMatch(trimmed)) {
      throw const FormatException('Expression contains disallowed characters.');
    }

    final normalized = trimmed
        .replaceAll('×', '*')
        .replaceAll('÷', '/')
        .replaceAll(RegExp(r'\s+'), '');

    final parser = _Parser(normalized);
    final result = parser.parseExpression();

    if (!parser.isAtEnd) {
      throw FormatException(
        'Unexpected token "${parser.current}" at position ${parser.position}.',
      );
    }
    if (!result.isFinite || result.abs() >= maxMagnitude) {
      throw const FormatException('Result is undefined or out of range.');
    }
    return result;
  }

  /// Formats a numeric result cleanly without scientific notation, suppressing
  /// binary floating-point noise (e.g. `0.1 + 0.2` -> `"0.3"`).
  String formatResult(double value) {
    if (!value.isFinite || value.abs() >= maxMagnitude) {
      return 'Error';
    }
    final normalized = value.abs() < 1e-9 ? 0.0 : value;
    final rounded = double.parse(normalized.toStringAsPrecision(12));
    if (rounded == rounded.truncateToDouble()) {
      return rounded.truncate().toString();
    }
    // Use fixed-point formatting and strip trailing zeros so scientific
    // notation (e.g. `1e-7`) is never emitted into the calculator buffer.
    final fixed = rounded.toStringAsFixed(8);
    return fixed.replaceFirst(RegExp(r'\.?0+$'), '');
  }
}

class _TermResult {
  const _TermResult(this.value, {this.isBarePercent = false});
  final double value;
  final bool isBarePercent;
}

class _Parser {
  _Parser(this._input);

  final String _input;
  int position = 0;
  int _depth = 0;

  bool get isAtEnd => position >= _input.length;
  String get current => _input[position];

  // expression := term (('+' | '-') term)*
  // Supports intuitive travel-tax percentages: `1850 + 18%` => `1850 + (1850 * 0.18)`.
  double parseExpression() {
    var value = _parseTerm().value;
    while (!isAtEnd && (current == '+' || current == '-')) {
      final op = current;
      position++;
      final right = _parseTerm();
      final delta = right.isBarePercent ? value * right.value : right.value;
      value = op == '+' ? value + delta : value - delta;
    }
    return value;
  }

  // term := unary (('*' | '/' | implicit '(') unary)*
  _TermResult _parseTerm() {
    final first = _parseUnary();
    var value = first.value;
    var barePercent = first.isBarePercent;

    while (!isAtEnd && (current == '*' || current == '/' || current == '(')) {
      barePercent = false;
      final op = current == '(' ? '*' : current;
      if (current == '*' || current == '/') {
        position++;
      }
      final right = _parseUnary().value;
      if (op == '/') {
        if (right == 0) {
          throw const FormatException('Division by zero is not allowed.');
        }
        value /= right;
      } else {
        value *= right;
      }
    }
    return _TermResult(value, isBarePercent: barePercent);
  }

  // unary := ('+' | '-') unary | postfix
  _TermResult _parseUnary() {
    if (!isAtEnd && (current == '+' || current == '-')) {
      final op = current;
      position++;
      final inner = _parseUnary();
      return _TermResult(
        op == '-' ? -inner.value : inner.value,
        isBarePercent: inner.isBarePercent,
      );
    }
    return _parsePostfix();
  }

  // postfix := primary ('%')*
  _TermResult _parsePostfix() {
    var value = _parsePrimary();
    var hasPercent = false;
    while (!isAtEnd && current == '%') {
      position++;
      value /= 100.0;
      hasPercent = true;
    }
    return _TermResult(value, isBarePercent: hasPercent);
  }

  // primary := number | '(' expression ')'
  double _parsePrimary() {
    if (isAtEnd) {
      throw const FormatException('Unexpected end of expression.');
    }

    if (current == '(') {
      _depth++;
      if (_depth > SafeExpressionEvaluator.maxNestingDepth) {
        throw const FormatException('Expression nesting is too deep.');
      }
      position++;
      final value = parseExpression();
      if (isAtEnd || current != ')') {
        throw const FormatException('Missing closing parenthesis.');
      }
      position++;
      _depth--;
      return value;
    }

    return _parseNumber();
  }

  double _parseNumber() {
    final start = position;
    var hasDot = false;

    while (!isAtEnd) {
      final ch = current;
      final isDigit = ch.codeUnitAt(0) >= 48 && ch.codeUnitAt(0) <= 57;
      if (isDigit) {
        position++;
      } else if (ch == '.') {
        if (hasDot) {
          throw FormatException(
            'Multiple decimal points at position $position.',
          );
        }
        hasDot = true;
        position++;
      } else {
        break;
      }
    }

    if (position == start) {
      throw FormatException('Expected number at position $position.');
    }
    final token = _input.substring(start, position);
    if (token == '.') {
      throw const FormatException('Invalid standalone decimal point.');
    }
    return double.parse(token);
  }
}
