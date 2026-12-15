import re
import unittest
from pathlib import Path


WORK_QUEUE = Path(__file__).resolve().parents[2] / "WORK_QUEUE.md"


class WorkQueuePrivacyTests(unittest.TestCase):
    def test_work_queue_has_no_contact_details_or_precise_coordinates(self):
        contents = WORK_QUEUE.read_text(encoding="utf-8")
        patterns = {
            "email addresses": re.compile(
                r"[A-Z0-9._%+-]+@[A-Z0-9.-]+\.[A-Z]{2,}",
                re.IGNORECASE,
            ),
            "phone numbers": re.compile(r"(?<!\w)(?:\+?\d[\d ()-]{7,}\d)(?!\w)"),
            "precise coordinate pairs": re.compile(
                r"[-+]?\d{1,2}\.\d{4,}\s*[,;|/]\s*[-+]?\d{1,3}\.\d{4,}"
            ),
        }
        found = [label for label, pattern in patterns.items() if pattern.search(contents)]

        self.assertEqual(found, [], f"Remove sensitive values from the work queue: {', '.join(found)}")


if __name__ == "__main__":
    unittest.main()
