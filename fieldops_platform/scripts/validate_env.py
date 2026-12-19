#!/usr/bin/env python3
from __future__ import annotations

import base64
import os
import re
import sys
from pathlib import Path


ROOT = Path(__file__).resolve().parents[1]
ENV_FILE = ROOT / ".env"

PLACEHOLDER_MARKERS = (
    "replace",
    "example",
    "placeholder",
    "changeme",
    "your-",
)


def parse_env(path: Path) -> dict[str, str]:
    values: dict[str, str] = {}
    if not path.is_file():
        raise RuntimeError(f"Missing environment file: {path}")
    for line_number, raw in enumerate(path.read_text(encoding="utf-8").splitlines(), 1):
        line = raw.strip()
        if not line or line.startswith("#"):
            continue
        if "=" not in line:
            raise RuntimeError(f"{path.name}:{line_number}: invalid environment line")
        key, value = line.split("=", 1)
        values[key.strip()] = value.strip()
    return values


def looks_placeholder(value: str) -> bool:
    normalized = value.strip().lower()
    return not normalized or any(marker in normalized for marker in PLACEHOLDER_MARKERS)


def validate_secret(name: str, value: str, minimum: int) -> list[str]:
    if looks_placeholder(value):
        return [f"{name} is missing or is still a placeholder"]
    if len(value) < minimum:
        return [f"{name} must contain at least {minimum} characters"]
    return []


def main() -> int:
    try:
        values = parse_env(ENV_FILE)
    except RuntimeError as exc:
        print(f"CONFIGURATION ERROR: {exc}", file=sys.stderr)
        print("Copy .env.example to .env, replace all placeholders, and retry.", file=sys.stderr)
        return 2

    errors: list[str] = []
    errors.extend(validate_secret("POSTGRES_PASSWORD", values.get("POSTGRES_PASSWORD", ""), 32))
    errors.extend(validate_secret("SECRET_KEY", values.get("SECRET_KEY", ""), 43))
    session_secret = values.get("SESSION_SECRET", "")
    if session_secret:
        errors.extend(validate_secret("SESSION_SECRET", session_secret, 43))

    hostname = values.get("PUBLIC_HOSTNAME", "").strip()
    if not hostname or looks_placeholder(hostname):
        errors.append("PUBLIC_HOSTNAME is required and must be the approved DNS hostname")
    elif not re.fullmatch(r"[A-Za-z0-9](?:[A-Za-z0-9.-]*[A-Za-z0-9])?", hostname):
        errors.append("PUBLIC_HOSTNAME must be a DNS hostname without a scheme or path")

    owner_email = values.get("OWNER_EMAIL", "")
    if not owner_email or looks_placeholder(owner_email) or "@" not in owner_email:
        errors.append("OWNER_EMAIL must be set to an approved CMRG email address")

    backup_key = values.get("BACKUP_ENCRYPTION_KEY", "")
    if looks_placeholder(backup_key):
        errors.append("BACKUP_ENCRYPTION_KEY is missing or is still a placeholder")
    else:
        try:
            padded = backup_key + "=" * (-len(backup_key) % 4)
            decoded = base64.urlsafe_b64decode(padded.encode("ascii"))
            if len(decoded) != 32:
                errors.append("BACKUP_ENCRYPTION_KEY must decode to exactly 32 bytes")
        except Exception:
            errors.append("BACKUP_ENCRYPTION_KEY must be URL-safe base64")

    cors = values.get("CORS_ORIGINS", "")
    if not cors or "*" in cors:
        errors.append("CORS_ORIGINS must contain exact approved HTTPS origins, never '*'")

    if errors:
        print("CONFIGURATION ERROR:", file=sys.stderr)
        for error in errors:
            print(f"- {error}", file=sys.stderr)
        return 2

    print("Environment configuration validation passed.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
