import sys
import unittest
import json
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from app.questionnaire_schema import validate_questionnaire_schema


class QuestionnaireSchemaValidationTests(unittest.TestCase):
    def test_representative_nested_multilingual_questionnaire_schema_is_valid(self):
        fixture_path = (
            Path(__file__).resolve().parents[2]
            / "shared_fixtures"
            / "complex_questionnaire_schema.json"
        )
        schema = json.loads(fixture_path.read_text(encoding="utf-8"))
        report = validate_questionnaire_schema(schema)
        self.assertTrue(report["valid"], report["errors"])
        self.assertEqual(schema["groups"][0]["groups"][0]["repeat_count"], "${purchase_count}")

    def test_versioned_basic_schema_is_valid(self):
        report = validate_questionnaire_schema({
            "schema_version": 1,
            "fields": [{
                "name": "consent",
                "label": "Do you consent?",
                "type": "select",
                "required": True,
                "choices": [
                    {"label": "Yes", "value": "yes"},
                    {"label": "No", "value": "no"},
                ],
            }],
            "groups": [],
        })

        self.assertTrue(report["valid"])
        self.assertEqual(report["errors"], [])
        self.assertEqual(report["warnings"], [])

    def test_unsupported_type_and_invalid_choices_are_reported(self):
        report = validate_questionnaire_schema({
            "schema_version": 1,
            "fields": [
                {"name": "ranking", "label": "Rank brands", "type": "ranking"},
                {
                    "name": "brand",
                    "label": "Brand",
                    "type": "select",
                    "choices": [
                        {"label": "First", "value": "same"},
                        {"label": "Second", "value": "same"},
                    ],
                },
            ],
            "groups": [],
        })

        self.assertFalse(report["valid"])
        codes = {error["code"] for error in report["errors"]}
        self.assertIn("unsupported_question_type", codes)
        self.assertIn("duplicate_choice_value", codes)

    def test_mixed_nodes_need_source_order_to_preserve_question_order(self):
        report = validate_questionnaire_schema({
            "schema_version": 1,
            "fields": [{"name": "age", "label": "Age", "type": "number"}],
            "groups": [{
                "name": "household",
                "label": "Household",
                "type": "group",
                "fields": [],
                "groups": [],
            }],
        })

        self.assertFalse(report["valid"])
        self.assertIn("mixed_order_missing", {error["code"] for error in report["errors"]})

    def test_media_in_repeat_is_rejected_for_current_flutter_flow(self):
        report = validate_questionnaire_schema({
            "schema_version": 1,
            "fields": [],
            "groups": [{
                "name": "members",
                "label": "Household members",
                "type": "repeat",
                "fields": [{"name": "photo", "label": "Member photo", "type": "photo"}],
                "groups": [],
            }],
        })

        self.assertFalse(report["valid"])
        self.assertIn(
            "media_in_repeat_unsupported",
            {error["code"] for error in report["errors"]},
        )

    def test_fixed_repeat_counts_are_bounded_and_text_expressions_remain_supported(self):
        def schema(repeat_count):
            return {
                "schema_version": 1,
                "fields": [],
                "groups": [{
                    "name": "members",
                    "label": "Household members",
                    "type": "repeat",
                    "repeat_count": repeat_count,
                    "fields": [],
                    "groups": [],
                }],
            }

        for repeat_count in (0, 100, "${household_size}"):
            with self.subTest(repeat_count=repeat_count):
                self.assertTrue(
                    validate_questionnaire_schema(schema(repeat_count))["valid"]
                )

        for repeat_count in (-1, 101, "-1", "101", "9" * 5000):
            with self.subTest(repeat_count=repeat_count):
                report = validate_questionnaire_schema(schema(repeat_count))
                self.assertFalse(report["valid"])
                self.assertIn(
                    "repeat_count_out_of_range",
                    {error["code"] for error in report["errors"]},
                )

    def test_logic_and_unversioned_schemas_are_explicitly_warned(self):
        report = validate_questionnaire_schema({
            "fields": [{
                "name": "details",
                "label": "Details",
                "type": "text",
                "relevant": "${consent} = 'yes'",
            }],
            "groups": [],
        })

        self.assertTrue(report["valid"])
        warning_codes = {warning["code"] for warning in report["warnings"]}
        self.assertIn("legacy_schema", warning_codes)
        self.assertIn("logic_parity_unverified", warning_codes)

    def test_logic_expressions_are_syntax_validated(self):
        valid = validate_questionnaire_schema({
            "schema_version": 1,
            "fields": [{
                "name": "age",
                "label": "Age",
                "type": "number",
                "constraint": ". >= 18 and . <= 120",
            }],
            "groups": [],
        })
        self.assertTrue(valid["valid"])

        invalid = validate_questionnaire_schema({
            "schema_version": 1,
            "fields": [{
                "name": "age",
                "label": "Age",
                "type": "number",
                "relevant": "${consent} = 'yes'",
                "constraint": ". >",
            }],
            "groups": [],
        })
        self.assertFalse(invalid["valid"])
        self.assertEqual(
            [error["path"] for error in invalid["errors"]
             if error["code"] == "invalid_expression"],
            ["$.fields[0].constraint"],
        )

    def test_schema_version_must_be_an_integer_supported_by_validator(self):
        report = validate_questionnaire_schema({
            "schema_version": True,
            "fields": [{"name": "answer", "label": "Answer", "type": "text"}],
            "groups": [],
        })

        self.assertFalse(report["valid"])
        self.assertIn(
            "unsupported_schema_version",
            {error["code"] for error in report["errors"]},
        )

    def test_multilingual_labels_validate_and_preserve_fallback_metadata(self):
        report = validate_questionnaire_schema({
            "schema_version": 1,
            "default_language": "en",
            "fields": [{
                "name": "consent",
                "label": "Do you consent?",
                "label_translations": {"yo": "Ṣe o gba?"},
                "type": "select",
                "choices": [{
                    "label": "Yes",
                    "label_translations": {"yo": "Bẹẹni"},
                    "value": "yes",
                }],
            }],
            "groups": [],
        })
        self.assertTrue(report["valid"])
        self.assertFalse(any(
            warning["code"] == "translations_not_selectable"
            for warning in report["warnings"]
        ))

        invalid = validate_questionnaire_schema({
            "schema_version": 1,
            "default_language": " ",
            "fields": [{
                "name": "name",
                "label": "Name",
                "label_translations": {"": ""},
                "type": "text",
            }],
            "groups": [],
        })
        codes = {error["code"] for error in invalid["errors"]}
        self.assertIn("invalid_default_language", codes)
        self.assertIn("invalid_translation_language", codes)
        self.assertIn("invalid_translation_text", codes)


if __name__ == "__main__":
    unittest.main()
