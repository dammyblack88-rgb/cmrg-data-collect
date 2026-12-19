import csv
import hashlib
import io
import json
import math
import re
import unicodedata
from dataclasses import dataclass
from datetime import date, datetime, timezone
from pathlib import PurePath
from zipfile import BadZipFile

from openpyxl import load_workbook
from openpyxl.utils.exceptions import InvalidFileException


MAX_IMPORT_BYTES = 20 * 1024 * 1024
MAX_IMPORT_ROWS = 10_000
MAX_IMPORT_COLUMNS = 200
MAX_CELL_LENGTH = 20_000
MAX_SELECT_CHOICES = 500

NUMERIC_HEADERS = {
    "accuracy",
    "duration",
    "duration_seconds",
    "elapsed_duration_seconds",
    "gp_accuracy",
    "gp_altitude",
    "gp_latitude",
    "gp_longitude",
    "gps_accuracy",
    "gps_latitude",
    "gps_longitude",
    "latitude",
    "longitude",
}
CHOICE_HEADERS = {
    "region",
    "state",
    "state_code",
    "select_the_state_for_the_outlet",
    "gender",
    "sex",
    "yes_no",
    "employment_status",
    "education_level",
}
ALIASES = {
    "latitude": ("gp_latitude", "gps_latitude", "latitude", "gps_lat"),
    "longitude": ("gp_longitude", "gps_longitude", "longitude", "gps_lon"),
    "gps_accuracy": ("gp_accuracy", "gps_accuracy", "accuracy", "gps_accuracy_m"),
    "duration": ("duration", "duration_seconds", "interview_duration"),
    "submitted_at": ("submission_date", "submitted_at", "submission_time"),
    "started_at": ("start_time", "started_at", "interview_start"),
    "finished_at": ("end_time", "finished_at", "interview_end"),
    "instance_key": ("key", "instance_id", "instanceid", "uuid"),
    "state": (
        "select_the_state_for_the_outlet",
        "state_code",
        "state",
    ),
    "region": ("region", "survey_region"),
    "lga": ("lga", "local_government_area", "local_govt_area", "local_government"),
    "landmark": (
        "landmark",
        "nearest_landmark",
        "location_landmark",
        "nearest_street",
        "street",
        "town",
    ),
    "household_id": (
        "household_id",
        "householdid",
        "hh_id",
        "household_code",
        "respondent_id",
    ),
    "outlet_code": (
        "retailer_s_code",
        "retailers_code",
        "retailer_code",
        "outlet_code",
        "distributor_code",
    ),
    "interviewer": (
        "interviewer_s_name",
        "interviewers_name",
        "interviewer_name",
        "enumerator_name",
    ),
    "interviewer_phone": (
        "interviewer_s_phone_number",
        "interviewers_phone_number",
        "interviewer_phone",
        "enumerator_phone",
    ),
    "username": ("username", "user_name", "enumerator_username"),
}
DATE_FORMATS = (
    "%d-%b-%Y %H:%M:%S",
    "%d-%B-%Y %H:%M:%S",
    "%Y-%m-%d %H:%M:%S",
    "%Y-%m-%dT%H:%M:%S",
    "%m/%d/%Y %H:%M:%S",
)


class ImportFileError(ValueError):
    pass


@dataclass(frozen=True)
class ParsedRow:
    row_number: int
    cells: list[str]
    alignment_repaired: bool = False
    column_count_mismatch: bool = False


@dataclass(frozen=True)
class PreparedRow:
    row_number: int
    instance_id: str
    answers: dict
    latitude: float | None
    longitude: float | None
    gps_accuracy: float | None
    duration_seconds: int
    submitted_at: datetime
    device_started_at: datetime | None
    device_finished_at: datetime | None
    quality_flags: list[str]
    alignment_repaired: bool


def normalize_import_header(value: str) -> str:
    value = str(value or "").replace("’", "_").replace("‘", "_").replace("'", "_")
    ascii_value = unicodedata.normalize("NFKD", value).encode("ascii", "ignore").decode()
    return re.sub(r"[^a-zA-Z0-9]+", "_", ascii_value).strip("_").lower()


