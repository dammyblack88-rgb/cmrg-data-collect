import ast
import math
import re
from datetime import datetime, timezone
from typing import Any


_TOKEN = re.compile(
    r'\s*(?:(\d+(?:\.\d+)?)|("(?:\\.|[^"\\])*"|\'(?:\\.|[^\'\\])*\')'
    r'|(<=|>=|!=|==|[().,+*/<>=-])|([A-Za-z_][\w.-]*))'
)
_PRECEDENCE = {
    "or": 1,
    "and": 2,
    "=": 3,
    "==": 3,
    "!=": 3,
    "<": 3,
    ">": 3,
    "<=": 3,
    ">=": 3,
    "+": 4,
    "-": 4,
    "*": 5,
    "div": 5,
    "mod": 5,
}
_MAX_EXPRESSION_LENGTH = 2048
_MAX_TOKENS = 256
_MAX_FUNCTION_ARGS = 16


class ExpressionError(ValueError):
    pass


def _truth(value: Any) -> bool:
    if isinstance(value, bool):
        return value
    if value is None:
        return False
    if isinstance(value, (int, float)):
        return value != 0 and not (isinstance(value, float) and math.isnan(value))
    if isinstance(value, (list, tuple, dict)):
        return bool(value)
    if isinstance(value, str):
        return value.strip().lower() not in ("", "0", "false")
    return bool(value)


def _string(value: Any) -> str:
    if value is None:
        return ""
    if isinstance(value, bool):
        return "true" if value else "false"
    if isinstance(value, float) and value.is_integer():
        return str(int(value))
    return str(value)


def _number(value: Any) -> float:
    if isinstance(value, bool):
        return float(value)
    if value is None or value == "":
        return 0.0
    try:
        return float(value)
    except (TypeError, ValueError, OverflowError):
        return math.nan


def _integer(value: Any) -> int:
    number = _number(value)
    if not math.isfinite(number):
        raise ExpressionError("function received a non-finite number")
    return int(number)


def _equal(left: Any, right: Any) -> bool:
    if _string(left) == _string(right):
        return True
    if left is None or right is None or not _string(left).strip() or not _string(right).strip():
        return False
    a, b = _number(left), _number(right)
    return math.isfinite(a) and math.isfinite(b) and a == b


def _tokenize(expression: str) -> list[tuple[str, str]]:
    expression = re.sub(
        r"(\$\{[^}]+\})\s*-\s*(?=\$\{[^}]+\}|\d|\()",
        r"\1 - ",
        expression,
    )
    source = re.sub(
        r"\$\{([^}]+)\}",
        lambda match: match.group(1).split("/")[-1] or match.group(1),
        expression,
    ).replace("/data/", "")
    if len(source) > _MAX_EXPRESSION_LENGTH:
        raise ExpressionError("expression is too long")
    tokens = []
    position = 0
    while position < len(source):
        match = _TOKEN.match(source, position)
        if not match:
            if source[position:].strip() == "":
                break
            raise ExpressionError("expression contains unsupported syntax")
        number, string, operator, identifier = match.groups()
        if number is not None:
            tokens.append(("number", number))
        elif string is not None:
            tokens.append(("string", string))
        elif operator is not None:
            tokens.append(("operator", operator))
        else:
            tokens.append(("identifier", identifier))
        if len(tokens) > _MAX_TOKENS:
            raise ExpressionError("expression has too many tokens")
        position = match.end()
    return tokens


