import 'dart:math' as math;

class XlsFormExpressionException implements Exception {
  const XlsFormExpressionException(this.message);

  final String message;

  @override
  String toString() => message;
}

Object? evaluateXlsFormExpression(
  String expression,
  Map<String, Object?> answers, {
  Object? currentValue,
  int position = 1,
  DateTime? now,
}) {
  var source = expression.trim();
  if (source.startsWith('=')) source = source.substring(1).trim();
  if (source.isEmpty) return true;
  if (source.length > 2048) {
    throw const XlsFormExpressionException('Expression is too long.');
  }
  final references = <String, String>{};
  source = source.replaceAllMapped(RegExp(r'\$\{([^}]+)\}'), (match) {
    final path = match[1]!.trim().replaceAll('/data/', '');
    final name =
        path.split('/').where((part) => part.isNotEmpty).lastOrNull ??
        path.replaceAll('./', '');
    final placeholder = '__xls_ref_${references.length}__';
    references[placeholder] = name;
    return placeholder;
  });
  final parser = _XlsParser(
    _tokenize(source, references),
    answers,
    currentValue,
    position,
    now ?? DateTime.now().toUtc(),
  );
  return parser.parse();
}

bool xlsFormExpressionTruth(Object? value) {
  if (value is bool) return value;
  if (value == null) return false;
  if (value is num) return value != 0 && value.isFinite;
  if (value is Iterable) return value.isNotEmpty;
  if (value is Map) return value.isNotEmpty;
  if (value is String) {
    final normalized = value.trim().toLowerCase();
    return normalized.isNotEmpty && normalized != '0' && normalized != 'false';
  }
  return true;
}

bool isSupportedXlsFormExpression(String expression) {
  try {
    evaluateXlsFormExpression(expression, const {});
    return true;
  } on XlsFormExpressionException {
    return false;
  } on FormatException {
    return false;
  } on UnsupportedError {
    return false;
  }
}

List<_XlsToken> _tokenize(String source, Map<String, String> references) {
  final tokens = <_XlsToken>[];
  var index = 0;
  while (index < source.length) {
    if (source.substring(index).trim().isEmpty) break;
    final whitespace = RegExp(r'\s+').matchAsPrefix(source, index);
    if (whitespace != null) {
      index = whitespace.end;
      continue;
    }

    final remaining = source.substring(index);
    final placeholder = RegExp(r'__xls_ref_(\d+)__').matchAsPrefix(remaining);
    if (placeholder != null) {
      final key = remaining.substring(0, placeholder.end);
      tokens.add(_XlsToken('identifier', references[key] ?? key));
      index += placeholder.end;
    } else if (source[index] == '"' || source[index] == "'") {
      final quote = source[index];
      final start = index++;
      var escaped = false;
      while (index < source.length) {
        final char = source[index++];
        if (escaped) {
          escaped = false;
        } else if (char == r'\') {
          escaped = true;
        } else if (char == quote) {
          break;
        }
      }
      if (source[index - 1] != quote) {
        throw const XlsFormExpressionException('Unclosed string literal.');
      }
      tokens.add(_XlsToken('string', source.substring(start, index)));
    } else {
      final number = RegExp(r'\d+(?:\.\d+)?').matchAsPrefix(source, index);
      final identifier = RegExp(r'[A-Za-z_][A-Za-z0-9_.-]*')
          .matchAsPrefix(source, index);
      final operator = RegExp(r'<=|>=|!=|==|[().,+*/%<>=-]')
          .matchAsPrefix(source, index);
      if (number != null) {
        tokens.add(_XlsToken('number', number.group(0)!));
        index = number.end;
      } else if (operator != null) {
        tokens.add(_XlsToken('operator', operator.group(0)!));
        index = operator.end;
      } else if (identifier != null) {
        tokens.add(_XlsToken('identifier', identifier.group(0)!));
        index = identifier.end;
      } else {
        throw const XlsFormExpressionException(
          'Expression contains unsupported syntax.',
        );
      }
    }
    if (tokens.length > 256) {
      throw const XlsFormExpressionException('Expression has too many tokens.');
    }
  }
  return tokens;
}