def _cell_text(value) -> str:
    if value is None:
        return ""
    if isinstance(value, datetime):
        return value.isoformat(sep=" ")
    if isinstance(value, date):
        return value.isoformat()
    if isinstance(value, bool):
        return "true" if value else "false"
    if isinstance(value, float) and value.is_integer():
        return str(int(value))
    result = str(value).strip()
    if len(result) > MAX_CELL_LENGTH:
        raise ImportFileError("A cell exceeds the 20,000-character import limit.")
    return result


def _read_csv(payload: bytes) -> tuple[list[str], list[tuple[int, list[str]]]]:
    try:
        text = payload.decode("utf-8-sig")
    except UnicodeDecodeError as exc:
        raise ImportFileError("CSV files must use UTF-8 encoding.") from exc

    sample = text[:8192]
    try:
        dialect = csv.Sniffer().sniff(sample, delimiters=",;\t")
    except csv.Error:
        dialect = csv.excel

    reader = csv.reader(io.StringIO(text, newline=""), dialect)
    try:
        header_cells = next(reader)
    except StopIteration as exc:
        raise ImportFileError("The uploaded file is empty.") from exc
    headers = [_cell_text(value) for value in header_cells]
    rows = []
    for row_number, values in enumerate(reader, start=2):
        if not any(_cell_text(value) for value in values):
            continue
        rows.append((row_number, [_cell_text(value) for value in values]))
        if len(rows) > MAX_IMPORT_ROWS:
            raise ImportFileError(f"CSV files may contain at most {MAX_IMPORT_ROWS:,} data rows.")
    return headers, rows


def _read_xlsx(payload: bytes) -> tuple[list[str], list[tuple[int, list[str]]]]:
    try:
        workbook = load_workbook(io.BytesIO(payload), read_only=True, data_only=True)
    except (BadZipFile, InvalidFileException, OSError, ValueError, KeyError) as exc:
        raise ImportFileError("The uploaded Excel file is invalid or unreadable.") from exc
    try:
        if not workbook.worksheets:
            raise ImportFileError("The uploaded Excel file has no worksheets.")
        sheet = workbook.active
        iterator = sheet.iter_rows(values_only=True)
        try:
            header_cells = next(iterator)
        except StopIteration as exc:
            raise ImportFileError("The uploaded worksheet is empty.") from exc
        headers = [_cell_text(value) for value in header_cells]
        rows = []
        for row_number, values in enumerate(iterator, start=2):
            cells = [_cell_text(value) for value in values]
            if not any(cells):
                continue
            rows.append((row_number, cells))
            if len(rows) > MAX_IMPORT_ROWS:
                raise ImportFileError(f"Excel files may contain at most {MAX_IMPORT_ROWS:,} data rows.")
        return headers, rows
    finally:
        workbook.close()


