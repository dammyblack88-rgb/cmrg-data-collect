import tempfile
import sys
import unittest
from pathlib import Path
import pandas as pd
sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from app.xlsform import parse_upload

class XLSFormStructureTests(unittest.TestCase):
    def test_nested_group_repeat_and_logic_metadata_are_preserved(self):
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / "sample.xlsx"
            survey = pd.DataFrame([
                {"type": "begin_group", "name": "household", "label": "Household"},
                {"type": "text", "name": "head", "label": "Head name", "required": "yes"},
                {"type": "begin_repeat", "name": "members", "label": "Members", "repeat_count": "2",
                 "required": "${head} = 'Ada'"},
                {"type": "integer", "name": "age", "label": "Age", "constraint": ". >= 0",
                 "relevant": "${head} != ''", "required": "${head} = 'Ada'"},
                {"type": "end_repeat", "name": "members_end"},
                {"type": "end_group", "name": "household_end"},
                {"type": "select_one yesno", "name": "consent", "label": "Consent", "required": "yes"},
            ])
            choices = pd.DataFrame([{"list_name": "yesno", "name": "yes", "label": "Yes", "region": "south"},
                                    {"list_name": "yesno", "name": "no", "label": "No"}])
            settings = pd.DataFrame([{"form_title": "Sample Survey", "form_id": "sample", "version": "20261118"}])
            with pd.ExcelWriter(path) as writer:
                survey.to_excel(writer, sheet_name="survey", index=False)
                choices.to_excel(writer, sheet_name="choices", index=False)
                settings.to_excel(writer, sheet_name="settings", index=False)
            parsed = parse_upload(str(path))
            self.assertEqual(parsed["title"], "Sample Survey")
            household = parsed["groups"][0]
            self.assertEqual(household["type"], "group")
            self.assertEqual(household["source_order"], 0)
            self.assertEqual(household["fields"][0]["source_order"], 1)
            self.assertEqual(household["groups"][0]["type"], "repeat")
            self.assertEqual(household["groups"][0]["source_order"], 2)
            age = household["groups"][0]["fields"][0]
            self.assertEqual(age["source_order"], 3)
            self.assertEqual(age["constraint"], ". >= 0")
            self.assertEqual(age["relevant"], "${head} != ''")
            self.assertEqual(age["required_expression"], "${head} = 'Ada'")
            self.assertEqual(household["groups"][0]["required_expression"], "${head} = 'Ada'")
            self.assertEqual(parsed["fields"][0]["choices"][1]["value"], "no")
            self.assertEqual(parsed["fields"][0]["source_order"], 6)
            self.assertEqual(household["groups"][0]["repeat_count"], "2")
            self.assertEqual(parsed["fields"][0]["choices"][0]["region"], "south")

if __name__ == "__main__": unittest.main()

class XLSFormValidationTests(unittest.TestCase):
    def test_csv_import_uses_uploaded_filename_as_fallback_title(self):
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / "temporary-upload.csv"
            path.write_text(
                "type,name,label\ntext,respondent_name,Respondent name\n",
                encoding="utf-8",
            )
            parsed = parse_upload(str(path), fallback_title="households")
            self.assertEqual(parsed["title"], "households")

    def test_rejects_unmatched_group_closing_row(self):
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / "bad.xlsx"
            survey = pd.DataFrame([{"type": "end_repeat", "name": "members_end"}])
            with pd.ExcelWriter(path) as writer:
                survey.to_excel(writer, sheet_name="survey", index=False)
            with self.assertRaisesRegex(ValueError, "Unexpected end_repeat"):
                parse_upload(str(path))

    def test_rejects_unclosed_repeat_group(self):
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / "bad.xlsx"
            survey = pd.DataFrame([{"type": "begin_repeat", "name": "members", "label": "Members"}])
            with pd.ExcelWriter(path) as writer:
                survey.to_excel(writer, sheet_name="survey", index=False)
            with self.assertRaisesRegex(ValueError, "Unclosed XLSForm repeat"):
                parse_upload(str(path))

    def test_rejects_unsupported_xlsform_question_type_instead_of_importing_as_text(self):
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / "unsupported.xlsx"
            survey = pd.DataFrame([
                {"type": "geotrace", "name": "route", "label": "Route"},
            ])
            with pd.ExcelWriter(path) as writer:
                survey.to_excel(writer, sheet_name="survey", index=False)
            with self.assertRaisesRegex(
                ValueError,
                "Unsupported XLSForm question type 'geotrace' for 'route' on survey row 2",
            ):
                parse_upload(str(path))