class _XlsToken {
  const _XlsToken(this.kind, this.value);

  final String kind;
  final String value;
}

class _XlsParser {
  _XlsParser(
    this.tokens,
    this.answers,
    this.currentValue,
    this.position,
    this.now,
  );

  static const _precedence = {
    'or': 1,
    'and': 2,
    '=': 3,
    '==': 3,
    '!=': 3,
    '<': 3,
    '>': 3,
    '<=': 3,
    '>=': 3,
    '+': 4,
    '-': 4,
    '*': 5,
    'div': 5,
    'mod': 5,
  };

  final List<_XlsToken> tokens;
  final Map<String, Object?> answers;
  final Object? currentValue;
  final int position;
  final DateTime now;
  int index = 0;

  Object? parse() {
    final result = _expression(0);
    if (index != tokens.length) {
      throw const XlsFormExpressionException(
        'Expression contains trailing syntax.',
      );
    }
    return result;
  }

  String? get _peek => index < tokens.length ? tokens[index].value : null;

  _XlsToken? _take() => index < tokens.length ? tokens[index++] : null;

  Object? _expression(int minimumPrecedence) {
    var left = _primary();
    while (index < tokens.length) {
      final operator = _peek!.toLowerCase();
      final precedence = _precedence[operator];
      if (precedence == null || precedence < minimumPrecedence) break;
      _take();
      final right = _expression(precedence + 1);
      left = _apply(operator, left, right);
    }
    return left;
  }

  Object? _primary() {
    final token = _take();
    if (token == null) {
      throw const XlsFormExpressionException('Expression ended unexpectedly.');
    }
    final value = token.value;
    if (token.kind == 'number') return double.parse(value);
    if (token.kind == 'string') return _decodeString(value);
    if (value == '.') return currentValue;
    if (value == '(') {
      final nested = _expression(0);
      if (_take()?.value != ')') {
        throw const XlsFormExpressionException(
          'Expression is missing a closing parenthesis.',
        );
      }
      return nested;
    }
    final lowered = value.toLowerCase();
    if (value == '-' || value == '+' || lowered == 'not') {
      final operand = _primary();
      if (lowered == 'not') return !xlsFormExpressionTruth(operand);
      final number = _number(operand);
      return _finite(value == '-' ? -number : number);
    }
    if (token.kind != 'identifier') {
      throw const XlsFormExpressionException(
        'Expression has an unexpected token.',
      );
    }
    if (_peek == '(') {
      _take();
      final args = <Object?>[];
      if (_peek != ')') {
        while (true) {
          args.add(_expression(0));
          if (args.length > 16) {
            throw const XlsFormExpressionException(
              'Function has too many arguments.',
            );
          }
          if (_peek != ',') break;
          _take();
        }
      }
      if (_take()?.value != ')') {
        throw const XlsFormExpressionException(
          'Function call is missing a closing parenthesis.',
        );
      }
      return _call(lowered, args);
    }
    if (lowered == 'true') return true;
    if (lowered == 'false') return false;
    if (lowered == 'position') return position;
    if (lowered == 'today') return _dateOnly(now);
    if (lowered == 'now') return now.toIso8601String();
    return answers[value] ?? answers[value.replaceFirst('./', '')] ?? '';
  }

