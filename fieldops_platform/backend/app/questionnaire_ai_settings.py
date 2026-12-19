import base64
import hashlib
import ipaddress
import json
import os
import tempfile
from contextlib import contextmanager
from dataclasses import dataclass
from pathlib import Path
from typing import Iterator
from urllib.parse import urlsplit, urlunsplit

from cryptography.fernet import Fernet, InvalidToken

from .runtime_secrets import runtime_data_dir


PROVIDERS = {"local", "gemini", "groq", "openai", "custom"}


class QuestionnaireAISettingsError(Exception):
    pass


@dataclass(frozen=True)
class QuestionnaireAIProvider:
    provider: str
    model: str
    base_url: str
    api_key: str
    key_source: str


def _vault_path() -> Path:
    return runtime_data_dir() / "questionnaire-ai-vault" / "workspace-providers.json"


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


def _read_vault(path: Path) -> dict[str, dict[str, str]]:
    try:
        payload = json.loads(path.read_text(encoding="utf-8"))
    except FileNotFoundError:
        return {}
    except (OSError, json.JSONDecodeError) as exc:
        raise QuestionnaireAISettingsError("The questionnaire AI vault could not be read") from exc
    organizations = payload.get("organizations") if isinstance(payload, dict) else None
    if not isinstance(organizations, dict) or any(
        not isinstance(value, dict)
        or any(not isinstance(item, str) for item in value.values())
        for value in organizations.values()
    ):
        raise QuestionnaireAISettingsError("The questionnaire AI vault has an invalid format")
    return organizations


def _write_vault(path: Path, organizations: dict[str, dict[str, str]]) -> None:
    path.parent.mkdir(parents=True, exist_ok=True, mode=0o700)
    if os.name != "nt":
        os.chmod(path.parent, 0o700)
    descriptor, temporary_name = tempfile.mkstemp(
        prefix=".workspace-providers-",
        suffix=".tmp",
        dir=path.parent,
    )
    try:
        if hasattr(os, "fchmod"):
            os.fchmod(descriptor, 0o600)
        with os.fdopen(descriptor, "w", encoding="utf-8") as temporary_file:
            json.dump(
                {"version": 1, "organizations": organizations},
                temporary_file,
                separators=(",", ":"),
                sort_keys=True,
            )
            temporary_file.flush()
            os.fsync(temporary_file.fileno())
        os.replace(temporary_name, path)
        if os.name != "nt":
            os.chmod(path, 0o600)
    finally:
        if os.path.exists(temporary_name):
            os.unlink(temporary_name)


def _cipher(session_secret: str) -> Fernet:
    key = hashlib.sha256(
        session_secret.encode("utf-8") + b"\0cmrg-questionnaire-provider-v1"
    ).digest()
    return Fernet(base64.urlsafe_b64encode(key))


def _decrypt_api_key(encrypted: str, session_secret: str) -> str:
    try:
        return _cipher(session_secret).decrypt(encrypted.encode("ascii")).decode("utf-8")
    except (InvalidToken, UnicodeDecodeError, ValueError) as exc:
        raise QuestionnaireAISettingsError(
            "The saved workspace AI key cannot be decrypted; save the key again"
        ) from exc


def validate_custom_base_url(value: str) -> str:
    candidate = (value or "").strip()
    try:
        parsed = urlsplit(candidate)
        hostname = parsed.hostname
        parsed.port
    except ValueError as exc:
        raise ValueError("Enter a valid custom OpenAI-compatible base URL") from exc
    if (
        parsed.scheme not in {"http", "https"}
        or not hostname
        or parsed.username
        or parsed.password
        or parsed.query
        or parsed.fragment
        or any(character.isspace() for character in candidate)
    ):
        raise ValueError("Enter an HTTP(S) base URL without credentials, query, or fragment")
    normalized_host = hostname.casefold()
    local_endpoint = (
        normalized_host in {"localhost", "host.docker.internal"}
        or "." not in normalized_host
        or normalized_host.endswith(".local")
    )
    try:
        address = ipaddress.ip_address(normalized_host)
        local_endpoint = address.is_private or address.is_loopback
    except ValueError:
        pass
    if parsed.scheme == "http" and not local_endpoint:
        raise ValueError("Custom endpoints must use HTTPS except for a local or private-network service")
    path = parsed.path.rstrip("/")
    return urlunsplit((parsed.scheme, parsed.netloc, path, "", ""))