class _Parser:
    def __init__(self, tokens: list[tuple[str, str]], answers: dict[str, Any],
                 current_value: Any, position: int):
        self.tokens = tokens
        self.answers = answers
        self.current_value = current_value
        self.position = position
        self.index = 0

    def _peek(self) -> str | None:
        return self.tokens[self.index][1] if self.index < len(self.tokens) else None

    def _take(self) -> tuple[str, str] | None:
        if self.index >= len(self.tokens):
            return None
        token = self.tokens[self.index]
        self.index += 1
        return token

    def parse(self) -> Any:
        value = self._expression(0)
        if self.index != len(self.tokens):
            raise ExpressionError("expression contains trailing syntax")
        return value

    def _expression(self, minimum_precedence: int) -> Any:
        left = self._primary()
        while self.index < len(self.tokens):
            operator = self._peek()
            precedence = _PRECEDENCE.get(operator)
            if precedence is None or precedence < minimum_precedence:
                break
            self._take()
            right = self._expression(precedence + 1)
            left = self._apply(operator, left, right)
        return left

    def _primary(self) -> Any:
        token = self._take()
        if token is None:
            raise ExpressionError("expression ended unexpectedly")
        kind, value = token
        if kind == "number":
            return float(value)
        if kind == "string":
            try:
                return ast.literal_eval(value)
            except (SyntaxError, ValueError) as exc:
                raise ExpressionError("expression contains an invalid string") from exc
        if value == ".":
            return self.current_value
        if value == "(":
            nested = self._expression(0)
            if self._take() != ("operator", ")"):
                raise ExpressionError("expression is missing a closing parenthesis")
            return nested
        if value in ("-", "+"):
            operand = _number(self._primary())
            result = -operand if value == "-" else operand
            if not math.isfinite(result):
                raise ExpressionError("expression produced a non-finite number")
            return result
        if kind != "identifier":
            raise ExpressionError("expression contains an unexpected token")
        if self._peek() == "(":
            self._take()
            args = []
            if self._peek() != ")":
                while True:
                    args.append(self._expression(0))
                    if len(args) > _MAX_FUNCTION_ARGS:
                        raise ExpressionError("function has too many arguments")
                    if self._peek() != ",":
                        break
                    self._take()
            if self._take() != ("operator", ")"):
                raise ExpressionError("function call is missing a closing parenthesis")
            return self._call(value.lower(), args)
        lowered = value.lower()
        if lowered == "true":
            return True
        if lowered == "false":
            return False
        if lowered == "position":
            return self.position
        if lowered == "today":
            return datetime.now(timezone.utc).date().isoformat()
        if lowered == "now":
            return datetime.now(timezone.utc).isoformat()
        return self.answers.get(value, self.answers.get(value.removeprefix("./"), ""))

    def _call(self, name: str, args: list[Any]) -> Any:
        if name == "true" and not args:
            return True
        if name == "false" and not args:
            return False
        if name == "if" and len(args) == 3:
            return args[1] if _truth(args[0]) else args[2]
        if name == "not" and len(args) == 1:
            return not _truth(args[0])
        if name == "position" and not args:
            return self.position
        if name == "selected" and len(args) == 2:
            selected = args[0] if isinstance(args[0], (list, tuple)) else _string(args[0]).split()
            return _string(args[1]) in [_string(item) for item in selected]
        if name == "count" and len(args) == 1:
            if isinstance(args[0], (list, tuple)):
                return len(args[0])
            value = _string(args[0]).strip()
            return 0 if not value else len(value.split())
        if name == "string" and len(args) == 1:
            return _string(args[0])
        if name == "boolean" and len(args) == 1:
            return _truth(args[0])
        if name == "empty" and len(args) == 1:
            return args[0] is None or args[0] == ""
        if name == "string-length" and len(args) == 1:
            return len(_string(args[0]))
        if name in ("contains", "starts-with", "ends-with") and len(args) == 2:
            left, right = _string(args[0]), _string(args[1])
            return right in left if name == "contains" else (
                left.startswith(right) if name == "starts-with" else left.endswith(right)
            )
        if name == "concat" and args:
            return "".join(_string(item) for item in args)
        if name in ("number", "int") and len(args) == 1:
            number = _number(args[0])
            if name == "int":
                number = math.trunc(number) if math.isfinite(number) else 0
            return number if math.isfinite(number) else 0
        if name == "round" and len(args) in (1, 2):
            places = _integer(args[1]) if len(args) == 2 else 0
            if places < 0 or places > 6:
                raise ExpressionError("round precision is outside the supported range")
            number = _number(args[0])
            return round(number, places) if math.isfinite(number) else 0
        if name in ("floor", "ceiling", "abs") and len(args) == 1:
            number = _number(args[0])
            if not math.isfinite(number):
                return 0
            return math.floor(number) if name == "floor" else (
                math.ceil(number) if name == "ceiling" else abs(number)
            )
        if name in ("min", "max") and args:
            numbers = [_number(item) for item in args]
            if any(not math.isfinite(item) for item in numbers):
                raise ExpressionError("numeric function received a non-finite value")
            return min(numbers) if name == "min" else max(numbers)
        if name == "normalize-space" and len(args) == 1:
            return " ".join(_string(args[0]).split())
        if name in ("lower-case", "upper-case") and len(args) == 1:
            value = _string(args[0])
            return value.lower() if name == "lower-case" else value.upper()
        if name == "coalesce" and args:
            return next((value for value in args if value not in (None, "")), "")
        if name == "date" and len(args) == 1:
            return _string(args[0])[:10]
        if name == "once" and len(args) == 1:
            return args[0]
        if name == "selected-at" and len(args) == 2:
            values = args[0] if isinstance(args[0], (list, tuple)) else []
            index = _integer(args[1]) - 1
            return values[index] if 0 <= index < len(values) else ""
        if name == "substring" and len(args) in (2, 3):
            start = max(0, _integer(args[1]) - 1)
            end = start + max(0, _integer(args[2])) if len(args) == 3 else None
            return _string(args[0])[start:end]
        if name in ("substring-before", "substring-after") and len(args) == 2:
            value, separator = _string(args[0]), _string(args[1])
            if name == "substring-before":
                return value.split(separator, 1)[0] if separator else ""
            return value.split(separator, 1)[1] if separator and separator in value else ""
        raise ExpressionError("expression uses an unsupported function or argument shape")

    @staticmethod
    def _apply(operator: str, left: Any, right: Any) -> Any:
        if operator == "or":
            return _truth(left) or _truth(right)
        if operator == "and":
            return _truth(left) and _truth(right)
        if operator in ("=", "=="):
            return _equal(left, right)
        if operator == "!=":
            return not _equal(left, right)
        if operator in ("<", ">", "<=", ">="):
            a, b = _number(left), _number(right)
            if not math.isfinite(a) or not math.isfinite(b):
                return False
            return {"<": a < b, ">": a > b, "<=": a <= b, ">=": a >= b}[operator]
        a, b = _number(left), _number(right)
        if not math.isfinite(a) or not math.isfinite(b):
            raise ExpressionError("arithmetic received a non-finite value")
        if operator in ("div", "mod") and b == 0:
            raise ExpressionError("arithmetic divides by zero")
        result = {
            "+": lambda: a + b,
            "-": lambda: a - b,
            "*": lambda: a * b,
            "div": lambda: a / b,
            "mod": lambda: a % b,
        }[operator]()
        if not math.isfinite(result):
            raise ExpressionError("arithmetic produced a non-finite number")
        return result


def evaluate_xlsform_expression(expression: str, answers: dict[str, Any],
                                current_value: Any = None, position: int = 1) -> Any:
    source = expression.strip()
    if source.startswith("="):
        source = source[1:].strip()
    if not source:
        return True
    tokens = _tokenize(source)
    return _Parser(tokens, answers, current_value, position).parse()


def validate_xlsform_expression(expression: str) -> None:
    """Validate supported expression syntax without requiring respondent answers."""
    if not isinstance(expression, str):
        raise ExpressionError("expression must be text")
    source = expression.strip()
    if source.startswith("="):
        source = source[1:].strip()
    if not source:
        raise ExpressionError("expression must not be empty")
    tokens = _tokenize(source)
    _Parser(tokens, {}, current_value="", position=1).parse()


def expression_truth(value: Any) -> bool:
    return _truth(value)


def expression_equal(left: Any, right: Any) -> bool:
    return _equal(left, right)