  Object? _call(String name, List<Object?> args) {
    if ((name == 'true' || name == 'false') && args.isEmpty) {
      return name == 'true';
    }
    if (name == 'today' && args.isEmpty) return _dateOnly(now);
    if (name == 'now' && args.isEmpty) return now.toIso8601String();
    if (name == 'if' && args.length == 3) {
      return xlsFormExpressionTruth(args[0]) ? args[1] : args[2];
    }
    if (name == 'not' && args.length == 1) {
      return !xlsFormExpressionTruth(args[0]);
    }
    if (name == 'position' && args.isEmpty) return position;
    if (name == 'selected' && args.length == 2) {
      final selected = args[0] is Iterable
          ? (args[0] as Iterable).map(_string).toList()
          : _string(args[0]).split(RegExp(r'\s+'));
      return selected.contains(_string(args[1]));
    }
    if (name == 'selected-at' && args.length == 2) {
      final values = args[0] is Iterable
          ? (args[0] as Iterable).toList()
          : const <Object?>[];
      final offset = _integer(args[1]) - 1;
      return offset >= 0 && offset < values.length ? values[offset] : '';
    }
    if (name == 'count' && args.length == 1) {
      if (args[0] is Iterable) return (args[0] as Iterable).length;
      final value = _string(args[0]).trim();
      return value.isEmpty ? 0 : value.split(RegExp(r'\s+')).length;
    }
    if (name == 'string' && args.length == 1) return _string(args[0]);
    if (name == 'boolean' && args.length == 1) {
      return xlsFormExpressionTruth(args[0]);
    }
    if (name == 'empty' && args.length == 1) {
      return args[0] == null ||
          args[0] == '' ||
          args[0] is Iterable && (args[0] as Iterable).isEmpty;
    }
    if (name == 'string-length' && args.length == 1) {
      return _string(args[0]).length;
    }
    if (name == 'contains' && args.length == 2) {
      return _string(args[0]).contains(_string(args[1]));
    }
    if (name == 'starts-with' && args.length == 2) {
      return _string(args[0]).startsWith(_string(args[1]));
    }
    if (name == 'ends-with' && args.length == 2) {
      return _string(args[0]).endsWith(_string(args[1]));
    }
    if (name == 'concat' && args.isNotEmpty) {
      return args.map(_string).join();
    }
    if (name == 'number' && args.length == 1) {
      final value = double.tryParse(_string(args[0]));
      return value == null || !value.isFinite ? 0 : value;
    }
    if (name == 'int' && args.length == 1) {
      final value = double.tryParse(_string(args[0]));
      return value == null || !value.isFinite ? 0 : value.truncate();
    }
    if (name == 'round' && (args.length == 1 || args.length == 2)) {
      final precision = args.length == 2 ? _integer(args[1]) : 0;
      if (precision < 0 || precision > 6) {
        throw const XlsFormExpressionException(
          'Round precision is outside the supported range.',
        );
      }
      final value = _number(args[0]);
      final factor = math.pow(10, precision).toDouble();
      return _finite((value * factor).roundToDouble() / factor);
    }
    if ((name == 'floor' || name == 'ceiling' || name == 'abs') &&
        args.length == 1) {
      final value = _number(args[0]);
      if (name == 'floor') return value.floor();
      if (name == 'ceiling') return value.ceil();
      return value.abs();
    }
    if ((name == 'min' || name == 'max') && args.isNotEmpty) {
      final values = args.map(_number).toList();
      return name == 'min' ? values.reduce(math.min) : values.reduce(math.max);
    }
    if (name == 'normalize-space' && args.length == 1) {
      return _string(args[0]).trim().split(RegExp(r'\s+')).join(' ');
    }
    if ((name == 'lower-case' || name == 'upper-case') && args.length == 1) {
      final value = _string(args[0]);
      return name == 'lower-case' ? value.toLowerCase() : value.toUpperCase();
    }
    if (name == 'coalesce' && args.isNotEmpty) {
      return args.firstWhere(
        (value) => value != null && value != '',
        orElse: () => '',
      );
    }
    if (name == 'date' && args.length == 1) {
      final value = _string(args[0]);
      return value.length > 10 ? value.substring(0, 10) : value;
    }
    if (name == 'once' && args.length == 1) return args[0];
    if (name == 'substring' && (args.length == 2 || args.length == 3)) {
      final source = _string(args[0]);
      final start = (_integer(args[1]) - 1).clamp(0, source.length);
      final end = args.length == 3
          ? (start + _integer(args[2])).clamp(start, source.length)
          : source.length;
      return source.substring(start, end);
    }
    if ((name == 'substring-before' || name == 'substring-after') &&
        args.length == 2) {
      final source = _string(args[0]);
      final separator = _string(args[1]);
      final offset = source.indexOf(separator);
      if (offset < 0 || separator.isEmpty) {
        return name == 'substring-before' ? source : '';
      }
      return name == 'substring-before'
          ? source.substring(0, offset)
          : source.substring(offset + separator.length);
    }
    if ((name == 'year' || name == 'month' || name == 'day') &&
        args.length == 1) {
      final date = DateTime.tryParse(_string(args[0]));
      if (date == null) return 0;
      if (name == 'year') return date.year;
      if (name == 'month') return date.month;
      return date.day;
    }
    if (name == 'format-date' && args.length >= 2 && args.length <= 4) {
      final date = DateTime.tryParse(_string(args[0]));
      if (date == null) return '';
      final pattern = _string(args[1]);
      return pattern
          .replaceAll('%Y', date.year.toString().padLeft(4, '0'))
          .replaceAll('%y', (date.year % 100).toString().padLeft(2, '0'))
          .replaceAll('%m', date.month.toString().padLeft(2, '0'))
          .replaceAll('%d', date.day.toString().padLeft(2, '0'));
    }
    throw XlsFormExpressionException(
      'Unsupported function or argument shape: $name.',
    );
  }

