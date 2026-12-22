import 'package:flutter_test/flutter_test.dart';
import 'package:travel_go/core/security/safe_expression_evaluator.dart';

void main() {
  late SafeExpressionEvaluator evaluator;

  setUp(() {
    evaluator = SafeExpressionEvaluator();
  });

  group('SafeExpressionEvaluator arithmetic accuracy', () {
    test('respects operator precedence, parentheses, and implicit multiplication', () {
      expect(evaluator.evaluate('10+20×3'), closeTo(70, 1e-9));
      expect(evaluator.evaluate('(10+20)×3'), closeTo(90, 1e-9));
      expect(evaluator.evaluate('100÷4+15'), closeTo(40, 1e-9));
      expect(evaluator.evaluate('2*(3+(4*5))'), closeTo(46, 1e-9));
      expect(evaluator.evaluate('2(3+4)'), closeTo(14, 1e-9));
    });

    test('handles decimals, unary signs, and intuitive additive percentages', () {
      expect(evaluator.formatResult(evaluator.evaluate('0.1+0.2')), '0.3');
      expect(evaluator.evaluate('-50+125.5'), closeTo(75.5, 1e-9));
      expect(evaluator.evaluate('200*18%'), closeTo(36, 1e-9));
      expect(evaluator.evaluate('1850+18%'), closeTo(2183, 1e-9));
      expect(evaluator.evaluate('1000-10%'), closeTo(900, 1e-9));
      expect(evaluator.evaluate('50%'), closeTo(0.5, 1e-9));
    });

    test('formats integer and floating results cleanly for round-trip evaluation', () {
      expect(evaluator.formatResult(2090.0), '2090');
      expect(evaluator.formatResult(12.75), '12.75');
      expect(evaluator.formatResult(-0.0), '0');
      expect(evaluator.formatResult(double.nan), 'Error');

      // Very small decimals never format with scientific notation ('e').
      final tiny = evaluator.formatResult(evaluator.evaluate('1/1000000'));
      expect(tiny.contains('e'), isFalse);
      expect(evaluator.evaluate('$tiny+1'), closeTo(1.000001, 1e-9));
    });
  });

  group('SafeExpressionEvaluator security hardening', () {
    test('rejects code injection and arbitrary script payloads', () {
      const payloads = <String>[
        'java.lang.Runtime.getRuntime().exec("id")',
        'alert(1)',
        '1+1; process.exit(1)',
        'eval("2+2")',
        'Math.pow(2, 100)',
        'constructor.constructor("return this")()',
      ];
      for (final payload in payloads) {
        expect(
          () => evaluator.evaluate(payload),
          throwsFormatException,
          reason: 'Payload should be rejected: $payload',
        );
      }
    });

    test('rejects division by zero, overflow, malformed syntax, and DoS inputs', () {
      expect(() => evaluator.evaluate(''), throwsFormatException);
      expect(() => evaluator.evaluate('10/0'), throwsFormatException);
      expect(() => evaluator.evaluate('10÷(5-5)'), throwsFormatException);
      expect(() => evaluator.evaluate('(1+2'), throwsFormatException);
      expect(() => evaluator.evaluate('1..2+3'), throwsFormatException);
      expect(() => evaluator.evaluate('999999999*999999999'), throwsFormatException);

      // Excessive nesting depth (> 16)
      final deep = '${'(' * 20}1${')' * 20}';
      expect(() => evaluator.evaluate(deep), throwsFormatException);

      // Excessive expression length (> 128)
      final tooLong = '${List<String>.filled(80, '1+').join()}1';
      expect(() => evaluator.evaluate(tooLong), throwsFormatException);
    });
  });
}
