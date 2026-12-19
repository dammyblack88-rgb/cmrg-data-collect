import asyncio
import base64
import hashlib
import hmac
import re
import secrets
import struct
import time
from datetime import datetime, timedelta, timezone
from urllib.parse import quote

import httpx
from cryptography.fernet import Fernet, InvalidToken
from jose import JWTError, jwt

from .config import settings


_cloudflare_keys: dict[str, tuple[float, list[dict]]] = {}
_cloudflare_keys_lock = asyncio.Lock()
_cloudflare_key_cache_seconds = 900
_totp_code_pattern = re.compile(r"^[0-9]{6}$")


class PrivateAccessError(Exception):
    pass


def _totp_fernet() -> Fernet:
    key = hashlib.sha256(
        settings.session_secret.encode("utf-8") + b"\0cmrg-totp-secret-v1"
    ).digest()
    return Fernet(base64.urlsafe_b64encode(key))


def encrypt_totp_secret(secret: str) -> str:
    return _totp_fernet().encrypt(secret.encode("ascii")).decode("ascii")


def decrypt_totp_secret(encrypted: str) -> str:
    try:
        return _totp_fernet().decrypt(encrypted.encode("ascii")).decode("ascii")
    except (InvalidToken, UnicodeDecodeError) as exc:
        raise ValueError("The stored TOTP secret could not be decrypted") from exc


def create_totp_secret() -> str:
    return base64.b32encode(secrets.token_bytes(20)).decode("ascii").rstrip("=")


def totp_code(secret: str, at: datetime | None = None) -> str:
    normalized = secret.strip().upper()
    padded = normalized + "=" * ((8 - len(normalized) % 8) % 8)
    key = base64.b32decode(padded, casefold=True)
    timestamp = at or datetime.now(timezone.utc)
    counter = int(timestamp.timestamp()) // 30
    digest = hmac.new(key, struct.pack(">Q", counter), hashlib.sha1).digest()
    offset = digest[-1] & 0x0F
    binary = struct.unpack(">I", digest[offset : offset + 4])[0] & 0x7FFFFFFF
    return f"{binary % 1_000_000:06d}"


def verify_totp(secret: str, code: str, at: datetime | None = None) -> bool:
    if not _totp_code_pattern.fullmatch(code or ""):
        return False
    timestamp = at or datetime.now(timezone.utc)
    return any(
        secrets.compare_digest(
            totp_code(
                secret,
                timestamp.replace(microsecond=0)
                + timedelta(seconds=step * 30),
            ),
            code,
        )
        for step in (-1, 0, 1)
    )


def totp_provisioning_uri(secret: str, account_name: str) -> str:
    label = quote(f"CMRG Data Collect:{account_name}", safe="")
    issuer = quote("CMRG Data Collect", safe="")
    return (
        f"otpauth://totp/{label}?secret={quote(secret)}"
        f"&issuer={issuer}&algorithm=SHA1&digits=6&period=30"
    )


def create_recovery_codes(count: int = 8) -> list[str]:
    return [
        f"{secrets.token_hex(4).upper()}-{secrets.token_hex(4).upper()}"
        for _ in range(count)
    ]


def recovery_code_hash(code: str) -> str:
    normalized = re.sub(r"[^A-Z0-9]", "", (code or "").upper())
    return hmac.new(
        settings.session_secret.encode("utf-8"),
        normalized.encode("ascii"),
        hashlib.sha256,
    ).hexdigest()


def create_totp_login_challenge(user_id: int, token_version: int) -> tuple[str, str, datetime]:
    now = datetime.now(timezone.utc)
    challenge_id = secrets.token_urlsafe(24)
    expires_at = now + timedelta(seconds=180)
    token = jwt.encode(
        {
            "sub": str(user_id),
            "ver": token_version,
            "purpose": "admin_totp_challenge",
            "iat": now,
            "exp": expires_at,
            "jti": challenge_id,
        },
        settings.jwt_secret,
        algorithm="HS256",
    )
    return token, challenge_id, expires_at


def decode_totp_login_challenge(token: str) -> tuple[int, int, str] | None:
    try:
        payload = jwt.decode(token, settings.jwt_secret, algorithms=["HS256"])
        if payload.get("purpose") != "admin_totp_challenge":
            return None
        user_id = int(payload["sub"])
        token_version = payload["ver"]
        challenge_id = payload.get("jti")
        if user_id <= 0 or type(token_version) is not int or not isinstance(challenge_id, str):
            return None
        return user_id, token_version, challenge_id
    except (JWTError, ValueError, KeyError):
        return None


async def _load_cloudflare_keys(team_domain: str) -> list[dict]:
    now = time.monotonic()
    cached = _cloudflare_keys.get(team_domain)
    if cached and cached[0] > now:
        return cached[1]

    async with _cloudflare_keys_lock:
        now = time.monotonic()
        cached = _cloudflare_keys.get(team_domain)
        if cached and cached[0] > now:
            return cached[1]
        url = f"https://{team_domain}/cdn-cgi/access/certs"
        try:
            async with httpx.AsyncClient(timeout=3, follow_redirects=False) as client:
                response = await client.get(url)
                response.raise_for_status()
                body = response.json()
        except (httpx.HTTPError, ValueError) as exc:
            raise PrivateAccessError("Cloudflare Access keys are unavailable") from exc
        keys = body.get("public_certs")
        if not isinstance(keys, list) or not keys:
            raise PrivateAccessError("Cloudflare Access returned no verification keys")
        valid_keys = [
            item for item in keys
            if isinstance(item, dict)
            and item.get("kid")
            and item.get("kty") == "RSA"
            and item.get("use", "sig") == "sig"
        ]
        if not valid_keys:
            raise PrivateAccessError("Cloudflare Access returned no usable verification keys")
        _cloudflare_keys[team_domain] = (
            time.monotonic() + _cloudflare_key_cache_seconds,
            valid_keys,
        )
        return valid_keys


async def verify_cloudflare_access(token: str) -> bool:
    team_domain = settings.cloudflare_access_team_domain.strip().lower()
    audience = settings.cloudflare_access_audience.strip()
    if not team_domain or not audience or not token:
        return False
    issuer = f"https://{team_domain}"
    try:
        token_header = jwt.get_unverified_header(token)
    except JWTError:
        return False
    kid = token_header.get("kid")
    if not isinstance(kid, str) or token_header.get("alg") != "RS256":
        return False
    keys = await _load_cloudflare_keys(team_domain)
    key = next((item for item in keys if item.get("kid") == kid), None)
    if key is None:
        return False
    try:
        jwt.decode(
            token,
            key,
            algorithms=["RS256"],
            audience=audience,
            issuer=issuer,
        )
    except JWTError:
        return False
    return True
