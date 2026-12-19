import re
from typing import Any

from .answer_validation import SUPPORTED_QUESTION_TYPES
from .xlsform_expression import ExpressionError, validate_xlsform_expression

SCHEMA_VERSION = 1
_CROSS_CLIENT_TYPES = frozenset({
    "text", "number", "date", "time", "datetime", "select",
    "select_multiple", "gps", "photo", "audio", "note", "calculated",
})
_NAME_PATTERN = re.compile(r"^[A-Za-z_][A-Za-z0-9_]*$")
_LOGIC_KEYS = (
    "relevant", "required_expression", "constraint", "calculation",
    "choice_filter",
)
_KNOWN_FIELD_KEYS = frozenset({
    "name", "label", "label_translations", "hint", "hint_translations",
    "type", "required", "required_expression", "required_message",
    "relevant", "constraint", "constraint_message", "calculation",
    "default", "choice_filter", "appearance", "read_only", "repeat_count",
    "parameters", "media", "choices", "select_multiple", "source_order",
})
_KNOWN_GROUP_KEYS = frozenset({
    "name", "label", "label_translations", "type", "fields", "groups",
    "repeat_count", "relevant", "required", "required_expression",
    "appearance", "source_order",
})


def _validate_translations(
    translations: Any,
    path: str,
    add_error,
) -> None:
    if not isinstance(translations, dict):
        add_error("invalid_translations", path, "Translations must be an object keyed by language.")
        return
    for language, value in translations.items():
        language_path = f"{path}.{language}"
        if (
            not isinstance(language, str)
            or not language.strip()
            or len(language.strip()) > 64
        ):
            add_error(
                "invalid_translation_language",
                language_path,
                "Translation keys must be non-empty language names or codes.",
            )
        if not isinstance(value, str) or not value.strip():
            add_error(
                "invalid_translation_text",
                language_path,
                "Translated text must be non-empty text.",
            )


