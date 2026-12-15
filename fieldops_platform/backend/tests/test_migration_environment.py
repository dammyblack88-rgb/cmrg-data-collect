import os
import sqlite3
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path


BACKEND_DIR = Path(__file__).resolve().parents[1]


class MigrationEnvironmentTests(unittest.TestCase):
    def test_production_migration_requires_runtime_database_url(self):
        with tempfile.TemporaryDirectory(prefix="cmrg-production-migration-config-") as directory:
            environment = os.environ.copy()
            environment.update({
                "MIGRATION_DATABASE_URL": "sqlite:///" + (Path(directory) / "migration.sqlite").as_posix(),
                "ENVIRONMENT": "production",
                "DATA_DIR": str(Path(directory) / "data"),
                "SECRETS_FILE": str(Path(directory) / "data" / ".secrets.json"),
                "PYTHONPATH": str(BACKEND_DIR),
            })
            environment.pop("DATABASE_URL", None)

            result = subprocess.run(
                [sys.executable, "-m", "alembic", "upgrade", "head"],
                cwd=BACKEND_DIR,
                env=environment,
                capture_output=True,
                text=True,
                check=False,
            )

            self.assertNotEqual(result.returncode, 0)
            self.assertIn("Production requires DATABASE_URL", result.stderr)

    def test_explicit_migration_database_url_overrides_runtime_database_url(self):
        with tempfile.TemporaryDirectory(prefix="cmrg-migration-target-") as directory:
            runtime_database = Path(directory) / "runtime.sqlite"
            migration_database = Path(directory) / "migration.sqlite"
            environment = os.environ.copy()
            environment.update({
                "DATABASE_URL": "sqlite:///" + runtime_database.as_posix(),
                "MIGRATION_DATABASE_URL": "sqlite:///" + migration_database.as_posix(),
                "ENVIRONMENT": "development",
                "PYTHONPATH": str(BACKEND_DIR),
            })
            for variable in ("DATABASE_HOST", "DATABASE_NAME", "DATABASE_USER", "DATABASE_PASSWORD"):
                environment.pop(variable, None)

            result = subprocess.run(
                [sys.executable, "-m", "alembic", "upgrade", "head"],
                cwd=BACKEND_DIR,
                env=environment,
                capture_output=True,
                text=True,
                check=False,
            )

            self.assertEqual(
                result.returncode,
                0,
                "Alembic must use the dedicated migration URL against a disposable database.",
            )
            self.assertTrue(migration_database.is_file())
            self.assertFalse(runtime_database.exists())
            connection = sqlite3.connect(migration_database)
            try:
                revision = connection.execute(
                    "SELECT version_num FROM alembic_version"
                ).fetchone()[0]
                self.assertEqual(revision, "0027_stabilization_core")
                tables = {
                    row[0]
                    for row in connection.execute(
                        "SELECT name FROM sqlite_master WHERE type='table'"
                    )
                }
                self.assertIn("staff_invitations", tables)
                self.assertIn("media_transcripts", tables)
                columns = {
                    row[1]
                    for row in connection.execute("PRAGMA table_info(submissions)")
                }
                self.assertIn("project_id", columns)
                indexes = {
                    row[1]
                    for row in connection.execute("PRAGMA index_list(submissions)")
                }
                self.assertIn("ix_submissions_project_status", indexes)
                self.assertIn("ix_submissions_enumerator_project", indexes)
            finally:
                connection.close()


if __name__ == "__main__":
    unittest.main()
