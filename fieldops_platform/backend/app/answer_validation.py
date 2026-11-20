import math
from typing import Any

from .xlsform_expression import (
    ExpressionError,
    evaluate_xlsform_expression,
    expression_equal,
    expression_truth,
)

_MEDIA_TYPES = {"photo", "audio", "video", "signature", "file"}
_TEXT_TYPES = {
    "text", "note", "date", "time", "datetime", "barcode", "geopoint",
    "gps", "select",
}
_KNOWN_TYPES = _TEXT_TYPES | {"number", "select_multiple", "calculated"} | _MEDIA_TYPES
SUPPORTED_QUESTION_TYPES = frozenset(_KNOWN_TYPES)


def _is_required(field: dict[str, Any]) -> bool:
    value = field.get("required", False)
    return value is True or (isinstance(value, str) and value.strip().lower() in {"yes", "true", "1"})


def _is_empty(value: Any) -> bool:
    return value is None or value == "" or value == [] or (isinstance(value, str) and not value.strip())


def _collect_scope_names(fields: list, groups: list) -> set[str]:
    names = set()
    for field in fields:
        if isinstance(field, dict) and isinstance(field.get("name"), str):
            names.add(field["name"])
    for group in groups:
        if not isinstance(group, dict):
            continue
        if group.get("type") == "repeat":
            name = group.get("name")
            if isinstance(name, str):
                names.add(name)
        else:
            names.update(_collect_scope_names(group.get("fields") or [], group.get("groups") or []))
    return names


def _available_choices(field: dict[str, Any], answer_scope: dict[str, Any],
                      position: int) -> tuple[set[str], str | None]:
    choices = field.get("choices") if isinstance(field.get("choices"), list) else []
    choice_filter = str(field.get("choice_filter") or "").strip()
    allowed = set()
    for choice in choices:
        if not isinstance(choice, dict) or "value" not in choice:
            continue
        if choice_filter:
            scope = {**answer_scope, **choice}
            try:
                matches = expression_truth(evaluate_xlsform_expression(
                    choice_filter, scope, position=position,
                ))
            except ExpressionError:
                return set(), "choice filter cannot be validated by the server"
            if not matches:
                continue
        allowed.add(str(choice["value"]))
    return allowed, None


def _validate_field_value(field: dict[str, Any], value: Any,
                          answer_scope: dict[str, Any], position: int) -> str | None:
    field_type = field.get("type", "text")
    if value is None:
        return None

    if field_type == "number":
        if isinstance(value, bool):
            return "must be a number"
        try:
            numeric = float(value)
        except (TypeError, ValueError, OverflowError):
            return "must be a number"
        if not math.isfinite(numeric):
            return "must be finite"
        return None

    if field_type == "select_multiple":
        if not isinstance(value, list) or any(not isinstance(item, str) for item in value):
            return "must be a list of choice values"
        allowed, issue = _available_choices(field, answer_scope, position)
        if issue:
            return issue
        if any(item not in allowed for item in value):
            return "contains an unknown choice"
        return None

    if field_type == "select":
        if not isinstance(value, str):
            return "must be a choice value"
        allowed, issue = _available_choices(field, answer_scope, position)
        if issue:
            return issue
        if value not in allowed:
            return "contains an unknown choice"
        return None

    if field_type in _MEDIA_TYPES:
        if not isinstance(value, dict):
            return "must reference an uploaded media asset"
        media_id = value.get("media_id")
        if not isinstance(media_id, int) or isinstance(media_id, bool) or media_id <= 0:
            return "must reference an uploaded media asset"
        if "offline_media_id" in value:
            return "contains an unuploaded offline media reference"
        return None

    if field_type == "gps":
        if isinstance(value, str):
            return None
        if isinstance(value, dict):
            latitude = value.get("latitude", value.get("lat"))
            longitude = value.get("longitude", value.get("lon"))
            if (isinstance(latitude, (int, float)) and not isinstance(latitude, bool)
                    and isinstance(longitude, (int, float)) and not isinstance(longitude, bool)
                    and -90 <= latitude <= 90 and -180 <= longitude <= 180):
                return None
            return "must contain valid coordinates"
        return "must contain GPS coordinates"

    if field_type == "calculated":
        if isinstance(value, (str, bool, int)) or (isinstance(value, float) and math.isfinite(value)):
            return None
        return "has an unsupported calculated value"

    if field_type in _TEXT_TYPES:
        if isinstance(value, str):
            return None
        return "must be text"

    if field_type not in SUPPORTED_QUESTION_TYPES:
        return "uses an unsupported question type"
    return "has an unsupported value type"


