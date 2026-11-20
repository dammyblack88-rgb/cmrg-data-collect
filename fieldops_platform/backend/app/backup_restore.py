import argparse
import os
import shutil
import sqlite3
import subprocess
import tarfile
import tempfile
from contextlib import closing
from pathlib import Path, PurePosixPath

from sqlalchemy import create_engine, inspect
from sqlalchemy.engine import URL, make_url

from .backup_crypto import decode_backup_key, decrypt_backup


class RestoreError(Exception):
    pass


def _extract_archive(archive_path: Path, destination: Path) -> tuple[Path, Path]:
    destination.mkdir(mode=0o700)
    database_path = None
    upload_root_seen = False
    total_bytes = 0
    max_bytes = int(os.getenv("RESTORE_MAX_BYTES", str(100 * 1024**3)))

    try:
        with tarfile.open(archive_path, mode="r:gz") as archive:
            for member in archive:
                relative = PurePosixPath(member.name)
                if (not relative.parts or relative.is_absolute() or "\\" in member.name
                        or any(part in ("", ".", "..") for part in relative.parts)
                        or relative.parts[0] not in ("database", "uploads")):
                    raise RestoreError("Backup contains an unsafe archive path")
                if not (member.isdir() or member.isfile()):
                    raise RestoreError("Backup contains an unsupported archive entry")
                if relative.parts[0] == "database":
                    if len(relative.parts) == 1 and member.isdir():
                        pass
                    elif (len(relative.parts) == 2 and member.isfile()
                            and relative.name in ("fieldops.sqlite3", "fieldops.sql")):
                        if database_path is not None:
                            raise RestoreError("Backup contains multiple database snapshots")
                        database_path = destination.joinpath(*relative.parts)
                    else:
                        raise RestoreError("Backup contains an unexpected database entry")
                else:
                    upload_root_seen = True

                target = destination.joinpath(*relative.parts)
                try:
                    target.resolve().relative_to(destination.resolve())
                except ValueError as exc:
                    raise RestoreError("Backup path escapes its extraction directory") from exc
                if member.isdir():
                    target.mkdir(mode=0o700, parents=True, exist_ok=True)
                    continue
                total_bytes += member.size
                if member.size < 0 or total_bytes > max_bytes:
                    raise RestoreError("Backup exceeds the configured restore size limit")
                target.parent.mkdir(mode=0o700, parents=True, exist_ok=True)
                source = archive.extractfile(member)
                if source is None:
                    raise RestoreError("Backup file could not be read")
                with source, target.open("xb") as output:
                    shutil.copyfileobj(source, output, length=1024 * 1024)
                if target.stat().st_size != member.size:
                    raise RestoreError("Backup contains a truncated archive entry")
    except (tarfile.TarError, OSError) as exc:
        if isinstance(exc, RestoreError):
            raise
        raise RestoreError("Backup archive could not be safely extracted") from exc

    uploads = destination / "uploads"
    if database_path is None or not upload_root_seen or not uploads.is_dir():
        raise RestoreError("Backup must contain one database snapshot and its uploads directory")
    return database_path, uploads


def _restore_sqlite(snapshot: Path, target_url: URL) -> Path:
    if not target_url.database or target_url.database == ":memory:":
        raise RestoreError("SQLite restore requires a file-backed target database")
    target = Path(target_url.database).resolve()
    if target.exists():
        raise RestoreError("Refusing to overwrite an existing SQLite database")
    target.parent.mkdir(parents=True, exist_ok=True)
    with closing(sqlite3.connect(snapshot.as_uri() + "?mode=ro", uri=True)) as db:
        result = db.execute("PRAGMA integrity_check").fetchone()
    if not result or result[0] != "ok":
        raise RestoreError("SQLite backup failed its integrity check")
    descriptor, staged_name = tempfile.mkstemp(prefix=f".{target.name}.restore-", dir=target.parent)
    os.close(descriptor)
    staged = Path(staged_name)
    try:
        shutil.copyfile(snapshot, staged)
        os.replace(staged, target)
    finally:
        if staged.exists():
            staged.unlink()
    return target


