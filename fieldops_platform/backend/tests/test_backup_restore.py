import io
import os
import sqlite3
import sys
import tarfile
import tempfile
import unittest
from contextlib import closing
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

from app.backup_crypto import EncryptedArchiveWriter
from app.backup_restore import RestoreError, restore_encrypted_backup
from sqlalchemy.engine import URL


class EncryptedBackupRestoreTests(unittest.TestCase):
    def setUp(self):
        self.temporary = tempfile.TemporaryDirectory(prefix="cmrg-restore-test-")
        self.root = Path(self.temporary.name)
        self.key = os.urandom(32)
        self.snapshot = self.root / "source.sqlite3"
        with closing(sqlite3.connect(self.snapshot)) as db:
            db.execute("CREATE TABLE submissions (id INTEGER PRIMARY KEY, response TEXT)")
            db.execute("INSERT INTO submissions (response) VALUES ('restored test record')")
            db.commit()
        self.uploads = self.root / "uploads"
        self.uploads.mkdir()
        (self.uploads / "photo.jpg").write_bytes(b"test media bytes")
        self.archive_path = self.root / "backup.tar.gz.enc"

    def tearDown(self):
        self.temporary.cleanup()

    def _write_archive(self, unsafe_member=None):
        with self.archive_path.open("wb") as output:
            encrypted = EncryptedArchiveWriter(output, self.key)
            with tarfile.open(fileobj=encrypted, mode="w|gz") as archive:
                archive.add(str(self.snapshot), arcname="database/fieldops.sqlite3", recursive=False)
                archive.add(str(self.uploads), arcname="uploads")
                if unsafe_member:
                    member = tarfile.TarInfo(unsafe_member)
                    member.size = 4
                    archive.addfile(member, fileobj=io.BytesIO(b"evil"))
            encrypted.finish()

    def test_restore_copies_sqlite_snapshot_and_media_into_new_targets(self):
        self._write_archive()
        target_db = self.root / "restored" / "fieldops.sqlite3"
        target_uploads = self.root / "restored" / "uploads"

        restore_encrypted_backup(
            str(self.archive_path),
            URL.create("sqlite", database=str(target_db)),
            str(target_uploads),
            self.key,
        )

        with closing(sqlite3.connect(target_db)) as db:
            self.assertEqual(
                db.execute("SELECT response FROM submissions").fetchone()[0],
                "restored test record",
            )
            self.assertEqual(db.execute("PRAGMA integrity_check").fetchone()[0], "ok")
        self.assertEqual((target_uploads / "photo.jpg").read_bytes(), b"test media bytes")

    def test_restore_rejects_unsafe_archive_paths_without_creating_targets(self):
        self._write_archive("../escaped.txt")
        target_db = self.root / "restored.sqlite3"
        target_uploads = self.root / "restored-uploads"

        with self.assertRaisesRegex(RestoreError, "unsafe archive path"):
            restore_encrypted_backup(
                str(self.archive_path),
                URL.create("sqlite", database=str(target_db)),
                str(target_uploads),
                self.key,
            )
        self.assertFalse(target_db.exists())
        self.assertFalse(target_uploads.exists())

    def test_restore_refuses_existing_upload_directory(self):
        self._write_archive()
        target_uploads = self.root / "existing-uploads"
        target_uploads.mkdir()

        with self.assertRaisesRegex(RestoreError, "Refusing to overwrite"):
            restore_encrypted_backup(
                str(self.archive_path),
                URL.create("sqlite", database=str(self.root / "restored.sqlite3")),
                str(target_uploads),
                self.key,
            )
