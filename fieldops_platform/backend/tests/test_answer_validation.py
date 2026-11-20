import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from app.answer_validation import collect_media_asset_ids, validate_submission_answers


class SubmissionAnswerValidationTests(unittest.TestCase):
    def test_valid_nested_repeat_answers_are_accepted(self):
        schema = {
            "fields": [{"name": "consent", "type": "select", "required": True,
                        "choices": [{"value": "yes"}, {"value": "no"}]}],
            "groups": [{
                "name": "household",
                "type": "repeat",
                "repeat_count": "1",
                "fields": [{"name": "age", "type": "number", "required": True}],
                "groups": [],
            }],
        }
        answers = {"consent": "yes", "household": [{"age": "25"}]}
        self.assertEqual(validate_submission_answers(schema, answers), [])

    def test_unknown_choices_invalid_numbers_and_unuploaded_media_are_rejected(self):
        schema = {
            "fields": [
                {"name": "choice", "type": "select", "choices": [{"value": "allowed"}]},
                {"name": "count", "type": "number"},
                {"name": "photo", "type": "photo"},
            ],
            "groups": [],
        }
        answers = {
            "choice": "forged",
            "count": "NaN",
            "photo": {"offline_media_id": "queued-only"},
        }
        errors = validate_submission_answers(schema, answers)
        self.assertEqual(len(errors), 3)
        self.assertEqual(collect_media_asset_ids(schema, answers), set())

    def test_media_references_are_collected_from_repeat_rows(self):
        schema = {
            "fields": [],
            "groups": [{
                "name": "visits",
                "type": "repeat",
                "fields": [{"name": "evidence", "type": "photo"}],
                "groups": [],
            }],
        }
        answers = {
            "visits": [
                {"evidence": {"media_id": 17}},
                {"evidence": {"media_id": 22}},
            ],
        }
        self.assertEqual(collect_media_asset_ids(schema, answers), {17, 22})

    def test_dynamic_relevance_constraints_and_calculations_are_validated(self):
        schema = {
            "fields": [
                {"name": "age", "type": "number", "required": True},
                {"name": "adult_detail", "type": "text", "required": True, "relevant": "${age} >= 18"},
                {"name": "eligible", "type": "number", "constraint": ". >= 18",
                 "constraint_message": "Must be an adult"},
                {"name": "quantity", "type": "number"},
                {"name": "unit_price", "type": "number"},
                {"name": "total", "type": "calculated", "calculation": "${quantity} * ${unit_price}"},
            ],
            "groups": [],
        }
        answers = {
            "age": "20",
            "adult_detail": "verified",
            "eligible": "20",
            "quantity": "2",
            "unit_price": "3",
            "total": "6",
        }
        self.assertEqual(validate_submission_answers(schema, answers), [])

        invalid = {**answers, "eligible": "17", "total": "7", "adult_detail": ""}
        errors = validate_submission_answers(schema, invalid)
        self.assertTrue(any("Must be an adult" in error for error in errors), errors)
        self.assertTrue(any("calculated value" in error for error in errors), errors)
        self.assertTrue(any("adult_detail: is required" in error for error in errors), errors)

    def test_irrelevant_fields_are_skipped_and_unsupported_logic_fails_closed(self):
        conditional_schema = {
            "fields": [
                {"name": "consent", "type": "select", "choices": [{"value": "yes"}, {"value": "no"}]},
                {"name": "reason", "type": "text", "required": True, "relevant": "${consent} = 'yes'"},
            ],
            "groups": [],
        }
        self.assertEqual(
            validate_submission_answers(conditional_schema, {"consent": "no", "reason": 123}),
            [],
        )
        unsupported_schema = {
            "fields": [{"name": "answer", "type": "text", "relevant": "pulldata('external', 'value')"}],
            "groups": [],
        }
        errors = validate_submission_answers(unsupported_schema, {"answer": "anything"})
        self.assertEqual(len(errors), 1)
        self.assertIn("cannot be validated by the server", errors[0])

    def test_choice_filters_are_enforced_by_server(self):
        schema = {
            "fields": [
                {"name": "selected_region", "type": "text"},
                {
                    "name": "district",
                    "type": "select",
                    "choice_filter": "region = selected_region",
                    "choices": [
                        {"value": "north-town", "region": "north"},
                        {"value": "south-town", "region": "south"},
                    ],
                },
            ],
            "groups": [],
        }
        self.assertEqual(
            validate_submission_answers(schema, {"selected_region": "north", "district": "north-town"}),
            [],
        )
        errors = validate_submission_answers(
            schema, {"selected_region": "north", "district": "south-town"},
        )
        self.assertTrue(any("unknown choice" in error for error in errors), errors)

    def test_repeat_relevance_can_reference_parent_answers(self):
        schema = {
            "fields": [{"name": "minimum_age", "type": "number"}],
            "groups": [{
                "name": "people",
                "type": "repeat",
                "fields": [{
                    "name": "consent_detail",
                    "type": "text",
                    "required": True,
                    "relevant": "${minimum_age} >= 18",
                }],
                "groups": [],
            }],
        }
        self.assertEqual(
            validate_submission_answers(schema, {
                "minimum_age": "17", "people": [{"consent_detail": 123}],
            }),
            [],
        )
        errors = validate_submission_answers(schema, {
            "minimum_age": "18", "people": [{}],
        })
        self.assertTrue(any("consent_detail: is required" in error for error in errors), errors)

    def test_dynamic_required_rules_are_evaluated_and_unsupported_rules_fail_closed(self):
        schema = {
            "fields": [
                {"name": "consent", "type": "select", "choices": [{"value": "yes"}, {"value": "no"}]},
                {"name": "details", "type": "text", "required_expression": "${consent} = 'yes'"},
                {"name": "unsupported", "type": "text", "required_expression": "pulldata('x', 'y')"},
            ],
            "groups": [{
                "name": "members", "type": "repeat", "required_expression": "${consent} = 'yes'",
                "fields": [], "groups": [],
            }],
        }
        errors = validate_submission_answers(schema, {"consent": "yes"})
        self.assertTrue(any("details: is required" in error for error in errors), errors)
        self.assertTrue(any("unsupported: required expression cannot be validated" in error for error in errors), errors)
        self.assertTrue(any("members: is required" in error for error in errors), errors)
        self.assertEqual(
            validate_submission_answers(schema, {"consent": "no", "details": "optional"}),
            ["unsupported: required expression cannot be validated by the server."],
        )

    def test_dynamic_repeat_counts_are_evaluated_and_enforced(self):
        schema = {
            "fields": [{"name": "count", "type": "number"}],
            "groups": [{
                "name": "members", "type": "repeat", "repeat_count": "${count}",
                "fields": [{"name": "age", "type": "number"}], "groups": [],
            }],
        }
        self.assertEqual(validate_submission_answers(schema, {
            "count": 2, "members": [{"age": 20}, {"age": 31}],
        }), [])
        too_few = validate_submission_answers(schema, {"count": 2, "members": [{"age": 20}]})
        self.assertTrue(any("requires exactly 2 entries" in error for error in too_few), too_few)
        self.assertEqual(validate_submission_answers(schema, {"count": 0}), [])
        invalid = validate_submission_answers(schema, {"count": 1.5, "members": []})
        self.assertTrue(any("dynamic repeat count cannot be validated" in error for error in invalid), invalid)
        unsupported_schema = {
            **schema,
            "groups": [{
                **schema["groups"][0],
                "repeat_count": "pulldata('external', 'count')",
            }],
        }
        unsupported = validate_submission_answers(
            unsupported_schema, {"count": 2, "members": [{}, {}]},
        )
        self.assertTrue(
            any("dynamic repeat count cannot be validated" in error for error in unsupported),
            unsupported,
        )

    def test_nested_dynamic_repeat_counts_can_use_position(self):
        schema = {
            "fields": [],
            "groups": [{
                "name": "households",
                "type": "repeat",
                "fields": [],
                "groups": [{
                    "name": "visits",
                    "type": "repeat",
                    "repeat_count": "position()",
                    "fields": [],
                    "groups": [],
                }],
            }],
        }
        valid = {"households": [{"visits": [{}]}, {"visits": [{}, {}]}]}
        self.assertEqual(validate_submission_answers(schema, valid), [])
        invalid = {"households": [{"visits": [{}]}, {"visits": [{}]}]}
        errors = validate_submission_answers(schema, invalid)
        self.assertTrue(any("requires exactly 2 entries" in error for error in errors), errors)

    def test_calculated_answers_cannot_be_omitted_or_forged(self):
        schema = {
            "fields": [
                {"name": "left", "type": "number"},
                {"name": "right", "type": "number"},
                {"name": "total", "type": "calculated", "calculation": "${left}-${right}"},
                {"name": "numeric_total", "type": "number", "calculation": "${left}+${right}"},
            ],
            "groups": [],
        }
        missing = validate_submission_answers(schema, {"left": 9, "right": 4})
        self.assertTrue(any("total: calculated value is missing" in error for error in missing), missing)
        self.assertEqual(validate_submission_answers(
            schema, {"left": 9, "right": 4, "total": 5, "numeric_total": 13},
        ), [])
        forged = validate_submission_answers(
            schema, {"left": 9, "right": 4, "total": 6, "numeric_total": 12},
        )
        self.assertTrue(any("total: calculated value does not match" in error for error in forged), forged)

    def test_truth_values_are_case_insensitive(self):
        schema = {
            "fields": [
                {"name": "flag", "type": "text"},
                {"name": "details", "type": "text", "required": True, "relevant": "${flag}"},
            ],
            "groups": [],
        }
        self.assertEqual(validate_submission_answers(schema, {"flag": "FALSE"}), [])


if __name__ == "__main__":
    unittest.main()