def validate_submission_answers(schema: Any, answers: Any) -> list[str]:
    if not isinstance(schema, dict) or not isinstance(answers, dict):
        return ["Answers must be an object matching the questionnaire schema."]

    errors: list[str] = []

    def evaluate_condition(expression: Any, values: dict, parent_values: dict | None,
                           position: int, current_value: Any = None) -> bool:
        scope = {**(parent_values or {}), **values}
        return expression_truth(evaluate_xlsform_expression(
            str(expression), scope, current_value=current_value, position=position,
        ))

    def walk(fields: Any, groups: Any, values: dict, path: str = "",
             parent_values: dict | None = None, position: int = 1,
             check_unknown: bool = True):
        if not isinstance(fields, list) or not isinstance(groups, list):
            errors.append(f"{path or 'Questionnaire'} has an invalid schema structure.")
            return

        answer_scope = {**(parent_values or {}), **values}
        known_names = _collect_scope_names(fields, groups)
        for answer_name in values:
            if check_unknown and answer_name not in known_names:
                errors.append(f"{path}{answer_name}: is not a question in this questionnaire.")

        for field in fields:
            if not isinstance(field, dict) or not isinstance(field.get("name"), str) or not field["name"]:
                errors.append(f"{path or 'Questionnaire'} contains a question with an invalid name.")
                continue
            name = field["name"]
            label = str(field.get("label") or name)
            field_type = field.get("type", "text")
            if not isinstance(field_type, str) or field_type not in SUPPORTED_QUESTION_TYPES:
                errors.append(f"{path}{label}: uses an unsupported question type.")
                continue
            relevant = str(field.get("relevant") or "").strip()
            if relevant:
                try:
                    if not evaluate_condition(relevant, values, parent_values, position):
                        continue
                except ExpressionError:
                    errors.append(f"{path}{label}: relevance expression cannot be validated by the server.")
                    continue
            present = name in values
            value = values.get(name)
            required = _is_required(field)
            required_expression = str(field.get("required_expression") or "").strip()
            if required_expression:
                try:
                    required = required or evaluate_condition(
                        required_expression, values, parent_values, position,
                    )
                except ExpressionError:
                    errors.append(f"{path}{label}: required expression cannot be validated by the server.")
                    continue
            if (required and field.get("type") not in {"calculated", "note"}
                    and (not present or _is_empty(value))):
                errors.append(f"{path}{label}: is required.")
                continue
            calculation = str(field.get("calculation") or "").strip()
            if calculation:
                calculation_scope = dict(answer_scope)
                calculation_scope.pop(name, None)
                try:
                    calculated_value = evaluate_xlsform_expression(
                        calculation, calculation_scope, position=position,
                    )
                except ExpressionError:
                    errors.append(f"{path}{label}: calculation cannot be validated by the server.")
                    continue
                if not present:
                    errors.append(f"{path}{label}: calculated value is missing.")
                    continue
                if not expression_equal(calculated_value, value):
                    errors.append(f"{path}{label}: calculated value does not match the questionnaire.")
                    continue
            if present and not _is_empty(value):
                issue = _validate_field_value(field, value, answer_scope, position)
                if issue:
                    errors.append(f"{path}{label}: {issue}.")
                    continue
                constraint = str(field.get("constraint") or "").strip()
                if constraint:
                    try:
                        valid = evaluate_condition(
                            constraint, {**values, name: value}, parent_values, position, value,
                        )
                    except ExpressionError:
                        errors.append(f"{path}{label}: constraint expression cannot be validated by the server.")
                        continue
                    if not valid:
                        message = str(field.get("constraint_message") or "does not satisfy the validation rule")
                        errors.append(f"{path}{label}: {message}.")

        for group in groups:
            if not isinstance(group, dict):
                errors.append(f"{path or 'Questionnaire'} contains an invalid group.")
                continue
            group_name = str(group.get("name") or "")
            group_label = str(group.get("label") or group_name or "Group")
            if not group_name:
                errors.append(f"{path}{group_label}: has an invalid group name.")
                continue
            relevant = str(group.get("relevant") or "").strip()
            if relevant:
                try:
                    if not evaluate_condition(relevant, values, parent_values, position):
                        continue
                except ExpressionError:
                    errors.append(f"{path}{group_label}: relevance expression cannot be validated by the server.")
                    continue
            if group.get("type") != "repeat":
                walk(group.get("fields") or [], group.get("groups") or [], values,
                     f"{path}{group_label} / ", parent_values, position, False)
                continue

            present = group_name in values
            rows = values.get(group_name)
            if (present and not isinstance(rows, list)) or (present and any(not isinstance(row, dict) for row in rows)):
                errors.append(f"{path}{group_label}: repeat answers must be a list of objects.")
                continue
            repeat_count = str(group.get("repeat_count") or "").strip()
            dynamic_repeat_count = None
            if repeat_count and not repeat_count.isdigit():
                try:
                    evaluated_count = evaluate_xlsform_expression(
                        repeat_count, answer_scope, position=position,
                    )
                    numeric_count = float(
                        0 if evaluated_count is None or evaluated_count == "" else evaluated_count
                    )
                    if (not math.isfinite(numeric_count) or
                            numeric_count < 0 or
                            not numeric_count.is_integer() or
                            numeric_count > 100):
                        raise ValueError("repeat count is outside supported bounds")
                    dynamic_repeat_count = int(numeric_count)
                except (ExpressionError, TypeError, ValueError, OverflowError):
                    errors.append(
                        f"{path}{group_label}: dynamic repeat count cannot be validated by the server."
                    )
                    continue
            group_required = _is_required(group)
            required_expression = str(group.get("required_expression") or "").strip()
            if required_expression:
                try:
                    group_required = group_required or evaluate_condition(
                        required_expression, values, parent_values, position,
                    )
                except ExpressionError:
                    errors.append(f"{path}{group_label}: required expression cannot be validated by the server.")
                    continue
            if not present:
                minimum_count = (
                    dynamic_repeat_count
                    if dynamic_repeat_count is not None
                    else int(repeat_count) if repeat_count.isdigit() else 0
                )
                if group_required or minimum_count > 0:
                    errors.append(f"{path}{group_label}: is required.")
                continue
            if repeat_count.isdigit() and len(rows) < int(repeat_count):
                errors.append(f"{path}{group_label}: requires at least {repeat_count} entries.")
            if dynamic_repeat_count is not None and len(rows) != dynamic_repeat_count:
                errors.append(
                    f"{path}{group_label}: requires exactly {dynamic_repeat_count} entries."
                )
            for index, row in enumerate(rows):
                row_parent_values = {**(parent_values or {}), **values}
                walk(group.get("fields") or [], group.get("groups") or [], row,
                     f"{path}{group_label} #{index + 1} / ", row_parent_values, index + 1)

    walk(schema.get("fields", []), schema.get("groups", []), answers)
    return errors


def collect_media_asset_ids(schema: dict[str, Any], answers: dict[str, Any]) -> set[int]:
    media_ids: set[int] = set()

    def walk(fields: Any, groups: Any, values: dict):
        if not isinstance(fields, list) or not isinstance(groups, list):
            return
        for field in fields:
            if not isinstance(field, dict) or field.get("type") not in _MEDIA_TYPES:
                continue
            value = values.get(field.get("name"))
            if isinstance(value, dict) and isinstance(value.get("media_id"), int) and not isinstance(value.get("media_id"), bool):
                media_ids.add(value["media_id"])
        for group in groups:
            if not isinstance(group, dict):
                continue
            if group.get("type") == "repeat":
                rows = values.get(group.get("name"))
                if isinstance(rows, list):
                    for row in rows:
                        if isinstance(row, dict):
                            walk(group.get("fields") or [], group.get("groups") or [], row)
            else:
                walk(group.get("fields") or [], group.get("groups") or [], values)

    walk(schema.get("fields", []), schema.get("groups", []), answers)
    return media_ids
