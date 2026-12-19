import os
import re
import tempfile
from pathlib import Path
from pydantic import AliasChoices, Field
from pydantic_settings import BaseSettings, SettingsConfigDict
from sqlalchemy.engine import URL, make_url
from urllib.parse import urlsplit
from email.utils import parseaddr
from .runtime_secrets import load_runtime_secrets, runtime_data_dir


_runtime_secrets = load_runtime_secrets()


def _railway_app_url() -> str:
    domain = os.getenv("RAILWAY_PUBLIC_DOMAIN", "").strip()
    return f"https://{domain}" if domain and "://" not in domain else domain


def _media_directory() -> str:
    return str(runtime_data_dir() / "media")


def _backup_temp_directory() -> str:
    return str(Path(tempfile.gettempdir()) / "cmrg-backups")

class Settings(BaseSettings):
    environment: str = "development"
    database_url: str | None = None
    database_host: str | None = None
    database_port: int = Field(default=5432, gt=0, le=65535)
    database_name: str | None = None
    database_user: str | None = None
    database_password: str | None = None
    database_require_tls: bool = False
    database_pool_size: int = Field(default=5, gt=0, le=100)
    database_max_overflow: int = Field(default=5, ge=0, le=100)
    database_pool_timeout_seconds: int = Field(default=30, gt=0, le=300)
    debug: bool = False
    jwt_secret: str = Field(
        default_factory=lambda: _runtime_secrets["JWT_SECRET"],
        validation_alias=AliasChoices("JWT_SECRET", "SECRET_KEY"),
    )
    session_secret: str = Field(
        default_factory=lambda: _runtime_secrets["SESSION_SECRET"],
    )
    backup_encryption_key: str = Field(
        default_factory=lambda: _runtime_secrets["BACKUP_ENCRYPTION_KEY"],
    )
    owner_email: str = ""
    cors_origins: str = (
        "http://localhost:5173,"
        "http://127.0.0.1:5173,"
        "http://192.168.1.216:5173"
    )
    public_app_url: str = Field(default_factory=_railway_app_url)
    registration_admin_email: str = ""
    smtp_host: str = ""
    smtp_port: int = Field(default=587, gt=0, le=65535)
    smtp_secure: bool = False
    smtp_user: str = ""
    smtp_from_name: str = ""
    smtp_from_email: str = ""
    smtp_auth_required: bool = True
    # Legacy SMTP variables remain accepted for existing installations.
    smtp_username: str = ""
    smtp_password: str = ""
    smtp_sender: str = ""
    smtp_starttls: bool = True
    trusted_proxy_ips: str = ""
    private_access_required: bool = False
    private_access_header: str = "CF-Access-Jwt-Assertion"
    private_access_header_secret: str = ""
    private_access_ip_allowlist: str = ""
    cloudflare_access_team_domain: str = ""
    cloudflare_access_audience: str = ""
    admin_subdomain: str = ""
    country_code_header: str = "CF-IPCountry"
    country_access_emergency_bypass: bool = False
    upload_dir: str = Field(default_factory=_media_directory)
    backup_temp_dir: str = Field(default_factory=_backup_temp_directory)
    promotional_media_dir: str | None = None
    reverse_geocoder_url: str = Field(
        default="",
        validation_alias=AliasChoices(
            "CMRG_REVERSE_GEOCODER_URL",
            "REVERSE_GEOCODER_URL",
        ),
    )
    gps_max_accuracy_meters: float = Field(default=100, gt=0, le=10000)
    gps_max_age_seconds: int = Field(default=300, gt=0, le=3600)
    whisper_model: str = "tiny"
    whisper_local_files_only: bool = True
    whisper_cpu_threads: int = Field(default=2, gt=0, le=32)
    whisper_download_root: str | None = None
    openai_api_key: str = ""
    openai_questionnaire_model: str = "gpt-4o-mini"
    gemini_api_key: str = ""
    gemini_questionnaire_model: str = "gemini-2.0-flash"
    groq_api_key: str = ""
    groq_questionnaire_model: str = "llama-3.3-70b-versatile"
    model_config = SettingsConfigDict(env_file=".env", extra="ignore")

    @property
    def secret_key(self) -> str:
        return self.jwt_secret

    @property
    def resolved_database_url(self) -> str | URL:
        if self.database_url:
            url = make_url(self.database_url)
            if url.drivername == "postgresql":
                return url.set(drivername="postgresql+psycopg")
            return self.database_url
        if self.environment.casefold() == "production":
            raise RuntimeError("Production requires DATABASE_URL; SQLite and split database settings are not allowed")
        if self.database_host:
            if not all((self.database_name, self.database_user, self.database_password)):
                raise RuntimeError(
                    "DATABASE_NAME, DATABASE_USER and DATABASE_PASSWORD are required with DATABASE_HOST"
                )
            return URL.create(
                "postgresql+psycopg",
                username=self.database_user,
                password=self.database_password,
                host=self.database_host,
                port=self.database_port,
                database=self.database_name,
            )
        return "sqlite:///./fieldops.db"

    @property
    def is_sqlite(self) -> bool:
        return make_url(self.resolved_database_url).get_backend_name() == "sqlite"

    @property
    def resolved_smtp_user(self) -> str:
        return self.smtp_user.strip() or self.smtp_username.strip()

    @property
    def resolved_smtp_sender_name(self) -> str:
        legacy_name, _ = parseaddr(self.smtp_sender)
        return self.smtp_from_name.strip() or legacy_name or "CMRG Data Collect"

    @property
    def resolved_smtp_sender_email(self) -> str:
        _, legacy_email = parseaddr(self.smtp_sender)
        return self.smtp_from_email.strip() or legacy_email


