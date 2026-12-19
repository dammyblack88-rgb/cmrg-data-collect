import argparse
import logging
import os
import re
import time
from datetime import datetime, timezone
from pathlib import Path

from .backup_crypto import decode_backup_key


logger = logging.getLogger("cmrg.backup_scheduler")
BACKUP_PATTERN = re.compile(r"^cmrg-fieldops-\d{8}-\d{6}-\d+\.tar\.gz\.enc$")


def _backup_directory() -> Path:
    from .config import settings

    return Path(os.getenv(
        "BACKUP_DIR",
        str(Path(settings.upload_dir).parent / "backups"),
    )).resolve()


def _last_success_path() -> Path:
    return _backup_directory() / ".last-success"


def healthcheck() -> int:
    marker = _last_success_path()
    max_age = int(os.getenv("BACKUP_MAX_AGE_SECONDS", "172800"))
    if not marker.is_file() or time.time() - marker.stat().st_mtime > max_age:
        logger.error("No successful scheduled backup within the configured maximum age")
        return 1
    return 0


def _record_success() -> None:
    marker = _last_success_path()
    temporary = marker.with_suffix(".partial")
    temporary.write_text(datetime.now(timezone.utc).isoformat(), encoding="ascii")
    os.replace(temporary, marker)


def _prune_old_backups(directory: Path, retention_days: int) -> None:
    cutoff = time.time() - retention_days * 24 * 60 * 60
    for path in directory.iterdir():
        if path.is_file() and BACKUP_PATTERN.fullmatch(path.name) and path.stat().st_mtime < cutoff:
            path.unlink()
            logger.info("Removed expired encrypted backup %s", path.name)


def run_backup() -> tuple[str, int]:
    from .backup_service import create_encrypted_backup
    from .config import settings
    from .db import SessionLocal

    key = decode_backup_key(settings.backup_encryption_key)
    directory = _backup_directory()
    directory.mkdir(mode=0o700, parents=True, exist_ok=True)
    with SessionLocal() as db:
        result = create_encrypted_backup(
            settings.resolved_database_url,
            os.path.abspath(settings.upload_dir),
            str(directory),
            settings.backup_temp_dir,
            key,
            db,
        )
    _record_success()
    _prune_old_backups(directory, int(os.getenv("BACKUP_RETENTION_DAYS", "30")))
    return result


def run_scheduler() -> None:
    interval = int(os.getenv("BACKUP_INTERVAL_SECONDS", "86400"))
    retry_delay = int(os.getenv("BACKUP_RETRY_SECONDS", "300"))
    if interval < 60 or retry_delay < 10:
        raise RuntimeError("Backup interval must be at least 60 seconds and retry delay at least 10 seconds")

    while True:
        try:
            filename, size = run_backup()
            logger.info("Scheduled encrypted backup completed: %s (%s bytes)", filename, size)
            time.sleep(interval)
        except Exception:
            logger.exception("Scheduled encrypted backup failed")
            time.sleep(retry_delay)


def main() -> None:
    logging.basicConfig(
        level=os.getenv("LOG_LEVEL", "INFO").upper(),
        format="%(asctime)s %(levelname)s %(name)s %(message)s",
    )
    parser = argparse.ArgumentParser(description="CMRG Data Collect scheduled backup runner")
    parser.add_argument("--healthcheck", action="store_true")
    args = parser.parse_args()
    if args.healthcheck:
        raise SystemExit(healthcheck())
    run_scheduler()


if __name__ == "__main__":
    main()