def _restore_postgres(snapshot: Path, target_url: URL) -> None:
    if not all((target_url.host, target_url.database, target_url.username, target_url.password)):
        raise RestoreError("PostgreSQL restore requires a host, database, username and password")
    engine = create_engine(target_url, pool_pre_ping=True)
    try:
        if inspect(engine).get_table_names(schema="public"):
            raise RestoreError("Refusing to restore into a PostgreSQL database containing tables")
    finally:
        engine.dispose()

    psql = shutil.which("psql")
    if not psql:
        raise RestoreError("psql is not installed; configure the database restore environment")
    env = os.environ.copy()
    env["PGPASSWORD"] = target_url.password
    for query_key, environment_key in (
        ("sslmode", "PGSSLMODE"),
        ("sslrootcert", "PGSSLROOTCERT"),
        ("sslcert", "PGSSLCERT"),
        ("sslkey", "PGSSLKEY"),
    ):
        value = target_url.query.get(query_key)
        if value is not None:
            env[environment_key] = str(value)
    command = [
        psql, "--no-password", "--set", "ON_ERROR_STOP=1", "--single-transaction",
        "-h", target_url.host, "-p", str(target_url.port or 5432),
        "-U", target_url.username, "-d", target_url.database,
        "-f", str(snapshot),
    ]
    try:
        result = subprocess.run(command, env=env, capture_output=True, text=True, timeout=1800)
    except subprocess.TimeoutExpired as exc:
        raise RestoreError("PostgreSQL restore exceeded the 30-minute limit") from exc
    if result.returncode:
        raise RestoreError("PostgreSQL restore failed; discard the isolated target and inspect operator logs")


def restore_encrypted_backup(
    encrypted_backup: str,
    target_database_url: str | URL,
    target_upload_dir: str,
    encryption_key: bytes,
) -> None:
    target_url = make_url(target_database_url)
    if target_url.get_backend_name() not in ("sqlite", "postgresql"):
        raise RestoreError("Restore supports SQLite and PostgreSQL targets only")
    target_upload = Path(target_upload_dir).resolve()
    if target_upload.exists():
        raise RestoreError("Refusing to overwrite an existing uploads directory")
    target_upload.parent.mkdir(parents=True, exist_ok=True)

    with tempfile.TemporaryDirectory(prefix="cmrg-restore-") as workdir:
        work = Path(workdir)
        archive_path = work / "backup.tar.gz"
        extracted = work / "extracted"
        decrypt_backup(encrypted_backup, str(archive_path), encryption_key)
        database_snapshot, uploads = _extract_archive(archive_path, extracted)
        staged_parent = Path(tempfile.mkdtemp(
            prefix=f".{target_upload.name}.restore-",
            dir=target_upload.parent,
        ))
        staged_uploads = staged_parent / "uploads"
        try:
            shutil.copytree(uploads, staged_uploads)
            if target_url.get_backend_name() == "sqlite":
                _restore_sqlite(database_snapshot, target_url)
            else:
                if database_snapshot.name != "fieldops.sql":
                    raise RestoreError("A PostgreSQL target requires a PostgreSQL SQL dump")
                _restore_postgres(database_snapshot, target_url)
            os.replace(staged_uploads, target_upload)
        finally:
            shutil.rmtree(staged_parent)


def main() -> None:
    parser = argparse.ArgumentParser(description="Restore a CMRG encrypted backup into an isolated empty target")
    parser.add_argument("encrypted_backup")
    parser.add_argument("--target-upload-dir", required=True)
    args = parser.parse_args()
    target_database_url = os.getenv("RESTORE_DATABASE_URL")
    key_text = os.getenv("BACKUP_ENCRYPTION_KEY")
    if not target_database_url:
        parser.error("Set RESTORE_DATABASE_URL to an isolated, empty restore target")
    if not key_text:
        parser.error("Set BACKUP_ENCRYPTION_KEY to the retained backup key")
    restore_encrypted_backup(
        args.encrypted_backup,
        target_database_url,
        args.target_upload_dir,
        decode_backup_key(key_text),
    )
    print("Encrypted backup restored. Verify application health and reconcile record/media counts before use.")


if __name__ == "__main__":
    main()
