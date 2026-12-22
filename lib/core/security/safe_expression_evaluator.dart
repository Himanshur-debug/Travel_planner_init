/// Safe, zero-eval recursive-descent arithmetic expression evaluator.
///
/// Replaces legacy Rhino JavaScript evaluation (`rhino-android`) to eliminate
/// arbitrary code execution risks while supporting standard calculator syntax:
/// `+`, `-`, `*`, `/`, `×`, `÷`, `%`, decimals, unary signs, and parentheses.
class SafeExpressionEvaluator {
  static const int maxExpressionLength = 128;
  static const int maxNestingDepth = 16;

  static final RegExp _allowedChars = RegExp(r'^[0-9+\-*/×÷().%\s]+$');

  /// Evaluates [expression] safely and returns a finite [double].
  /// Throws [FormatException] on invalid syntax, injection attempts,
  /// excessive length/depth, or division by zero.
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
    if (result.isNaN || result.isInfinite) {
      throw const FormatException('Result is undefined or out of range.');
    }
    return result;
  }

  /// Formats a numeric result cleanly, suppressing binary floating-point noise
  /// (e.g. `0.1 + 0.2` -> `"0.3"`).
  String formatResult(double value) {
    if (value.isNaN || value.isInfinite) {
      return 'Error';
    }
    final normalized = value.abs() < 1e-12 ? 0.0 : value;
    final rounded = double.parse(normalized.toStringAsPrecision(12));
    if (rounded == rounded.truncateToDouble() && rounded.abs() < 1e12) {
      return rounded.truncate().toString();
    }
    return rounded.toString();
  }
}

class _Parser {
  _Parser(this._input);

  final String _input;
  int position = 0;
  int _depth = 0;

  bool get isAtEnd => position >= _input.length;
  String get current => _input[position];

  // expression := term (('+' | '-') term)*
  double parseExpression() {
    var value = _parseTerm();
    while (!isAtEnd && (current == '+' || current == '-')) {
      final op = current;
      position++;
      final right = _parseTerm();
      value = op == '+' ? value + right : value - right;
    }
    return value;
  }

  // term := unary (('*' | '/') unary)*
  double _parseTerm() {
    var value = _parseUnary();
    while (!isAtEnd && (current == '*' || current == '/')) {
      final op = current;
      position++;
      final right = _parseUnary();
      if (op == '/') {
        if (right == 0) {
          throw const FormatException('Division by zero is not allowed.');
        }
        value /= right;
      } else {
        value *= right;
      }
    }
    return value;
  }

  // unary := ('+' | '-') unary | postfix
  double _parseUnary() {
    if (!isAtEnd && (current == '+' || current == '-')) {
      final op = current;
      position++;
      final inner = _parseUnary();
      return op == '-' ? -inner : inner;
    }
    return _parsePostfix();
  }

  // postfix := primary ('%')*
  double _parsePostfix() {
    var value = _parsePrimary();
    while (!isAtEnd && current == '%') {
      position++;
      value /= 100.0;
    }
    return value;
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
          throw FormatException('Multiple decimal points at position $position.');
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
