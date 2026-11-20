from pydantic import Field
from pydantic_settings import BaseSettings, SettingsConfigDict
from sqlalchemy.engine import URL, make_url
from urllib.parse import urlsplit

class Settings(BaseSettings):
    database_url: str | None = None
    database_host: str | None = None
    database_port: int = Field(default=5432, gt=0, le=65535)
    database_name: str | None = None
    database_user: str | None = None
    database_password: str | None = None
    database_pool_size: int = Field(default=5, gt=0, le=100)
    database_max_overflow: int = Field(default=5, ge=0, le=100)
    database_pool_timeout_seconds: int = Field(default=30, gt=0, le=300)
    secret_key: str = "replace-with-a-long-random-secret"
    owner_email: str = "Shellvijoe43@gmail.com"
    cors_origins: str = "http://localhost:5173"
    public_app_url: str = ""
    registration_admin_email: str = ""
    smtp_host: str = ""
    smtp_port: int = Field(default=587, gt=0, le=65535)
    smtp_username: str = ""
    smtp_password: str = ""
    smtp_sender: str = ""
    smtp_starttls: bool = True
    trusted_proxy_ips: str = ""
    upload_dir: str = "./uploads"
    gps_max_accuracy_meters: float = Field(default=100, gt=0, le=10000)
    gps_max_age_seconds: int = Field(default=300, gt=0, le=3600)
    model_config = SettingsConfigDict(env_file=".env", extra="ignore")

    @property
    def resolved_database_url(self) -> str | URL:
        if self.database_url:
            return self.database_url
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


settings = Settings()


def validate_production_database(database_url: str | URL) -> None:
    url = make_url(database_url)
    if (url.get_backend_name() != "postgresql" or not url.host or not url.database
            or not url.username or not url.password):
        raise RuntimeError(
            "Production requires PostgreSQL configured with a host, database, username and password"
        )
    if not url.drivername.startswith("postgresql+"):
        raise RuntimeError("Production PostgreSQL connections must name an installed SQLAlchemy driver")


def validate_production_secret(secret_key: str) -> None:
    normalized = secret_key.strip().casefold()
    if (len(normalized) < 43 or len(set(normalized)) < 16
            or normalized.startswith(("replace-", "replace_"))):
        raise RuntimeError("Production requires a unique high-entropy SECRET_KEY of at least 32 random bytes, not an example placeholder")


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
    if not configuration.smtp_host or not configuration.smtp_sender:
        raise RuntimeError("SMTP_HOST and SMTP_SENDER are required for email verification and password recovery")
    if not configuration.smtp_starttls:
        raise RuntimeError("SMTP_STARTTLS must be enabled for production email delivery")
    if bool(configuration.smtp_username) != bool(configuration.smtp_password):
        raise RuntimeError("SMTP_USERNAME and SMTP_PASSWORD must be configured together")


def validate_public_app_url(public_app_url: str) -> None:
    parsed = urlsplit(public_app_url)
    if parsed.scheme.lower() != "https" or not parsed.hostname:
        raise RuntimeError("PUBLIC_APP_URL must be the application's public HTTPS origin")