def _environment_key(provider: str, configuration) -> str:
    return {
        "openai": configuration.openai_api_key.strip(),
        "gemini": configuration.gemini_api_key.strip(),
        "groq": configuration.groq_api_key.strip(),
    }.get(provider, "")


def _default_model(provider: str, configuration) -> str:
    return {
        "openai": configuration.openai_questionnaire_model,
        "gemini": configuration.gemini_questionnaire_model,
        "groq": configuration.groq_questionnaire_model,
    }.get(provider, "")


def get_questionnaire_ai_provider(
    organization_id: int,
    configuration,
) -> QuestionnaireAIProvider:
    path = _vault_path()
    path.parent.mkdir(parents=True, exist_ok=True, mode=0o700)
    with _exclusive_lock(path):
        stored = _read_vault(path).get(str(organization_id))

    if stored:
        provider = stored.get("provider", "local")
        if provider not in PROVIDERS:
            raise QuestionnaireAISettingsError("The saved workspace AI provider is invalid")
        encrypted_key = (
            stored.get("encrypted_api_key", "")
            if stored.get("key_provider", provider) == provider
            else ""
        )
        api_key = _decrypt_api_key(encrypted_key, configuration.session_secret) if encrypted_key else ""
        key_source = "workspace" if api_key else ""
        if not api_key:
            api_key = _environment_key(provider, configuration)
            key_source = "environment" if api_key else ""
        model = stored.get("model") or _default_model(provider, configuration)
        return QuestionnaireAIProvider(
            provider=provider,
            model=model,
            base_url=stored.get("base_url", ""),
            api_key=api_key,
            key_source=key_source,
        )

    for provider in ("openai", "gemini", "groq"):
        api_key = _environment_key(provider, configuration)
        if api_key:
            return QuestionnaireAIProvider(
                provider=provider,
                model=_default_model(provider, configuration),
                base_url="",
                api_key=api_key,
                key_source="environment",
            )
    return QuestionnaireAIProvider("local", "", "", "", "")


def save_questionnaire_ai_provider(
    organization_id: int,
    configuration,
    *,
    provider: str,
    model: str,
    base_url: str = "",
    api_key: str | None = None,
    clear_api_key: bool = False,
) -> dict[str, object]:
    if provider not in PROVIDERS:
        raise ValueError("Choose a supported AI provider")
    if provider == "custom":
        base_url = validate_custom_base_url(base_url)
        if not model.strip():
            raise ValueError("Enter the model name for the custom endpoint")
    else:
        base_url = ""
        model = model.strip() or _default_model(provider, configuration)

    normalized_key = api_key.strip() if api_key is not None else None
    if normalized_key is not None and (not normalized_key or len(normalized_key) > 4096):
        raise ValueError("API keys must contain between 1 and 4096 characters")

    path = _vault_path()
    path.parent.mkdir(parents=True, exist_ok=True, mode=0o700)
    with _exclusive_lock(path):
        organizations = _read_vault(path)
        current = dict(organizations.get(str(organization_id), {}))
        current.update({"provider": provider, "model": model.strip(), "base_url": base_url})
        if clear_api_key:
            current.pop("encrypted_api_key", None)
            current.pop("key_provider", None)
        if normalized_key is not None:
            current["encrypted_api_key"] = _cipher(configuration.session_secret).encrypt(
                normalized_key.encode("utf-8")
            ).decode("ascii")
            current["key_provider"] = provider
        organizations[str(organization_id)] = current
        _write_vault(path, organizations)

    return public_questionnaire_ai_provider(
        organization_id,
        configuration,
    )


def public_questionnaire_ai_provider(
    organization_id: int,
    configuration,
) -> dict[str, object]:
    selected = get_questionnaire_ai_provider(organization_id, configuration)
    return {
        "provider": selected.provider,
        "model": selected.model,
        "base_url": selected.base_url,
        "has_api_key": bool(selected.api_key),
        "masked_api_key": "••••••••" if selected.api_key else "",
        "key_source": selected.key_source,
        "custom_endpoint_editable": True,
    }
