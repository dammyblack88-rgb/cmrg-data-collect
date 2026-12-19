import os
import sys
import tempfile
import time
import unittest
from pathlib import Path
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

from app.backup_scheduler import _prune_old_backups, healthcheck


class ScheduledBackupTests(unittest.TestCase):
    def test_healthcheck_requires_a_recent_success_marker(self):
        with tempfile.TemporaryDirectory(prefix="cmrg-backup-health-") as directory:
            with patch.dict(os.environ, {"BACKUP_DIR": directory, "BACKUP_MAX_AGE_SECONDS": "3600"}):
                self.assertEqual(healthcheck(), 1)
                marker = Path(directory) / ".last-success"
                marker.write_text("test", encoding="ascii")
                self.assertEqual(healthcheck(), 0)
                os.utime(marker, (time.time() - 7200, time.time() - 7200))
                self.assertEqual(healthcheck(), 1)

    def test_retention_only_removes_expired_generated_backup_archives(self):
        with tempfile.TemporaryDirectory(prefix="cmrg-backup-retention-") as directory:
            root = Path(directory)
            expired = root / "cmrg-fieldops-20200101-000000-1.tar.gz.enc"
            recent = root / "cmrg-fieldops-20200101-000000-2.tar.gz.enc"
            unrelated = root / "customer-notes.txt"
            for path in (expired, recent, unrelated):
                path.write_bytes(b"test")
            old = time.time() - 3 * 24 * 60 * 60
            os.utime(expired, (old, old))

            _prune_old_backups(root, retention_days=1)

            self.assertFalse(expired.exists())
            self.assertTrue(recent.exists())
            self.assertTrue(unrelated.exists())
