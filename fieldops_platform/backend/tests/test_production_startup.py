import os
import secrets
import base64
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path


BACKEND_DIR = Path(__file__).resolve().parents[1]


class ProductionStartupTests(unittest.TestCase):
    def test_production_rejects_missing_database_url_even_with_legacy_fields(self):
        with tempfile.TemporaryDirectory(prefix="cmrg-production-db-config-") as directory:
            environment = os.environ.copy()
            environment.update({
                "ENVIRONMENT": "production",
                "DATABASE_HOST": "db.example.invalid",
                "DATABASE_NAME": "fieldops",
                "DATABASE_USER": "fieldops",
                "DATABASE_PASSWORD": "synthetic-test-password",
                "DATA_DIR": str(Path(directory) / "data"),
                "SECRETS_FILE": str(Path(directory) / "data" / ".secrets.json"),
                "PYTHONPATH": str(BACKEND_DIR),
            })
            environment.pop("DATABASE_URL", None)

            result = subprocess.run(
                [
                    sys.executable,
                    "-c",
                    "from app.config import settings; print(settings.resolved_database_url)",
                ],
                cwd=BACKEND_DIR,
                env=environment,
                capture_output=True,
                text=True,
                check=False,
            )

            self.assertNotEqual(result.returncode, 0)
            self.assertIn("Production requires DATABASE_URL", result.stderr)

    def test_production_rejects_debug_mode(self):
        with tempfile.TemporaryDirectory(prefix="cmrg-production-debug-") as directory:
            environment = os.environ.copy()
            environment.update({
                "DATABASE_URL": "postgresql+psycopg://runtime:masked@127.0.0.1:1/cmrg?sslmode=require",
                "DATABASE_REQUIRE_TLS": "true",
                "ENVIRONMENT": "production",
                "DEBUG": "true",
                "CORS_ORIGINS": "https://collect.example.invalid",
                "DATA_DIR": str(Path(directory) / "data"),
                "SECRETS_FILE": str(Path(directory) / "data" / ".secrets.json"),
                "PYTHONPATH": str(BACKEND_DIR),
            })
            for variable in ("DATABASE_HOST", "DATABASE_NAME", "DATABASE_USER", "DATABASE_PASSWORD"):
                environment.pop(variable, None)

            result = subprocess.run(
                [
                    sys.executable,
                    "-c",
                    "import app.main; app.main.validate_runtime_configuration()",
                ],
                cwd=BACKEND_DIR,
                env=environment,
                capture_output=True,
                text=True,
                check=False,
            )

            self.assertNotEqual(result.returncode, 0)
            self.assertIn("DEBUG must be false in production", result.stderr)

    def test_production_cors_rejects_http_and_loopback_origins(self):
        for origin in ("http://collect.example.invalid", "https://localhost", "https://127.0.0.1"):
            with self.subTest(origin=origin), tempfile.TemporaryDirectory(
                prefix="cmrg-production-cors-"
            ) as directory:
                environment = os.environ.copy()
                environment.update({
                    "DATABASE_URL": "postgresql+psycopg://runtime:masked@127.0.0.1:1/cmrg?sslmode=require",
                    "DATABASE_REQUIRE_TLS": "true",
                    "ENVIRONMENT": "production",
                    "DEBUG": "false",
                    "CORS_ORIGINS": origin,
                    "SECRET_KEY": secrets.token_urlsafe(48),
                    "SESSION_SECRET": secrets.token_urlsafe(48),
                    "BACKUP_ENCRYPTION_KEY": base64.urlsafe_b64encode(
                        secrets.token_bytes(32)
                    ).decode("ascii").rstrip("="),
                    "DATA_DIR": str(Path(directory) / "data"),
                    "SECRETS_FILE": str(Path(directory) / "data" / ".secrets.json"),
                    "PYTHONPATH": str(BACKEND_DIR),
                })

                result = subprocess.run(
                    [
                        sys.executable,
                        "-c",
                        "import app.main; app.main.validate_runtime_configuration()",
                    ],
                    cwd=BACKEND_DIR,
                    env=environment,
                    capture_output=True,
                    text=True,
                    check=False,
                )

                self.assertNotEqual(result.returncode, 0)
                self.assertIn("explicit trusted HTTPS origins", result.stderr)

    def test_production_app_import_does_not_connect_or_write_database_schema(self):
        with tempfile.TemporaryDirectory(prefix="cmrg-production-import-") as directory:
            environment = os.environ.copy()
            environment.update({
                "DATABASE_URL": "postgresql+psycopg://runtime:masked@127.0.0.1:1/cmrg?sslmode=require",
                "DATABASE_REQUIRE_TLS": "true",
                "ENVIRONMENT": "production",
                "CORS_ORIGINS": "https://collect.example.invalid",
                "DATA_DIR": str(Path(directory) / "data"),
                "SECRETS_FILE": str(Path(directory) / "data" / ".secrets.json"),
                "UPLOAD_DIR": str(Path(directory) / "uploads"),
                "PYTHONPATH": str(BACKEND_DIR),
            })
            for variable in (
                "DATABASE_HOST",
                "DATABASE_NAME",
                "DATABASE_USER",
                "DATABASE_PASSWORD",
                "SECRET_KEY",
                "JWT_SECRET",
                "SESSION_SECRET",
                "BACKUP_ENCRYPTION_KEY",
                "SMTP_HOST",
                "SMTP_USER",
                "SMTP_PASSWORD",
                "SMTP_FROM_EMAIL",
                "PUBLIC_APP_URL",
            ):
                environment.pop(variable, None)

            result = subprocess.run(
                [
                    sys.executable,
                    "-c",
                    "import app.main; app.main.validate_runtime_configuration()",
                ],
                cwd=BACKEND_DIR,
                env=environment,
                capture_output=True,
                text=True,
                check=False,
            )

            self.assertEqual(
                result.returncode,
                0,
                "Production configuration must work without SMTP or manually supplied signing keys, without connecting to PostgreSQL.",
            )
            self.assertTrue((Path(directory) / "data" / ".secrets.json").is_file())


if __name__ == "__main__":
    unittest.main()
