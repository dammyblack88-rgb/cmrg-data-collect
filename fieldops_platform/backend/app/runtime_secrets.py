import base64
import json
import os
import secrets
import tempfile
from contextlib import contextmanager
from pathlib import Path
from typing import Iterator, Mapping


_SECRET_ENV_NAMES = {
    "JWT_SECRET": ("JWT_SECRET", "SECRET_KEY"),
    "SESSION_SECRET": ("SESSION_SECRET",),
    "BACKUP_ENCRYPTION_KEY": ("BACKUP_ENCRYPTION_KEY",),
}


def runtime_data_dir(environ: Mapping[str, str] | None = None) -> Path:
    environment = os.environ if environ is None else environ
    configured = environment.get("DATA_DIR", "").strip()
    if configured:
        return Path(configured).expanduser()
    if environment.get("ENVIRONMENT", "development").casefold() == "production":
        return Path("/data")
    return Path("./data")


def secrets_file_path(environ: Mapping[str, str] | None = None) -> Path:
    environment = os.environ if environ is None else environ
    configured = environment.get("SECRETS_FILE", "").strip()
    return Path(configured).expanduser() if configured else runtime_data_dir(environment) / ".secrets.json"


def _read_secrets(path: Path) -> dict[str, str]:
    try:
        content = json.loads(path.read_text(encoding="utf-8"))
    except FileNotFoundError:
        return {}
    except (OSError, json.JSONDecodeError) as exc:
        raise RuntimeError(f"Could not read persistent runtime secrets at {path}") from exc
    if not isinstance(content, dict) or any(
        key in content and not isinstance(content[key], str)
        for key in _SECRET_ENV_NAMES
    ):
        raise RuntimeError(f"Persistent runtime secrets at {path} have an invalid format")
    return {key: value for key, value in content.items() if key in _SECRET_ENV_NAMES}


@contextmanager
def _exclusive_lock(path: Path) -> Iterator[None]:
    lock_path = path.with_name(path.name + ".lock")
    descriptor = os.open(lock_path, os.O_CREAT | os.O_RDWR, 0o600)
    with os.fdopen(descriptor, "r+b") as lock_file:
        if os.name == "nt":
            import msvcrt

            lock_file.seek(0, os.SEEK_END)
            if lock_file.tell() == 0:
                lock_file.write(b"\0")
                lock_file.flush()
            lock_file.seek(0)
            msvcrt.locking(lock_file.fileno(), msvcrt.LK_LOCK, 1)
            try:
                yield
            finally:
                lock_file.seek(0)
                msvcrt.locking(lock_file.fileno(), msvcrt.LK_UNLCK, 1)
        else:
            import fcntl

            fcntl.flock(lock_file.fileno(), fcntl.LOCK_EX)
            try:
                yield
            finally:
                fcntl.flock(lock_file.fileno(), fcntl.LOCK_UN)


def _write_secrets(path: Path, values: dict[str, str]) -> None:
    path.parent.mkdir(parents=True, exist_ok=True, mode=0o700)
    descriptor, temporary_name = tempfile.mkstemp(
        prefix=".secrets-",
        suffix=".tmp",
        dir=path.parent,
    )
    try:
        if hasattr(os, "fchmod"):
            os.fchmod(descriptor, 0o600)
        with os.fdopen(descriptor, "w", encoding="utf-8") as temporary_file:
            json.dump(values, temporary_file, separators=(",", ":"), sort_keys=True)
            temporary_file.flush()
            os.fsync(temporary_file.fileno())
        os.replace(temporary_name, path)
        if os.name != "nt":
            os.chmod(path, 0o600)
    finally:
        if os.path.exists(temporary_name):
            os.unlink(temporary_name)


def load_runtime_secrets(
    path: Path | None = None,
    environ: Mapping[str, str] | None = None,
) -> dict[str, str]:
    environment = os.environ if environ is None else environ
    secret_path = path or secrets_file_path(environment)
    secret_path.parent.mkdir(parents=True, exist_ok=True, mode=0o700)
    with _exclusive_lock(secret_path):
        stored = _read_secrets(secret_path)
        resolved: dict[str, str] = {}
        generated: dict[str, str] = {}
        for key, environment_names in _SECRET_ENV_NAMES.items():
            override = next(
                (environment[name].strip() for name in environment_names if environment.get(name, "").strip()),
                None,
            )
            value = override or stored.get(key)
            if value is None:
                value = (
                    base64.urlsafe_b64encode(secrets.token_bytes(32)).decode("ascii").rstrip("=")
                    if key == "BACKUP_ENCRYPTION_KEY"
                    else secrets.token_urlsafe(48)
                )
                generated[key] = value
            resolved[key] = value
        if generated:
            stored.update(generated)
            _write_secrets(secret_path, stored)
        return resolved
