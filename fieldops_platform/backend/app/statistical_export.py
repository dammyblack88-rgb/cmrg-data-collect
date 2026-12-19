import json
import math
import re
import tempfile
from pathlib import Path
from typing import Any


METADATA_LABELS = {
    "submission_id": "Submission ID",
    "unique_instance_id": "Unique instance ID",
    "form_id": "Questionnaire ID",
    "form_title": "Questionnaire title",
    "form_version_id": "Questionnaire version ID",
    "form_version_number": "Questionnaire version",
    "project_id": "Project ID",
    "enumerator_id": "Field worker ID",
    "enumerator_name": "Field worker name",
    "enumerator_email": "Field worker email",
    "submitted_at": "Submitted at (UTC)",
    "review_status": "Review status",
    "review_note": "Review note",
    "latitude": "Submission latitude",
    "longitude": "Submission longitude",
    "gps_accuracy": "GPS accuracy (m)",
    "gps_captured_at": "GPS captured at (UTC)",
    "geofence_verified": "Geofence verified",
    "distance_from_target_m": "Distance from target (m)",
    "duration_seconds": "Interview duration (s)",
    "device_started_at": "Device interview started at",
    "device_finished_at": "Device interview finished at",
    "device_submitted_at": "Device submission time",
    "elapsed_duration_seconds": "Elapsed duration (s)",
    "active_duration_seconds": "Active duration (s)",
    "pause_count": "Interview pause count",
    "timing_events": "Interview timing events (JSON)",
    "quality_flags": "Quality flags",
    "audio_transcript": "Audio transcript",
    "audio_transcription_quality": "Audio transcription review status",
    "audio_transcription_confidence": "Audio transcription confidence",
}

_METADATA_COLUMNS = tuple(METADATA_LABELS)
_NUMERIC_METADATA = {
    "submission_id", "form_id", "form_version_id", "form_version_number",
    "project_id", "enumerator_id", "latitude", "longitude", "gps_accuracy",
    "distance_from_target_m", "duration_seconds", "elapsed_duration_seconds",
    "active_duration_seconds", "pause_count",
}
_BOOLEAN_METADATA = {"geofence_verified"}
_SAFE_NAME = re.compile(r"[^A-Za-z0-9_]+")
_MAX_VARIABLE_NAME = 32
_MAX_VARIABLE_LABEL = 80


class StatisticalExportError(ValueError):
    pass


def _walk_fields(schema: Any):
    if not isinstance(schema, dict):
        return

    def walk(fields, groups, parent_path):
        for field in fields if isinstance(fields, list) else []:
            if not isinstance(field, dict) or not isinstance(field.get("name"), str):
                continue
            path = ".".join((*parent_path, field["name"]))
            yield path, field
        for group in groups if isinstance(groups, list) else []:
            if not isinstance(group, dict) or not isinstance(group.get("name"), str):
                continue
            path = ".".join((*parent_path, group["name"]))
            if group.get("type") == "repeat":
                yield path, {
                    "name": group["name"],
                    "label": group.get("label", group["name"]),
                    "type": "repeat",
                }
            else:
                yield from walk(group.get("fields"), group.get("groups"), (*parent_path, group["name"]))

    yield from walk(schema.get("fields"), schema.get("groups"), ())


def _extract_answers(schema: Any, answers: Any) -> dict[str, Any]:
    if not isinstance(answers, dict):
        return {}
    if not isinstance(schema, dict):
        return {str(key): value for key, value in answers.items()}

    result = {}

    def walk(fields, groups, scope, parent_path):
        if not isinstance(scope, dict):
            return
        known_names = set()
        for field in fields if isinstance(fields, list) else []:
            if not isinstance(field, dict) or not isinstance(field.get("name"), str):
                continue
            name = field["name"]
            known_names.add(name)
            path = ".".join((*parent_path, name))
            if name in scope:
                result[path] = scope[name]
        for group in groups if isinstance(groups, list) else []:
            if not isinstance(group, dict) or not isinstance(group.get("name"), str):
                continue
            name = group["name"]
            known_names.add(name)
            path = ".".join((*parent_path, name))
            value = scope.get(name)
            if group.get("type") == "repeat":
                if name in scope:
                    result[path] = value
            elif isinstance(value, dict):
                walk(group.get("fields"), group.get("groups"), value, (*parent_path, name))
        for name, value in scope.items():
            if name not in known_names:
                result.setdefault(".".join((*parent_path, str(name))), value)

    walk(schema.get("fields"), schema.get("groups"), answers, ())
    return result


def _json_text(value: Any) -> str | None:
    if value is None:
        return None
    if isinstance(value, (dict, list)):
        return json.dumps(value, ensure_ascii=False, separators=(",", ":"), sort_keys=True)
    if isinstance(value, bool):
        return "true" if value else "false"
    return str(value)