  Object? _apply(String operator, Object? left, Object? right) {
    if (operator == 'or') {
      return xlsFormExpressionTruth(left) || xlsFormExpressionTruth(right);
    }
    if (operator == 'and') {
      return xlsFormExpressionTruth(left) && xlsFormExpressionTruth(right);
    }
    if (operator == '=' || operator == '==') return _equal(left, right);
    if (operator == '!=') return !_equal(left, right);
    if (const {'<', '>', '<=', '>='}.contains(operator)) {
      final a = _number(left);
      final b = _number(right);
      return switch (operator) {
        '<' => a < b,
        '>' => a > b,
        '<=' => a <= b,
        '>=' => a >= b,
        _ => false,
      };
    }
    final a = _number(left);
    final b = _number(right);
    if ((operator == 'div' || operator == 'mod') && b == 0) {
      throw const XlsFormExpressionException('Division by zero.');
    }
    final result = switch (operator) {
      '+' => a + b,
      '-' => a - b,
      '*' => a * b,
      'div' => a / b,
      'mod' => a % b,
      _ => throw const XlsFormExpressionException('Unsupported operator.'),
    };
    return _finite(result);
  }
}

Object? _decodeString(String value) {
  final quote = value[0];
  final contents = value.substring(1, value.length - 1);
  return contents
      .replaceAll('\\$quote', quote)
      .replaceAll(r'\\', r'\')
      .replaceAll(r'\n', '\n')
      .replaceAll(r'\t', '\t');
}

double _number(Object? value) {
  if (value == null || value == '') return 0;
  if (value is bool) return value ? 1 : 0;
  if (value is num) {
    if (!value.isFinite) {
      throw const XlsFormExpressionException('A number is not finite.');
    }
    return value.toDouble();
  }
  final number = double.tryParse(_string(value));
  if (number == null || !number.isFinite) {
    throw const XlsFormExpressionException('A value is not a finite number.');
  }
  return number;
}

int _integer(Object? value) => _number(value).truncate();

Object _finite(double value) {
  if (!value.isFinite) {
    throw const XlsFormExpressionException(
      'Expression produced a non-finite number.',
    );
  }
  return value;
}

String _string(Object? value) {
  if (value == null) return '';
  if (value is bool) return value ? 'true' : 'false';
  if (value is double && value.isFinite && value == value.truncateToDouble()) {
    return value.toInt().toString();
  }
  if (value is Iterable) return value.map(_string).join(' ');
  return value.toString();
}

bool _equal(Object? left, Object? right) {
  if (_string(left) == _string(right)) return true;
  if (left == null ||
      right == null ||
      _string(left).trim().isEmpty ||
      _string(right).trim().isEmpty) {
    return false;
  }
  final a = double.tryParse(_string(left));
  final b = double.tryParse(_string(right));
  return a != null && b != null && a.isFinite && b.isFinite && a == b;
}

String _dateOnly(DateTime value) => value.toIso8601String().substring(0, 10);
