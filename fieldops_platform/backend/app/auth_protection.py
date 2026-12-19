import hashlib
import hmac
from datetime import datetime, timedelta, timezone

from sqlalchemy import delete, select, text
from sqlalchemy.orm import Session

from .config import settings
from .models import LoginAttemptLockout


FAILURE_WINDOW = timedelta(minutes=15)
LOCKOUT_DURATION = timedelta(minutes=15)
LOCKOUT_THRESHOLD = 5


def _key_hash(scope: str, value: str) -> str:
    normalized = value.strip().casefold()
    return hmac.new(
        settings.session_secret.encode("utf-8"),
        f"{scope}\0{normalized}".encode("utf-8"),
        hashlib.sha256,
    ).hexdigest()


def login_lockout_keys(email: str, client_ip: str) -> tuple[tuple[str, str], ...]:
    return (
        ("account", _key_hash("account", email)),
        ("ip", _key_hash("ip", client_ip)),
    )


def lock_login_keys(db: Session, keys: tuple[tuple[str, str], ...]) -> None:
    if db.get_bind().dialect.name != "postgresql":
        return
    lock_ids = sorted(
        int.from_bytes(bytes.fromhex(key_hash[:16]), "big", signed=True)
        for _, key_hash in keys
    )
    for lock_id in lock_ids:
        db.execute(text("SELECT pg_advisory_xact_lock(:lock_id)"), {"lock_id": lock_id})


def login_retry_after(
    db: Session,
    keys: tuple[tuple[str, str], ...],
    now: datetime | None = None,
) -> int:
    now = now or datetime.now(timezone.utc)
    retry_until = None
    for scope, key_hash in keys:
        row = db.execute(
            select(LoginAttemptLockout).where(
                LoginAttemptLockout.scope == scope,
                LoginAttemptLockout.key_hash == key_hash,
            )
        ).scalar_one_or_none()
        if row and row.locked_until:
            locked_until = _as_utc(row.locked_until)
            if locked_until > now and (retry_until is None or locked_until > retry_until):
                retry_until = locked_until
    return max(0, int((retry_until - now).total_seconds() + 0.999)) if retry_until else 0


def record_login_failure(
    db: Session,
    keys: tuple[tuple[str, str], ...],
    now: datetime | None = None,
) -> None:
    now = now or datetime.now(timezone.utc)
    for scope, key_hash in keys:
        row = db.execute(
            select(LoginAttemptLockout)
            .where(
                LoginAttemptLockout.scope == scope,
                LoginAttemptLockout.key_hash == key_hash,
            )
            .with_for_update()
        ).scalar_one_or_none()
        if row is None:
            row = LoginAttemptLockout(
                scope=scope,
                key_hash=key_hash,
                failed_attempts=0,
                window_started_at=now,
                updated_at=now,
            )
            db.add(row)
            db.flush()
        window_started_at = _as_utc(row.window_started_at)
        if now - window_started_at >= FAILURE_WINDOW or (
            row.locked_until and _as_utc(row.locked_until) <= now
        ):
            row.failed_attempts = 0
            row.window_started_at = now
            row.locked_until = None
        row.failed_attempts += 1
        row.updated_at = now
        if row.failed_attempts >= LOCKOUT_THRESHOLD:
            row.locked_until = now + LOCKOUT_DURATION


def clear_login_failures(
    db: Session,
    keys: tuple[tuple[str, str], ...],
) -> None:
    for scope, key_hash in keys:
        db.execute(
            delete(LoginAttemptLockout).where(
                LoginAttemptLockout.scope == scope,
                LoginAttemptLockout.key_hash == key_hash,
            )
        )


def _as_utc(value: datetime) -> datetime:
    return value.replace(tzinfo=timezone.utc) if value.tzinfo is None else value