def parse_import_file(filename: str, payload: bytes) -> tuple[list[str], list[ParsedRow]]:
    if not payload:
        raise ImportFileError("Choose a non-empty CSV or Excel file.")
    if len(payload) > MAX_IMPORT_BYTES:
        raise ImportFileError("CSV and Excel imports must be 20 MB or smaller.")

    suffix = PurePath(re.split(r"[\\/]", filename or "")[-1]).suffix.lower()
    if suffix == ".csv":
        headers, raw_rows = _read_csv(payload)
    elif suffix == ".xlsx":
        headers, raw_rows = _read_xlsx(payload)
    else:
        raise ImportFileError("Only .csv and .xlsx submission files are supported.")

    if not headers or len(headers) > MAX_IMPORT_COLUMNS:
        raise ImportFileError(f"Files must contain between 1 and {MAX_IMPORT_COLUMNS} columns.")
    normalized_headers = [
        normalize_import_header(header) or f"column_{index + 1}"
        for index, header in enumerate(headers)
    ]
    if len(set(normalized_headers)) != len(normalized_headers):
        raise ImportFileError("Column names must be unique after normalization.")

    keys = [normalize_import_header(header) for header in headers]
    audio1_index = next(
        (index for index, key in enumerate(keys) if key in {"audio1", "audio_1"}),
        None,
    )
    latitude_index = _alias_index(keys, ALIASES["latitude"])
    longitude_index = _alias_index(keys, ALIASES["longitude"])
    outlet_index = _alias_index(keys, ALIASES["outlet_code"])

    parsed_rows = []
    for row_number, cells in raw_rows:
        if len(cells) > len(headers):
            raise ImportFileError(
                f"Row {row_number} has more values than the header; correct its delimiters before importing."
            )
        if len(cells) == len(headers):
            parsed_rows.append(ParsedRow(row_number, cells))
            continue

        difference = len(headers) - len(cells)
        candidate = None
        if audio1_index is not None:
            candidate = (
                cells[:audio1_index + 1]
                + [""] * difference
                + cells[audio1_index + 1:]
            )
        if candidate is not None and _has_valid_survey_tail(
            candidate, latitude_index, longitude_index, outlet_index,
        ):
            parsed_rows.append(ParsedRow(row_number, candidate, alignment_repaired=True))
        else:
            parsed_rows.append(ParsedRow(
                row_number,
                cells + [""] * difference,
                column_count_mismatch=True,
            ))

    if not parsed_rows:
        raise ImportFileError("The uploaded file has no non-empty data rows.")
    return headers, parsed_rows


def _alias_index(keys: list[str], aliases: tuple[str, ...]) -> int | None:
    return next((keys.index(alias) for alias in aliases if alias in keys), None)


def _has_valid_survey_tail(
    cells: list[str],
    latitude_index: int | None,
    longitude_index: int | None,
    outlet_index: int | None,
) -> bool:
    if latitude_index is None or longitude_index is None or outlet_index is None:
        return False
    code = cells[outlet_index].strip()
    if not re.fullmatch(r"[RD]-[A-Z0-9-]+", code, flags=re.IGNORECASE):
        return False
    latitude = _finite_number(cells[latitude_index])
    longitude = _finite_number(cells[longitude_index])
    return (
        latitude is not None and -90 <= latitude <= 90
        and longitude is not None and -180 <= longitude <= 180
    )


def _finite_number(value) -> float | None:
    try:
        number = float(str(value).strip())
    except (TypeError, ValueError):
        return None
    return number if math.isfinite(number) else None


def _field_keys(headers: list[str]) -> list[str]:
    result = []
    for index, header in enumerate(headers):
        key = normalize_import_header(header) or f"column_{index + 1}"
        result.append(key)
    return result


def _category_mapping(keys: list[str]) -> dict[str, str]:
    mapping = {}
    for category, aliases in ALIASES.items():
        index = _alias_index(keys, aliases)
        if index is not None:
            mapping[category] = keys[index]
    return mapping


def _as_datetime(value: str) -> datetime | None:
    raw = value.strip()
    if not raw:
        return None
    normalized = raw.replace("Z", "+00:00")
    try:
        parsed = datetime.fromisoformat(normalized)
    except ValueError:
        parsed = None
        for date_format in DATE_FORMATS:
            try:
                parsed = datetime.strptime(raw, date_format)
                break
            except ValueError:
                continue
        if parsed is None:
            return None
    if parsed.tzinfo is None:
        return parsed.replace(tzinfo=timezone.utc)
    return parsed.astimezone(timezone.utc)


def _numeric_field(key: str, headers: list[str], index: int, columns: list[list[str]]) -> bool:
    if key in NUMERIC_HEADERS:
        return True
    if any(token in key for token in ("phone", "mobile", "code", "uuid", "instance", "key")):
        return False
    values = [row[index].strip() for row in columns if row[index].strip()]
    return bool(values) and all(_finite_number(value) is not None for value in values)