def _number(value: Any, path: str) -> float | None:
    if value is None or value == "":
        return None
    if isinstance(value, bool):
        raise StatisticalExportError(f"Question '{path}' contains a non-numeric answer.")
    try:
        number = float(value)
    except (TypeError, ValueError, OverflowError) as exc:
        raise StatisticalExportError(
            f"Question '{path}' contains a non-numeric answer."
        ) from exc
    if not math.isfinite(number):
        raise StatisticalExportError(f"Question '{path}' contains a non-finite number.")
    return number


def _unique_variable_name(raw_name: str, used_names: set[str]) -> str:
    normalized = _SAFE_NAME.sub("_", raw_name).strip("_") or "variable"
    if not normalized[0].isalpha() and normalized[0] != "_":
        normalized = f"v_{normalized}"
    normalized = normalized[:_MAX_VARIABLE_NAME]
    candidate = normalized
    suffix = 2
    while candidate.casefold() in used_names:
        ending = f"_{suffix}"
        candidate = f"{normalized[:_MAX_VARIABLE_NAME - len(ending)]}{ending}"
        suffix += 1
    used_names.add(candidate.casefold())
    return candidate


def _short_label(value: Any) -> str:
    return str(value or "").replace("\r", " ").replace("\n", " ")[:_MAX_VARIABLE_LABEL]


def _version_schema_map(questionnaire_schemas: dict[int, list[dict]]):
    versions_by_form = {}
    fields_by_form_path = {}
    for form_id, versions in questionnaire_schemas.items():
        versions_by_form[form_id] = {}
        for version in versions:
            version_id = version.get("version_id")
            schema = version.get("schema")
            versions_by_form[form_id][version_id] = schema
            fields = dict(_walk_fields(schema))
            for path, field in fields.items():
                fields_by_form_path.setdefault((form_id, path), []).append(field)
    return versions_by_form, fields_by_form_path


