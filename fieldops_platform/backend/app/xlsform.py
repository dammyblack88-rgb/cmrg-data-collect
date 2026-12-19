"""XLSForm reader. Preserves group/repeat nesting and common XLSForm metadata.

This is a structural importer, not yet a full XForms expression interpreter.
"""
import pandas as pd
from pathlib import Path

_SUPPORTED_XLSFORM_TYPES = {
    "text", "integer", "decimal", "range", "geopoint", "image", "photo",
    "audio", "video", "file", "barcode", "signature", "date", "time",
    "datetime", "calculate", "note", "select_one", "select_multiple",
    "begin_group", "end_group", "begin_repeat", "end_repeat",
}


def _str(value):
    if value is None or pd.isna(value): return ""
    if isinstance(value, float) and value.is_integer(): return str(int(value))
    return str(value).strip()


def _truth(value):
    return _str(value).lower() in {"yes", "true", "1"}

def _required_expression(value):
    text = _str(value)
    if not text or _truth(text) or text.lower() in {"no", "false", "0"}:
        return ""
    return text

def _translations(row, prefix):
    return {str(column).split("::", 1)[1]: _str(value) for column, value in row.items()
            if str(column).startswith(prefix + "::") and _str(value)}

def _label(row, fallback):
    direct = _str(row.get("label"))
    if direct: return direct
    translated = _translations(row, "label")
    return next(iter(translated.values()), fallback)


def map_type(value: str) -> str:
    token = _str(value).lower().split(" ", 1)[0]
    if token in ("select_one", "select_multiple"): return "select" if token == "select_one" else "select_multiple"
    if token in ("integer", "decimal", "range"): return "number"
    if token == "geopoint": return "gps"
    if token in ("image", "photo"): return "photo"
    if token in ("audio", "video", "file", "barcode", "signature"): return token
    if token in ("date", "time", "datetime"): return token
    if token == "calculate": return "calculated"
    if token == "note": return "note"
    if token in ("begin_group", "end_group", "begin_repeat", "end_repeat"): return token
    return "text"


def _field(row, choices):
    raw_type = _str(row.get("type", "text"))
    token, _, list_name = raw_type.partition(" ")
    return {
        "name": _str(row.get("name")), "label": _label(row, _str(row.get("name"))),
        "label_translations": _translations(row, "label"), "hint": _str(row.get("hint")),
        "hint_translations": _translations(row, "hint"), "type": map_type(raw_type),
        "required": _truth(row.get("required")), "required_expression": _required_expression(row.get("required")),
        "required_message": _str(row.get("required_message")),
        "relevant": _str(row.get("relevant")), "constraint": _str(row.get("constraint")),
        "constraint_message": _str(row.get("constraint_message")),
        "calculation": _str(row.get("calculation")), "default": _str(row.get("default")),
        "choice_filter": _str(row.get("choice_filter")), "appearance": _str(row.get("appearance")),
        "read_only": _truth(row.get("read_only")), "repeat_count": _str(row.get("repeat_count")),
        "parameters": _str(row.get("parameters")), "media": _str(row.get("media")),
        "choices": choices.get(list_name, []) if token in ("select_one", "select_multiple") else [],
        "select_multiple": token == "select_multiple",
    }


def parse_upload(path: str, fallback_title: str | None = None) -> dict:
    suffix = Path(path).suffix.lower()
    source_title = fallback_title or Path(path).stem
    if suffix == ".csv":
        frame = pd.read_csv(path).fillna("")
        return {"title": source_title, "fields": [_field(row, {}) for _, row in frame.iterrows()], "groups": [], "source_format": "csv"}
    with pd.ExcelFile(path) as book:
        sheet_names = book.sheet_names
        sheets = {name.lower(): pd.read_excel(book, sheet_name=name).fillna("") for name in sheet_names}
    if "survey" not in sheets:
        frame = sheets[sheet_names[0].lower()]
        return {"title": source_title, "fields": [_field(row, {}) for _, row in frame.iterrows()], "groups": [], "source_format": "spreadsheet"}
    choices = {}
    choice_frame = sheets.get("choices", pd.DataFrame())
    if not choice_frame.empty and {"list_name", "name", "label"}.issubset(choice_frame.columns):
        for _, row in choice_frame.iterrows():
            choices.setdefault(_str(row["list_name"]), []).append({"value": _str(row["name"]), "label": _label(row, _str(row["name"])), "label_translations": _translations(row, "label"), **{str(k): _str(v) for k, v in row.to_dict().items() if k not in {"list_name", "name", "label"} and _str(v)}})
    root = {"fields": [], "groups": []}
    stack = [root]
    for source_order, (_, row) in enumerate(sheets["survey"].iterrows()):
        raw_type = _str(row.get("type", "text"))
        name = _str(row.get("name"))
        type_token = raw_type.lower().split(" ", 1)[0]
        if type_token and type_token not in _SUPPORTED_XLSFORM_TYPES:
            raise ValueError(
                f"Unsupported XLSForm question type '{raw_type}' for "
                f"'{name or 'unnamed question'}' on survey row {source_order + 2}"
            )
        if raw_type.startswith(("begin_group", "begin_repeat")):
            node = {"name": name, "label": _label(row, name),
                    "label_translations": _translations(row, "label"),
                    "type": "repeat" if raw_type.startswith("begin_repeat") else "group",
                    "source_order": source_order,
                    "appearance": _str(row.get("appearance")), "relevant": _str(row.get("relevant")),
                    "fields": [], "groups": [], "repeat_count": _str(row.get("repeat_count")),
                    "required": _truth(row.get("required")),
                    "required_expression": _required_expression(row.get("required"))}
            stack[-1]["groups"].append(node); stack.append(node); continue
        if raw_type.startswith(("end_group", "end_repeat")):
            if len(stack) == 1: raise ValueError(f"Unexpected {raw_type} for {name or 'unnamed group'}")
            expected = "repeat" if raw_type.startswith("end_repeat") else "group"
            if stack[-1]["type"] != expected: raise ValueError(f"Mismatched XLSForm group closing row: {raw_type}")
            stack.pop(); continue
        field = _field(row, choices)
        field["source_order"] = source_order
        stack[-1]["fields"].append(field)
    if len(stack) != 1: raise ValueError(f"Unclosed XLSForm {stack[-1]['type']}: {stack[-1]['name']}")
    settings_frame = sheets.get("settings", pd.DataFrame())
    settings_data = settings_frame.iloc[0].to_dict() if not settings_frame.empty else {}
    settings_data = {str(k): _str(v) for k, v in settings_data.items()}
    return {"title": settings_data.get("form_title") or source_title,
            "form_id": settings_data.get("form_id", ""), "version": settings_data.get("version", ""),
            "default_language": settings_data.get("default_language", ""),
            "fields": root["fields"], "groups": root["groups"],
            "settings": settings_data, "source_format": "xlsform"}
