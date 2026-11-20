"""Export the supported CMRG questionnaire subset as an XLSForm workbook."""

from io import BytesIO
import re
from collections.abc import Mapping

from openpyxl import Workbook

from .questionnaire_schema import validate_questionnaire_schema

_NAME = re.compile(r"^[A-Za-z_][A-Za-z0-9_]*$")
_ROOT_KEYS = {
    "schema_version", "fields", "groups", "title", "form_id", "version",
    "default_language", "settings", "source_format", "builder_version",
}
_FIELD_KEYS = {
    "name", "label", "label_translations", "hint", "hint_translations",
    "type", "required", "required_expression", "required_message",
    "relevant", "constraint", "constraint_message", "calculation",
    "default", "choice_filter", "appearance", "read_only", "repeat_count",
    "parameters", "media", "choices", "select_multiple", "source_order",
}
_GROUP_KEYS = {
    "name", "label", "label_translations", "type", "fields", "groups",
    "repeat_count", "relevant", "required", "required_expression",
    "appearance", "source_order",
}
_QUESTION_TYPES = {
    "text": "text",
    "number": "decimal",
    "date": "date",
    "time": "time",
    "datetime": "datetime",
    "select": "select_one",
    "select_multiple": "select_multiple",
    "gps": "geopoint",
    "photo": "image",
    "audio": "audio",
    "note": "note",
    "calculated": "calculate",
}
_SURVEY_COLUMNS = (
    "type", "name", "label", "hint", "required", "required_message",
    "relevant", "constraint", "constraint_message", "calculation",
    "default", "choice_filter", "read_only", "repeat_count", "parameters",
    "media",
)


class XLSFormExportError(ValueError):
    """A questionnaire contains data that cannot be represented losslessly."""


def _text(value, path: str) -> str:
    if value is None:
        return ""
    if isinstance(value, (str, int, float, bool)):
        return str(value)
    raise XLSFormExportError(f"{path} must be simple text for XLSForm export.")


def _translation_columns(row: dict, key: str, path: str) -> dict[str, str]:
    translations = row.get(f"{key}_translations", {})
    if not isinstance(translations, Mapping):
        raise XLSFormExportError(
            f"{path}.{key}_translations must be an object keyed by language."
        )
    columns = {}
    for language, value in translations.items():
        if not isinstance(language, str) or not language.strip():
            raise XLSFormExportError(
                f"{path}.{key}_translations contains an invalid language key."
            )
        text = _text(value, f"{path}.{key}_translations.{language}")
        if text:
            columns[f"{key}::{language}"] = text
    return columns


def _truth(value) -> bool:
    return value is True or (
        isinstance(value, str) and value.strip().lower() in {"yes", "true", "1"}
    )


def _required_value(row: dict, path: str) -> str:
    expression = row.get("required_expression")
    if expression not in (None, ""):
        return _text(expression, f"{path}.required_expression")
    required = row.get("required")
    if required is not None and (
        not isinstance(required, (bool, str))
        or isinstance(required, str)
        and required.strip().lower() not in {
            "yes", "no", "true", "false", "1", "0",
        }
    ):
        raise XLSFormExportError(f"{path}.required must be a boolean or yes/no value.")
    return "yes" if _truth(required) else ""


def _ordered_nodes(fields: list, groups: list, path: str) -> list[tuple[str, dict]]:
    if not isinstance(fields, list) or not isinstance(groups, list):
        raise XLSFormExportError(f"{path} must contain fields and groups arrays.")
    if fields and groups:
        nodes = [("field", item) for item in fields] + [
            ("group", item) for item in groups
        ]
        orders = [node.get("source_order") if isinstance(node, dict) else None
                  for _, node in nodes]
        if any(type(order) is not int for order in orders) or len(set(orders)) != len(orders):
            raise XLSFormExportError(
                f"{path} mixes questions and groups without unique integer "
                "source_order values; refusing to reorder the questionnaire."
            )
        return sorted(nodes, key=lambda item: item[1]["source_order"])
    return [("field", item) for item in fields] + [
        ("group", item) for item in groups
    ]