def validate_questionnaire_schema(schema: Any) -> dict[str, Any]:
    errors: list[dict[str, str]] = []
    warnings: list[dict[str, str]] = []
    seen_warnings: set[tuple[str, str]] = set()

    def add_error(code: str, path: str, message: str) -> None:
        errors.append({"code": code, "path": path, "message": message})

    def add_warning(code: str, path: str, message: str) -> None:
        key = (code, path)
        if key not in seen_warnings:
            seen_warnings.add(key)
            warnings.append({"code": code, "path": path, "message": message})

    if not isinstance(schema, dict):
        add_error("schema_not_object", "$", "Questionnaire schema must be a JSON object.")
        return _result(errors, warnings)

    version = schema.get("schema_version")
    if version is None:
        add_warning(
            "legacy_schema",
            "$.schema_version",
            "This is an unversioned legacy schema; cross-client compatibility is not established.",
        )
    elif type(version) is not int or version != SCHEMA_VERSION:
        add_error(
            "unsupported_schema_version",
            "$.schema_version",
            f"Only questionnaire schema version {SCHEMA_VERSION} is supported by this validator.",
        )

    if not isinstance(schema.get("fields"), list):
        add_error("fields_must_be_array", "$.fields", "Questionnaire fields must be an array.")
    if not isinstance(schema.get("groups"), list):
        add_error("groups_must_be_array", "$.groups", "Questionnaire groups must be an array.")

    fields = schema.get("fields")
    groups = schema.get("groups")
    if not isinstance(fields, list) or not isinstance(groups, list):
        return _result(errors, warnings)
    if not fields and not groups:
        add_error("questionnaire_empty", "$", "Add at least one question or group.")
        return _result(errors, warnings)
    default_language = schema.get("default_language")
    if default_language is not None and (
        not isinstance(default_language, str)
        or not default_language.strip()
        or len(default_language.strip()) > 64
    ):
        add_error(
            "invalid_default_language",
            "$.default_language",
            "Default language must be non-empty text such as 'en' or 'English'.",
        )

    def walk(
        scope_fields: list,
        scope_groups: list,
        path: str,
        names: set[str],
        inside_repeat: bool = False,
        depth: int = 0,
    ) -> None:
        if depth > 16:
            add_error(
                "group_nesting_too_deep",
                path or "$",
                "Questionnaire groups may be nested no more than 16 levels.",
            )
            return
        if scope_fields and scope_groups:
            orders = [
                node.get("source_order") if isinstance(node, dict) else None
                for node in [*scope_fields, *scope_groups]
            ]
            if (any(type(order) is not int for order in orders)
                    or len(set(orders)) != len(orders)):
                add_error(
                    "mixed_order_missing",
                    path or "$",
                    "Questions and groups at the same level need unique integer source_order values to preserve their order.",
                )

        for index, field in enumerate(scope_fields):
            field_path = f"{path}.fields[{index}]"
            if not isinstance(field, dict):
                add_error("field_not_object", field_path, "Each question must be an object.")
                continue
            name = field.get("name")
            if not isinstance(name, str) or not _NAME_PATTERN.fullmatch(name):
                add_error(
                    "invalid_question_name",
                    f"{field_path}.name",
                    "Question name must start with a letter or underscore and contain only letters, numbers, and underscores.",
                )
            elif name in names:
                add_error("duplicate_question_name", f"{field_path}.name", f"Question name '{name}' is duplicated in this answer scope.")
            else:
                names.add(name)

            question_type = field.get("type")
            supported_server_type = (
                isinstance(question_type, str)
                and question_type in SUPPORTED_QUESTION_TYPES
            )
            if not supported_server_type:
                add_error(
                    "unsupported_question_type",
                    f"{field_path}.type",
                    f"Question type '{question_type}' is not supported by the current server validator.",
                )
            elif question_type not in _CROSS_CLIENT_TYPES:
                add_error(
                    "client_type_not_supported",
                    f"{field_path}.type",
                    f"Question type '{question_type}' is not supported by both current React and Flutter interview clients.",
                )

            label = field.get("label")
            if not isinstance(label, str) or not label.strip():
                add_error("invalid_label", f"{field_path}.label", "Question label must be non-empty text.")
            required = field.get("required")
            if required is not None and (
                not isinstance(required, (bool, str))
                or isinstance(required, str)
                and required.strip().lower() not in {"yes", "no", "true", "false", "1", "0"}
            ):
                add_error(
                    "invalid_required_value",
                    f"{field_path}.required",
                    "Required must be a boolean or yes/no value.",
                )

            if supported_server_type and question_type in {"select", "select_multiple"}:
                choices = field.get("choices")
                if not isinstance(choices, list) or not choices:
                    add_error(
                        "choices_required",
                        f"{field_path}.choices",
                        "Choice questions need at least one answer option.",
                    )
                else:
                    choice_values: set[str] = set()
                    for choice_index, choice in enumerate(choices):
                        choice_path = f"{field_path}.choices[{choice_index}]"
                        if not isinstance(choice, dict):
                            add_error("choice_not_object", choice_path, "Each answer option must be an object.")
                            continue
                        value = choice.get("value")
                        if not isinstance(value, str) or not value.strip():
                            add_error("invalid_choice_value", f"{choice_path}.value", "Answer option value must be non-empty text.")
                        elif value in choice_values:
                            add_error("duplicate_choice_value", f"{choice_path}.value", f"Answer option value '{value}' is duplicated.")
                        else:
                            choice_values.add(value)
                        choice_label = choice.get("label")
                        if not isinstance(choice_label, str) or not choice_label.strip():
                            add_error("invalid_choice_label", f"{choice_path}.label", "Answer option label must be non-empty text.")
                        if choice.get("label_translations") is not None:
                            _validate_translations(
                                choice["label_translations"],
                                f"{choice_path}.label_translations",
                                add_error,
                            )

            if supported_server_type and question_type in {"photo", "audio"} and inside_repeat:
                add_error(
                    "media_in_repeat_unsupported",
                    field_path,
                    "Photo and audio questions inside repeat groups are not supported by the current Flutter interview flow.",
                )

            read_only = field.get("read_only")
            if read_only is not None and not isinstance(read_only, (bool, str)):
                add_error(
                    "invalid_read_only_value",
                    f"{field_path}.read_only",
                    "read_only must be a boolean or yes/no value.",
                )
            if read_only is True or (
                isinstance(read_only, str)
                and read_only.strip().lower() in {"yes", "true", "1"}
            ):
                add_error(
                    "read_only_not_supported",
                    f"{field_path}.read_only",
                    "Read-only questions are not supported consistently by the current interview clients.",
                )
            if field.get("appearance"):
                add_error(
                    "appearance_not_supported",
                    f"{field_path}.appearance",
                    "XLSForm appearance settings are not supported consistently by the current interview clients.",
                )

            for key in ("label_translations", "hint_translations"):
                if key in field and not isinstance(field[key], dict):
                    add_error(
                        "invalid_translations",
                        f"{field_path}.{key}",
                        f"{key} must be an object keyed by language.",
                    )
                elif key in field:
                    _validate_translations(field[key], f"{field_path}.{key}", add_error)
            for key in _LOGIC_KEYS:
                if key in field and not isinstance(field[key], str):
                    add_error(
                        "invalid_logic_value",
                        f"{field_path}.{key}",
                        f"{key} must be a text expression.",
                    )
                elif key in field and field[key].strip():
                    try:
                        validate_xlsform_expression(field[key])
                    except ExpressionError as exc:
                        add_error(
                            "invalid_expression",
                            f"{field_path}.{key}",
                            f"Unsupported {key} expression: {exc}",
                        )
            if question_type == "calculated" and not field.get("calculation"):
                add_error(
                    "calculation_required",
                    f"{field_path}.calculation",
                    "Calculated questions need a calculation expression.",
                )
            for key in ("required_message", "constraint_message"):
                if field.get(key):
                    add_warning(
                        "custom_message_not_rendered",
                        f"{field_path}.{key}",
                        "Custom validation messages are retained, but the current clients do not consistently render them.",
                    )
            if field.get("default") not in (None, ""):
                add_warning(
                    "default_not_applied",
                    f"{field_path}.default",
                    "Default answers are retained, but are not consistently initialized by both interview clients.",
                )
            unknown_field_keys = set(field) - _KNOWN_FIELD_KEYS
            if unknown_field_keys:
                add_warning(
                    "unknown_question_properties",
                    field_path,
                    "Unrecognized question properties are stored but are not interpreted by the current clients: "
                    + ", ".join(sorted(unknown_field_keys)),
                )
            if any(field.get(key) for key in _LOGIC_KEYS):
                add_warning(
                    "logic_parity_unverified",
                    field_path,
                    "This question uses logic or calculations; this endpoint does not syntax-validate expressions, and React and Flutter do not yet have a shared conformance suite.",
                )

        group_names: set[str] = set()
        for index, group in enumerate(scope_groups):
            group_path = f"{path}.groups[{index}]"
            if not isinstance(group, dict):
                add_error("group_not_object", group_path, "Each group must be an object.")
                continue
            name = group.get("name")
            group_type = group.get("type")
            supported_group_type = (
                isinstance(group_type, str) and group_type in {"group", "repeat"}
            )
            if not supported_group_type:
                add_error(
                    "unsupported_group_type",
                    f"{group_path}.type",
                    "Group type must be 'group' or 'repeat'.",
                )
            if not isinstance(name, str) or not _NAME_PATTERN.fullmatch(name):
                add_error(
                    "invalid_group_name",
                    f"{group_path}.name",
                    "Group name must start with a letter or underscore and contain only letters, numbers, and underscores.",
                )
            else:
                if name in group_names:
                    add_error("duplicate_group_name", f"{group_path}.name", f"Group name '{name}' is duplicated at this level.")
                else:
                    group_names.add(name)
                if supported_group_type and group_type == "repeat":
                    if name in names:
                        add_error("duplicate_group_name", f"{group_path}.name", f"Repeat name '{name}' is duplicated in this answer scope.")
                    else:
                        names.add(name)
            group_label = group.get("label")
            if not isinstance(group_label, str) or not group_label.strip():
                add_error("invalid_group_label", f"{group_path}.label", "Group label must be non-empty text.")
            group_required = group.get("required")
            if group_required is not None and (
                not isinstance(group_required, (bool, str))
                or isinstance(group_required, str)
                and group_required.strip().lower() not in {"yes", "no", "true", "false", "1", "0"}
            ):
                add_error(
                    "invalid_required_value",
                    f"{group_path}.required",
                    "Group required must be a boolean or yes/no value.",
                )
            for key in ("relevant", "required_expression"):
                if key in group and not isinstance(group[key], str):
                    add_error(
                        "invalid_logic_value",
                        f"{group_path}.{key}",
                        f"{key} must be a text expression.",
                    )
                elif key in group and group[key].strip():
                    try:
                        validate_xlsform_expression(group[key])
                    except ExpressionError as exc:
                        add_error(
                            "invalid_expression",
                            f"{group_path}.{key}",
                            f"Unsupported {key} expression: {exc}",
                        )
            repeat_count = group.get("repeat_count")
            if repeat_count is not None and (
                isinstance(repeat_count, bool)
                or not isinstance(repeat_count, (int, str))
            ):
                add_error(
                    "invalid_repeat_count",
                    f"{group_path}.repeat_count",
                    "Repeat count must be an integer or text expression.",
                )
            fixed_repeat_count = None
            if type(repeat_count) is int:
                fixed_repeat_count = repeat_count
            elif isinstance(repeat_count, str):
                match = re.fullmatch(r"([+-]?)(\d+)", repeat_count.strip())
                if match:
                    sign, digits = match.groups()
                    significant_digits = digits.lstrip("0") or "0"
                    if len(significant_digits) > 3:
                        fixed_repeat_count = -101 if sign == "-" else 101
                    else:
                        signed_digits = (
                            "-" if sign == "-" else ""
                        ) + significant_digits
                        fixed_repeat_count = int(signed_digits)
            if fixed_repeat_count is not None and not 0 <= fixed_repeat_count <= 100:
                add_error(
                    "repeat_count_out_of_range",
                    f"{group_path}.repeat_count",
                    "Fixed repeat count must be a whole number from 0 to 100.",
                )
            if group.get("appearance"):
                add_error(
                    "appearance_not_supported",
                    f"{group_path}.appearance",
                    "XLSForm appearance settings are not supported consistently by the current interview clients.",
                )
            if group.get("label_translations") is not None:
                _validate_translations(
                    group["label_translations"],
                    f"{group_path}.label_translations",
                    add_error,
                )
            unknown_group_keys = set(group) - _KNOWN_GROUP_KEYS
            if unknown_group_keys:
                add_warning(
                    "unknown_group_properties",
                    group_path,
                    "Unrecognized group properties are stored but are not interpreted by the current clients: "
                    + ", ".join(sorted(unknown_group_keys)),
                )

            child_fields = group.get("fields")
            child_groups = group.get("groups")
            if not isinstance(child_fields, list):
                add_error("group_fields_must_be_array", f"{group_path}.fields", "Group fields must be an array.")
                continue
            if not isinstance(child_groups, list):
                add_error("group_groups_must_be_array", f"{group_path}.groups", "Nested groups must be an array.")
                continue

            if any(group.get(key) for key in ("relevant", "required_expression", "repeat_count")):
                add_warning(
                    "group_logic_parity_unverified",
                    group_path,
                    "This group uses conditions or repeat counts; React and Flutter behavior has not been proven equivalent.",
                )
            child_names = set() if group_type == "repeat" else names
            walk(
                child_fields,
                child_groups,
                group_path,
                child_names,
                inside_repeat or group_type == "repeat",
                depth + 1,
            )

    walk(fields, groups, "$", set())
    return _result(errors, warnings)


def _result(errors: list[dict[str, str]], warnings: list[dict[str, str]]) -> dict[str, Any]:
    return {
        "valid": not errors,
        "validator_version": SCHEMA_VERSION,
        "validation_scope": (
            "Structure and current client type support only; expressions are not "
            "syntax-validated, and XLSForm completeness, cross-runtime parity, "
            "and physical-device behavior are not certified."
        ),
        "errors": errors,
        "warnings": warnings,
    }