settings = Settings()


def validate_production_database(database_url: str | URL, require_tls: bool = False) -> None:
    url = make_url(database_url)
    if (url.get_backend_name() != "postgresql" or not url.host or not url.database
            or not url.username or not url.password):
        raise RuntimeError(
            "Production requires PostgreSQL configured with a host, database, username and password"
        )
    if url.drivername != "postgresql+psycopg":
        raise RuntimeError("Production PostgreSQL connections must use the installed psycopg driver")
    if require_tls and str(url.query.get("sslmode", "")).lower() not in {
        "require",
        "verify-ca",
        "verify-full",
    }:
        raise RuntimeError("The configured production PostgreSQL URL must require TLS")


def validate_production_secret(secret_key: str) -> None:
    normalized = secret_key.strip().casefold()
    if (len(normalized) < 43 or len(set(normalized)) < 16
            or normalized.startswith(("replace-", "replace_"))):
        raise RuntimeError("Production requires a unique high-entropy SECRET_KEY of at least 32 random bytes, not an example placeholder")


def validate_private_access_settings(configuration: Settings) -> None:
    header_name = configuration.private_access_header.strip()
    if not header_name or not header_name.isascii() or not header_name.replace("-", "").isalnum():
        raise RuntimeError("PRIVATE_ACCESS_HEADER must be a valid HTTP header name")
    team_domain = configuration.cloudflare_access_team_domain.strip().lower()
    audience = configuration.cloudflare_access_audience.strip()
    if bool(team_domain) != bool(audience):
        raise RuntimeError("CF_ACCESS_TEAM_DOMAIN and CF_ACCESS_AUDIENCE must be configured together")
    if team_domain and (
        "://" in team_domain
        or "/" in team_domain
        or ":" in team_domain
        or not re.fullmatch(r"[a-z0-9.-]+", team_domain)
    ):
        raise RuntimeError("CF_ACCESS_TEAM_DOMAIN must be a hostname without a scheme or path")
    from .rate_limit import parse_trusted_proxy_networks

    allowlist = parse_trusted_proxy_networks(configuration.private_access_ip_allowlist)
    has_access_provider = bool(
        configuration.private_access_header_secret
        or (team_domain and audience)
        or allowlist
    )
    if configuration.private_access_required and not has_access_provider:
        raise RuntimeError(
            "PRIVATE_ACCESS_REQUIRED needs a shared header secret, Cloudflare Access audience, or IP allowlist"
        )
    admin_host = configuration.admin_subdomain.strip().lower()
    if admin_host and (
        "://" in admin_host
        or "/" in admin_host
        or ":" in admin_host
        or not re.fullmatch(r"[a-z0-9.-]+", admin_host)
    ):
        raise RuntimeError("ADMIN_SUBDOMAIN must be a hostname without a scheme or path")


def validate_sms_webhook_url(webhook_url: str) -> None:
    if not webhook_url:
        return
    parsed = urlsplit(webhook_url)
    if (parsed.scheme.lower() != "https" or not parsed.hostname
            or parsed.username is not None or parsed.password is not None):
        raise RuntimeError("SMS_WEBHOOK_URL must be an HTTPS URL with a valid host and no embedded credentials")


def validate_odk_central_url(odk_url: str) -> None:
    if not odk_url:
        return
    parsed = urlsplit(odk_url)
    if (
        parsed.scheme.lower() != "https"
        or not parsed.hostname
        or parsed.username is not None
        or parsed.password is not None
        or parsed.query
        or parsed.fragment
    ):
        raise RuntimeError(
        "ODK_CENTRAL_URL must be an HTTPS URL without embedded credentials, query or fragment"
        )


def validate_email_settings(configuration: Settings) -> None:
    sender_email = configuration.resolved_smtp_sender_email
    if not configuration.smtp_host or not sender_email:
        raise RuntimeError("SMTP_HOST and SMTP_FROM_EMAIL are required for email verification and password recovery")
    if (
        configuration.smtp_host.strip().casefold() == "smtppro.zoho.com"
        and configuration.smtp_port == 465
        and not configuration.smtp_secure
    ):
        raise RuntimeError("Zoho SMTP on port 465 requires implicit SSL with SMTP_SECURE=true")
    if (
        configuration.smtp_host.strip().casefold() == "smtppro.zoho.com"
        and not configuration.smtp_auth_required
    ):
        raise RuntimeError("Zoho SMTP requires authentication with SMTP_AUTH_REQUIRED=true")
    if not configuration.smtp_secure and not configuration.smtp_starttls:
        raise RuntimeError("SMTP_SECURE or SMTP_STARTTLS must enable transport encryption")
    username = configuration.resolved_smtp_user
    if bool(username) != bool(configuration.smtp_password):
        raise RuntimeError("SMTP_USER and SMTP_PASSWORD must be configured together")
    if configuration.smtp_auth_required and not (username and configuration.smtp_password):
        raise RuntimeError("SMTP_USER and SMTP_PASSWORD are required when SMTP_AUTH_REQUIRED is enabled")
    try:
        from email.headerregistry import Address

        Address(addr_spec=sender_email)
    except ValueError as exc:
        raise RuntimeError("SMTP_FROM_EMAIL must be a valid email address") from exc
    if not configuration.country_code_header.isascii() or not configuration.country_code_header.replace("-", "").isalnum():
        raise RuntimeError("COUNTRY_CODE_HEADER must be a valid HTTP header name")


def validate_public_app_url(public_app_url: str) -> None:
    parsed = urlsplit(public_app_url)
    if parsed.scheme.lower() != "https" or not parsed.hostname:
        raise RuntimeError("PUBLIC_APP_URL must be the application's public HTTPS origin")