def build_xlsform(schema, title: str, version_number: int) -> bytes:
    """Build an XLSForm workbook, rejecting unsupported or lossy schema data."""
    if not isinstance(schema, dict):
        raise XLSFormExportError("Questionnaire schema must be an object.")
    unknown_root = set(schema) - _ROOT_KEYS
    if unknown_root:
        raise XLSFormExportError(
            "Unsupported questionnaire properties at $: "
            + ", ".join(sorted(unknown_root))
        )
    if "schema_version" in schema and (
        type(schema["schema_version"]) is not int
        or schema["schema_version"] != 1
    ):
        raise XLSFormExportError(
            "Only questionnaire schema_version 1 can be exported."
        )

    if schema.get("schema_version") == 1:
        diagnostics = validate_questionnaire_schema(schema)
        if not diagnostics["valid"]:
            first = diagnostics["errors"][0]
            raise XLSFormExportError(
                f"Questionnaire schema is invalid at {first['path']}: "
                f"{first['message']}"
            )

    settings = schema.get("settings", {})
    if not isinstance(settings, dict):
        raise XLSFormExportError("$.settings must be an object.")
    settings_row = {
        key: _text(value, f"$.settings.{key}")
        for key, value in settings.items()
    }
    settings_row["form_title"] = _text(title, "$.title")
    settings_row["version"] = _text(
        schema.get("version", version_number), "$.version"
    )
    for key in ("form_id", "default_language"):
        if schema.get(key) not in (None, ""):
            settings_row[key] = _text(schema[key], f"$.{key}")

    survey_rows: list[dict[str, str]] = []
    choice_rows: list[dict[str, str]] = []
    choice_columns: list[str] = []
    seen_choices: set[str] = set()

    def walk(fields, groups, path="$"):
        for node_kind, node in _ordered_nodes(fields, groups, path):
            if not isinstance(node, dict):
                raise XLSFormExportError(f"{path} contains a non-object node.")
            node_path = f"{path}.{node_kind}"
            if node_kind == "field":
                unknown = set(node) - _FIELD_KEYS
                if unknown:
                    raise XLSFormExportError(
                        f"Unsupported question properties at {node_path}: "
                        + ", ".join(sorted(unknown))
                    )
                question_type = node.get("type")
                if not isinstance(question_type, str) or question_type not in _QUESTION_TYPES:
                    raise XLSFormExportError(
                        f"Question type '{question_type}' at {node_path} "
                        "cannot be exported to XLSForm."
                    )
                if "select_multiple" in node:
                    flag = node["select_multiple"]
                    if (
                        not isinstance(flag, (bool, str))
                        or isinstance(flag, str)
                        and flag.strip().lower() not in {
                            "yes", "no", "true", "false", "1", "0",
                        }
                        or _truth(flag) != (question_type == "select_multiple")
                    ):
                        raise XLSFormExportError(
                            f"{node_path}.select_multiple conflicts with its question type."
                        )
                name = node.get("name")
                if not isinstance(name, str) or not _NAME.fullmatch(name):
                    raise XLSFormExportError(
                        f"{node_path}.name must be a valid XLSForm identifier."
                    )
                row = {column: "" for column in _SURVEY_COLUMNS}
                row["type"] = _QUESTION_TYPES[question_type]
                row["name"] = name
                for key in ("label", "hint"):
                    row[key] = _text(node.get(key), f"{node_path}.{key}")
                    row.update(_translation_columns(node, key, node_path))
                if not row["label"].strip():
                    raise XLSFormExportError(
                        f"{node_path}.label must be non-empty text."
                    )
                row["required"] = _required_value(node, node_path)
                for key in (
                    "required_message", "relevant", "constraint",
                    "constraint_message", "calculation", "default",
                    "choice_filter", "appearance", "parameters", "media",
                    "repeat_count",
                ):
                    if key in node:
                        row[key] = _text(node[key], f"{node_path}.{key}")
                read_only = node.get("read_only")
                if read_only is not None and (
                    not isinstance(read_only, (bool, str))
                    or isinstance(read_only, str)
                    and read_only.strip().lower() not in {
                        "yes", "no", "true", "false", "1", "0",
                    }
                ):
                    raise XLSFormExportError(
                        f"{node_path}.read_only must be a boolean or yes/no value."
                    )
                if _truth(read_only):
                    row["read_only"] = "yes"

                if question_type in {"select", "select_multiple"}:
                    list_name = f"{name}_choices"
                    row["type"] = f"{row['type']} {list_name}"
                    choices = node.get("choices")
                    if not isinstance(choices, list) or not choices:
                        raise XLSFormExportError(
                            f"{node_path}.choices must contain at least one choice."
                        )
                    for index, choice in enumerate(choices):
                        choice_path = f"{node_path}.choices[{index}]"
                        if not isinstance(choice, dict):
                            raise XLSFormExportError(
                                f"{choice_path} must be an object."
                            )
                        if not isinstance(choice.get("value"), str) or not choice["value"]:
                            raise XLSFormExportError(
                                f"{choice_path}.value must be non-empty text."
                            )
                        if not isinstance(choice.get("label"), str) or not choice["label"]:
                            raise XLSFormExportError(
                                f"{choice_path}.label must be non-empty text."
                            )
                        choice_key = f"{list_name}:{choice['value']}"
                        if choice_key in seen_choices:
                            raise XLSFormExportError(
                                f"Choice value '{choice['value']}' is duplicated "
                                f"in {node_path}."
                            )
                        seen_choices.add(choice_key)
                        choice_row = {
                            "list_name": list_name,
                            "name": choice["value"],
                            "label": choice["label"],
                        }
                        choice_row.update(
                            _translation_columns(choice, "label", choice_path)
                        )
                        extras = [
                            key for key in choice
                            if key not in {
                                "value", "label", "label_translations",
                            }
                        ]
                        for key in extras:
                            if not isinstance(key, str) or not key:
                                raise XLSFormExportError(
                                    f"{choice_path} has an invalid metadata column."
                                )
                            value = _text(choice[key], f"{choice_path}.{key}")
                            if key.startswith("label::"):
                                existing = choice_row.get(key)
                                if existing and existing != value:
                                    raise XLSFormExportError(
                                        f"{choice_path} has conflicting translated labels for {key}."
                                    )
                            choice_row[key] = value
                            if key not in choice_columns:
                                choice_columns.append(key)
                        for key in choice_row:
                            if key.startswith("label::") and key not in choice_columns:
                                choice_columns.append(key)
                        choice_rows.append(choice_row)

                for key in row:
                    if key.startswith(("label::", "hint::")):
                        row[key] = _text(row[key], f"{node_path}.{key}")
                survey_rows.append(row)
                continue

            unknown = set(node) - _GROUP_KEYS
            if unknown:
                raise XLSFormExportError(
                    f"Unsupported group properties at {node_path}: "
                    + ", ".join(sorted(unknown))
                )
            group_type = node.get("type")
            if not isinstance(group_type, str) or group_type not in {"group", "repeat"}:
                raise XLSFormExportError(
                    f"{node_path}.type must be 'group' or 'repeat'."
                )
            name = node.get("name")
            if not isinstance(name, str) or not _NAME.fullmatch(name):
                raise XLSFormExportError(
                    f"{node_path}.name must be a valid XLSForm identifier."
                )
            row = {
                "type": "begin_repeat" if group_type == "repeat" else "begin_group",
                "name": name,
                "label": _text(node.get("label"), f"{node_path}.label"),
                "required": _required_value(node, node_path),
                "relevant": _text(node.get("relevant"), f"{node_path}.relevant"),
                "repeat_count": _text(
                    node.get("repeat_count"), f"{node_path}.repeat_count"
                ),
                "appearance": _text(
                    node.get("appearance"), f"{node_path}.appearance"
                ),
            }
            if not row["label"].strip():
                raise XLSFormExportError(
                    f"{node_path}.label must be non-empty text."
                )
            row.update(_translation_columns(node, "label", node_path))
            survey_rows.append(row)
            walk(node.get("fields"), node.get("groups"), node_path)
            survey_rows.append({
                "type": "end_repeat" if group_type == "repeat" else "end_group",
                "name": f"{name}_end",
            })

    walk(schema.get("fields", []), schema.get("groups", []))
    if not survey_rows:
        raise XLSFormExportError("Questionnaire has no questions or groups to export.")

    survey_columns = list(_SURVEY_COLUMNS)
    for row in survey_rows:
        for key in row:
            if (key.startswith(("label::", "hint::")) and key not in survey_columns):
                survey_columns.append(key)
    choice_headers = ["list_name", "name", "label", *choice_columns]

    workbook = Workbook()
    survey_sheet = workbook.active
    survey_sheet.title = "survey"
    choices_sheet = workbook.create_sheet("choices")
    settings_sheet = workbook.create_sheet("settings")

    def write_sheet(sheet, headers, rows):
        sheet.append(headers)
        for row in rows:
            cells = []
            for header in headers:
                value = row.get(header, "")
                cells.append("" if value is None else str(value))
            sheet.append(cells)
            for cell in sheet[sheet.max_row]:
                cell.data_type = "s"

    write_sheet(survey_sheet, survey_columns, survey_rows)
    write_sheet(choices_sheet, choice_headers, choice_rows)
    write_sheet(settings_sheet, list(settings_row), [settings_row])

    output = BytesIO()
    workbook.save(output)
    return output.getvalue()
