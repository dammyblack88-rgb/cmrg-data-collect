import unittest

from pydantic import ValidationError

from app.schemas import BankDetailsIn, FieldOverrideIn, SubmissionResolutionIn


class StabilizationSchemaTests(unittest.TestCase):
    def test_bank_account_must_be_ten_ascii_digits(self):
        BankDetailsIn(
            bank_name="Example Bank",
            bank_code="058",
            account_number="0123456789",
            account_name="Example Enumerator",
        )
        with self.assertRaises(ValidationError):
            BankDetailsIn(
                bank_name="Example Bank",
                bank_code="058",
                account_number="123",
                account_name="Example Enumerator",
            )

    def test_field_override_requires_reason_and_question_code(self):
        with self.assertRaises(ValidationError):
            FieldOverrideIn(question_code="", new_value="clean", reason="")
        override = FieldOverrideIn(
            question_code="age",
            new_value=31,
            reason="Corrected from verified respondent record",
        )
        self.assertEqual(override.question_code, "age")

    def test_duplicate_resolution_requires_original_submission(self):
        with self.assertRaises(ValidationError):
            SubmissionResolutionIn(
                status="duplicate",
                resolution_note="Confirmed duplicate",
                duplicate_of=None,
            )


if __name__ == "__main__":
    unittest.main()
