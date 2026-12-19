import unittest

from app.staff_import import (
    StaffImportError,
    parse_staff_import,
    preview_staff_rows,
)


class StaffImportTests(unittest.TestCase):
    def test_csv_preview_normalizes_roles_departments_and_duplicates(self):
        payload = (
            "full_name,email,phone,role,department\n"
            "Ada Example,ada@example.test,+234,Field Enumerator,Field Operations\n"
            "Ada Duplicate,ada@example.test,,Supervisor,Research & Project Management\n"
            "Bad Person,bad-email,1234,Unknown,Unknown\n"
        ).encode("utf-8")
        headers, rows = parse_staff_import("staff.csv", payload)
        preview = preview_staff_rows(headers, rows)

        self.assertEqual(preview[0]["role"], "enumerator")
        self.assertEqual(preview[0]["department"], "Field Operations")
        self.assertTrue(preview[0]["valid"])
        self.assertIn("duplicated within this file", preview[1]["errors"][0])
        self.assertFalse(preview[2]["valid"])
        self.assertGreaterEqual(len(preview[2]["errors"]), 2)

    def test_missing_required_headers_fail_closed(self):
        payload = b"name,email\nAda Example,ada@example.test\n"
        headers, rows = parse_staff_import("staff.csv", payload)
        with self.assertRaisesRegex(StaffImportError, "Missing required columns"):
            preview_staff_rows(headers, rows)

    def test_unsupported_file_and_empty_file_fail(self):
        with self.assertRaisesRegex(StaffImportError, "Only .csv"):
            parse_staff_import("staff.txt", b"name,email")
        with self.assertRaisesRegex(StaffImportError, "non-empty"):
            parse_staff_import("staff.csv", b"")

    def test_excel_preview_requires_supported_headers(self):
        import io

        from openpyxl import Workbook

        workbook = Workbook()
        sheet = workbook.active
        sheet.append(["Full name", "Email", "Phone", "Role", "Department"])
        sheet.append(["Ada Example", "ada@example.test", "+234", "Supervisor", "Field Operations"])
        buffer = io.BytesIO()
        workbook.save(buffer)

        headers, rows = parse_staff_import("staff.xlsx", buffer.getvalue())
        preview = preview_staff_rows(headers, rows)
        self.assertTrue(preview[0]["valid"])
        self.assertEqual(preview[0]["role"], "supervisor")


if __name__ == "__main__":
    unittest.main()
