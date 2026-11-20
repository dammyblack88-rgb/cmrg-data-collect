import base64
import os
import secrets
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path


BACKEND_DIR = Path(__file__).resolve().parents[1]


class ProductionStartupTests(unittest.TestCase):
    def test_production_app_import_does_not_connect_or_write_database_schema(self):
        with tempfile.TemporaryDirectory(prefix="cmrg-production-import-") as directory:
            environment = os.environ.copy()
            environment.update({
                "DATABASE_URL": "postgresql+psycopg://runtime:masked@127.0.0.1:1/cmrg?sslmode=require",
                "DATABASE_REQUIRE_TLS": "true",
                "ENVIRONMENT": "production",
                "SECRET_KEY": secrets.token_urlsafe(32),
                "OWNER_EMAIL": "owner@example.invalid",
                "PUBLIC_APP_URL": "https://collect.example.invalid",
                "CORS_ORIGINS": "https://collect.example.invalid",
                "SMTP_HOST": "smtppro.zoho.com",
                "SMTP_PORT": "465",
                "SMTP_SECURE": "true",
                "SMTP_USER": "mailer@example.invalid",
                "SMTP_PASSWORD": "test-only-secret",
                "SMTP_FROM_NAME": "CMRG Data Collect",
                "SMTP_FROM_EMAIL": "mailer@example.invalid",
                "SMTP_AUTH_REQUIRED": "true",
                "SMTP_STARTTLS": "false",
                "BACKUP_ENCRYPTION_KEY": base64.urlsafe_b64encode(
                    secrets.token_bytes(32)
                ).decode("ascii").rstrip("="),
                "BACKUP_TEMP_DIR": str(Path(directory) / "tmp"),
                "UPLOAD_DIR": str(Path(directory) / "uploads"),
                "PYTHONPATH": str(BACKEND_DIR),
            })
            for variable in ("DATABASE_HOST", "DATABASE_NAME", "DATABASE_USER", "DATABASE_PASSWORD"):
                environment.pop(variable, None)

            result = subprocess.run(
                [sys.executable, "-c", "import app.main"],
                cwd=BACKEND_DIR,
                env=environment,
                capture_output=True,
                text=True,
                check=False,
            )

        self.assertEqual(
            result.returncode,
            0,
            "Importing the production API must not connect to PostgreSQL or alter its schema.",
        )


if __name__ == "__main__":
    unittest.main()