def _schema_field(
    header: str,
    key: str,
    index: int,
    rows: list[ParsedRow],
    numeric: bool,
) -> dict:
    field = {
        "name": key,
        "label": header.strip() or f"Column {index + 1}",
        "type": "number" if numeric else "text",
        "required": False,
    }
    if numeric:
        return field

    values = []
    seen = set()
    for row in rows:
        value = row.cells[index].strip()
        if value and value not in seen:
            values.append(value)
            seen.add(value)
        if len(values) > MAX_SELECT_CHOICES:
            return field
    sensitive_header = any(
        token in key
        for token in ("name", "phone", "mobile", "address", "email", "code", "id", "key", "audio")
    )
    if values and (
        key in CHOICE_HEADERS
        or (len(values) <= 12 and not sensitive_header)
    ):
        field["type"] = "select"
        field["choices"] = [{"value": value, "label": value} for value in values]
    return field


def _audio_key(key: str) -> bool:
    return "audio" in key or "recording" in key or "voice_recording" in key


def _clean_value(value: str, key: str, row_number: int) -> tuple[str, bool]:
    if "surveycto.com" not in value.casefold():
        return value, False
    if _audio_key(key):
        return f"local-demo-audio/row-{row_number:04d}/{key}.wav", True
    return "[external SurveyCTO reference removed]", True


def _build_instance_id(project_id: int, source_key: str, row_number: int, answers: dict) -> str:
    identity = source_key.strip()
    if not identity:
        identity = f"{row_number}:{json.dumps(answers, sort_keys=True, ensure_ascii=True, default=str)}"
    digest = hashlib.sha256(f"{project_id}:{identity}".encode("utf-8")).hexdigest()
    return f"import:{project_id}:{digest}"


