import sys
import tempfile
import unittest
import json
from io import BytesIO
from pathlib import Path

from openpyxl import load_workbook

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from app.xlsform import parse_upload
from app.xlsform_export import XLSFormExportError, build_xlsform


class XLSFormExportTests(unittest.TestCase):
    def setUp(self):
        self.schema = {
            "schema_version": 1,
            "default_language": "English",
            "form_id": "consumer_study",
            "fields": [
                {
                    "name": "consent",
                    "label": "Consent",
                    "label_translations": {"French": "Consentement"},
                    "type": "select",
                    "required": True,
                    "source_order": 0,
                    "choices": [
                        {
                            "value": "yes",
                            "label": "Yes",
                            "label_translations": {"French": "Oui"},
                        },
                        {"value": "no", "label": "No"},
                    ],
                },
                {
                    "name": "purchase_count",
                    "label": "How many purchases?",
                    "type": "number",
                    "required_expression": "${consent} = 'yes'",
                    "constraint": ". >= 0",
                    "relevant": "${consent} = 'yes'",
                    "source_order": 2,
                },
            ],
            "groups": [
                {
                    "name": "members",
                    "label": "Household members",
                    "label_translations": {"French": "Membres du foyer"},
                    "type": "repeat",
                    "repeat_count": "2",
                    "fields": [
                        {
                            "name": "member_age",
                            "label": "Age",
                            "type": "number",
                            "source_order": 1,
                        }
                    ],
                    "groups": [],
                    "source_order": 1,
                }
            ],
        }

    def test_round_trips_supported_types_order_translations_logic_and_repeats(self):
        workbook_bytes = build_xlsform(self.schema, "Consumer study", 3)
        workbook = load_workbook(BytesIO(workbook_bytes), data_only=False)
        self.assertEqual(workbook.sheetnames, ["survey", "choices", "settings"])
        self.assertEqual(
            [row[0].value for row in workbook["survey"].iter_rows(min_row=2)],
            [
                "select_one consent_choices",
                "begin_repeat",
                "decimal",
                "end_repeat",
                "decimal",
            ],
        )
        self.assertEqual(workbook["survey"]["C2"].value, "Consent")
        self.assertEqual(workbook["survey"]["Q1"].value, "label::French")
        self.assertEqual(workbook["survey"]["Q2"].value, "Consentement")
        self.assertEqual(workbook["choices"]["D1"].value, "label::French")
        self.assertEqual(workbook["choices"]["D2"].value, "Oui")
        self.assertEqual(workbook["settings"]["A2"].value, "Consumer study")
        self.assertTrue(all(
            cell.data_type == "s"
            for row in workbook["survey"].iter_rows()
            for cell in row
            if cell.value is not None
        ))

        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / "export.xlsx"
            path.write_bytes(workbook_bytes)
            imported = parse_upload(str(path))

        self.assertEqual(imported["title"], "Consumer study")
        self.assertEqual(imported["form_id"], "consumer_study")
        self.assertEqual(imported["fields"][0]["source_order"], 0)
        self.assertEqual(
            imported["fields"][0]["label_translations"]["French"],
            "Consentement",
        )
        self.assertEqual(imported["fields"][1]["source_order"], 4)
        self.assertEqual(imported["fields"][1]["required_expression"], "${consent} = 'yes'")
        self.assertEqual(imported["fields"][1]["relevant"], "${consent} = 'yes'")
        self.assertEqual(imported["groups"][0]["type"], "repeat")
        self.assertEqual(imported["groups"][0]["repeat_count"], "2")
        self.assertEqual(
            imported["groups"][0]["label_translations"]["French"],
            "Membres du foyer",
        )

    def test_round_trips_representative_nested_multilingual_logic_fixture(self):
        fixture_path = (
            Path(__file__).resolve().parents[2]
            / "shared_fixtures"
            / "complex_questionnaire_schema.json"
        )
        schema = json.loads(fixture_path.read_text(encoding="utf-8"))
        workbook_bytes = build_xlsform(schema, "Consumer research", 1)
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / "consumer-research.xlsx"
            path.write_bytes(workbook_bytes)
            imported = parse_upload(str(path))

        self.assertEqual(imported["default_language"], "English")
        self.assertEqual(imported["fields"][0]["choices"][0]["label_translations"]["French"], "Oui")
        profile = imported["groups"][0]
        purchases = profile["groups"][0]
        self.assertEqual(profile["relevant"], "${consent} = 'yes'")
        self.assertEqual(purchases["type"], "repeat")
        self.assertEqual(purchases["repeat_count"], "${purchase_count}")
        self.assertEqual(
            purchases["fields"][3]["calculation"],
            "round(${unit_price} * ${quantity}, 2)",
        )
        self.assertEqual(
            purchases["fields"][0]["choices"][0]["label_translations"]["French"],
            "Marque CMRG",
        )
        self.assertEqual(purchases["fields"][4]["relevant"], "${brand} = 'cmrg'")

    def test_rejects_unrepresentable_properties_and_ambiguous_mixed_order(self):
        unknown_property = {
            "fields": [{
                "name": "age", "label": "Age", "type": "number",
                "new_runtime_feature": True,
            }],
            "groups": [],
        }
        with self.assertRaisesRegex(XLSFormExportError, "new_runtime_feature"):
            build_xlsform(unknown_property, "Study", 1)

        mixed_order = {
            "fields": [{"name": "age", "label": "Age", "type": "number"}],
            "groups": [{
                "name": "profile", "label": "Profile", "type": "group",
                "fields": [], "groups": [],
            }],
        }
        with self.assertRaisesRegex(XLSFormExportError, "source_order"):
            build_xlsform(mixed_order, "Study", 1)

    def test_rejects_unknown_schema_versions_and_invalid_export_flags(self):
        with self.assertRaisesRegex(XLSFormExportError, "schema_version 1"):
            build_xlsform({
                "schema_version": 2,
                "fields": [{"name": "age", "label": "Age", "type": "number"}],
                "groups": [],
            }, "Study", 1)

        with self.assertRaisesRegex(XLSFormExportError, "required must"):
            build_xlsform({
                "fields": [{
                    "name": "age", "label": "Age", "type": "number",
                    "required": "sometimes",
                }],
                "groups": [],
            }, "Study", 1)

        with self.assertRaisesRegex(XLSFormExportError, "read_only must"):
            build_xlsform({
                "fields": [{
                    "name": "age", "label": "Age", "type": "number",
                    "read_only": "sometimes",
                }],
                "groups": [],
            }, "Study", 1)

    def test_forces_formula_like_labels_to_plain_text(self):
        schema = {
            "fields": [{
                "name": "label", "label": '=HYPERLINK("https://example.test")',
                "type": "text",
            }],
            "groups": [],
        }
        workbook = load_workbook(
            BytesIO(build_xlsform(schema, "Study", 1)),
            data_only=False,
        )
        label_cell = workbook["survey"]["C2"]
        self.assertEqual(label_cell.value, '=HYPERLINK("https://example.test")')
        self.assertEqual(label_cell.data_type, "s")


if __name__ == "__main__":
    unittest.main()
