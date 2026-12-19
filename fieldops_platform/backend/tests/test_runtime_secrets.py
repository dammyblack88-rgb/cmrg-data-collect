import json
import os
import tempfile
import unittest
from pathlib import Path
import sys

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from app.runtime_secrets import load_runtime_secrets


class RuntimeSecretsTests(unittest.TestCase):
    def test_secrets_are_generated_once_and_persisted_with_restricted_permissions(self):
        with tempfile.TemporaryDirectory(prefix="cmrg-runtime-secrets-") as directory:
            path = Path(directory) / "runtime" / ".secrets.json"

            first = load_runtime_secrets(path=path, environ={})
            second = load_runtime_secrets(path=path, environ={})

            self.assertEqual(first, second)
            self.assertEqual(
                set(first),
                {"JWT_SECRET", "SESSION_SECRET", "BACKUP_ENCRYPTION_KEY"},
            )
            self.assertEqual(json.loads(path.read_text(encoding="utf-8")), first)
            if os.name != "nt":
                self.assertEqual(path.stat().st_mode & 0o777, 0o600)

    def test_environment_secret_overrides_are_used_without_being_written_to_disk(self):
        with tempfile.TemporaryDirectory(prefix="cmrg-runtime-secrets-") as directory:
            path = Path(directory) / ".secrets.json"
            environment_secret = "a-managed-secret-from-the-environment"

            resolved = load_runtime_secrets(
                path=path,
                environ={"JWT_SECRET": environment_secret},
            )
            stored = json.loads(path.read_text(encoding="utf-8"))

            self.assertEqual(resolved["JWT_SECRET"], environment_secret)
            self.assertNotIn("JWT_SECRET", stored)
            self.assertIn("SESSION_SECRET", stored)
            self.assertIn("BACKUP_ENCRYPTION_KEY", stored)


if __name__ == "__main__":
    unittest.main()
