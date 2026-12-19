import json
import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from app.xlsform_expression import (
    ExpressionError,
    evaluate_xlsform_expression,
    validate_xlsform_expression,
)

VECTORS = (
    Path(__file__).resolve().parents[2]
    / "shared_fixtures"
    / "questionnaire_expression_vectors.json"
)


class SharedQuestionnaireExpressionVectorTests(unittest.TestCase):
    def test_backend_matches_shared_expression_vectors(self):
        fixture = json.loads(VECTORS.read_text(encoding="utf-8"))
        for vector in fixture["vectors"]:
            with self.subTest(vector=vector["name"]):
                result = evaluate_xlsform_expression(
                    vector["expression"],
                    vector["answers"],
                    current_value=vector.get("current_value"),
                    position=vector.get("position", 1),
                )
                self.assertEqual(result, vector["expected"])

    def test_backend_rejects_expressions_outside_the_shared_subset(self):
        fixture = json.loads(VECTORS.read_text(encoding="utf-8"))
        for expression in fixture["unsupported_expressions"]:
            with self.subTest(expression=expression):
                with self.assertRaises(ExpressionError):
                    validate_xlsform_expression(expression)


if __name__ == "__main__":
    unittest.main()