def build_statistical_dataframe(rows: list[dict], questionnaire_schemas: dict[int, list[dict]]):
    import pandas as pd

    versions_by_form, fields_by_form_path = _version_schema_map(
        questionnaire_schemas,
    )
    extracted_rows = []
    for row in rows:
        form_id = row.get("form_id")
        version_id = row.get("form_version_id")
        schema = versions_by_form.get(form_id, {}).get(version_id)
        if schema is None:
            schema = versions_by_form.get(form_id, {}).get(None)
        answer_values = row.get("_answers", {
            key: value for key, value in row.items()
            if key not in METADATA_LABELS
        })
        answers = _extract_answers(schema, answer_values)
        extracted_rows.append((row, answers))
        for path in answers:
            fields_by_form_path.setdefault((form_id, path), [{
                "name": path.rsplit(".", 1)[-1],
                "label": path,
                "type": "text",
            }])

    used_names = {name.casefold() for name in _METADATA_COLUMNS}
    field_specs = {}
    value_labels = {}
    labels = dict(METADATA_LABELS)

    for (form_id, path), definitions in sorted(
        fields_by_form_path.items(),
        key=lambda item: (item[0][0] or 0, item[0][1]),
    ):
        types = {field.get("type", "text") for field in definitions}
        field_type = types.pop() if len(types) == 1 else "text"
        question_labels = {
            str(field.get("label") or path)
            for field in definitions
        }
        question_label = (
            next(iter(question_labels))
            if len(question_labels) == 1
            else f"{path} (label varies by version)"
        )
        base_name = f"f{form_id}_{path}"
        if field_type == "select":
            column = _unique_variable_name(base_name, used_names)
            choices = {}
            labels_by_choice = {}
            for field in definitions:
                for choice in field.get("choices", []) if isinstance(field.get("choices"), list) else []:
                    if not isinstance(choice, dict):
                        continue
                    choice_value = choice.get("value", choice.get("name"))
                    if choice_value is None:
                        continue
                    code = str(choice_value)
                    choices.setdefault(code, len(choices) + 1)
                    labels_by_choice.setdefault(code, set()).add(
                        str(choice.get("label") or choice_value),
                    )
            for row, answers in extracted_rows:
                if row.get("form_id") == form_id and path in answers and answers[path] is not None:
                    code = str(answers[path])
                    if code not in choices:
                        choices[code] = len(choices) + 1
                        labels_by_choice[code] = {code}
            value_labels[column] = {
                code: _short_label(next(iter(labels_by_choice[value])) if len(labels_by_choice[value]) == 1 else value)
                for value, code in choices.items()
            }
            labels[column] = _short_label(question_label)
            field_specs[(form_id, path)] = {
                "type": field_type,
                "column": column,
                "choices": choices,
            }
        elif field_type == "select_multiple":
            choices = {}
            choice_labels = {}
            for field in definitions:
                for choice in field.get("choices", []) if isinstance(field.get("choices"), list) else []:
                    if not isinstance(choice, dict):
                        continue
                    choice_value = choice.get("value", choice.get("name"))
                    if choice_value is None:
                        continue
                    code = str(choice_value)
                    choices.setdefault(code, len(choices) + 1)
                    choice_labels.setdefault(code, set()).add(
                        str(choice.get("label") or choice_value),
                    )
            for row, answers in extracted_rows:
                if row.get("form_id") == form_id and path in answers:
                    selected = answers[path]
                    if selected is None:
                        continue
                    if not isinstance(selected, list) or any(not isinstance(item, str) for item in selected):
                        raise StatisticalExportError(
                            f"Question '{path}' contains an invalid multiple-choice answer."
                        )
                    for code in selected:
                        if code not in choices:
                            choices[code] = len(choices) + 1
                            choice_labels[code] = {code}
            columns = {}
            for value in choices:
                column = _unique_variable_name(f"{base_name}_{value}", used_names)
                columns[value] = column
                labels[column] = _short_label(
                    f"{question_label}: "
                    f"{next(iter(choice_labels[value])) if len(choice_labels[value]) == 1 else value}",
                )
                value_labels[column] = {0: "Not selected", 1: "Selected"}
            field_specs[(form_id, path)] = {
                "type": field_type,
                "columns": columns,
                "choices": choices,
            }
        else:
            column = _unique_variable_name(base_name, used_names)
            labels[column] = _short_label(question_label)
            spec = {"type": field_type, "column": column}
            if field_type == "calculated":
                calculated_values = [
                    answers[path]
                    for row, answers in extracted_rows
                    if row.get("form_id") == form_id
                    and path in answers
                    and answers[path] not in (None, "")
                ]
                spec["numeric"] = True
                for value in calculated_values:
                    try:
                        _number(value, path)
                    except StatisticalExportError:
                        spec["numeric"] = False
                        break
            field_specs[(form_id, path)] = spec

    for column, label in METADATA_LABELS.items():
        labels[column] = _short_label(label)
    columns = [*_METADATA_COLUMNS]
    for spec in field_specs.values():
        if spec["type"] == "select_multiple":
            columns.extend(spec["columns"].values())
        else:
            columns.append(spec["column"])

    records = []
    for row, answers in extracted_rows:
        form_id = row.get("form_id")
        record = {}
        for column in _METADATA_COLUMNS:
            value = row.get(column)
            if column in _NUMERIC_METADATA:
                record[column] = _number(value, column)
            elif column in _BOOLEAN_METADATA:
                record[column] = None if value is None else int(bool(value))
            elif column == "timing_events":
                record[column] = _json_text(value)
            else:
                record[column] = _json_text(value)

        for (spec_form_id, path), spec in field_specs.items():
            if spec_form_id != form_id or path not in answers:
                continue
            value = answers[path]
            if spec["type"] == "select":
                record[spec["column"]] = (
                    None if value is None else spec["choices"][str(value)]
                )
            elif spec["type"] == "select_multiple":
                if value is None:
                    for column in spec["columns"].values():
                        record[column] = None
                else:
                    selected = set(value)
                    for code, column in spec["columns"].items():
                        record[column] = int(code in selected)
            elif spec["type"] == "number":
                record[spec["column"]] = _number(value, path)
            elif spec["type"] == "calculated":
                if value is None:
                    record[spec["column"]] = None
                elif spec["numeric"]:
                    record[spec["column"]] = _number(value, path)
                else:
                    record[spec["column"]] = _json_text(value)
            else:
                record[spec["column"]] = _json_text(value)

        records.append(record)

    dataframe = pd.DataFrame.from_records(records, columns=columns)
    for column in _NUMERIC_METADATA:
        if column in dataframe:
            dataframe[column] = pd.to_numeric(dataframe[column], errors="raise")
    for column in _BOOLEAN_METADATA:
        if column in dataframe:
            dataframe[column] = pd.to_numeric(dataframe[column], errors="raise")
    return dataframe, labels, value_labels


def write_statistical_export(
    rows: list[dict],
    questionnaire_schemas: dict[int, list[dict]],
    format_name: str,
) -> bytes:
    import pyreadstat

    if format_name not in {"sav", "dta"}:
        raise StatisticalExportError("Choose a supported statistical file format.")
    dataframe, column_labels, value_labels = build_statistical_dataframe(
        rows,
        questionnaire_schemas,
    )
    suffix = f".{format_name}"
    with tempfile.TemporaryDirectory(prefix="cmrg-statistical-export-") as directory:
        path = Path(directory) / f"field-submissions{suffix}"
        if format_name == "sav":
            pyreadstat.write_sav(
                dataframe,
                str(path),
                file_label="CMRG field submissions",
                column_labels=column_labels,
                variable_value_labels=value_labels,
                compress=True,
            )
        else:
            pyreadstat.write_dta(
                dataframe,
                str(path),
                file_label="CMRG field submissions",
                column_labels=column_labels,
                variable_value_labels=value_labels,
                version=15,
            )
        return path.read_bytes()
