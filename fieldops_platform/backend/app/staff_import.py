import csv
import io
import re
from pathlib import PurePath
from zipfile import BadZipFile

from openpyxl import load_workbook
from openpyxl.utils.exceptions import InvalidFileException


MAX_STAFF_IMPORT_BYTES = 5 * 1024 * 1024
MAX_STAFF_IMPORT_ROWS = 500

DEPARTMENTS = (
    "Research and Project Management",
    "Field Operations",
    "Data Processing and Analytics",
    "Situation Room",
    "Quality Assurance",
    "Administration",
    "IT and Technical Support",
)

ROLE_ALIASES = {
    "enumerator": "enumerator",
    "field enumerator": "enumerator",
    "field worker": "enumerator",
    "supervisor": "supervisor",
    "field supervisor": "supervisor",
    "research manager": "research_manager",
    "research_manager": "research_manager",
    "researcher": "researcher",
    "survey author": "researcher",
    "situation room officer": "situation_room_officer",
    "situation_room_officer": "situation_room_officer",
    "data analyst": "data_analyst",
    "data_analyst": "data_analyst",
    "finance": "finance",
    "finance officer": "finance",
    "organization administrator": "org_admin",
    "administrator": "org_admin",
    "org admin": "org_admin",
    "org_admin": "org_admin",
}

DEPARTMENT_ALIASES = {
    re.sub(r"[^a-z0-9]+", " ", value.lower()).strip(): value
    for value in DEPARTMENTS
}
DEPARTMENT_ALIASES.update({
    "research project management": "Research and Project Management",
    "research and project management": "Research and Project Management",
    "research project": "Research and Project Management",
})


class StaffImportError(ValueError):
    pass


def normalize_header(value) -> str:
    text = str(value or "").strip().lower()
    text = re.sub(r"[^a-z0-9]+", "_", text).strip("_")
    aliases = {
        "name": "full_name",
        "fullname": "full_name",
        "staff_name": "full_name",
        "telephone": "phone",
        "mobile": "phone",
        "mobile_number": "phone",
        "email_address": "email",
        "staff_role": "role",
        "department_name": "department",
    }
    return aliases.get(text, text)


def normalize_role(value) -> str:
    key = re.sub(r"[^a-z0-9]+", " ", str(value or "").lower()).strip()
    return ROLE_ALIASES.get(key, "")


def normalize_department(value) -> str:
    key = re.sub(r"[^a-z0-9]+", " ", str(value or "").lower()).strip()
    return DEPARTMENT_ALIASES.get(key, "")


def _cell_text(value) -> str:
    if value is None:
        return ""
    text = str(value).strip()
    if len(text) > 20_000:
        raise StaffImportError("A staff import cell exceeds 20,000 characters.")
    return text


def parse_staff_import(filename: str, payload: bytes) -> tuple[list[str], list[tuple[int, list[str]]]]:
    if not payload:
        raise StaffImportError("Choose a non-empty CSV or Excel file.")
    if len(payload) > MAX_STAFF_IMPORT_BYTES:
        raise StaffImportError("Staff imports must be 5 MB or smaller.")

    suffix = PurePath(filename or "").suffix.lower()
    if suffix == ".csv":
        try:
            text = payload.decode("utf-8-sig")
        except UnicodeDecodeError as exc:
            raise StaffImportError("CSV files must use UTF-8 encoding.") from exc
        try:
            dialect = csv.Sniffer().sniff(text[:8192], delimiters=",;\t")
        except csv.Error:
            dialect = csv.excel
        reader = csv.reader(io.StringIO(text, newline=""), dialect)
        try:
            headers = [_cell_text(value) for value in next(reader)]
        except StopIteration as exc:
            raise StaffImportError("The uploaded file is empty.") from exc
        rows = []
        for row_number, values in enumerate(reader, start=2):
            cells = [_cell_text(value) for value in values]
            if not any(cells):
                continue
            rows.append((row_number, cells))
    elif suffix == ".xlsx":
        try:
            workbook = load_workbook(io.BytesIO(payload), read_only=True, data_only=True)
        except (BadZipFile, InvalidFileException, OSError, ValueError, KeyError) as exc:
            raise StaffImportError("The uploaded Excel file is invalid or unreadable.") from exc
        try:
            if not workbook.worksheets:
                raise StaffImportError("The uploaded Excel file has no worksheets.")
            iterator = workbook.active.iter_rows(values_only=True)
            try:
                headers = [_cell_text(value) for value in next(iterator)]
            except StopIteration as exc:
                raise StaffImportError("The uploaded worksheet is empty.") from exc
            rows = []
            for row_number, values in enumerate(iterator, start=2):
                cells = [_cell_text(value) for value in values]
                if not any(cells):
                    continue
                rows.append((row_number, cells))
        finally:
            workbook.close()
    else:
        raise StaffImportError("Only .csv and .xlsx staff import files are supported.")

    if len(rows) > MAX_STAFF_IMPORT_ROWS:
        raise StaffImportError(f"Staff imports may contain at most {MAX_STAFF_IMPORT_ROWS:,} data rows.")
    if not headers or len(headers) > 100:
        raise StaffImportError("Staff imports must contain between 1 and 100 columns.")
    return headers, rows


def preview_staff_rows(headers: list[str], raw_rows: list[tuple[int, list[str]]]) -> list[dict]:
    normalized_headers = [normalize_header(header) for header in headers]
    if len(set(normalized_headers)) != len(normalized_headers):
        raise StaffImportError("Column names must be unique after normalization.")

    required = {"full_name", "email", "role", "department"}
    missing = sorted(required - set(normalized_headers))
    if missing:
        raise StaffImportError(
            "Missing required columns: " + ", ".join(missing)
        )

    previews = []
    seen_emails = set()
    for row_number, cells in raw_rows:
        if len(cells) > len(normalized_headers):
            previews.append({
                "row": row_number,
                "full_name": "",
                "email": "",
                "phone": "",
                "role": "",
                "department": "",
                "valid": False,
                "errors": ["Row has more values than the header columns."],
            })
            continue
        values = {
            header: _cell_text(cells[index]) if index < len(cells) else ""
            for index, header in enumerate(normalized_headers)
        }
        full_name = values.get("full_name", "").strip()
        email = values.get("email", "").strip().lower()
        phone = values.get("phone", "").strip()
        role = normalize_role(values.get("role", ""))
        department = normalize_department(values.get("department", ""))
        errors = []
        if len(full_name) < 2:
            errors.append("Full name must contain at least 2 characters.")
        if not re.match(r"^[^@\s]+@[^@\s]+\.[^@\s]+$", email):
            errors.append("Email address is invalid.")
        if not role:
            errors.append("Role is not recognized.")
        if not department:
            errors.append("Department is not recognized.")
        if email in seen_emails:
            errors.append("Email is duplicated within this file.")
        if email:
            seen_emails.add(email)
        previews.append({
            "row": row_number,
            "full_name": full_name,
            "email": email,
            "phone": phone,
            "role": role,
            "department": department,
            "valid": not errors,
            "errors": errors,
        })
    return previews
