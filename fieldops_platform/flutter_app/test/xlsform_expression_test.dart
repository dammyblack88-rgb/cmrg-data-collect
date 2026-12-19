import 'dart:convert';
import 'dart:io';

import 'package:cmrg_data_collect/data/xlsform_expression.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late List<Map<String, Object?>> sharedVectors;
  late List<String> unsupportedExpressions;

  setUpAll(() async {
    final fixture = File(
      '../shared_fixtures/questionnaire_expression_vectors.json',
    );
    final data = jsonDecode(await fixture.readAsString()) as Map;
    sharedVectors = (data['vectors'] as List)
        .cast<Map>()
        .map((vector) => Map<String, Object?>.from(vector))
        .toList();
    unsupportedExpressions = (data['unsupported_expressions'] as List)
        .cast<String>();
  });

  group('XLSForm expression evaluator', () {
    test('matches shared questionnaire expression vectors', () {
      for (final vector in sharedVectors) {
        expect(
          evaluateXlsFormExpression(
            vector['expression']! as String,
            Map<String, Object?>.from(vector['answers']! as Map),
            currentValue: vector['current_value'],
            position: vector['position'] as int? ?? 1,
          ),
          vector['expected'],
          reason: vector['name']! as String,
        );
      }
    });

    test(
      'resolves variables, current value, boolean and numeric operators',
      () {
        final answers = {
          'age': '20',
          'selected': ['north', 'west'],
        };

        expect(evaluateXlsFormExpression(r'${age} + 2 * 3', answers), 26);
        expect(
          evaluateXlsFormExpression(
            '. >= 18 and position() = 2',
            answers,
            currentValue: 20,
            position: 2,
          ),
          isTrue,
        );
        expect(
          evaluateXlsFormExpression('true() and not(false())', answers),
          isTrue,
        );
        expect(evaluateXlsFormExpression('if(true, 1, 0)', answers), 1);
        expect(evaluateXlsFormExpression('false or true', answers), isTrue);
        expect(
          evaluateXlsFormExpression(
            r"selected(${selected}, 'west') or ${age} < 18",
            answers,
          ),
          isTrue,
        );
        expect(evaluateXlsFormExpression('position', answers, position: 3), 3);
        expect(evaluateXlsFormExpression('10 div 2 + 5 mod 3', answers), 7);
      },
    );

    test('supports selection, collection, numeric and string functions', () {
      final answers = {
        'choices': ['first', 'second'],
        'amount': '2.345',
      };

      expect(
        evaluateXlsFormExpression(r"selected-at(${choices}, 2)", answers),
        'second',
      );
      expect(evaluateXlsFormExpression("count('a b c')", answers), 3);
      expect(
        evaluateXlsFormExpression(r"coalesce(${missing}, 'fallback')", answers),
        'fallback',
      );
      expect(
        evaluateXlsFormExpression("concat('a', 'b', 'c')", answers),
        'abc',
      );
      expect(
        evaluateXlsFormExpression("number('2.5') * int('3.9')", answers),
        7.5,
      );
      expect(evaluateXlsFormExpression('round(2.345, 2)', answers), 2.35);
      expect(
        evaluateXlsFormExpression('floor(2.9) + ceiling(1.1)', answers),
        4,
      );
      expect(
        evaluateXlsFormExpression('abs(-4) + min(3, 5) + max(3, 5)', answers),
        12,
      );
      expect(
        evaluateXlsFormExpression(
          "substring-before(lower-case('North Zone'), ' ')",
          answers,
        ),
        'north',
      );
      expect(
        evaluateXlsFormExpression(
          "string-length(normalize-space('  a   b  '))",
          answers,
        ),
        3,
      );
      expect(
        evaluateXlsFormExpression("contains('north', 'or')", answers),
        isTrue,
      );
      expect(
        evaluateXlsFormExpression("starts-with('north', 'no')", answers),
        isTrue,
      );
      expect(
        evaluateXlsFormExpression("ends-with('north', 'th')", answers),
        isTrue,
      );
      expect(
        evaluateXlsFormExpression("substring('abcdef', 2, 3)", answers),
        'bcd',
      );
      expect(
        evaluateXlsFormExpression("substring-after('a-b-c', '-')", answers),
        'b-c',
      );
    });

    test('supports basic date expressions and rejects unknown functions', () {
      final now = DateTime.utc(2026, 11, 19, 10, 29);
      expect(
        evaluateXlsFormExpression('today()', const {}, now: now),
        '2026-11-19',
      );
      expect(
        evaluateXlsFormExpression("date('2026-02-03T10:00:00Z')", const {}),
        '2026-02-03',
      );
      expect(evaluateXlsFormExpression("year('2026-02-03')", const {}), 2026);
      expect(evaluateXlsFormExpression("month('2026-02-03')", const {}), 2);
      expect(evaluateXlsFormExpression("day('2026-02-03')", const {}), 3);
      expect(
        evaluateXlsFormExpression(
          "format-date('2026-02-03', '%d/%m/%Y')",
          const {},
        ),
        '03/02/2026',
      );
      expect(isSupportedXlsFormExpression(r'${age} >= 18'), isTrue);
      expect(isSupportedXlsFormExpression("pulldata('x', 'y')"), isFalse);
      expect(
        () => evaluateXlsFormExpression("pulldata('x', 'y')", const {}),
        throwsA(isA<XlsFormExpressionException>()),
      );
    });

    test('rejects expression syntax outside the shared client subset', () {
      for (final expression in unsupportedExpressions) {
        expect(
          () => evaluateXlsFormExpression(expression, const {}),
          throwsA(isA<XlsFormExpressionException>()),
          reason: expression,
        );
      }
    });
  });
}