def prepare_import_rows(
    headers: list[str],
    rows: list[ParsedRow],
    project_id: int,
    gps_max_accuracy_meters: float,
    *,
    now: datetime | None = None,
) -> tuple[dict, list[PreparedRow], dict[str, str], int]:
    keys = _field_keys(headers)
    category_mapping = _category_mapping(keys)
    field_columns = list(zip(keys, range(len(headers))))
    numeric_fields = {
        key: _numeric_field(
            key, headers, index, [row.cells for row in rows],
        )
        for key, index in field_columns
    }
    schema_fields = [
        _schema_field(header, key, index, rows, numeric_fields[key])
        for index, (header, key) in enumerate(zip(headers, keys))
    ]
    audio_columns = [key for key in keys if _audio_key(key)]
    populated_audio_columns = {
        key for index, key in enumerate(keys)
        if key in audio_columns and any(row.cells[index].strip() for row in rows)
    }
    required_audio_columns = populated_audio_columns | {
        key for key in audio_columns if key in {"audio1", "audio_1"}
    }
    scrubbed_reference_count = 0
    prepared = []
    seen_instance_ids = set()
    imported_at = now or datetime.now(timezone.utc)
    if imported_at.tzinfo is None:
        imported_at = imported_at.replace(tzinfo=timezone.utc)

    for row in rows:
        answers = {}
        row_flags = []
        for index, key in enumerate(keys):
            value, scrubbed = _clean_value(row.cells[index], key, row.row_number)
            scrubbed_reference_count += int(scrubbed)
            if numeric_fields[key] and value:
                number = _finite_number(value)
                if number is None:
                    answers[key] = value
                    row_flags.append(f"invalid_numeric_value_{key}")
                else:
                    answers[key] = int(number) if number.is_integer() else number
            else:
                answers[key] = value
        if row.column_count_mismatch:
            row_flags.append("import_row_column_count_mismatch")
        for key in required_audio_columns:
            if not str(answers.get(key, "")).strip():
                row_flags.append(f"missing_audio_reference_{key}")

        latitude = _finite_number(str(answers.get(category_mapping.get("latitude", ""), "")))
        longitude = _finite_number(str(answers.get(category_mapping.get("longitude", ""), "")))
        accuracy = _finite_number(str(answers.get(category_mapping.get("gps_accuracy", ""), "")))
        if (latitude is None) != (longitude is None):
            row_flags.append("incomplete_import_gps_coordinates")
        if latitude is not None and not -90 <= latitude <= 90:
            row_flags.append("invalid_import_latitude")
            latitude = None
        if longitude is not None and not -180 <= longitude <= 180:
            row_flags.append("invalid_import_longitude")
            longitude = None
        if accuracy is not None and accuracy > gps_max_accuracy_meters:
            row_flags.append("gps_accuracy_over_policy_limit")
        if accuracy is not None and accuracy < 0:
            row_flags.append("invalid_import_gps_accuracy")
            accuracy = None

        username = str(answers.get(category_mapping.get("username", ""), "")).casefold()
        if "not yet authenticated" in username or "not authenticated" in username:
            row_flags.append("unverified_import_username")
        interviewer_key = category_mapping.get("interviewer")
        if interviewer_key is not None:
            interviewer = str(answers.get(interviewer_key, "")).strip()
            if not interviewer:
                row_flags.append("missing_interviewer_name")
            else:
                geography = {
                    str(answers.get(category_mapping.get(key, ""), "")).strip().casefold()
                    for key in ("state", "region")
                }
                if interviewer.casefold() in geography:
                    row_flags.append("malformed_interviewer_entry")
        interviewer_phone_key = category_mapping.get("interviewer_phone")
        if interviewer_phone_key is not None:
            phone = str(answers.get(interviewer_phone_key, "")).strip()
            digits = re.sub(r"\D", "", phone)
            if phone and not 7 <= len(digits) <= 15:
                row_flags.append("malformed_interviewer_entry")

        duration_value = _finite_number(
            str(answers.get(category_mapping.get("duration", ""), "")),
        )
        duration_seconds = max(0, int(duration_value)) if duration_value is not None else 0
        submitted_at = _as_datetime(
            str(answers.get(category_mapping.get("submitted_at", ""), "")),
        )
        if submitted_at is None:
            submitted_at = imported_at
            row_flags.append("missing_or_invalid_import_submission_date")
        started_at = _as_datetime(
            str(answers.get(category_mapping.get("started_at", ""), "")),
        )
        finished_at = _as_datetime(
            str(answers.get(category_mapping.get("finished_at", ""), "")),
        )
        if duration_value is None and category_mapping.get("duration"):
            row_flags.append("invalid_import_duration")

        source_key = str(answers.get(category_mapping.get("instance_key", ""), ""))
        instance_id = _build_instance_id(project_id, source_key, row.row_number, answers)
        if instance_id in seen_instance_ids:
            raise ImportFileError("The file contains duplicate instance identifiers.")
        seen_instance_ids.add(instance_id)
        prepared.append(PreparedRow(
            row_number=row.row_number,
            instance_id=instance_id,
            answers=answers,
            latitude=latitude,
            longitude=longitude,
            gps_accuracy=accuracy,
            duration_seconds=duration_seconds,
            submitted_at=submitted_at,
            device_started_at=started_at,
            device_finished_at=finished_at,
            quality_flags=sorted(set(row_flags)),
            alignment_repaired=row.alignment_repaired,
        ))

    coordinate_counts = {}
    for row in prepared:
        if row.latitude is None or row.longitude is None:
            continue
        point = (round(row.latitude, 5), round(row.longitude, 5))
        coordinate_counts[point] = coordinate_counts.get(point, 0) + 1
    for row in prepared:
        if row.latitude is None or row.longitude is None:
            continue
        point = (round(row.latitude, 5), round(row.longitude, 5))
        if coordinate_counts[point] > 1:
            row.quality_flags.append("clustered_gps_coordinates")
            row.quality_flags.sort()

    schema = {
        "schema_version": 1,
        "title": "Imported submissions",
        "fields": schema_fields,
        "groups": [],
    }
    mapped_columns = {
        category: keys[index]
        for category, aliases in ALIASES.items()
        if (index := _alias_index(keys, aliases)) is not None
    }
    return schema, prepared, mapped_columns, scrubbed_reference_count


def safe_import_title(filename: str) -> str:
    basename = re.split(r"[\\/]", filename or "")[-1]
    clean = re.sub(r"[\x00-\x1f<>:\"|?*]", "_", basename).strip(" .")
    return clean[:160] or "uploaded-data"
