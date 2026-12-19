import logging
import os
import shutil
import sqlite3
import subprocess
import tarfile
import tempfile
from contextlib import closing
from datetime import datetime, timezone
from pathlib import Path

from sqlalchemy.engine import make_url
from sqlalchemy.orm import Session

from .backup_crypto import EncryptedArchiveWriter
from .models import MediaAsset


logger = logging.getLogger(__name__)


class BackupError(Exception):
    pass


def _snapshot_database(database_url: str, staging_dir: str) -> tuple[str, str]:
    url = make_url(database_url)
    if url.get_backend_name() == "sqlite":
        source_path = url.database
        if not source_path or source_path == ":memory:":
            raise BackupError("A file-backed SQLite database is required for backups")
        if not os.path.isabs(source_path):
            source_path = os.path.abspath(source_path)
        if not os.path.isfile(source_path):
            raise BackupError("SQLite database file was not found")
        snapshot_path = os.path.join(staging_dir, "fieldops.sqlite3")
        with closing(sqlite3.connect(source_path)) as source, closing(sqlite3.connect(snapshot_path)) as destination:
            source.backup(destination)
        return snapshot_path, "database/fieldops.sqlite3"

    if url.get_backend_name() != "postgresql":
        raise BackupError(f"Database backend {url.get_backend_name()} is not supported for backups")
    pg_dump = shutil.which("pg_dump")
    if not pg_dump:
        raise BackupError("pg_dump is not installed; configure the database backup job")

    snapshot_path = os.path.join(staging_dir, "fieldops.sql")
    env = os.environ.copy()
    if url.password:
        env["PGPASSWORD"] = url.password
    for query_key, environment_key in (
        ("sslmode", "PGSSLMODE"),
        ("sslrootcert", "PGSSLROOTCERT"),
        ("sslcert", "PGSSLCERT"),
        ("sslkey", "PGSSLKEY"),
    ):
        value = url.query.get(query_key)
        if value is not None:
            env[environment_key] = str(value)
    command = [
        pg_dump, "--no-password", "--no-owner", "--no-privileges",
        "-h", url.host or "localhost", "-p", str(url.port or 5432),
        "-U", url.username or "", "-d", url.database or "",
        "-f", snapshot_path,
    ]
    try:
        result = subprocess.run(command, env=env, capture_output=True, text=True, timeout=300)
    except subprocess.TimeoutExpired as exc:
        raise BackupError("PostgreSQL backup exceeded the 5-minute limit") from exc
    if result.returncode:
        logger.error("pg_dump failed with exit code %s: %s", result.returncode, result.stderr[:1000])
        raise BackupError("PostgreSQL backup failed; check the server log")
    return snapshot_path, "database/fieldops.sql"


def _add_uploads(archive: tarfile.TarFile, upload_dir: str, db: Session) -> None:
    root = Path(upload_dir).resolve()
    root_item = Path(upload_dir)
    if not root_item.exists():
        raise BackupError("Media upload directory was not found")
    if root_item.is_symlink():
        raise BackupError("Media upload directory must not be a symbolic link")

    for asset in db.query(MediaAsset).all():
        stored_path = (root / str(asset.organization_id) / asset.stored_name).resolve()
        try:
            stored_path.relative_to(root)
        except ValueError as exc:
            raise BackupError("Media metadata contains an invalid storage path") from exc
        if stored_path.is_symlink() or not stored_path.is_file():
            raise BackupError(f"Media file for asset {asset.id} is missing or unsafe")

    archive.add(str(root), arcname="uploads", recursive=False)
    for current, directories, filenames in os.walk(root, followlinks=False):
        current_path = Path(current)
        for directory in directories:
            full_path = current_path / directory
            if full_path.is_symlink():
                raise BackupError("Media directory contains a symbolic link")
            archive.add(str(full_path), arcname=full_path.relative_to(root.parent).as_posix(), recursive=False)
        for filename in filenames:
            full_path = current_path / filename
            if full_path.is_symlink() or not full_path.is_file():
                raise BackupError("Media directory contains an unsafe file")
            archive.add(str(full_path), arcname=full_path.relative_to(root.parent).as_posix(), recursive=False)


def create_encrypted_backup(
    database_url: str,
    upload_dir: str,
    backup_dir: str,
    backup_temp_dir: str | None,
    encryption_key: bytes,
    db: Session,
) -> tuple[str, int]:
    os.makedirs(backup_dir, mode=0o700, exist_ok=True)
    staging_root = backup_temp_dir or tempfile.gettempdir()
    os.makedirs(staging_root, mode=0o700, exist_ok=True)
    stamp = datetime.now(timezone.utc).strftime("%Y%m%d-%H%M%S-%f")
    filename = f"cmrg-fieldops-{stamp}.tar.gz.enc"
    destination = os.path.join(backup_dir, filename)
    completed = False

    try:
        with tempfile.TemporaryDirectory(prefix="cmrg-backup-", dir=staging_root) as staging_dir:
            database_path, database_archive_path = _snapshot_database(database_url, staging_dir)
            with open(destination, "xb") as output:
                encrypted_writer = EncryptedArchiveWriter(output, encryption_key)
                with tarfile.open(fileobj=encrypted_writer, mode="w|gz") as archive:
                    archive.add(database_path, arcname=database_archive_path, recursive=False)
                    _add_uploads(archive, upload_dir, db)
                encrypted_writer.finish()
        completed = True
        return filename, os.path.getsize(destination)
    finally:
        if not completed and os.path.exists(destination):
            os.remove(destination)
