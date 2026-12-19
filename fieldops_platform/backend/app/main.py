import asyncio, os, io, csv, secrets, string, tempfile, hashlib, mimetypes, re, time, json, logging, base64, binascii, uuid, hmac, ipaddress, contextvars
from contextlib import asynccontextmanager
from datetime import datetime, timezone, timedelta, date
from urllib.parse import quote, urlsplit
import smtplib
from pathlib import Path
from alembic import command
from alembic.config import Config
from fastapi import FastAPI, BackgroundTasks, Depends, HTTPException, UploadFile, File, Form as FormField, WebSocket, WebSocketDisconnect, Request
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import StreamingResponse, FileResponse, Response, JSONResponse, HTMLResponse
from fastapi.exception_handlers import http_exception_handler
from fastapi.staticfiles import StaticFiles
from starlette.exceptions import HTTPException as StarletteHTTPException
from starlette.websockets import WebSocketState
from sqlalchemy.orm import Session
from sqlalchemy import String, and_, case, cast, func, or_, text
from sqlalchemy.exc import IntegrityError, SQLAlchemyError
from starlette.concurrency import run_in_threadpool
from .config import settings, validate_odk_central_url, validate_private_access_settings, validate_production_database, validate_production_secret, validate_public_app_url, validate_sms_webhook_url
from .rate_limit import parse_trusted_proxy_networks, rate_limit_client_ip
from .db import Base, engine, get_db, SessionLocal
from .models import Organization, User, Form, FormVersion, QuestionnaireDraft, Project, ProjectMembership, Assignment, Submission, LocationPing, FieldIncident, AuditLog, AdminAuditLog, AdminMfaChallenge, AdminWebSession, LoginAttemptLockout, MediaAsset, MediaTranscript, IdentityVerification, OtpChallenge, AccessRequest, StaffInvitation, RegistrationRequestEvent, PasswordResetToken, CountryAccessPolicy, CountryAccessException, MessengerThread, MessengerThreadMember, MessengerMessage, MessengerMessageRead, CmrClient, Study, Wave, FieldOverride, SupervisorContactLog, EnumeratorBankDetails, PayoutBatch, PayoutItem
from .schemas import RegisterIn, LoginIn, FormIn, FormVersionIn, QuestionnaireSchemaValidationIn, QuestionnaireAIGenerateIn, QuestionnaireAIProviderSettingsIn, QuestionnaireDraftCreateIn, QuestionnaireDraftUpdateIn, QuestionnaireDraftReviewIn, SubmissionIn, LocationIn, LocationHistorySyncIn, ProjectBoundaryIn, FieldIncidentIn, FieldIncidentUpdateIn, IdentityVerificationCreateIn, IdentityVerificationReviewIn, AudioReviewIn, DEPARTMENTS, ASSIGNABLE_ROLES, AccessRequestIn, AccessVerificationIn, AccessRequestResendIn, AccessRequestInformationIn, AccessRequestReviewIn, StaffInvitationIn, StaffInvitationAcceptIn, PasswordResetRequestIn, PasswordResetIn, CountryAccessPolicyIn, CountryAccessExceptionIn, ISO_ALPHA2_CODES, MessengerDirectThreadIn, MessengerMessageIn, SubmissionClaimIn, SubmissionResolutionIn, FieldOverrideIn, BankDetailsIn, ClientIn, ProjectWaveIn, PayoutBatchIn, PayoutMarkPaidIn, PayoutHoldIn
from .answer_validation import validate_submission_answers, collect_media_asset_ids
from .questionnaire_schema import validate_questionnaire_schema
from .questionnaire_generation import (
    QuestionnaireGenerationError,
    QuestionnaireProviderNotConfigured,
    generate_questionnaire_from_brief,
    test_questionnaire_ai_provider_connection,
)
from .questionnaire_ai_settings import (
    QuestionnaireAISettingsError,
    get_questionnaire_ai_provider,
    public_questionnaire_ai_provider,
    save_questionnaire_ai_provider,
)
from .security import hash_password, verify_password, make_token, current_user, require_admin
from .auth_protection import (
    clear_login_failures,
    login_lockout_keys,
    login_retry_after,
    lock_login_keys,
    record_login_failure,
)
from .security_controls import (
    PrivateAccessError,
    create_recovery_codes,
    create_totp_login_challenge,
    create_totp_secret,
    decode_totp_login_challenge,
    decrypt_totp_secret,
    encrypt_totp_secret,
    recovery_code_hash,
    totp_provisioning_uri,
    verify_cloudflare_access,
    verify_totp,
)
from .country_access import audit_country_access_bypass, audit_country_access_exception_use, country_access_decision, country_is_allowed, enforce_country_access, record_country_access_denial, verified_request_country
from .xlsform import parse_upload
from .xlsform_export import build_xlsform, XLSFormExportError
from .statistical_export import StatisticalExportError, write_statistical_export
from .import_service import (
    ALIASES as IMPORT_COLUMN_ALIASES,
    ImportFileError,
    MAX_IMPORT_BYTES,
    normalize_import_header,
    parse_import_file,
    prepare_import_rows,
    safe_import_title,
)
from .verification import check_circular_geofence, point_in_geojson_boundary, validate_geojson_boundary
from .backup_crypto import decode_backup_key
from .backup_service import BackupError, create_encrypted_backup
from .email_service import send_email
from .transcription_service import (
    AudioDecodeError,
    AudioDurationError,
    ModelUnavailableError,
    transcribe_audio_file,
)
from .staff_import import (
    StaffImportError,
    parse_staff_import,
    preview_staff_rows,
)

ASSIGNABLE_ROLE_VALUES = set(ASSIGNABLE_ROLES)

PROMOTIONAL_VIDEO_FILES = {
    "welcome": "cmrg-01-welcome-hero-16x9-1080p.mp4",
    "gps": "cmrg-02-field-gps-verification-16x9-1080p.mp4",
    "situation-room": "cmrg-03-situation-room-live-16x9-1080p.mp4",
    "offline-sync": "cmrg-04-offline-first-sync-16x9-1080p.mp4",
    "security": "cmrg-05-security-pipeline-16x9-1080p.mp4",
    "virtual-watch": "cmrg-06-virtual-watch-radar-16x9-1080p.mp4",
    "coverage": "cmrg-07-national-coverage-globe-16x9-1080p.mp4",
    "brand": "cmrg-08-brand-bumper-16x9-1080p.mp4",
}

def normalize_trusted_origin(value: str) -> str | None:
    value = (value or "").strip()
    if not value or value == "*":
        return None
    parsed = urlsplit(value)
    if parsed.scheme.lower() not in {"http", "https"} or not parsed.hostname:
        return None
    if parsed.username or parsed.password or parsed.query or parsed.fragment:
        return None
    if parsed.path not in ("", "/"):
        return None
    host = parsed.hostname.lower()
    if ":" in host and not host.startswith("["):
        host = f"[{host}]"
    port = f":{parsed.port}" if parsed.port is not None else ""
    return f"{parsed.scheme.lower()}://{host}{port}"

def validate_runtime_configuration() -> None:
    if settings.environment.casefold() != "production":
        return
    if settings.debug:
        raise RuntimeError("DEBUG must be false in production")
    validate_production_secret(settings.jwt_secret)
    validate_production_secret(settings.session_secret)
    validate_private_access_settings(settings)
    validate_production_database(
        settings.resolved_database_url,
        require_tls=settings.database_require_tls,
    )
    configured_origins = [value.strip() for value in settings.cors_origins.split(",") if value.strip()]
    if not configured_origins:
        raise RuntimeError("Production CORS_ORIGINS must list explicit trusted HTTPS origins")
    for origin in configured_origins:
        normalized = normalize_trusted_origin(origin)
        parsed = urlsplit(normalized or "")
        host = parsed.hostname or ""
        try:
            is_loopback = ipaddress.ip_address(host).is_loopback
        except ValueError:
            is_loopback = host.lower() == "localhost"
        if origin == "*" or not normalized or parsed.scheme != "https" or is_loopback:
            raise RuntimeError("Production CORS_ORIGINS must list explicit trusted HTTPS origins")
    try:
        decode_backup_key(settings.backup_encryption_key)
    except ValueError as exc:
        raise RuntimeError("The persistent runtime backup key is invalid") from exc
    if settings.public_app_url:
        validate_public_app_url(settings.public_app_url)
    if not settings.country_code_header.isascii() or not settings.country_code_header.replace("-", "").isalnum():
        raise RuntimeError("COUNTRY_CODE_HEADER must be a valid HTTP header name")
    validate_sms_webhook_url(os.getenv("SMS_WEBHOOK_URL", ""))
    validate_odk_central_url(os.getenv("ODK_CENTRAL_URL", ""))


def run_database_migrations() -> None:
    backend_dir = Path(__file__).resolve().parents[1]
    migration_config = Config(str(backend_dir / "alembic.ini"))
    migration_config.set_main_option("script_location", str(backend_dir / "alembic"))
    if engine.dialect.name != "postgresql":
        command.upgrade(migration_config, "head")
        return
    lock_id = 0x434D5247
    with engine.connect() as connection:
        connection.execute(text("SELECT pg_advisory_lock(:lock_id)"), {"lock_id": lock_id})
        try:
            command.upgrade(migration_config, "head")
        finally:
            connection.execute(text("SELECT pg_advisory_unlock(:lock_id)"), {"lock_id": lock_id})
            connection.commit()


@asynccontextmanager
async def lifespan(_app):
    production = settings.environment.casefold() == "production"
    if production:
        validate_runtime_configuration()
    os.makedirs(settings.upload_dir, exist_ok=True)
    if production:
        await run_in_threadpool(run_database_migrations)
    yield

def initialize_development_schema(target_engine):
    Base.metadata.create_all(bind=target_engine)
    # Keep the legacy SQLite development path compatible with older local files.
    from sqlalchemy import inspect

    inspector = inspect(target_engine)
    if "submissions" in inspector.get_table_names():
        columns = {column["name"] for column in inspector.get_columns("submissions")}
        with target_engine.begin() as connection:
            if "review_status" not in columns:
                connection.execute(text("ALTER TABLE submissions ADD COLUMN review_status VARCHAR(20) NOT NULL DEFAULT 'pending'"))
            if "reviewed_by" not in columns:
                connection.execute(text("ALTER TABLE submissions ADD COLUMN reviewed_by INTEGER"))
            if "review_note" not in columns:
                connection.execute(text("ALTER TABLE submissions ADD COLUMN review_note VARCHAR(2000) NOT NULL DEFAULT ''"))
            if "gps_captured_at" not in columns:
                connection.execute(text("ALTER TABLE submissions ADD COLUMN gps_captured_at DATETIME"))
            if "assignment_id" not in columns:
                connection.execute(text("ALTER TABLE submissions ADD COLUMN assignment_id INTEGER REFERENCES assignments(id)"))
                connection.execute(text("CREATE INDEX IF NOT EXISTS ix_submissions_assignment_id ON submissions (assignment_id)"))
            if "project_id" not in columns:
                connection.execute(text("ALTER TABLE submissions ADD COLUMN project_id INTEGER REFERENCES projects(id)"))
            connection.execute(text(
                "UPDATE submissions SET project_id = "
                "(SELECT project_id FROM forms WHERE forms.id = submissions.form_id) "
                "WHERE project_id IS NULL"
            ))
            connection.execute(text(
                "UPDATE submissions SET project_id = "
                "(SELECT project_id FROM assignments WHERE assignments.id = submissions.assignment_id) "
                "WHERE project_id IS NULL AND assignment_id IS NOT NULL"
            ))
            connection.execute(text(
                "CREATE INDEX IF NOT EXISTS ix_submissions_project_status "
                "ON submissions (project_id, review_status)"
            ))
            connection.execute(text(
                "CREATE INDEX IF NOT EXISTS ix_submissions_enumerator_project "
                "ON submissions (enumerator_id, project_id)"
            ))
            connection.execute(text(
                "CREATE INDEX IF NOT EXISTS ix_submissions_org_created_at "
                "ON submissions (organization_id, submitted_at)"
            ))
    if "projects" in inspector.get_table_names():
        with target_engine.begin() as connection:
            connection.execute(text(
                "CREATE INDEX IF NOT EXISTS ix_projects_org_created_at "
                "ON projects (organization_id, created_at)"
            ))
    if "assignments" in inspector.get_table_names():
        with target_engine.begin() as connection:
            connection.execute(text(
                "CREATE INDEX IF NOT EXISTS ix_assignments_enumerator_project "
                "ON assignments (enumerator_id, project_id)"
            ))
    if "users" in inspector.get_table_names():
        columns = {column["name"] for column in inspector.get_columns("users")}
        with target_engine.begin() as connection:
            if "tracking_enabled" not in columns:
                connection.execute(text("ALTER TABLE users ADD COLUMN tracking_enabled BOOLEAN NOT NULL DEFAULT TRUE"))
            if "token_version" not in columns:
                connection.execute(text("ALTER TABLE users ADD COLUMN token_version INTEGER NOT NULL DEFAULT 0"))
            if "department" not in columns:
                connection.execute(text("ALTER TABLE users ADD COLUMN department VARCHAR(80) NOT NULL DEFAULT ''"))
            if "email_verified" not in columns:
                connection.execute(text("ALTER TABLE users ADD COLUMN email_verified BOOLEAN NOT NULL DEFAULT TRUE"))
            if "totp_enabled" not in columns:
                connection.execute(text("ALTER TABLE users ADD COLUMN totp_enabled BOOLEAN NOT NULL DEFAULT FALSE"))
            if "totp_secret_encrypted" not in columns:
                connection.execute(text("ALTER TABLE users ADD COLUMN totp_secret_encrypted TEXT"))
            if "totp_pending_secret_encrypted" not in columns:
                connection.execute(text("ALTER TABLE users ADD COLUMN totp_pending_secret_encrypted TEXT"))
            if "totp_recovery_hashes" not in columns:
                connection.execute(text("ALTER TABLE users ADD COLUMN totp_recovery_hashes JSON"))


if settings.environment.casefold() != "production":
    initialize_development_schema(engine)
app = FastAPI(title="CMRG Data Collect API", version="1.2.1", debug=settings.debug, lifespan=lifespan)
logger = logging.getLogger("cmrg.api")


@app.middleware("http")
async def reject_out_of_scope_live_channels(request: Request, call_next):
    path = request.url.path.lower()
    if path.startswith("/api/messenger") or path.startswith("/api/live"):
        return JSONResponse(
            status_code=410,
            content={"detail": "Live chat and messaging are not enabled in this CMRG build"},
        )
    return await call_next(request)
_dummy_login_password_hash = hash_password(secrets.token_urlsafe(32))
_audit_client_ip = contextvars.ContextVar("cmrg_audit_client_ip", default="")

def trusted_origin_values() -> set[str]:
    origins: set[str] = set()
    for raw in settings.cors_origins.split(","):
        normalized = normalize_trusted_origin(raw)
        if normalized:
            origins.add(normalized)
    public_origin = normalize_trusted_origin(settings.public_app_url)
    if public_origin:
        origins.add(public_origin)
    return origins


_trusted_origins = trusted_origin_values()
_trusted_proxy_networks = parse_trusted_proxy_networks(settings.trusted_proxy_ips)
_private_access_networks = parse_trusted_proxy_networks(settings.private_access_ip_allowlist)
app.add_middleware(CORSMiddleware, allow_origins=sorted(_trusted_origins),
                   allow_credentials=True, allow_methods=["*"], allow_headers=["*"])
sockets: dict[int, set[WebSocket]] = {}
socket_users: dict[WebSocket, int] = {}
LIVE_AUTH_RECHECK_INTERVAL_SECONDS = 15
LOCATION_STALE_AFTER_SECONDS = 90
_rate_events: dict[str, list[float]] = {}
OTP_RESEND_COOLDOWN_SECONDS = 60
OTP_MAX_REQUESTS_PER_HOUR = 5


def _new_csrf_token() -> str:
    nonce = secrets.token_urlsafe(24)
    signature = hmac.new(
        settings.session_secret.encode(),
        nonce.encode(),
        hashlib.sha256,
    ).hexdigest()
    return f"{nonce}.{signature}"


def _valid_csrf_token(token: str) -> bool:
    if "." not in token:
        return bool(token)
    nonce, signature = token.rsplit(".", 1)
    expected = hmac.new(
        settings.session_secret.encode(),
        nonce.encode(),
        hashlib.sha256,
    ).hexdigest()
    return bool(nonce) and secrets.compare_digest(signature, expected)


@app.middleware("http")
async def request_rate_limit(request: Request, call_next):
    # Per-process limiter; use a shared gateway/Redis limiter for multi-worker production.
    ip = rate_limit_client_ip(request, _trusted_proxy_networks)
    auth_path = request.url.path.startswith("/api/auth/")
    key = ("auth:" if auth_path else "api:") + ip
    now = time.monotonic(); window = 60.0
    events = [t for t in _rate_events.get(key, []) if now - t < window]
    limit = int(os.getenv("AUTH_RATE_LIMIT_PER_MINUTE", "12")) if auth_path else int(os.getenv("API_RATE_LIMIT_PER_MINUTE", "300"))
    if len(events) >= limit:
        return Response("Too many requests. Please wait and try again.", status_code=429, headers={"Retry-After":"60"})
    if request.method in {"POST", "PUT", "PATCH", "DELETE"} and request.cookies.get("cmrg_session"):
        authorization = request.headers.get("authorization", "")
        csrf_cookie = request.cookies.get("cmrg_csrf", "")
        csrf_header = request.headers.get("x-csrf-token", "")
        if not authorization and (
            not csrf_cookie
            or not secrets.compare_digest(csrf_cookie, csrf_header)
            or not _valid_csrf_token(csrf_cookie)
        ):
            return JSONResponse({"detail": "CSRF token is missing or invalid"}, status_code=403)
    events.append(now); _rate_events[key] = events
    if len(_rate_events) > 10000:
        for k in list(_rate_events)[:2000]: _rate_events.pop(k, None)
    return await call_next(request)


def is_admin_surface(path: str) -> bool:
    if path == "/robots.txt" or path == "/health" or path.startswith("/install"):
        return False
    if path.startswith("/api/"):
        return (
            path.startswith(("/api/admin/", "/api/virtual-watch", "/api/live/"))
            or path in {"/api/situation-room", "/api/analysis"}
            or path.startswith("/api/submissions/export")
        )
    return True


async def private_access_allowed(request: Request) -> bool:
    client_ip = rate_limit_client_ip(request, _trusted_proxy_networks)
    if _private_access_networks:
        try:
            address = ipaddress.ip_address(client_ip)
        except ValueError:
            return False
        if not any(address in network for network in _private_access_networks):
            return False

    has_header_provider = bool(
        settings.private_access_header_secret
        or (
            settings.cloudflare_access_team_domain
            and settings.cloudflare_access_audience
        )
    )
    if has_header_provider:
        value = request.headers.get(settings.private_access_header, "")
        secret_valid = bool(settings.private_access_header_secret) and secrets.compare_digest(
            value,
            settings.private_access_header_secret,
        )
        cloudflare_valid = False
        if (
            not secret_valid
            and settings.cloudflare_access_team_domain
            and settings.cloudflare_access_audience
            and value
        ):
            try:
                cloudflare_valid = await verify_cloudflare_access(value)
            except PrivateAccessError as exc:
                logger.warning("Cloudflare Access verification unavailable: %s", exc)
        return secret_valid or cloudflare_valid
    return bool(_private_access_networks)


@app.middleware("http")
async def security_boundary(request: Request, call_next):
    path = request.url.path
    if is_admin_surface(path):
        configured_admin_host = settings.admin_subdomain.strip().lower()
        if configured_admin_host and (request.url.hostname or "").lower() != configured_admin_host:
            return Response(status_code=404)
        if settings.private_access_required or _private_access_networks:
            if request.method != "OPTIONS" and not await private_access_allowed(request):
                return Response(status_code=404)

    audit_ip_token = _audit_client_ip.set(
        rate_limit_client_ip(request, _trusted_proxy_networks)
    )
    try:
        response = await call_next(request)
    finally:
        _audit_client_ip.reset(audit_ip_token)
    response.headers["X-Robots-Tag"] = "noindex, nofollow, noarchive, nosnippet"
    response.headers["X-Content-Type-Options"] = "nosniff"
    response.headers["X-Frame-Options"] = "DENY"
    response.headers["Referrer-Policy"] = "strict-origin-when-cross-origin"
    response.headers["Permissions-Policy"] = "camera=(self), microphone=(self), geolocation=(self)"
    try:
        del response.headers["X-Powered-By"]
    except KeyError:
        pass
    try:
        del response.headers["Server"]
    except KeyError:
        pass
    if request.url.scheme == "https":
        response.headers["Strict-Transport-Security"] = "max-age=31536000; includeSubDomains"
    if path.startswith("/api/"):
        response.headers["Content-Security-Policy"] = (
            "default-src 'none'; frame-ancestors 'none'; base-uri 'none'; form-action 'self'"
        )
        if "/auth/" in path or is_admin_surface(path):
            response.headers["Cache-Control"] = "no-store"
    return response


@app.exception_handler(StarletteHTTPException)
async def generic_unknown_route_handler(request: Request, exc: StarletteHTTPException):
    if exc.status_code == 404 and exc.detail == "Not Found":
        return Response(status_code=404)
    return await http_exception_handler(request, exc)


@app.get("/robots.txt", include_in_schema=False)
def robots_txt():
    return Response(
        content="User-agent: *\nDisallow: /\n",
        media_type="text/plain",
        headers={"X-Robots-Tag": "noindex, nofollow, noarchive, nosnippet"},
    )


def get_org(user: User, db: Session) -> Organization:
    org = db.get(Organization, user.organization_id)
    if not org: raise HTTPException(404, "Workspace not found")
    return org

def cmrg_workspace(db: Session) -> Organization:
    org = db.query(Organization).filter_by(slug="cmrg").first()
    if org and not org.internal_cmrg:
        raise RuntimeError("The reserved CMRG workspace slug is already assigned to a non-CMRG organization")
    if not org:
        org = Organization(
            name="Communication and Marketing Research Group Limited",
            slug="cmrg",
            owner_email=settings.owner_email.lower(),
            internal_cmrg=True,
            primary_color="#D91E2A",
            plan="internal",
        )
        db.add(org)
        db.flush()
    return org

if os.getenv("ENVIRONMENT", "development").lower() != "production":
    with SessionLocal() as _db:
        cmrg_workspace(_db)
        _db.commit()

def is_owner(user: User) -> bool:
    return user.email.lower() == settings.owner_email.lower()

def require_supervisor(user: User = Depends(current_user)) -> User:
    if user.role not in ("supervisor", "research_manager", "situation_room_officer", "org_admin", "platform_admin", "super_admin"):
        raise HTTPException(403, "Supervisor access required")
    return user

def require_project_manager(user: User = Depends(current_user)) -> User:
    if user.role not in ("research_manager", "org_admin", "platform_admin", "super_admin"):
        raise HTTPException(403, "Research project management access required")
    return user

def require_questionnaire_author(user: User = Depends(current_user)) -> User:
    if user.role not in ("researcher", "research_manager", "org_admin", "platform_admin", "super_admin"):
        raise HTTPException(403, "Questionnaire author access required")
    return user

def require_questionnaire_draft_reader(user: User = Depends(current_user)) -> User:
    if user.role not in (
        "researcher", "supervisor", "research_manager", "org_admin",
        "platform_admin", "super_admin",
    ):
        raise HTTPException(403, "Questionnaire draft access required")
    return user

def require_platform_odk_access(user: User = Depends(current_user)) -> User:
    if user.role not in ("platform_admin", "super_admin"):
        raise HTTPException(403, "Platform ODK integration access required")
    return user

def require_questionnaire_reviewer(user: User = Depends(current_user)) -> User:
    if user.role not in ("supervisor", "research_manager", "org_admin", "platform_admin", "super_admin"):
        raise HTTPException(403, "Questionnaire review access required")
    return user

def require_data_access(user: User = Depends(current_user)) -> User:
    if user.role not in ("data_analyst", "supervisor", "research_manager", "org_admin", "platform_admin", "super_admin"):
        raise HTTPException(403, "Data access permission required")
    return user

def require_data_import(user: User = Depends(current_user)) -> User:
    if user.role not in ("data_analyst", "research_manager", "org_admin", "platform_admin", "super_admin"):
        raise HTTPException(403, "Data import permission required")
    return user

def require_finance(user: User = Depends(current_user)) -> User:
    if user.role not in ("finance", "org_admin", "platform_admin", "super_admin"):
        raise HTTPException(403, "Finance access required")
    return user

def _supervisor_project_ids(user: User, db: Session):
    return db.query(ProjectMembership.project_id).filter_by(
        organization_id=user.organization_id,
        user_id=user.id,
    )


def _supervisor_assignment_ids(
    user: User,
    db: Session,
    project_id: int | None = None,
    active_only: bool = False,
):
    query = db.query(Assignment.id).join(
        ProjectMembership,
        ProjectMembership.project_id == Assignment.project_id,
    ).filter(
        Assignment.organization_id == user.organization_id,
        ProjectMembership.organization_id == user.organization_id,
        ProjectMembership.user_id == user.id,
    )
    if project_id is not None:
        query = query.filter(Assignment.project_id == project_id)
    if active_only:
        query = query.filter(Assignment.status == "active")
    return query


def _supervisor_assignment_access(
    user: User,
    assignment_id: int | None,
    db: Session,
) -> bool:
    if user.role != "supervisor":
        return True
    if assignment_id is None:
        return False
    return _supervisor_assignment_ids(user, db).filter(
        Assignment.id == assignment_id,
    ).first() is not None


def _supervisor_enumerator_ids(user: User, db: Session, active_only: bool = False):
    query = db.query(Assignment.enumerator_id).join(
        ProjectMembership,
        ProjectMembership.project_id == Assignment.project_id,
    ).filter(
        Assignment.organization_id == user.organization_id,
        ProjectMembership.organization_id == user.organization_id,
        ProjectMembership.user_id == user.id,
    )
    if active_only:
        query = query.filter(Assignment.status == "active")
    return query.distinct()


def _form_project_access(form: Form, user: User, db: Session) -> bool:
    if user.role == "enumerator":
        return db.query(Assignment.id).filter_by(
            organization_id=user.organization_id,
            form_id=form.id,
            enumerator_id=user.id,
            status="active",
        ).first() is not None
    if user.role != "supervisor":
        return True
    if form.project_id is not None and _supervisor_project_ids(user, db).filter(
        ProjectMembership.project_id == form.project_id,
    ).first():
        return True
    return db.query(Assignment.id).join(
        ProjectMembership,
        ProjectMembership.project_id == Assignment.project_id,
    ).filter(
        Assignment.organization_id == user.organization_id,
        Assignment.form_id == form.id,
        ProjectMembership.organization_id == user.organization_id,
        ProjectMembership.user_id == user.id,
    ).first() is not None


def scope_submission_query(query, user: User, db: Session):
    if user.role == "supervisor":
        project_ids = _supervisor_project_ids(user, db)
        visible_form_ids = db.query(Form.id).filter(
            Form.organization_id == user.organization_id,
            Form.project_id.in_(project_ids),
        )
        visible_assignment_ids = db.query(Assignment.id).filter(
            Assignment.organization_id == user.organization_id,
            Assignment.project_id.in_(project_ids),
        )
        return query.filter(or_(
            and_(
                Submission.assignment_id.is_not(None),
                Submission.assignment_id.in_(visible_assignment_ids),
            ),
            and_(
                Submission.assignment_id.is_(None),
                Submission.form_id.in_(visible_form_ids),
            ),
        ))
    return query


def _analysis_context(
    form_id: int,
    project_id: int | None,
    version_id: int | None,
    review_status: str | None,
    date_from: date | None,
    date_to: date | None,
    user: User,
    db: Session,
):
    allowed_review_statuses = {"pending", "approved", "rejected", "needs_correction"}
    if review_status is not None and review_status not in allowed_review_statuses:
        raise HTTPException(422, "Invalid review status filter")
    if date_from is not None and date_to is not None and date_from > date_to:
        raise HTTPException(422, "Start date must not be after end date")

    form = db.query(Form).filter_by(
        id=form_id,
        organization_id=user.organization_id,
    ).first()
    if not form or not _form_project_access(form, user, db):
        raise HTTPException(404, "Questionnaire not found")

    versions = db.query(FormVersion).filter_by(form_id=form.id).order_by(
        FormVersion.version_number.desc(),
    ).all()
    if version_id is None:
        if len(versions) > 1:
            raise HTTPException(422, "Select a questionnaire version for analysis")
        selected_version = versions[0] if versions else None
    elif version_id == 0:
        selected_version = None
    elif version_id < 0:
        raise HTTPException(422, "Invalid questionnaire version")
    else:
        selected_version = next(
            (version for version in versions if version.id == version_id),
            None,
        )
        if selected_version is None:
            raise HTTPException(404, "Questionnaire version not found")

    schema = (
        selected_version.schema
        if selected_version and isinstance(selected_version.schema, dict)
        else form.schema if isinstance(form.schema, dict) else {}
    )
    query = scope_submission_query(
        db.query(Submission).filter(
            Submission.organization_id == user.organization_id,
            Submission.form_id == form.id,
        ),
        user,
        db,
    )
    if project_id is not None:
        project = db.query(Project).filter_by(
            id=project_id,
            organization_id=user.organization_id,
        ).first()
        if not project or not _project_data_access(project, user, db):
            raise HTTPException(404, "Project not found")
        project_assignments = db.query(Assignment.id).filter_by(
            organization_id=user.organization_id,
            project_id=project.id,
            form_id=form.id,
        )
        has_project_assignment = project_assignments.first() is not None
        if form.project_id != project.id and not has_project_assignment:
            raise HTTPException(422, "Questionnaire is not assigned to the selected project")
        project_conditions = [and_(
            Submission.assignment_id.is_not(None),
            Submission.assignment_id.in_(project_assignments),
        )]
        if form.project_id == project.id:
            project_conditions.append(Submission.assignment_id.is_(None))
        query = query.filter(or_(*project_conditions))

    if review_status is not None:
        query = query.filter(Submission.review_status == review_status)
    if date_from is not None:
        query = query.filter(
            Submission.submitted_at
            >= datetime.combine(date_from, datetime.min.time(), tzinfo=timezone.utc)
        )
    if date_to is not None:
        try:
            end_exclusive = date_to + timedelta(days=1)
        except OverflowError as exc:
            raise HTTPException(422, "End date is outside the supported range") from exc
        query = query.filter(
            Submission.submitted_at
            < datetime.combine(end_exclusive, datetime.min.time(), tzinfo=timezone.utc)
        )
    return form, selected_version, schema, query

def require_platform_backup_access(user: User = Depends(current_user)) -> User:
    # Backups contain the shared multi-tenant database, so workspace admins must not
    # be able to download other organisations' records. Restrict to platform owners.
    if user.role not in ("platform_admin", "super_admin") and not is_owner(user):
        raise HTTPException(403, "Platform administrator access required for full database backups")
    return user

def user_data(user, org):
    brand = {"name": org.name, "primary": org.primary_color, "background": "#F8F7F4", "logo": org.logo_url}
    return {"id": user.id, "name": user.full_name, "email": user.email, "phone": user.phone,
            "role": user.role, "department": user.department, "email_verified": user.email_verified,
            "access_code": user.access_code, "tracking_enabled": user.tracking_enabled,
            "organization": {"id": org.id, "name": org.name, "slug": org.slug,
                             "internal_cmrg": org.internal_cmrg, "brand": brand}}

def form_data(f, version, assignment_id=None):
    return {"id": f.id, "title": version.title, "schema": version.schema,
            "version_id": version.id, "version_number": version.version_number,
            "project_id": f.project_id, "active": f.active,
            "assignment_id": assignment_id,
            "geofence_enabled": f.geofence_enabled, "target_lat": f.target_lat,
            "target_lon": f.target_lon, "radius_m": f.radius_m}

def validate_questionnaire_for_lifecycle(schema):
    if not isinstance(schema, dict) or schema.get("schema_version") != 1:
        return
    diagnostics = validate_questionnaire_schema(schema)
    if not diagnostics["valid"]:
        messages = "; ".join(
            f'{item["path"]}: {item["message"]}'
            for item in diagnostics["errors"]
        )
        raise HTTPException(422, f"Questionnaire schema validation failed: {messages}")

def questionnaire_draft_data(draft):
    return {
        "id": draft.id,
        "form_id": draft.form_id,
        "project_id": draft.project_id,
        "base_version_id": draft.base_version_id,
        "title": draft.title,
        "schema": draft.schema,
        "status": draft.status,
        "review_note": draft.review_note,
        "created_by": draft.created_by,
        "updated_by": draft.updated_by,
        "submitted_by": draft.submitted_by,
        "reviewed_by": draft.reviewed_by,
        "approved_by": draft.approved_by,
        "published_by": draft.published_by,
        "published_version_id": draft.published_version_id,
        "created_at": draft.created_at.isoformat(),
        "updated_at": draft.updated_at.isoformat(),
        "submitted_at": draft.submitted_at.isoformat() if draft.submitted_at else None,
        "reviewed_at": draft.reviewed_at.isoformat() if draft.reviewed_at else None,
        "approved_at": draft.approved_at.isoformat() if draft.approved_at else None,
        "published_at": draft.published_at.isoformat() if draft.published_at else None,
    }

def form_data_for_forms(forms, user, db):
    if not forms:
        return []
    form_ids = [form.id for form in forms]
    current_versions = db.query(FormVersion).join(
        Form, Form.id == FormVersion.form_id,
    ).filter(
        Form.id.in_(form_ids),
        FormVersion.version_number == Form.current_version,
    ).all()
    current_version_ids = {version.form_id: version.id for version in current_versions}
    assignments_by_form = {}
    if user.role == "enumerator":
        assignments = db.query(Assignment).filter(
            Assignment.organization_id == user.organization_id,
            Assignment.form_id.in_(form_ids),
        ).all()
        for assignment in assignments:
            assignments_by_form.setdefault(assignment.form_id, []).append(assignment)

    version_ids_by_form = {}
    for form in forms:
        assigned_rows = assignments_by_form.get(form.id)
        if assigned_rows:
            version_ids_by_form[form.id] = [
                (assignment.form_version_id, assignment.id)
                for assignment in assigned_rows
                if assignment.enumerator_id == user.id
                and assignment.status == "active"
                and assignment.form_version_id is not None
            ]
        else:
            current_id = current_version_ids.get(form.id)
            if current_id is None:
                raise HTTPException(500, "Current questionnaire version metadata is missing")
            version_ids_by_form[form.id] = [(current_id, None)]

    version_ids = {
        version_id for rows in version_ids_by_form.values()
        for version_id, _ in rows
    }
    versions_by_id = {
        version.id: version for version in db.query(FormVersion).filter(
            FormVersion.id.in_(version_ids),
        ).all()
    } if version_ids else {}
    result = []
    for form in forms:
        for version_id, assignment_id in sorted(
            version_ids_by_form[form.id],
            key=lambda item: versions_by_id[item[0]].version_number if item[0] in versions_by_id else -1,
            reverse=True,
        ):
            version = versions_by_id.get(version_id)
            if not version:
                raise HTTPException(500, "Questionnaire version metadata is inconsistent")
            result.append(form_data(form, version, assignment_id))
    return result

@app.get("/health", include_in_schema=False)
@app.get("/api/health")
def health():
    try:
        with engine.connect() as connection:
            connection.execute(text("SELECT 1"))
    except SQLAlchemyError as exc:
        logger.error("Database health check failed (%s)", type(exc).__name__)
        raise HTTPException(503, "Database is unavailable") from exc
    return {"status": "ok", "service": "CMRG Data Collect API", "database": "ok"}


@app.get("/api/internal/private-access-check", include_in_schema=False)
async def internal_private_access_check(request: Request):
    configured_gate = (
        settings.private_access_required
        or bool(_private_access_networks)
        or bool(settings.admin_subdomain)
    )
    if not configured_gate:
        return Response(status_code=204)
    if settings.admin_subdomain and (
        (request.url.hostname or "").lower() != settings.admin_subdomain.strip().lower()
    ):
        return Response(status_code=404)
    if (settings.private_access_required or _private_access_networks) and not await private_access_allowed(request):
        return Response(status_code=404)
    return Response(status_code=204)


@app.api_route("/api/promotional-videos/{video_id}", methods=["GET", "HEAD"])
def get_promotional_video(video_id: str):
    filename = PROMOTIONAL_VIDEO_FILES.get(video_id)
    if not filename:
        raise HTTPException(404, "Promotional video not found")
    if not settings.promotional_media_dir:
        return Response(status_code=204)
    media_dir = Path(settings.promotional_media_dir).expanduser().resolve()
    video_path = (media_dir / filename).resolve()
    if video_path.parent != media_dir or not video_path.is_file():
        raise HTTPException(404, "Promotional video not found")
    return FileResponse(
        video_path,
        media_type="video/mp4",
        headers={
            "Cache-Control": "no-store",
            "X-Content-Type-Options": "nosniff",
        },
    )

@app.post("/api/auth/phone/request-otp")
async def request_phone_otp(payload: dict, db: Session = Depends(get_db)):
    import httpx
    phone = re.sub(r"\s+", "", str(payload.get("phone", "")))
    if not re.fullmatch(r"\+?[1-9][0-9]{7,14}", phone): raise HTTPException(422, "Enter a valid international phone number, e.g. +2348000000001 (synthetic example)")
    now = datetime.now(timezone.utc)
    if db.query(OtpChallenge).filter(
        OtpChallenge.phone == phone,
        OtpChallenge.created_at >= now - timedelta(seconds=OTP_RESEND_COOLDOWN_SECONDS),
    ).count():
        raise HTTPException(429, "Please wait before requesting another verification code",
                            headers={"Retry-After": str(OTP_RESEND_COOLDOWN_SECONDS)})
    if db.query(OtpChallenge).filter(
        OtpChallenge.phone == phone,
        OtpChallenge.created_at >= now - timedelta(hours=1),
    ).count() >= OTP_MAX_REQUESTS_PER_HOUR:
        raise HTTPException(429, "Too many verification codes requested for this phone number",
                            headers={"Retry-After": "3600"})
    webhook = os.getenv("SMS_WEBHOOK_URL", "")
    twilio_sid, twilio_token, twilio_from = (os.getenv("TWILIO_ACCOUNT_SID", ""), os.getenv("TWILIO_AUTH_TOKEN", ""), os.getenv("TWILIO_FROM_NUMBER", ""))
    if not webhook and not (twilio_sid and twilio_token and twilio_from): raise HTTPException(503, "Phone OTP is not enabled: configure Twilio credentials or SMS_WEBHOOK_URL")
    try:
        validate_sms_webhook_url(webhook)
    except RuntimeError as exc:
        raise HTTPException(503, "SMS_WEBHOOK_URL must use HTTPS") from exc
    code = "".join(secrets.choice(string.digits) for _ in range(6))
    digest = hashlib.sha256((phone + code + settings.secret_key).encode()).hexdigest()
    challenge = OtpChallenge(phone=phone, code_hash=digest, expires_at=datetime.now(timezone.utc) + timedelta(minutes=5))
    db.add(challenge); db.commit()
    try:
        async with httpx.AsyncClient(timeout=12) as client:
            message = f"Your CMRG Data Collect verification code is {code}. It expires in 5 minutes."
            if webhook:
                response = await client.post(webhook, json={"to": phone, "message": message})
            else:
                response = await client.post(f"https://api.twilio.com/2010-04-01/Accounts/{twilio_sid}/Messages.json",
                    data={"To": phone, "From": twilio_from, "Body": message}, auth=(twilio_sid, twilio_token))
            response.raise_for_status()
    except httpx.HTTPError as exc:
        raise HTTPException(502, "SMS provider could not deliver the verification code") from exc
    return {"sent": True, "expires_in_seconds": 300}

@app.post("/api/auth/phone/verify-otp")
def verify_phone_otp(payload: dict, db: Session = Depends(get_db)):
    phone = re.sub(r"\s+", "", str(payload.get("phone", "")))
    code = str(payload.get("code", ""))
    challenge = (db.query(OtpChallenge).filter_by(phone=phone, consumed=False)
                 .order_by(OtpChallenge.created_at.desc()).with_for_update().first())
    if not challenge or (challenge.expires_at.replace(tzinfo=timezone.utc) if challenge.expires_at.tzinfo is None else challenge.expires_at) < datetime.now(timezone.utc) or challenge.attempts >= 5:
        raise HTTPException(400, "Verification code expired or unavailable")
    challenge.attempts += 1
    expected = hashlib.sha256((phone + code + settings.secret_key).encode()).hexdigest()
    if not secrets.compare_digest(expected, challenge.code_hash):
        db.commit(); raise HTTPException(400, "Incorrect verification code")
    challenge.consumed = True; db.commit()
    return {"verified": True, "phone": phone}

def registration_event(db: Session, access_request: AccessRequest, action: str,
                       actor: User | None = None, details: dict | None = None) -> None:
    db.add(RegistrationRequestEvent(
        organization_id=access_request.organization_id,
        request_id=access_request.id,
        actor_id=actor.id if actor else None,
        action=action,
        details=details or {},
    ))


def access_link(request: Request, parameter: str, raw_token: str) -> str:
    origin = settings.public_app_url.rstrip("/") or str(request.base_url).rstrip("/")
    return f"{origin}/?{parameter}={quote(raw_token)}"


def set_session_cookies(
    response: Response,
    token: str,
    remember_device: bool = False,
    *,
    admin: bool = False,
) -> None:
    secure = os.getenv("ENVIRONMENT", "development").lower() == "production"
    same_site = "strict" if admin else "lax"
    response.set_cookie(
        "cmrg_session",
        token,
        max_age=30 * 24 * 60 * 60 if remember_device else None,
        httponly=True,
        secure=secure,
        samesite=same_site,
        path="/",
    )
    response.set_cookie(
        "cmrg_csrf",
        _new_csrf_token(),
        max_age=30 * 24 * 60 * 60 if remember_device else None,
        httponly=False,
        secure=secure,
        samesite=same_site,
        path="/",
    )


def issue_user_session(
    response: Response,
    request: Request | None,
    user: User,
    organization: Organization,
    db: Session,
    *,
    remember_device: bool = False,
) -> dict:
    admin = user.role in {"org_admin", "platform_admin", "super_admin"}
    browser_client = bool(request and request.headers.get("x-cmrg-client") == "web")
    web_session_id = None
    if browser_client and admin:
        web_session_id = secrets.token_urlsafe(32)
        now = datetime.now(timezone.utc)
        db.add(AdminWebSession(
            user_id=user.id,
            session_hash=hashlib.sha256(web_session_id.encode("utf-8")).hexdigest(),
            created_at=now,
            last_activity_at=now,
            expires_at=now + timedelta(hours=8),
        ))
    token = make_token(
        user.id,
        user.token_version,
        remember_device=remember_device and not (browser_client and admin),
        web_session_id=web_session_id,
    )
    set_session_cookies(
        response,
        token,
        remember_device=remember_device and not (browser_client and admin),
        admin=admin,
    )
    result = {"user": user_data(user, organization)}
    if not browser_client:
        result["token"] = token
    return result


def utc_aware(value: datetime) -> datetime:
    return value.replace(tzinfo=timezone.utc) if value.tzinfo is None else value


def mail_admin_for_access_request(access_request: AccessRequest, link: str | None = None) -> None:
    recipient = settings.registration_admin_email.strip() or settings.owner_email.strip()
    message = (
        f"A CMRG staff access request is ready for review.\n\n"
        f"Applicant: {access_request.full_name}\n"
        f"Email: {access_request.email}\n"
        f"Department: {access_request.department}\n"
        f"Requested role: {access_request.requested_role}\n"
        f"Reason: {access_request.reason or '(not provided)'}\n"
    )
    if link:
        message += f"\nReview requests in the CMRG administration area: {link}\n"
    send_email(recipient, "CMRG staff access request", message, category="admin_notification")


def deliver_email(recipient: str, subject: str, body: str, category: str = "system") -> None:
    try:
        send_email(recipient, subject, body, category=category)
    except (smtplib.SMTPException, OSError, RuntimeError) as exc:
        logger.error("Email delivery failed category=%s error_type=%s", category, type(exc).__name__)
        raise HTTPException(503, "Email delivery is unavailable. Please retry later or contact a CMRG administrator.") from exc


@app.post("/api/auth/access-requests", status_code=201)
def create_access_request(data: AccessRequestIn, db: Session = Depends(get_db)):
    email = str(data.email).strip().lower()
    if db.query(User).filter(func.lower(User.email) == email).first():
        raise HTTPException(409, "An account with this email already exists. Sign in or contact a CMRG administrator.")
    open_request = db.query(AccessRequest).filter(
        func.lower(AccessRequest.email) == email,
        AccessRequest.status.in_(("pending_email", "pending_review", "info_requested")),
    ).first()
    if open_request:
        raise HTTPException(409, "An access request for this email is already in progress.")

    org = cmrg_workspace(db)
    access_request = AccessRequest(
        organization_id=org.id,
        full_name=data.full_name.strip(),
        email=email,
        phone=data.phone.strip(),
        password_hash=hash_password(data.password),
        department=data.department,
        requested_role=data.requested_role,
        reason=data.reason.strip(),
        status="pending_review",
        email_verified=True,
    )
    db.add(access_request)
    db.flush()
    registration_event(db, access_request, "request.created")
    db.commit()
    return {
        "message": "Access request created. A CMRG administrator can approve it from the Situation Room.",
        "status": "pending_review",
    }


@app.post("/api/auth/access-requests/verify")
def verify_access_request(data: AccessVerificationIn, db: Session = Depends(get_db)):
    token_hash = hashlib.sha256(data.token.encode()).hexdigest()
    access_request = db.query(AccessRequest).filter_by(verification_token_hash=token_hash).first()
    if (not access_request or access_request.status != "pending_email"
            or not access_request.verification_expires_at
            or utc_aware(access_request.verification_expires_at) <= datetime.now(timezone.utc)):
        raise HTTPException(400, "The verification link is invalid or expired. Request a new email.")

    access_request.email_verified = True
    access_request.status = "pending_review"
    access_request.verification_token_hash = None
    access_request.verification_expires_at = None
    registration_event(db, access_request, "email.verified")
    db.flush()
    try:
        mail_admin_for_access_request(access_request)
    except (smtplib.SMTPException, OSError, RuntimeError) as exc:
        db.rollback()
        logger.error("Access-request administrator notification failed (%s)", type(exc).__name__)
        raise HTTPException(503, "Your email could not be confirmed because CMRG notification delivery is unavailable. Please try again.") from exc
    db.commit()
    return {"verified": True, "status": "pending_review", "message": "Email verified. Your request is now waiting for CMRG administrator review."}


@app.post("/api/auth/access-requests/resend-verification")
def resend_access_verification(data: AccessRequestResendIn, request: Request, db: Session = Depends(get_db)):
    email = str(data.email).strip().lower()
    access_request = db.query(AccessRequest).filter(
        func.lower(AccessRequest.email) == email,
        AccessRequest.status == "pending_email",
    ).order_by(AccessRequest.created_at.desc()).first()
    if not access_request or not access_request.password_hash or not verify_password(data.password, access_request.password_hash):
        raise HTTPException(400, "No unverified access request matches those credentials.")
    if access_request.verification_sent_at and utc_aware(access_request.verification_sent_at) > datetime.now(timezone.utc) - timedelta(seconds=60):
        raise HTTPException(429, "Please wait before requesting another verification email.", headers={"Retry-After": "60"})

    token = secrets.token_urlsafe(32)
    access_request.verification_token_hash = hashlib.sha256(token.encode()).hexdigest()
    access_request.verification_expires_at = datetime.now(timezone.utc) + timedelta(hours=24)
    access_request.verification_sent_at = datetime.now(timezone.utc)
    registration_event(db, access_request, "verification.resent")
    try:
        send_email(
            email,
            "Verify your CMRG Data Collect access request",
            f"Confirm your email address to continue your CMRG access request:\n{access_link(request, 'access_verification', token)}\n\nThis link expires in 24 hours.",
            category="verification",
        )
    except (smtplib.SMTPException, OSError, RuntimeError) as exc:
        db.rollback()
        logger.error("Access-request verification resend failed (%s)", type(exc).__name__)
        raise HTTPException(503, "We could not deliver the verification email. Please try again later.") from exc
    db.commit()
    return {"message": "A new verification email has been sent."}


@app.post("/api/auth/access-requests/information")
def submit_requested_information(data: AccessRequestInformationIn, db: Session = Depends(get_db)):
    email = str(data.email).strip().lower()
    access_request = db.query(AccessRequest).filter(
        func.lower(AccessRequest.email) == email,
        AccessRequest.status == "info_requested",
    ).order_by(AccessRequest.created_at.desc()).first()
    if not access_request or not access_request.password_hash or not verify_password(data.password, access_request.password_hash):
        raise HTTPException(400, "No request needing additional information matches those credentials.")
    access_request.reason = (access_request.reason + "\n\nAdditional information:\n" + data.additional_information.strip()).strip()
    access_request.status = "pending_review"
    registration_event(db, access_request, "information.provided")
    db.commit()
    return {"message": "Additional information was saved for CMRG administrator review."}


@app.post("/api/auth/register-enumerator", status_code=410)
def register_enumerator():
    raise HTTPException(410, "Direct enumerator registration is closed. Submit a CMRG access request for administrator approval.")


@app.post("/api/auth/register")
def register(
    data: RegisterIn,
    response: Response,
    db: Session = Depends(get_db),
    request: Request = None,
):
    bind = db.get_bind()
    if bind.dialect.name == "postgresql":
        db.execute(text("SELECT pg_advisory_xact_lock(:lock_id)"), {"lock_id": 0x434D5247})
    elif bind.dialect.name == "sqlite":
        db.connection().exec_driver_sql("BEGIN IMMEDIATE")

    email = data.email.strip().lower()
    if db.query(User).filter(func.lower(User.email) == email).first():
        raise HTTPException(409, "An account with this email already exists.")

    has_users = db.query(User.id).limit(1).first() is not None
    org = db.query(Organization).filter_by(slug=data.organization_slug).first()
    if not has_users:
        if org is None:
            org = Organization(
                name=data.organization_name.strip(),
                slug=data.organization_slug,
                owner_email=email,
                internal_cmrg=data.organization_slug == "cmrg",
            )
            db.add(org)
            db.flush()
        else:
            org.owner_email = email
        role = "super_admin"
    else:
        if org is None:
            raise HTTPException(404, "Workspace not found. Check the workspace slug and try again.")
        invite_code = data.invite_code.strip().upper()
        expected_code_hash = hashlib.sha256(invite_code.encode()).hexdigest() if invite_code else ""
        if invite_code and org.join_code_hash and secrets.compare_digest(
            expected_code_hash,
            org.join_code_hash,
        ):
            role = "enumerator"
        else:
            open_request = db.query(AccessRequest).filter(
                AccessRequest.organization_id == org.id,
                func.lower(AccessRequest.email) == email,
                AccessRequest.status.in_(("pending_review", "info_requested")),
            ).first()
            if open_request:
                raise HTTPException(409, "An access request for this email is already awaiting review.")
            access_request = AccessRequest(
                organization_id=org.id,
                full_name=data.full_name.strip(),
                email=email,
                phone=data.phone.strip(),
                password_hash=hash_password(data.password),
                department=data.department or "Field Operations",
                requested_role="Enumerator",
                reason="Workspace signup awaiting administrator approval",
                status="pending_review",
                email_verified=True,
            )
            db.add(access_request)
            db.flush()
            registration_event(db, access_request, "request.created")
            db.commit()
            response.status_code = 202
            return {
                "status": "pending_review",
                "message": "Your request is waiting for workspace administrator approval.",
            }

    user = User(
        organization_id=org.id,
        full_name=data.full_name.strip(),
        email=email,
        phone=data.phone.strip(),
        password_hash=hash_password(data.password),
        access_code="".join(secrets.choice(string.digits) for _ in range(6)),
        role=role,
        department=data.department or ("Administration" if role == "super_admin" else "Field Operations"),
        email_verified=True,
        active=True,
    )
    db.add(user)
    try:
        db.flush()
        result = issue_user_session(response, request, user, org, db)
        db.commit()
    except IntegrityError as exc:
        db.rollback()
        raise HTTPException(409, "An account with this email or workspace slug already exists.") from exc
    db.refresh(user)
    result["user"] = user_data(user, org)
    return result


@app.post("/api/auth/staff-invitations/accept")
def accept_staff_invitation(data: StaffInvitationAcceptIn, db: Session = Depends(get_db)):
    token_hash = hashlib.sha256(data.token.encode()).hexdigest()
    invitation = db.query(StaffInvitation).filter_by(
        token_hash=token_hash,
    ).with_for_update().first()
    if not invitation or invitation.status != "pending":
        raise HTTPException(400, "This staff invitation is invalid, revoked, or already used.")
    if utc_aware(invitation.expires_at) <= datetime.now(timezone.utc):
        raise HTTPException(400, "This staff invitation has expired. Ask a CMRG administrator to resend it.")
    if db.query(User).filter(func.lower(User.email) == invitation.email.casefold()).first():
        raise HTTPException(409, "An account with this email already exists. Contact a CMRG administrator.")
    organization = db.get(Organization, invitation.organization_id)
    if not organization:
        raise HTTPException(409, "This staff invitation no longer belongs to an active workspace.")

    accepted_user = User(
        organization_id=invitation.organization_id,
        full_name=invitation.full_name,
        email=invitation.email,
        phone=invitation.phone,
        password_hash=hash_password(data.password),
        access_code="".join(secrets.choice(string.digits) for _ in range(6)),
        role=invitation.role,
        department=invitation.department,
        email_verified=True,
        active=True,
    )
    db.add(accepted_user)
    db.flush()
    invitation.status = "accepted"
    invitation.accepted_user_id = accepted_user.id
    invitation.accepted_at = datetime.now(timezone.utc)
    write_audit(db, accepted_user, "staff_invitation.accepted", "staff_invitation", invitation.id, {
        "role": accepted_user.role,
    })
    try:
        db.commit()
    except IntegrityError as exc:
        db.rollback()
        raise HTTPException(409, "An account with this email already exists or this invitation was already used.") from exc
    return {
        "email": accepted_user.email,
        "message": "Invitation accepted. Your email is verified; sign in with the password you just created.",
    }


@app.post("/api/auth/login")
def login(data: LoginIn, response: Response, request: Request, db: Session = Depends(get_db)):
    email = data.email.strip().lower()
    client_ip = rate_limit_client_ip(request, _trusted_proxy_networks)
    lockout_keys = login_lockout_keys(email, client_ip)
    lock_login_keys(db, lockout_keys)
    retry_after = login_retry_after(db, lockout_keys)
    if retry_after:
        raise HTTPException(
            429,
            "Too many sign-in attempts. Try again after the lockout period.",
            headers={"Retry-After": str(retry_after)},
        )

    user = db.query(User).filter(func.lower(User.email) == email).first()
    if user and user.role in {"org_admin", "platform_admin", "super_admin"}:
        configured_admin_host = settings.admin_subdomain.strip().lower()
        if configured_admin_host and (request.url.hostname or "").lower() != configured_admin_host:
            return Response(status_code=404)
    if not user:
        access_request = db.query(AccessRequest).filter(
            func.lower(AccessRequest.email) == email,
        ).order_by(AccessRequest.created_at.desc()).first()
        candidate_hash = (
            access_request.password_hash
            if access_request and access_request.password_hash
            else _dummy_login_password_hash
        )
        if access_request and access_request.password_hash and verify_password(data.password, candidate_hash):
            clear_login_failures(db, lockout_keys)
            db.commit()
            messages = {
                "pending_email": "Verify your email address before your CMRG access request can be reviewed.",
                "pending_review": "Your email is verified. Your CMRG access request is waiting for administrator approval.",
                "info_requested": f"CMRG requested more information: {access_request.admin_note}",
                "rejected": f"Your CMRG access request was not approved. {access_request.admin_note}".strip(),
            }
            if access_request.status in messages:
                raise HTTPException(403, messages[access_request.status])
        else:
            record_login_failure(db, lockout_keys)
            db.commit()
        raise HTTPException(401, "Incorrect email or password")
    if not verify_password(data.password, user.password_hash):
        record_login_failure(db, lockout_keys)
        db.commit()
        raise HTTPException(401, "Incorrect email or password")
    if not user.active:
        clear_login_failures(db, lockout_keys)
        db.commit()
        raise HTTPException(403, "Your CMRG account is suspended. Contact an administrator.")
    if not user.email_verified:
        clear_login_failures(db, lockout_keys)
        db.commit()
        raise HTTPException(403, "Verify your email address before signing in.")
    enforce_country_access(request, user, db)
    clear_login_failures(db, lockout_keys)
    if user.totp_enabled:
        challenge, challenge_id, challenge_expires_at = create_totp_login_challenge(
            user.id,
            user.token_version,
        )
        db.add(AdminMfaChallenge(
            user_id=user.id,
            challenge_hash=hashlib.sha256(challenge_id.encode("utf-8")).hexdigest(),
            expires_at=challenge_expires_at,
        ))
        write_audit(db, user, "auth.mfa_challenge.created", "user", user.id, {})
        db.commit()
        return {
            "mfa_required": True,
            "challenge": challenge,
            "expires_in": 180,
        }
    write_audit(db, user, "auth.login", "user", user.id, {})
    result = issue_user_session(
        response,
        request,
        user,
        get_org(user, db),
        db,
        remember_device=data.remember_device,
    )
    db.commit()
    return result


@app.post("/api/auth/mfa/verify")
def verify_admin_login_mfa(
    payload: dict,
    response: Response,
    request: Request,
    db: Session = Depends(get_db),
):
    challenge = str(payload.get("challenge", ""))
    code = str(payload.get("code", "")).strip()
    decoded = decode_totp_login_challenge(challenge)
    if not decoded:
        raise HTTPException(401, "The sign-in challenge is invalid or expired.")
    user_id, token_version, challenge_id = decoded
    user = db.get(User, user_id)
    if (
        not user
        or not user.active
        or not user.totp_enabled
        or user.token_version != token_version
        or user.role not in {"org_admin", "platform_admin", "super_admin"}
    ):
        raise HTTPException(401, "The sign-in challenge is invalid or expired.")

    client_ip = rate_limit_client_ip(request, _trusted_proxy_networks)
    keys = login_lockout_keys(user.email, client_ip)
    lock_login_keys(db, keys)
    retry_after = login_retry_after(db, keys)
    if retry_after:
        raise HTTPException(
            429,
            "Too many verification attempts. Try again after the lockout period.",
            headers={"Retry-After": str(retry_after)},
        )

    challenge_hash = hashlib.sha256(challenge_id.encode("utf-8")).hexdigest()
    challenge_row = db.query(AdminMfaChallenge).filter_by(
        user_id=user.id,
        challenge_hash=challenge_hash,
    ).with_for_update().first()
    now = datetime.now(timezone.utc)
    if (
        not challenge_row
        or challenge_row.consumed_at is not None
        or utc_aware(challenge_row.expires_at) <= now
    ):
        raise HTTPException(401, "The sign-in challenge is invalid or expired.")

    secret = decrypt_totp_secret(user.totp_secret_encrypted or "")
    verified = verify_totp(secret, code, now)
    recovery_hashes = list(user.totp_recovery_hashes or [])
    recovery_match_index = None
    if not verified and code:
        submitted_hash = recovery_code_hash(code)
        for index, stored_hash in enumerate(recovery_hashes):
            if secrets.compare_digest(submitted_hash, stored_hash):
                recovery_match_index = index
        verified = recovery_match_index is not None

    if not verified:
        record_login_failure(db, keys, now)
        db.add(AdminAuditLog(
            organization_id=user.organization_id,
            actor_id=user.id,
            action="auth.mfa.failed",
            resource_type="user",
            resource_id=str(user.id),
            source_ip_hash=hmac.new(
                settings.session_secret.encode("utf-8"),
                client_ip.encode("utf-8"),
                hashlib.sha256,
            ).hexdigest(),
            details={"reason": "invalid_code"},
            created_at=now,
        ))
        db.commit()
        raise HTTPException(401, "The verification code is incorrect.")

    if recovery_match_index is not None:
        recovery_hashes.pop(recovery_match_index)
        user.totp_recovery_hashes = recovery_hashes
    challenge_row.consumed_at = now
    clear_login_failures(db, keys)
    write_audit(db, user, "auth.mfa.completed", "user", user.id, {
        "recovery_code_used": recovery_match_index is not None,
    })
    result = issue_user_session(
        response,
        request,
        user,
        get_org(user, db),
        db,
    )
    db.commit()
    return result


@app.post("/api/auth/logout", status_code=204)
def logout(response: Response, request: Request, background_tasks: BackgroundTasks,
           user: User = Depends(current_user), db: Session = Depends(get_db)):
    user.token_version += 1
    web_session_id = getattr(request.state, "admin_web_session_id", None)
    if web_session_id:
        web_session = db.query(AdminWebSession).filter_by(
            user_id=user.id,
            session_hash=hashlib.sha256(web_session_id.encode("utf-8")).hexdigest(),
            revoked_at=None,
        ).first()
        if web_session:
            web_session.revoked_at = datetime.now(timezone.utc)
    write_audit(db, user, "auth.logout", "user", user.id, {})
    db.commit()
    background_tasks.add_task(disconnect_user_sockets, user.organization_id, user.id)
    secure = os.getenv("ENVIRONMENT", "development").lower() == "production"
    same_site = "strict" if user.role in {"org_admin", "platform_admin", "super_admin"} else "lax"
    response.delete_cookie("cmrg_session", path="/", secure=secure, httponly=True, samesite=same_site)
    response.delete_cookie("cmrg_csrf", path="/", secure=secure, httponly=False, samesite=same_site)
    response.status_code = 204
    return response


@app.post("/api/auth/password/forgot")
def request_password_reset(data: PasswordResetRequestIn, request: Request, db: Session = Depends(get_db)):
    generic_message = "If an active verified account matches that email, password reset instructions will be sent."
    email = str(data.email).strip().lower()
    user = db.query(User).filter(func.lower(User.email) == email, User.active.is_(True), User.email_verified.is_(True)).first()
    if not user:
        return {"message": generic_message}
    recent = db.query(PasswordResetToken).filter(
        PasswordResetToken.user_id == user.id,
        PasswordResetToken.created_at >= datetime.now(timezone.utc) - timedelta(minutes=1),
    ).first()
    if recent:
        return {"message": generic_message}
    token = secrets.token_urlsafe(32)
    db.query(PasswordResetToken).filter_by(user_id=user.id, consumed=False).update({"consumed": True})
    db.add(PasswordResetToken(
        user_id=user.id,
        token_hash=hashlib.sha256(token.encode()).hexdigest(),
        expires_at=datetime.now(timezone.utc) + timedelta(minutes=30),
    ))
    write_audit(db, user, "auth.password_reset.requested", "user", user.id, {})
    try:
        send_email(
            user.email,
            "Reset your CMRG Data Collect password",
            f"A password reset was requested for your CMRG account.\n\n"
            f"Continue securely within 30 minutes:\n{access_link(request, 'password_reset', token)}\n\n"
            "If you did not request this, ignore this email. Your password will not change.",
            category="password_reset",
        )
    except (smtplib.SMTPException, OSError, RuntimeError) as exc:
        db.rollback()
        logger.error("Password-reset email delivery failed for user %s (%s)", user.id, type(exc).__name__)
        return {"message": generic_message}
    db.commit()
    return {"message": generic_message}


@app.post("/api/auth/password/reset")
def reset_password(data: PasswordResetIn, db: Session = Depends(get_db)):
    token_hash = hashlib.sha256(data.token.encode()).hexdigest()
    reset = db.query(PasswordResetToken).filter_by(token_hash=token_hash, consumed=False).first()
    if not reset or utc_aware(reset.expires_at) <= datetime.now(timezone.utc):
        raise HTTPException(400, "The password reset link is invalid or expired. Request another email.")
    user = db.get(User, reset.user_id)
    if not user or not user.active:
        raise HTTPException(400, "This account cannot be reset. Contact a CMRG administrator.")
    user.password_hash = hash_password(data.password)
    user.token_version += 1
    db.query(PasswordResetToken).filter_by(user_id=user.id, consumed=False).update({"consumed": True})
    write_audit(db, user, "auth.password_reset.completed", "user", user.id, {})
    db.commit()
    return {"message": "Password updated. Sign in with your new password."}

@app.get("/api/me")
def me(user: User = Depends(current_user), db: Session = Depends(get_db)):
    return user_data(user, get_org(user, db))

@app.patch("/api/me/password")
def update_own_password(payload: dict, response: Response, request: Request, background_tasks: BackgroundTasks,
                        user: User = Depends(current_user), db: Session = Depends(get_db)):
    current = str(payload.get("current_password", "")); new = str(payload.get("new_password", ""))
    if len(current.encode("utf-8")) > 72: raise HTTPException(400, "Current password is incorrect")
    if not verify_password(current, user.password_hash): raise HTTPException(400, "Current password is incorrect")
    if len(new) < 10: raise HTTPException(422, "New password must contain at least 10 characters")
    if len(new.encode("utf-8")) > 72: raise HTTPException(422, "New password must not exceed 72 UTF-8 bytes")
    user.password_hash = hash_password(new)
    user.token_version += 1
    write_audit(db, user, "auth.password.changed", "user", user.id, {})
    db.commit()
    background_tasks.add_task(disconnect_user_sockets, user.organization_id, user.id)
    result = issue_user_session(response, request, user, get_org(user, db), db)
    db.commit()
    result["changed"] = True
    return result

@app.patch("/api/me/tracking")
def update_own_tracking(payload: dict, user: User = Depends(current_user), db: Session = Depends(get_db)):
    if "enabled" not in payload or not isinstance(payload["enabled"], bool): raise HTTPException(422, "enabled must be true or false")
    user.tracking_enabled = payload["enabled"]
    write_audit(db, user, "tracking.preference.updated", "user", user.id, {"tracking_enabled":user.tracking_enabled})
    db.commit()
    return {"tracking_enabled":user.tracking_enabled}

@app.patch("/api/admin/organization/branding")
def update_branding(payload: dict, user: User = Depends(require_admin), db: Session = Depends(get_db)):
    org = get_org(user, db)
    if "name" in payload:
        name = str(payload["name"]).strip()
        if not 2 <= len(name) <= 160: raise HTTPException(422, "Organisation name must be 2–160 characters")
        org.name = name
    if "primary_color" in payload:
        color = str(payload["primary_color"])
        if not re.fullmatch(r"#[0-9a-fA-F]{6}", color): raise HTTPException(422, "Brand colour must be a six-digit hex colour")
        org.primary_color = color
    if "logo_url" in payload:
        logo = str(payload["logo_url"]).strip()
        if logo and not (logo.startswith("https://") or logo.startswith("/")): raise HTTPException(422, "Logo URL must use HTTPS or a local path")
        org.logo_url = logo[:500]
    write_audit(db, user, "organization.branding.updated", "organization", org.id, {"name":org.name,"primary_color":org.primary_color})
    db.commit()
    return {"name":org.name,"primary_color":org.primary_color,"logo_url":org.logo_url,"internal_cmrg":org.internal_cmrg}


@app.get("/api/admin/security/totp")
def totp_status(user: User = Depends(require_admin)):
    return {"enabled": user.totp_enabled}


@app.post("/api/admin/security/totp/setup")
def begin_totp_setup(
    payload: dict,
    user: User = Depends(require_admin),
    db: Session = Depends(get_db),
):
    if not verify_password(str(payload.get("current_password", "")), user.password_hash):
        raise HTTPException(401, "Current password is incorrect.")
    if user.totp_enabled:
        raise HTTPException(409, "Two-factor authentication is already enabled.")
    secret = create_totp_secret()
    user.totp_pending_secret_encrypted = encrypt_totp_secret(secret)
    write_audit(db, user, "security.totp.setup_started", "user", user.id, {})
    db.commit()
    return {
        "secret": secret,
        "provisioning_uri": totp_provisioning_uri(secret, user.email),
    }


@app.post("/api/admin/security/totp/confirm")
def confirm_totp_setup(
    payload: dict,
    user: User = Depends(require_admin),
    db: Session = Depends(get_db),
):
    if user.totp_enabled or not user.totp_pending_secret_encrypted:
        raise HTTPException(409, "Start a new two-factor setup before confirming.")
    secret = decrypt_totp_secret(user.totp_pending_secret_encrypted)
    if not verify_totp(secret, str(payload.get("code", "")).strip()):
        raise HTTPException(400, "The authenticator code is invalid.")
    recovery_codes = create_recovery_codes()
    user.totp_secret_encrypted = user.totp_pending_secret_encrypted
    user.totp_pending_secret_encrypted = None
    user.totp_recovery_hashes = [recovery_code_hash(code) for code in recovery_codes]
    user.totp_enabled = True
    write_audit(db, user, "security.totp.enabled", "user", user.id, {})
    db.commit()
    return {"enabled": True, "recovery_codes": recovery_codes}


@app.post("/api/admin/security/totp/disable")
def disable_totp(
    payload: dict,
    user: User = Depends(require_admin),
    db: Session = Depends(get_db),
):
    if not user.totp_enabled or not user.totp_secret_encrypted:
        raise HTTPException(409, "Two-factor authentication is not enabled.")
    if not verify_password(str(payload.get("current_password", "")), user.password_hash):
        raise HTTPException(401, "Current password is incorrect.")
    secret = decrypt_totp_secret(user.totp_secret_encrypted)
    if not verify_totp(secret, str(payload.get("code", "")).strip()):
        raise HTTPException(400, "The authenticator code is invalid.")
    user.totp_enabled = False
    user.totp_secret_encrypted = None
    user.totp_pending_secret_encrypted = None
    user.totp_recovery_hashes = None
    write_audit(db, user, "security.totp.disabled", "user", user.id, {})
    db.commit()
    return {"enabled": False}


@app.get("/api/admin/security/country-access")
def get_country_access_policy(user: User = Depends(require_admin), db: Session = Depends(get_db)):
    policy = db.get(CountryAccessPolicy, user.organization_id)
    return {
        "enabled": policy.enabled if policy else False,
        "mode": policy.mode if policy else "allow",
        "countries": policy.countries if policy else ["NG"],
        "available_countries": sorted(ISO_ALPHA2_CODES),
        "trusted_proxy_configured": bool(_trusted_proxy_networks),
        "country_header": settings.country_code_header,
        "emergency_bypass_active": settings.country_access_emergency_bypass,
        "exceptions": country_access_exceptions_data(user.organization_id, db),
    }


@app.patch("/api/admin/security/country-access")
def update_country_access_policy(
    payload: CountryAccessPolicyIn,
    request: Request,
    user: User = Depends(require_admin),
    db: Session = Depends(get_db),
):
    current_country = None
    if payload.enabled:
        if not _trusted_proxy_networks:
            raise HTTPException(409, "Configure a trusted country-reporting proxy before enabling country restrictions.")
        current_country = verified_request_country(request)
        if current_country is None:
            raise HTTPException(409, "Your country cannot be verified through the configured trusted proxy.")
        if not country_is_allowed(current_country, payload.mode, set(payload.countries)):
            raise HTTPException(409, "The new policy would block your current verified country; keep at least one administrator able to access the workspace.")

    policy = db.get(CountryAccessPolicy, user.organization_id)
    previous = {
        "enabled": policy.enabled if policy else False,
        "mode": policy.mode if policy else "allow",
        "countries": policy.countries if policy else ["NG"],
    }
    if policy is None:
        policy = CountryAccessPolicy(
            organization_id=user.organization_id,
            enabled=payload.enabled,
            mode=payload.mode,
            countries=payload.countries,
            updated_by=user.id,
        )
        db.add(policy)
    else:
        policy.enabled = payload.enabled
        policy.mode = payload.mode
        policy.countries = payload.countries
        policy.updated_by = user.id
    write_audit(db, user, "security.country_access.updated", "country_access", user.organization_id, {
        "previous": previous,
        "enabled": payload.enabled,
        "mode": payload.mode,
        "countries": payload.countries,
        "verified_admin_country": current_country,
    })
    db.commit()
    db.refresh(policy)
    return {
        "enabled": policy.enabled,
        "mode": policy.mode,
        "countries": policy.countries,
        "available_countries": sorted(ISO_ALPHA2_CODES),
        "trusted_proxy_configured": bool(_trusted_proxy_networks),
        "country_header": settings.country_code_header,
        "emergency_bypass_active": settings.country_access_emergency_bypass,
        "exceptions": country_access_exceptions_data(user.organization_id, db),
    }


def country_access_exceptions_data(organization_id: int, db: Session) -> list[dict]:
    now = datetime.now(timezone.utc)
    exceptions = db.query(CountryAccessException).filter_by(
        organization_id=organization_id,
    ).all()
    result = []
    for exception in exceptions:
        if utc_aware(exception.expires_at) <= now:
            continue
        account = db.get(User, exception.user_id)
        approver = db.get(User, exception.approved_by)
        if not account or account.organization_id != organization_id:
            continue
        result.append({
            "user_id": account.id,
            "name": account.full_name,
            "email": account.email,
            "reason": exception.reason,
            "expires_at": utc_aware(exception.expires_at).isoformat(),
            "approved_by": approver.full_name if approver else "Administrator",
        })
    return result


@app.put("/api/admin/security/country-access/users/{target_user_id}/exception")
def set_country_access_exception(
    target_user_id: int,
    payload: CountryAccessExceptionIn,
    user: User = Depends(require_admin),
    db: Session = Depends(get_db),
):
    if payload.expires_at.utcoffset() is None:
        raise HTTPException(422, "Exception expiry must include a timezone.")
    expires_at = payload.expires_at.astimezone(timezone.utc)
    now = datetime.now(timezone.utc)
    if expires_at <= now or expires_at > now + timedelta(days=30):
        raise HTTPException(422, "Temporary country exceptions must expire within the next 30 days.")
    account = db.query(User).filter_by(
        id=target_user_id,
        organization_id=user.organization_id,
        active=True,
        email_verified=True,
    ).first()
    if not account:
        raise HTTPException(404, "Active, verified account not found in this workspace.")
    exception = db.get(CountryAccessException, (user.organization_id, account.id))
    previous_expiry = utc_aware(exception.expires_at).isoformat() if exception else None
    if exception is None:
        exception = CountryAccessException(
            organization_id=user.organization_id,
            user_id=account.id,
            reason=payload.reason,
            expires_at=expires_at,
            approved_by=user.id,
        )
        db.add(exception)
    else:
        exception.reason = payload.reason
        exception.expires_at = expires_at
        exception.approved_by = user.id
    write_audit(db, user, "security.country_access.exception.updated", "country_access", account.id, {
        "user_id": account.id,
        "previous_expires_at": previous_expiry,
        "expires_at": expires_at.isoformat(),
        "reason": payload.reason,
    })
    db.commit()
    return {
        "user_id": account.id,
        "name": account.full_name,
        "email": account.email,
        "reason": exception.reason,
        "expires_at": expires_at.isoformat(),
        "approved_by": user.full_name,
    }


@app.delete("/api/admin/security/country-access/users/{target_user_id}/exception")
def revoke_country_access_exception(
    target_user_id: int,
    user: User = Depends(require_admin),
    db: Session = Depends(get_db),
):
    exception = db.get(CountryAccessException, (user.organization_id, target_user_id))
    if not exception:
        raise HTTPException(404, "Temporary country access exception not found.")
    db.delete(exception)
    write_audit(db, user, "security.country_access.exception.revoked", "country_access", target_user_id, {})
    db.commit()
    return {"revoked": True, "user_id": target_user_id}


@app.post("/api/admin/organization/join-code")
def rotate_organization_join_code(user: User = Depends(require_admin), db: Session = Depends(get_db)):
    org = get_org(user, db)
    code = "".join(secrets.choice(string.ascii_uppercase + string.digits) for _ in range(10))
    org.join_code_hash = hashlib.sha256(code.encode()).hexdigest()
    write_audit(db, user, "organization.join_code.rotated", "organization", org.id, {})
    db.commit()
    return {"join_code": code, "message": "Share this code only with authorised enumerators. It is shown once; rotate it if exposed."}

_PROJECT_DETAIL_FIELDS = {
    "client_name": 240,
    "client_organization": 240,
    "client_contact": 240,
    "service_type": 80,
    "objectives": 2000,
}

CMRG_SERVICE_TYPES = frozenset({
    "Ad hoc study",
    "Advertising research",
    "Brand health tracker",
    "Customer intercept survey",
    "Customer satisfaction survey",
    "Consumer usage, habit and attitude study",
    "Distribution check",
    "Full-mix consumer product test",
    "Opinion poll study",
})


def _project_date_value(value, field_name: str):
    if value in (None, ""):
        return None
    if not isinstance(value, str):
        raise HTTPException(422, f"{field_name} must be an ISO calendar date")
    try:
        return date.fromisoformat(value).isoformat()
    except ValueError as exc:
        raise HTTPException(
            422,
            f"{field_name} must be an ISO calendar date",
        ) from exc


def _project_details(project: Project) -> dict:
    metadata = project.metadata_json if isinstance(project.metadata_json, dict) else {}
    return {
        key: str(metadata.get(key, ""))[:limit]
        for key, limit in _PROJECT_DETAIL_FIELDS.items()
    } | {
        "start_date": metadata.get("start_date") or None,
        "end_date": metadata.get("end_date") or None,
    }


def _project_response(project: Project, *, include_client_contact: bool = True) -> dict:
    details = _project_details(project)
    if not include_client_contact:
        details["client_contact"] = ""
    return {
        "id": project.id,
        "project_code": project.project_code,
        "name": project.name,
        "description": project.description,
        "status": project.status,
        "created_at": project.created_at.isoformat(),
        "updated_at": project.updated_at.isoformat(),
        **details,
    }


def _apply_project_details(project: Project, payload: dict) -> set[str]:
    metadata = dict(project.metadata_json or {})
    changed = set()
    for key, limit in _PROJECT_DETAIL_FIELDS.items():
        if key not in payload:
            continue
        value = payload[key]
        if not isinstance(value, str) or len(value.strip()) > limit:
            raise HTTPException(
                422,
                f"{key} must be text of {limit} characters or fewer",
            )
        if key == "service_type" and value.strip() and value.strip() not in CMRG_SERVICE_TYPES:
            raise HTTPException(422, "service_type is not a supported CMRG research service")
        metadata[key] = value.strip()
        changed.add(key)
    for key in ("start_date", "end_date"):
        if key in payload:
            metadata[key] = _project_date_value(payload[key], key) or ""
            changed.add(key)
    start_date = metadata.get("start_date") or None
    end_date = metadata.get("end_date") or None
    if start_date and end_date and start_date > end_date:
        raise HTTPException(422, "Project end_date cannot be before start_date")
    if changed:
        project.metadata_json = metadata
    return changed


def _parse_assignment_due_at(value):
    if value in (None, ""):
        return None
    if not isinstance(value, str):
        raise HTTPException(422, "Assignment deadline must be an ISO date-time")
    normalized = value[:-1] + "+00:00" if value.endswith("Z") else value
    try:
        due_at = datetime.fromisoformat(normalized)
    except ValueError as exc:
        raise HTTPException(422, "Assignment deadline must be an ISO date-time") from exc
    if due_at.tzinfo is None or due_at.utcoffset() is None:
        raise HTTPException(422, "Assignment deadline must include a timezone")
    return due_at.astimezone(timezone.utc)


def _utc_isoformat(value: datetime | None) -> str | None:
    if value is None:
        return None
    if value.tzinfo is None or value.utcoffset() is None:
        value = value.replace(tzinfo=timezone.utc)
    else:
        value = value.astimezone(timezone.utc)
    return value.isoformat()


def _project_member_access(project: Project, user: User, db: Session) -> bool:
    if user.organization_id != project.organization_id:
        return False
    if user.role in {"research_manager", "org_admin", "platform_admin", "super_admin"}:
        return True
    if user.role == "enumerator":
        return db.query(Assignment.id).filter_by(
            organization_id=user.organization_id,
            project_id=project.id,
            enumerator_id=user.id,
        ).first() is not None
    if user.role != "supervisor":
        return False
    return db.query(ProjectMembership.id).filter_by(
        organization_id=user.organization_id,
        project_id=project.id,
        user_id=user.id,
    ).first() is not None


def _project_data_access(project: Project, user: User, db: Session) -> bool:
    if user.organization_id != project.organization_id:
        return False
    if user.role in {
        "data_analyst", "research_manager", "situation_room_officer",
        "org_admin", "platform_admin", "super_admin",
    }:
        return True
    return _project_member_access(project, user, db)

def _imported_answer_value(answers: dict, category: str) -> str:
    if not isinstance(answers, dict):
        return ""
    normalized_answers = {
        normalize_import_header(str(key)): value
        for key, value in answers.items()
    }
    for alias in IMPORT_COLUMN_ALIASES.get(category, ()):
        value = normalized_answers.get(alias)
        if isinstance(value, str) and value.strip():
            return value.strip()
        if isinstance(value, (int, float)) and math.isfinite(value):
            return str(value)
    return ""


def _submission_source_metadata(answers: dict) -> dict:
    return {
        "source_interviewer_name": _imported_answer_value(answers, "interviewer"),
        "source_username": _imported_answer_value(answers, "username"),
        "outlet_code": _imported_answer_value(answers, "outlet_code"),
        "state": _imported_answer_value(answers, "state"),
        "region": _imported_answer_value(answers, "region"),
        "lga": _imported_answer_value(answers, "lga"),
        "landmark": _imported_answer_value(answers, "landmark"),
        "household_id": _imported_answer_value(answers, "household_id"),
    }

_MESSENGER_STAFF_ROLES = {
    "supervisor", "research_manager", "situation_room_officer",
    "org_admin", "platform_admin", "super_admin",
}
_MESSENGER_MAX_PHOTO_BYTES = 2 * 1024 * 1024


def _messenger_project_access(project: Project, user: User, db: Session) -> bool:
    if user.organization_id != project.organization_id:
        return False
    if user.role == "enumerator":
        return db.query(Assignment.id).filter_by(
            organization_id=user.organization_id,
            project_id=project.id,
            enumerator_id=user.id,
        ).first() is not None
    return _project_data_access(project, user, db)


def _messenger_thread_access(thread: MessengerThread, user: User, db: Session) -> bool:
    if thread.organization_id != user.organization_id:
        return False
    project = db.query(Project).filter_by(
        id=thread.project_id,
        organization_id=thread.organization_id,
    ).first()
    if project is None or not _messenger_project_access(project, user, db):
        return False
    if thread.kind == "project_broadcast":
        return True
    if thread.kind != "support_direct":
        return False
    return db.query(MessengerThreadMember.id).filter_by(
        thread_id=thread.id,
        user_id=user.id,
    ).first() is not None


def _messenger_add_member(db: Session, thread_id: int, user_id: int):
    existing = db.query(MessengerThreadMember.id).filter_by(
        thread_id=thread_id,
        user_id=user_id,
    ).first()
    if not existing:
        db.add(MessengerThreadMember(thread_id=thread_id, user_id=user_id))


def _messenger_get_project_channel(
    project: Project,
    user: User,
    db: Session,
) -> MessengerThread:
    thread = db.query(MessengerThread).filter_by(
        organization_id=project.organization_id,
        project_id=project.id,
        kind="project_broadcast",
    ).first()
    if thread is None:
        thread = MessengerThread(
            organization_id=project.organization_id,
            project_id=project.id,
            kind="project_broadcast",
            title=project.name[:160],
            created_by=user.id,
        )
        db.add(thread)
        db.flush()
    _messenger_add_member(db, thread.id, user.id)
    db.commit()
    return thread


def _messenger_message_data(
    message: MessengerMessage,
    sender_name: str,
    receipts: list[dict],
    read_count: int | None = None,
) -> dict:
    return {
        "id": message.id,
        "thread_id": message.thread_id,
        "sender_id": message.sender_id,
        "sender_name": sender_name,
        "client_id": message.client_id,
        "body": message.body,
        "photo_url": (
            f"/api/messenger/messages/{message.id}/photo"
            if message.photo_path else None
        ),
        "photo_mime": message.photo_mime,
        "latitude": message.latitude,
        "longitude": message.longitude,
        "submission_id": message.submission_id,
        "created_at": message.created_at.isoformat(),
        "read_receipts": receipts,
        "read_count": read_count if read_count is not None else len(receipts),
    }


def _messenger_message_data_for_db(
    message: MessengerMessage,
    db: Session,
) -> dict:
    sender = db.get(User, message.sender_id)
    receipt_query = db.query(MessengerMessageRead, User).join(
        User,
        User.id == MessengerMessageRead.user_id,
    ).filter(
        MessengerMessageRead.message_id == message.id,
    )
    read_count = receipt_query.count()
    receipts = receipt_query.order_by(
        MessengerMessageRead.read_at.asc(),
    ).limit(50).all()
    return _messenger_message_data(
        message,
        sender.full_name if sender else "Former user",
        [
            {"user_id": receipt.user_id, "name": user.full_name, "read_at": receipt.read_at.isoformat()}
            for receipt, user in receipts
        ],
        read_count,
    )


def _messenger_message_list_data(
    messages: list[MessengerMessage],
    db: Session,
) -> list[dict]:
    if not messages:
        return []
    message_ids = [message.id for message in messages]
    sender_ids = {message.sender_id for message in messages}
    sender_names = dict(
        db.query(User.id, User.full_name).filter(User.id.in_(sender_ids)).all(),
    )
    receipt_window = db.query(
        MessengerMessageRead.message_id.label("message_id"),
        MessengerMessageRead.user_id.label("user_id"),
        MessengerMessageRead.read_at.label("read_at"),
        func.row_number().over(
            partition_by=MessengerMessageRead.message_id,
            order_by=MessengerMessageRead.read_at.asc(),
        ).label("position"),
        func.count().over(
            partition_by=MessengerMessageRead.message_id,
        ).label("total"),
    ).filter(
        MessengerMessageRead.message_id.in_(message_ids),
    ).subquery()
    receipts_by_message: dict[int, list[dict]] = {}
    receipt_counts: dict[int, int] = {}
    for message_id, user_id, read_at, total, name in db.query(
        receipt_window.c.message_id,
        receipt_window.c.user_id,
        receipt_window.c.read_at,
        receipt_window.c.total,
        User.full_name,
    ).join(
        User,
        User.id == receipt_window.c.user_id,
    ).filter(
        receipt_window.c.position <= 50,
    ).order_by(
        receipt_window.c.message_id,
        receipt_window.c.read_at.asc(),
    ).all():
        receipt_counts[message_id] = total
        receipts_by_message.setdefault(message_id, []).append({
            "user_id": user_id,
            "name": name,
            "read_at": read_at.isoformat(),
        })
    return [
        _messenger_message_data(
            message,
            sender_names.get(message.sender_id, "Former user"),
            receipts_by_message.get(message.id, []),
            receipt_counts.get(message.id, 0),
        )
        for message in messages
    ]


def _messenger_thread_data(
    thread: MessengerThread,
    user: User,
    db: Session,
) -> dict:
    project = db.get(Project, thread.project_id)
    member = db.query(MessengerThreadMember).filter_by(
        thread_id=thread.id,
        user_id=user.id,
    ).first()
    latest = db.query(MessengerMessage).filter_by(
        thread_id=thread.id,
    ).order_by(MessengerMessage.id.desc()).first()
    unread_query = db.query(func.count(MessengerMessage.id)).filter(
        MessengerMessage.thread_id == thread.id,
        MessengerMessage.sender_id != user.id,
    )
    if member and member.last_read_at:
        unread_query = unread_query.filter(MessengerMessage.created_at > member.last_read_at)
    names = db.query(User.id, User.full_name).join(
        MessengerThreadMember,
        MessengerThreadMember.user_id == User.id,
    ).filter(
        MessengerThreadMember.thread_id == thread.id,
        User.active.is_(True),
    ).all()
    label = thread.title
    if thread.kind == "support_direct":
        other_names = [name for member_id, name in names if member_id != user.id]
        label = other_names[0] if other_names else "Field support"
    return {
        "id": thread.id,
        "kind": thread.kind,
        "project_id": thread.project_id,
        "project_name": project.name if project else "Project",
        "title": label,
        "member_names": [name for member_id, name in names if member_id != user.id],
        "unread_count": unread_query.scalar() or 0,
        "last_message": (
            _messenger_message_data_for_db(latest, db) if latest else None
        ),
        "updated_at": thread.updated_at.isoformat(),
    }


def _messenger_thread_list_data(
    threads: list[MessengerThread],
    user: User,
    db: Session,
) -> list[dict]:
    if not threads:
        return []
    thread_ids = [thread.id for thread in threads]
    project_ids = {thread.project_id for thread in threads}
    project_names = dict(
        db.query(Project.id, Project.name).filter(Project.id.in_(project_ids)).all(),
    )
    member_names: dict[int, list[str]] = {}
    direct_thread_ids = [
        thread.id for thread in threads if thread.kind == "support_direct"
    ]
    for thread_id, name in db.query(
        MessengerThreadMember.thread_id,
        User.full_name,
    ).join(
        User,
        User.id == MessengerThreadMember.user_id,
    ).filter(
        MessengerThreadMember.thread_id.in_(direct_thread_ids),
        MessengerThreadMember.user_id != user.id,
        User.active.is_(True),
    ).order_by(User.full_name).all():
        member_names.setdefault(thread_id, []).append(name)

    latest_messages: dict[int, dict] = {}
    for message, sender_name in db.query(
        MessengerMessage,
        User.full_name,
    ).join(
        User,
        User.id == MessengerMessage.sender_id,
    ).filter(
        MessengerMessage.thread_id.in_(thread_ids),
    ).order_by(MessengerMessage.id.desc()).all():
        if message.thread_id not in latest_messages:
            latest_messages[message.thread_id] = {
                "id": message.id,
                "thread_id": message.thread_id,
                "sender_id": message.sender_id,
                "sender_name": sender_name,
                "client_id": message.client_id,
                "body": message.body,
                "photo_url": (
                    f"/api/messenger/messages/{message.id}/photo"
                    if message.photo_path else None
                ),
                "photo_mime": message.photo_mime,
                "latitude": message.latitude,
                "longitude": message.longitude,
                "created_at": message.created_at.isoformat(),
                "read_receipts": [],
            }

    unread_counts = dict(db.query(
        MessengerMessage.thread_id,
        func.count(MessengerMessage.id),
    ).outerjoin(
        MessengerThreadMember,
        and_(
            MessengerThreadMember.thread_id == MessengerMessage.thread_id,
            MessengerThreadMember.user_id == user.id,
        ),
    ).filter(
        MessengerMessage.thread_id.in_(thread_ids),
        MessengerMessage.sender_id != user.id,
        or_(
            MessengerThreadMember.last_read_at.is_(None),
            MessengerMessage.created_at > MessengerThreadMember.last_read_at,
        ),
    ).group_by(MessengerMessage.thread_id).all())

    results = []
    for thread in threads:
        names = member_names.get(thread.id, [])
        title = thread.title
        if thread.kind == "support_direct":
            title = names[0] if names else "Field support"
        results.append({
            "id": thread.id,
            "kind": thread.kind,
            "project_id": thread.project_id,
            "project_name": project_names.get(thread.project_id, "Project"),
            "title": title,
            "member_names": names,
            "unread_count": unread_counts.get(thread.id, 0),
            "last_message": latest_messages.get(thread.id),
            "updated_at": thread.updated_at.isoformat(),
        })
    return results


def _messenger_get_thread(
    thread_id: int,
    user: User,
    db: Session,
) -> MessengerThread:
    thread = db.query(MessengerThread).filter_by(
        id=thread_id,
        organization_id=user.organization_id,
    ).first()
    if thread is None or not _messenger_thread_access(thread, user, db):
        raise HTTPException(404, "Message thread not found")
    return thread


@app.get("/api/messenger/threads")
def messenger_threads(
    user: User = Depends(current_user),
    db: Session = Depends(get_db),
):
    memberships = db.query(MessengerThreadMember.thread_id).filter_by(user_id=user.id)
    query = db.query(MessengerThread).filter(
        MessengerThread.organization_id == user.organization_id,
    )
    if user.role == "enumerator":
        project_ids = db.query(Assignment.project_id).filter(
            Assignment.organization_id == user.organization_id,
            Assignment.enumerator_id == user.id,
        ).distinct()
    elif user.role == "supervisor":
        project_ids = _supervisor_project_ids(user, db)
    elif user.role in _MESSENGER_STAFF_ROLES:
        project_ids = db.query(Project.id).filter(
            Project.organization_id == user.organization_id,
        )
    else:
        project_ids = db.query(Project.id).filter(Project.id == -1)
    threads = query.filter(
        or_(
            MessengerThread.id.in_(memberships),
            and_(
                MessengerThread.kind == "project_broadcast",
                MessengerThread.project_id.in_(project_ids),
            ),
        ),
    ).order_by(MessengerThread.updated_at.desc()).limit(200).all()
    threads = [
        thread for thread in threads
        if _messenger_thread_access(thread, user, db)
    ]
    for thread in threads:
        if thread.kind == "project_broadcast":
            project = db.get(Project, thread.project_id)
            if project and _messenger_project_access(project, user, db):
                _messenger_add_member(db, thread.id, user.id)
    db.commit()
    return _messenger_thread_list_data(threads, user, db)


@app.post("/api/messenger/projects/{project_id}/broadcast")
def messenger_project_broadcast(
    project_id: int,
    user: User = Depends(require_supervisor),
    db: Session = Depends(get_db),
):
    project = db.query(Project).filter_by(
        id=project_id,
        organization_id=user.organization_id,
    ).first()
    if project is None or not _messenger_project_access(project, user, db):
        raise HTTPException(404, "Project not found")
    thread = _messenger_get_project_channel(project, user, db)
    return _messenger_thread_data(thread, user, db)


@app.post("/api/messenger/direct")
def messenger_direct(
    payload: MessengerDirectThreadIn,
    user: User = Depends(require_supervisor),
    db: Session = Depends(get_db),
):
    enumerator = db.query(User).filter_by(
        id=payload.enumerator_id,
        organization_id=user.organization_id,
        role="enumerator",
        active=True,
    ).first()
    project_query = db.query(Project).join(
        Assignment,
        Assignment.project_id == Project.id,
    ).filter(
        Project.organization_id == user.organization_id,
        Assignment.organization_id == user.organization_id,
        Assignment.enumerator_id == payload.enumerator_id,
        Assignment.status.in_(("active", "paused")),
    )
    if payload.project_id is not None:
        project_query = project_query.filter(Project.id == payload.project_id)
    if user.role == "supervisor":
        project_query = project_query.join(
            ProjectMembership,
            ProjectMembership.project_id == Project.id,
        ).filter(
            ProjectMembership.organization_id == user.organization_id,
            ProjectMembership.user_id == user.id,
        )
    project = project_query.order_by(Project.name, Project.id).first()
    if project is None or not _messenger_project_access(project, user, db):
        raise HTTPException(404, "Project not found")
    if enumerator is None:
        raise HTTPException(404, "Assigned enumerator not found")
    direct_key = f"{min(user.id, enumerator.id)}:{max(user.id, enumerator.id)}"
    thread_query = db.query(MessengerThread).filter_by(
        organization_id=user.organization_id,
        project_id=project.id,
        kind="support_direct",
        direct_key=direct_key,
    )
    thread = thread_query.first()
    if thread is None:
        thread = MessengerThread(
            organization_id=user.organization_id,
            project_id=project.id,
            kind="support_direct",
            direct_key=direct_key,
            title=enumerator.full_name[:160],
            created_by=user.id,
        )
        try:
            db.add(thread)
            db.flush()
            _messenger_add_member(db, thread.id, user.id)
            _messenger_add_member(db, thread.id, enumerator.id)
            db.commit()
        except IntegrityError:
            db.rollback()
            thread = thread_query.first()
            if thread is None:
                raise
    return _messenger_thread_data(thread, user, db)


@app.get("/api/messenger/threads/{thread_id}/messages")
def messenger_messages(
    thread_id: int,
    after_id: int | None = None,
    limit: int = 100,
    user: User = Depends(current_user),
    db: Session = Depends(get_db),
):
    thread = _messenger_get_thread(thread_id, user, db)
    query = db.query(MessengerMessage).filter_by(thread_id=thread.id)
    if after_id is not None:
        query = query.filter(MessengerMessage.id > after_id)
    messages = query.order_by(MessengerMessage.id.desc()).limit(
        max(1, min(limit, 100)),
    ).all()
    messages.reverse()
    return _messenger_message_list_data(messages, db)


@app.post("/api/messenger/threads/{thread_id}/messages", status_code=201)
async def messenger_send_message(
    thread_id: int,
    payload: MessengerMessageIn,
    user: User = Depends(current_user),
    db: Session = Depends(get_db),
):
    thread = _messenger_get_thread(thread_id, user, db)
    existing = db.query(MessengerMessage).filter_by(
        thread_id=thread.id,
        sender_id=user.id,
        client_id=payload.client_id,
    ).first()
    if existing:
        return JSONResponse(
            _messenger_message_data_for_db(existing, db),
            status_code=200,
        )

    linked_submission = None
    if payload.submission_id is not None:
        if user.role not in (
            "supervisor",
            "research_manager",
            "situation_room_officer",
            "org_admin",
            "platform_admin",
            "super_admin",
        ):
            raise HTTPException(403, "Supervisor access required for QC submission references")
        if thread.kind != "support_direct":
            raise HTTPException(404, "Submission-linked messages require a direct support chat")
        linked_submission = db.query(Submission).filter_by(
            id=payload.submission_id,
            organization_id=user.organization_id,
        ).first()
        if linked_submission is None:
            raise HTTPException(404, "Submission not found")
        assignment = (
            db.get(Assignment, linked_submission.assignment_id)
            if linked_submission.assignment_id else None
        )
        form = db.get(Form, linked_submission.form_id)
        submission_project_id = (
            assignment.project_id if assignment
            else (form.project_id if form else None)
        )
        member_ids = set(db.query(MessengerThreadMember.user_id).filter_by(
            thread_id=thread.id,
        ).all())
        member_ids = {row[0] for row in member_ids}
        if (
            submission_project_id != thread.project_id
            or user.id not in member_ids
            or linked_submission.enumerator_id not in member_ids
            or linked_submission.enumerator_id == user.id
        ):
            raise HTTPException(404, "Submission is not part of this direct support chat")

    photo_path = None
    photo_bytes = None
    photo_extension = None
    if payload.photo_base64:
        try:
            photo_bytes = base64.b64decode(payload.photo_base64, validate=True)
        except (binascii.Error, ValueError) as exc:
            raise HTTPException(422, "Photo must be valid base64-encoded image data") from exc
        if not photo_bytes or len(photo_bytes) > _MESSENGER_MAX_PHOTO_BYTES:
            raise HTTPException(413, "Message photos must not exceed 2 MB")
        signatures = {
            "image/jpeg": (b"\xff\xd8\xff", ".jpg"),
            "image/png": (b"\x89PNG\r\n\x1a\n", ".png"),
            "image/webp": (b"RIFF", ".webp"),
        }
        signature, photo_extension = signatures[payload.photo_mime]
        if not photo_bytes.startswith(signature) or (
            payload.photo_mime == "image/webp" and photo_bytes[8:12] != b"WEBP"
        ):
            raise HTTPException(422, "Photo bytes do not match the declared image type")
        photo_path = f"{uuid.uuid4().hex}{photo_extension}"
    message = MessengerMessage(
        organization_id=user.organization_id,
        thread_id=thread.id,
        sender_id=user.id,
        client_id=payload.client_id,
        body=payload.body.strip(),
        photo_path=photo_path,
        photo_mime=payload.photo_mime if photo_path else None,
        latitude=payload.latitude,
        longitude=payload.longitude,
        submission_id=linked_submission.id if linked_submission else None,
    )
    if photo_bytes:
        folder = os.path.join(settings.upload_dir, str(user.organization_id), "messages")
        os.makedirs(folder, exist_ok=True)
        with open(os.path.join(folder, photo_path), "xb") as photo_file:
            photo_file.write(photo_bytes)
    db.add(message)
    thread.updated_at = datetime.now(timezone.utc)
    try:
        db.commit()
    except SQLAlchemyError:
        db.rollback()
        if photo_path:
            try:
                os.remove(os.path.join(settings.upload_dir, str(user.organization_id), "messages", photo_path))
            except FileNotFoundError:
                pass
        raise
    db.refresh(message)
    response = _messenger_message_data_for_db(message, db)
    await broadcast(
        user.organization_id,
        {"type": "messenger_message", "thread_id": thread.id, "message": response},
    )
    return response


@app.post("/api/messenger/threads/{thread_id}/read")
async def messenger_mark_read(
    thread_id: int,
    user: User = Depends(current_user),
    db: Session = Depends(get_db),
):
    thread = _messenger_get_thread(thread_id, user, db)
    now = datetime.now(timezone.utc)
    member = db.query(MessengerThreadMember).filter_by(
        thread_id=thread.id,
        user_id=user.id,
    ).first()
    if member is None:
        member = MessengerThreadMember(thread_id=thread.id, user_id=user.id)
        db.add(member)
    member.last_read_at = now
    messages = db.query(MessengerMessage).filter(
        MessengerMessage.thread_id == thread.id,
        MessengerMessage.sender_id != user.id,
    ).order_by(MessengerMessage.id.desc()).limit(100).all()
    for message in messages:
        receipt = db.query(MessengerMessageRead.id).filter_by(
            message_id=message.id,
            user_id=user.id,
        ).first()
        if not receipt:
            db.add(MessengerMessageRead(
                message_id=message.id,
                user_id=user.id,
                read_at=now,
            ))
    db.commit()
    message_ids = [message.id for message in messages]
    await broadcast(
        user.organization_id,
        {
            "type": "messenger_read",
            "thread_id": thread.id,
            "user_id": user.id,
            "message_ids": message_ids,
            "read_at": now.isoformat(),
        },
    )
    return {"thread_id": thread.id, "read_at": now.isoformat(), "read_count": len(message_ids)}


@app.get("/api/messenger/messages/{message_id}/photo")
def messenger_message_photo(
    message_id: int,
    user: User = Depends(current_user),
    db: Session = Depends(get_db),
):
    message = db.query(MessengerMessage).filter_by(
        id=message_id,
        organization_id=user.organization_id,
    ).first()
    if message is None:
        raise HTTPException(404, "Message photo not found")
    _messenger_get_thread(message.thread_id, user, db)
    if not message.photo_path or not message.photo_mime:
        raise HTTPException(404, "Message photo not found")
    if os.path.basename(message.photo_path) != message.photo_path:
        raise HTTPException(404, "Message photo not found")
    path = os.path.join(
        settings.upload_dir,
        str(user.organization_id),
        "messages",
        message.photo_path,
    )
    if not os.path.isfile(path):
        raise HTTPException(404, "Message photo not found")
    return FileResponse(path, media_type=message.photo_mime)

def _supervisor_media_project_access(
    user: User,
    db: Session,
    submission: Submission | None = None,
    identity_capture: IdentityVerification | None = None,
    assignment: Assignment | None = None,
) -> bool:
    if user.role != "supervisor":
        return True

    project_id = assignment.project_id if assignment is not None else None
    if submission is not None:
        if submission.assignment_id is not None:
            assignment = db.query(Assignment).filter_by(
                id=submission.assignment_id,
                organization_id=user.organization_id,
            ).first()
            if not assignment:
                return False
            project_id = assignment.project_id
        else:
            form = db.query(Form).filter_by(
                id=submission.form_id,
                organization_id=user.organization_id,
            ).first()
            project_id = form.project_id if form else None
    elif identity_capture is not None:
        assignment = db.query(Assignment).filter_by(
            id=identity_capture.assignment_id,
            organization_id=user.organization_id,
        ).first()
        if not assignment:
            return False
        project_id = assignment.project_id

    if project_id is None:
        return False
    project = db.query(Project).filter_by(
        id=project_id,
        organization_id=user.organization_id,
    ).first()
    return bool(project and _project_member_access(project, user, db))


@app.post("/api/projects")
def create_project(payload: dict, user: User = Depends(require_project_manager), db: Session = Depends(get_db)):
    allowed_fields = {"name", "project_code", "description", *_PROJECT_DETAIL_FIELDS, "start_date", "end_date"}
    if set(payload) - allowed_fields:
        raise HTTPException(422, "Project contains unsupported fields")
    name = str(payload.get("name", "")).strip()
    if not name or len(name) > 240: raise HTTPException(422, "Project name is required and must be at most 240 characters")
    code = re.sub(r"[^A-Za-z0-9_-]", "", str(payload.get("project_code") or secrets.token_hex(5).upper()))[:64]
    if not code: raise HTTPException(422, "Project code is invalid")
    if db.query(Project).filter_by(organization_id=user.organization_id, project_code=code).first():
        raise HTTPException(409, "A project with this code already exists in this workspace")
    project = Project(organization_id=user.organization_id, project_code=code, name=name,
        description=str(payload.get("description", ""))[:2000], status="draft",
        metadata_json={}, created_by=user.id)
    _apply_project_details(project, payload)
    db.add(project); db.flush(); write_audit(db, user, "project.created", "project", project.id, {"project_code": code})
    db.commit(); db.refresh(project)
    return _project_response(project)

@app.get("/api/projects")
def list_projects(offset: int | None = None, page: int | None = None, limit: int = 50,
                 search: str | None = None, status: str | None = None,
                 user: User = Depends(current_user), db: Session = Depends(get_db)):
    # Bounded pagination and organisation/status indexes keep large portfolios queryable.
    limit = min(100, max(1, limit))
    page = max(1, page or 1)
    offset = max(0, offset) if offset is not None else (page - 1) * limit
    page = offset // limit + 1
    query = db.query(Project).filter(Project.organization_id == user.organization_id)
    if status: query = query.filter(Project.status == status)
    if search and search.strip():
        term = f"%{search.strip()[:120]}%"
        query = query.filter(or_(Project.name.ilike(term), Project.project_code.ilike(term)))
    if user.role == "enumerator":
        project_ids = db.query(Assignment.project_id).filter_by(
            organization_id=user.organization_id,
            enumerator_id=user.id,
        ).filter(Assignment.status.in_(("active", "paused")))
        query = query.filter(Project.id.in_(project_ids))
    elif user.role == "supervisor":
        project_ids = db.query(ProjectMembership.project_id).filter_by(
            organization_id=user.organization_id,
            user_id=user.id,
        )
        query = query.filter(Project.id.in_(project_ids))
    total = query.count()
    rows = query.order_by(Project.created_at.desc(), Project.id.desc()).offset(offset).limit(limit).all()
    if user.role == "researcher":
        items = [{
            "id": project.id,
            "name": project.name,
            "project_code": project.project_code,
            "status": project.status,
        } for project in rows]
    else:
        items = [
            _project_response(project, include_client_contact=user.role != "enumerator")
            for project in rows
        ]
    return {
        "items": items,
        "total": total,
        "offset": offset,
        "limit": limit,
        "page": page,
        "pages": (total + limit - 1) // limit,
    }

@app.patch("/api/projects/{project_id}")
def update_project(project_id: int, payload: dict, user: User = Depends(require_project_manager), db: Session = Depends(get_db)):
    allowed_fields = {"name", "description", "status", *_PROJECT_DETAIL_FIELDS, "start_date", "end_date"}
    if not payload or set(payload) - allowed_fields:
        raise HTTPException(422, "Provide valid project details to update")
    project = db.query(Project).filter_by(id=project_id, organization_id=user.organization_id).first()
    if not project: raise HTTPException(404, "Project not found")
    if "name" in payload:
        name = str(payload["name"]).strip()
        if not name or len(name) > 240: raise HTTPException(422, "Invalid project name")
        project.name = name
    if "description" in payload: project.description = str(payload["description"])[:2000]
    if "status" in payload:
        if payload["status"] not in ("draft", "active", "paused", "completed", "archived"): raise HTTPException(422, "Invalid project status")
        project.status = payload["status"]
    changed_details = _apply_project_details(project, payload)
    write_audit(db, user, "project.updated", "project", project.id, {
        "changed_fields": sorted(set(payload.keys())),
        "project_detail_fields": sorted(changed_details),
    })
    db.commit(); db.refresh(project)
    return _project_response(project)

@app.get("/api/projects/{project_id}/boundary")
def get_project_boundary(project_id: int, user: User = Depends(current_user), db: Session = Depends(get_db)):
    project = db.query(Project).filter_by(
        id=project_id, organization_id=user.organization_id,
    ).first()
    if not project or not _project_member_access(project, user, db):
        raise HTTPException(404, "Project not found")
    return {
        "project_id": project.id,
        "geojson": project.boundary_geojson,
        "enforced": project.boundary_enforced,
    }


@app.put("/api/projects/{project_id}/boundary")
def update_project_boundary(
    project_id: int,
    payload: ProjectBoundaryIn,
    user: User = Depends(require_project_manager),
    db: Session = Depends(get_db),
):
    project = db.query(Project).filter_by(
        id=project_id, organization_id=user.organization_id,
    ).first()
    if not project or not _project_member_access(project, user, db):
        raise HTTPException(404, "Project not found")
    try:
        boundary = validate_geojson_boundary(payload.geojson)
    except ValueError as exc:
        raise HTTPException(422, str(exc)) from exc
    project.boundary_geojson = boundary
    project.boundary_enforced = payload.enforce
    write_audit(db, user, "project.boundary_updated", "project", project.id, {
        "enforced": project.boundary_enforced,
        "feature_count": len(boundary["features"]),
    })
    db.commit()
    return {
        "project_id": project.id,
        "geojson": project.boundary_geojson,
        "enforced": project.boundary_enforced,
    }


@app.get("/api/projects/{project_id}/boundary.geojson")
def export_project_boundary(project_id: int, user: User = Depends(current_user), db: Session = Depends(get_db)):
    project = db.query(Project).filter_by(
        id=project_id, organization_id=user.organization_id,
    ).first()
    if not project or not _project_member_access(project, user, db):
        raise HTTPException(404, "Project not found")
    if not project.boundary_geojson:
        raise HTTPException(404, "This project has no GeoJSON boundary")
    return JSONResponse(
        content=project.boundary_geojson,
        headers={
            "Content-Disposition": f'attachment; filename="project-{project.project_code}-boundary.geojson"',
        },
    )

@app.post("/api/forms")
def create_form(data: FormIn, user: User = Depends(require_questionnaire_author), db: Session = Depends(get_db)):
    return create_questionnaire_draft(
        QuestionnaireDraftCreateIn(
            title=data.title,
            schema_data=data.schema_data,
            geofence_enabled=data.geofence_enabled,
            target_lat=data.target_lat,
            target_lon=data.target_lon,
            radius_m=data.radius_m,
            project_id=data.project_id,
        ),
        user,
        db,
    )


@app.post("/api/forms/validate")
def validate_form_schema(
    data: QuestionnaireSchemaValidationIn,
    user: User = Depends(require_questionnaire_author),
):
    return validate_questionnaire_schema(data.schema_data)

@app.post("/api/questionnaires/ai-generate")
async def ai_generate_questionnaire(
    data: QuestionnaireAIGenerateIn,
    user: User = Depends(require_questionnaire_author),
):
    try:
        provider = get_questionnaire_ai_provider(user.organization_id, settings)
        generated = await generate_questionnaire_from_brief(data.brief, settings, provider)
    except QuestionnaireAISettingsError as exc:
        raise HTTPException(503, str(exc)) from exc
    except QuestionnaireGenerationError as exc:
        raise HTTPException(502, str(exc)) from exc
    return generated


@app.get("/api/questionnaires/ai-provider")
def get_questionnaire_ai_provider_settings(
    user: User = Depends(require_questionnaire_author),
):
    try:
        result = public_questionnaire_ai_provider(user.organization_id, settings)
    except QuestionnaireAISettingsError as exc:
        raise HTTPException(503, str(exc)) from exc
    result["custom_endpoint_editable"] = user.role in (
        "org_admin", "super_admin", "platform_admin",
    )
    if not result["custom_endpoint_editable"] and result["provider"] == "custom":
        result["base_url"] = ""
    return result


@app.put("/api/questionnaires/ai-provider")
def update_questionnaire_ai_provider_settings(
    data: QuestionnaireAIProviderSettingsIn,
    user: User = Depends(require_questionnaire_author),
):
    if user.role not in ("researcher", "org_admin", "super_admin", "platform_admin"):
        raise HTTPException(403, "Workspace AI provider settings access required")
    if data.provider == "custom" and user.role == "researcher":
        raise HTTPException(403, "Only a workspace owner can configure a custom AI endpoint")
    try:
        result = save_questionnaire_ai_provider(
            user.organization_id,
            settings,
            provider=data.provider,
            model=data.model,
            base_url=data.base_url,
            api_key=data.api_key.get_secret_value() if data.api_key is not None else None,
            clear_api_key=data.clear_api_key,
        )
    except ValueError as exc:
        raise HTTPException(422, str(exc)) from exc
    except QuestionnaireAISettingsError as exc:
        raise HTTPException(503, str(exc)) from exc
    result["custom_endpoint_editable"] = user.role in (
        "org_admin", "super_admin", "platform_admin",
    )
    return result


@app.post("/api/questionnaires/ai-provider/test")
async def test_questionnaire_ai_provider(
    user: User = Depends(require_questionnaire_author),
):
    try:
        provider = get_questionnaire_ai_provider(user.organization_id, settings)
        await test_questionnaire_ai_provider_connection(provider)
    except QuestionnaireAISettingsError as exc:
        raise HTTPException(503, str(exc)) from exc
    except QuestionnaireProviderNotConfigured as exc:
        raise HTTPException(400, str(exc)) from exc
    except QuestionnaireGenerationError as exc:
        raise HTTPException(502, str(exc)) from exc
    return {"connected": True, "provider": provider.provider, "model": provider.model}


@app.get("/api/forms")
def list_forms(
    include_imported: bool = False,
    user: User = Depends(current_user),
    db: Session = Depends(get_db),
):
    forms = db.query(Form).filter_by(
        organization_id=user.organization_id,
        active=True,
    ).all()
    if not include_imported or user.role == "enumerator":
        forms = [
            form for form in forms
            if not (
                isinstance(form.schema, dict)
                and form.schema.get("data_import_only") is True
            )
        ]
    if user.role == "supervisor":
        forms = [form for form in forms if _form_project_access(form, user, db)]
    elif user.role == "enumerator":
        assigned_form_ids = {
            row[0] for row in db.query(Assignment.form_id).filter(
            Assignment.organization_id == user.organization_id,
            Assignment.enumerator_id == user.id,
            Assignment.status == "active",
            ).distinct().all()
        }
        forms = [form for form in forms if form.id in assigned_form_ids]
    return form_data_for_forms(forms, user, db)

@app.get("/api/forms/{form_id}/versions")
def list_form_versions(form_id: int, user: User = Depends(require_data_access), db: Session = Depends(get_db)):
    form = db.query(Form).filter_by(id=form_id, organization_id=user.organization_id).first()
    if not form:
        raise HTTPException(404, "Questionnaire not found in this workspace")
    if not _form_project_access(form, user, db):
        raise HTTPException(404, "Questionnaire not found in this workspace")
    versions = db.query(FormVersion).filter_by(form_id=form.id).order_by(
        FormVersion.version_number.desc(),
    ).all()
    return [{
        "id": version.id,
        "version_number": version.version_number,
        "title": version.title,
        "schema": version.schema,
        "created_at": version.created_at.isoformat(),
        "created_by": version.created_by,
        "current": version.version_number == form.current_version,
    } for version in versions]

def get_questionnaire_draft(draft_id, user, db):
    draft = db.query(QuestionnaireDraft).filter_by(
        id=draft_id,
        organization_id=user.organization_id,
    ).first()
    if not draft:
        raise HTTPException(404, "Questionnaire draft not found in this workspace")
    return draft


@app.post("/api/questionnaire-drafts")
def create_questionnaire_draft(
    data: QuestionnaireDraftCreateIn,
    user: User = Depends(require_questionnaire_author),
    db: Session = Depends(get_db),
):
    validate_questionnaire_for_lifecycle(data.schema_data)
    if data.geofence_enabled and (data.target_lat is None or data.target_lon is None):
        raise HTTPException(422, "Geofence requires target latitude and longitude")
    if data.project_id is not None and not db.query(Project).filter_by(
        id=data.project_id,
        organization_id=user.organization_id,
    ).first():
        raise HTTPException(404, "Project not found in this workspace")

    draft = QuestionnaireDraft(
        organization_id=user.organization_id,
        project_id=data.project_id,
        title=data.title,
        schema=data.schema_data,
        geofence_enabled=data.geofence_enabled,
        target_lat=data.target_lat,
        target_lon=data.target_lon,
        radius_m=data.radius_m,
        created_by=user.id,
        updated_by=user.id,
    )
    db.add(draft)
    db.flush()
    write_audit(db, user, "questionnaire_draft.created", "questionnaire_draft", draft.id, {"title": draft.title})
    db.commit()
    db.refresh(draft)
    return questionnaire_draft_data(draft)


@app.get("/api/questionnaire-drafts")
def list_questionnaire_drafts(
    user: User = Depends(require_questionnaire_draft_reader),
    db: Session = Depends(get_db),
):
    query = db.query(QuestionnaireDraft).filter_by(
        organization_id=user.organization_id,
    )
    if user.role == "researcher":
        query = query.filter_by(created_by=user.id)
    drafts = query.order_by(
        QuestionnaireDraft.updated_at.desc(), QuestionnaireDraft.id.desc(),
    ).all()
    return [questionnaire_draft_data(draft) for draft in drafts]


@app.get("/api/questionnaire-drafts/{draft_id}")
def read_questionnaire_draft(
    draft_id: int,
    user: User = Depends(require_questionnaire_draft_reader),
    db: Session = Depends(get_db),
):
    draft = get_questionnaire_draft(draft_id, user, db)
    if user.role == "researcher" and draft.created_by != user.id:
        raise HTTPException(404, "Questionnaire draft not found in this workspace")
    return questionnaire_draft_data(draft)


@app.put("/api/questionnaire-drafts/{draft_id}")
def update_questionnaire_draft(
    draft_id: int,
    data: QuestionnaireDraftUpdateIn,
    user: User = Depends(require_questionnaire_author),
    db: Session = Depends(get_db),
):
    draft = get_questionnaire_draft(draft_id, user, db)
    if draft.created_by != user.id:
        raise HTTPException(403, "Only the draft author can edit this questionnaire")
    if draft.status not in ("draft", "changes_requested"):
        raise HTTPException(409, "Only drafts or drafts returned for changes can be edited")
    if data.title is None and data.schema_data is None and "project_id" not in data.model_fields_set:
        raise HTTPException(422, "Provide a questionnaire title or schema to update")
    if data.title is not None:
        draft.title = data.title
    if data.schema_data is not None:
        validate_questionnaire_for_lifecycle(data.schema_data)
        draft.schema = data.schema_data
    if "project_id" in data.model_fields_set:
        if data.project_id is not None and not db.query(Project).filter_by(
            id=data.project_id,
            organization_id=user.organization_id,
        ).first():
            raise HTTPException(404, "Project not found in this workspace")
        draft.project_id = data.project_id
    draft.status = "draft"
    draft.review_note = ""
    draft.updated_by = user.id
    draft.updated_at = datetime.now(timezone.utc)
    write_audit(db, user, "questionnaire_draft.updated", "questionnaire_draft", draft.id, {
        "title_updated": data.title is not None,
        "schema_updated": data.schema_data is not None,
    })
    db.commit()
    db.refresh(draft)
    return questionnaire_draft_data(draft)


@app.post("/api/questionnaire-drafts/{draft_id}/submit")
def submit_questionnaire_draft(
    draft_id: int,
    user: User = Depends(require_questionnaire_author),
    db: Session = Depends(get_db),
):
    draft = get_questionnaire_draft(draft_id, user, db)
    if draft.created_by != user.id:
        raise HTTPException(403, "Only the draft author can submit this questionnaire for review")
    if draft.status not in ("draft", "changes_requested"):
        raise HTTPException(409, "Only drafts or drafts returned for changes can be submitted")
    validate_questionnaire_for_lifecycle(draft.schema)
    draft.status = "pending_review"
    draft.submitted_by = user.id
    draft.submitted_at = datetime.now(timezone.utc)
    draft.review_note = ""
    draft.reviewed_by = None
    draft.reviewed_at = None
    draft.approved_by = None
    draft.approved_at = None
    draft.updated_by = user.id
    draft.updated_at = datetime.now(timezone.utc)
    write_audit(db, user, "questionnaire_draft.submitted", "questionnaire_draft", draft.id)
    db.commit()
    db.refresh(draft)
    return questionnaire_draft_data(draft)


@app.post("/api/questionnaire-drafts/{draft_id}/request-changes")
def request_questionnaire_draft_changes(
    draft_id: int,
    data: QuestionnaireDraftReviewIn,
    user: User = Depends(require_questionnaire_reviewer),
    db: Session = Depends(get_db),
):
    draft = get_questionnaire_draft(draft_id, user, db)
    if draft.status != "pending_review":
        raise HTTPException(409, "Only questionnaires pending review can be returned")
    if draft.created_by == user.id:
        raise HTTPException(403, "Authors cannot review their own questionnaires")
    draft.status = "changes_requested"
    draft.review_note = data.note.strip()
    draft.reviewed_by = user.id
    draft.reviewed_at = datetime.now(timezone.utc)
    draft.updated_by = user.id
    draft.updated_at = datetime.now(timezone.utc)
    write_audit(db, user, "questionnaire_draft.changes_requested", "questionnaire_draft", draft.id, {"note": draft.review_note})
    db.commit()
    db.refresh(draft)
    return questionnaire_draft_data(draft)


@app.post("/api/questionnaire-drafts/{draft_id}/approve")
def approve_questionnaire_draft(
    draft_id: int,
    user: User = Depends(require_questionnaire_reviewer),
    db: Session = Depends(get_db),
):
    draft = get_questionnaire_draft(draft_id, user, db)
    if draft.status != "pending_review":
        raise HTTPException(409, "Only questionnaires pending review can be approved")
    if draft.created_by == user.id:
        raise HTTPException(403, "Authors cannot approve their own questionnaires")
    validate_questionnaire_for_lifecycle(draft.schema)
    draft.status = "approved"
    draft.reviewed_by = user.id
    draft.reviewed_at = datetime.now(timezone.utc)
    draft.approved_by = user.id
    draft.approved_at = datetime.now(timezone.utc)
    draft.updated_by = user.id
    draft.updated_at = datetime.now(timezone.utc)
    write_audit(db, user, "questionnaire_draft.approved", "questionnaire_draft", draft.id)
    db.commit()
    db.refresh(draft)
    return questionnaire_draft_data(draft)


@app.post("/api/questionnaire-drafts/{draft_id}/publish")
def publish_questionnaire_draft(
    draft_id: int,
    user: User = Depends(require_project_manager),
    db: Session = Depends(get_db),
):
    draft = db.query(QuestionnaireDraft).filter_by(
        id=draft_id,
        organization_id=user.organization_id,
    ).with_for_update().first()
    if not draft:
        raise HTTPException(404, "Questionnaire draft not found in this workspace")
    if draft.status != "approved" or draft.approved_by is None:
        raise HTTPException(409, "Only an independently approved questionnaire can be published")
    if draft.created_by == draft.approved_by:
        raise HTTPException(409, "Questionnaire author cannot approve their own publication")
    validate_questionnaire_for_lifecycle(draft.schema)
    if draft.geofence_enabled and (draft.target_lat is None or draft.target_lon is None):
        raise HTTPException(422, "Geofence requires target latitude and longitude")
    if draft.project_id is not None and not db.query(Project).filter_by(
        id=draft.project_id,
        organization_id=user.organization_id,
    ).first():
        raise HTTPException(404, "Project not found in this workspace")

    form = None
    if draft.form_id is None:
        form = Form(
            organization_id=user.organization_id,
            title=draft.title,
            schema=draft.schema,
            current_version=1,
            project_id=draft.project_id,
            geofence_enabled=draft.geofence_enabled,
            target_lat=draft.target_lat,
            target_lon=draft.target_lon,
            radius_m=draft.radius_m,
        )
        db.add(form)
        db.flush()
        version_number = 1
    else:
        form = db.query(Form).filter_by(
            id=draft.form_id,
            organization_id=user.organization_id,
        ).with_for_update().first()
        if not form:
            raise HTTPException(409, "The questionnaire being revised no longer exists")
        current_version = db.query(FormVersion).filter_by(
            form_id=form.id,
            version_number=form.current_version,
        ).first()
        if not current_version or current_version.id != draft.base_version_id:
            raise HTTPException(409, "A newer questionnaire version exists; create a fresh draft before publishing")
        version_number = form.current_version + 1
        form.title = draft.title
        form.schema = draft.schema
        form.project_id = draft.project_id
        form.geofence_enabled = draft.geofence_enabled
        form.target_lat = draft.target_lat
        form.target_lon = draft.target_lon
        form.radius_m = draft.radius_m
        form.current_version = version_number

    version = FormVersion(
        form_id=form.id,
        version_number=version_number,
        title=draft.title,
        schema=draft.schema,
        created_by=user.id,
    )
    db.add(version)
    db.flush()
    draft.status = "published"
    draft.published_by = user.id
    draft.published_at = datetime.now(timezone.utc)
    draft.published_version_id = version.id
    draft.updated_by = user.id
    draft.updated_at = datetime.now(timezone.utc)
    write_audit(db, user, "questionnaire_draft.published", "questionnaire_draft", draft.id, {
        "form_id": form.id,
        "form_version_id": version.id,
        "version_number": version.version_number,
    })
    write_audit(db, user, "form.published", "form", form.id, {
        "form_version_id": version.id,
        "version_number": version.version_number,
        "approved_by": draft.approved_by,
    })
    try:
        db.commit()
    except IntegrityError as exc:
        db.rollback()
        raise HTTPException(
            409,
            "The questionnaire changed during publication; refresh the draft and retry",
        ) from exc
    db.refresh(form)
    db.refresh(version)
    db.refresh(draft)
    return {"draft": questionnaire_draft_data(draft), "form": form_data(form, version)}

def _codebook_fields(schema):
    variables = []

    def walk(fields, groups, parent_path=()):
        if not isinstance(fields, list):
            fields = []
        if not isinstance(groups, list):
            groups = []
        for field in fields:
            if not isinstance(field, dict):
                continue
            name = field.get("name")
            if not isinstance(name, str) or not name:
                continue
            choices = field.get("choices", [])
            if not isinstance(choices, list):
                choices = []
            variables.append({
                "name": name,
                "path": ".".join((*parent_path, name)),
                "label": field.get("label", name),
                "type": field.get("type", "text"),
                "required": field.get("required", False),
                "required_expression": field.get("required_expression"),
                "relevant": field.get("relevant"),
                "constraint": field.get("constraint"),
                "calculation": field.get("calculation"),
                "choice_filter": field.get("choice_filter"),
                "choices": [{
                    "value": choice.get("value", choice.get("name")),
                    "label": choice.get("label", choice.get("value", choice.get("name"))),
                } for choice in choices if isinstance(choice, dict)],
            })
        for group in groups:
            if not isinstance(group, dict):
                continue
            group_name = group.get("name")
            group_path = (*parent_path, str(group_name)) if group_name else parent_path
            walk(group.get("fields"), group.get("groups"), group_path)

    schema = schema if isinstance(schema, dict) else {}
    walk(schema.get("fields"), schema.get("groups"))
    return variables

@app.get("/api/forms/{form_id}/codebook.json")
def export_form_codebook(
    form_id: int,
    user: User = Depends(require_data_access),
    db: Session = Depends(get_db),
):
    form = db.query(Form).filter_by(
        id=form_id,
        organization_id=user.organization_id,
    ).first()
    if not form:
        raise HTTPException(404, "Questionnaire not found")
    if not _form_project_access(form, user, db):
        raise HTTPException(404, "Questionnaire not found")
    versions = db.query(FormVersion).filter_by(form_id=form.id).order_by(
        FormVersion.version_number.asc(),
    ).all()
    codebook_versions = [{
        "version_id": version.id,
        "version_number": version.version_number,
        "title": version.title,
        "created_at": _iso_timestamp(version.created_at),
        "variables": _codebook_fields(version.schema),
    } for version in versions]
    if not codebook_versions:
        codebook_versions.append({
            "version_id": None,
            "version_number": form.current_version,
            "title": form.title,
            "created_at": _iso_timestamp(form.created_at),
            "variables": _codebook_fields(form.schema),
        })
    variable_count = sum(len(version["variables"]) for version in codebook_versions)
    response = JSONResponse(
        content={
            "form_id": form.id,
            "project_id": form.project_id,
            "current_version": form.current_version,
            "versions": codebook_versions,
        },
        headers={
            "Content-Disposition":
                f'attachment; filename="questionnaire-{form.id}-codebook.json"',
        },
    )
    write_audit(
        db, user, "form.codebook.exported", "form", form.id,
        {"version_count": len(codebook_versions), "variable_count": variable_count},
    )
    db.commit()
    return response

@app.get("/api/forms/{form_id}/versions/{version_id}")
def get_form_version(
    form_id: int,
    version_id: int,
    user: User = Depends(current_user),
    db: Session = Depends(get_db),
):
    form = db.query(Form).filter_by(
        id=form_id, organization_id=user.organization_id, active=True,
    ).first()
    if not form:
        raise HTTPException(404, "Questionnaire not found in this workspace")
    if not _form_project_access(form, user, db):
        raise HTTPException(404, "Questionnaire not found in this workspace")
    version = db.query(FormVersion).filter_by(
        id=version_id, form_id=form.id,
    ).first()
    if not version:
        raise HTTPException(404, "Questionnaire version not found")
    if user.role == "enumerator":
        assigned = db.query(Assignment.id).filter_by(
            organization_id=user.organization_id, form_id=form.id,
            form_version_id=version.id, enumerator_id=user.id, status="active",
        ).first()
        if not assigned:
            raise HTTPException(403, "This questionnaire version has not been assigned to your account")
    return form_data(form, version)

@app.get("/api/forms/{form_id}/versions/{version_id}/export.xlsx")
def export_form_xlsform(
    form_id: int,
    version_id: int,
    user: User = Depends(require_project_manager),
    db: Session = Depends(get_db),
):
    form = db.query(Form).filter_by(
        id=form_id, organization_id=user.organization_id, active=True,
    ).first()
    if not form:
        raise HTTPException(404, "Questionnaire not found in this workspace")
    version = db.query(FormVersion).filter_by(
        id=version_id, form_id=form.id,
    ).first()
    if not version:
        raise HTTPException(404, "Questionnaire version not found")
    try:
        workbook = build_xlsform(version.schema, version.title, version.version_number)
    except XLSFormExportError as exc:
        raise HTTPException(422, str(exc)) from exc

    write_audit(
        db, user, "form.xlsform.exported", "form", form.id,
        {"version_id": version.id, "version_number": version.version_number},
    )
    db.commit()
    return StreamingResponse(
        iter([workbook]),
        media_type="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet",
        headers={
            "Content-Disposition":
                f'attachment; filename="questionnaire-{form.id}-v{version.version_number}.xlsx"',
        },
    )

@app.post("/api/forms/{form_id}/versions")
def publish_form_version(
    form_id: int,
    data: FormVersionIn,
    user: User = Depends(require_project_manager),
    db: Session = Depends(get_db),
):
    form = db.query(Form).filter_by(
        id=form_id, organization_id=user.organization_id, active=True,
    ).first()
    if not form:
        raise HTTPException(404, "Active questionnaire not found in this workspace")
    if data.title is None and data.schema_data is None:
        raise HTTPException(422, "Provide a questionnaire title or schema for the new draft")

    current_version = db.query(FormVersion).filter_by(
        form_id=form.id,
        version_number=form.current_version,
    ).first()
    if not current_version:
        raise HTTPException(409, "Current questionnaire version metadata is missing")
    title = data.title if data.title is not None else current_version.title
    schema = data.schema_data if data.schema_data is not None else current_version.schema
    validate_questionnaire_for_lifecycle(schema)
    draft = QuestionnaireDraft(
        organization_id=user.organization_id,
        form_id=form.id,
        project_id=form.project_id,
        base_version_id=current_version.id,
        title=title,
        schema=schema,
        geofence_enabled=form.geofence_enabled,
        target_lat=form.target_lat,
        target_lon=form.target_lon,
        radius_m=form.radius_m,
        created_by=user.id,
        updated_by=user.id,
    )
    db.add(draft)
    db.flush()
    write_audit(db, user, "questionnaire_draft.version_created", "questionnaire_draft", draft.id, {
        "form_id": form.id,
        "base_version_id": current_version.id,
    })
    db.commit()
    db.refresh(draft)
    return questionnaire_draft_data(draft)

@app.post("/api/forms/import")
async def import_form(file: UploadFile = File(...), project_id: int | None = FormField(default=None), user: User = Depends(require_questionnaire_author), db: Session = Depends(get_db)):
    original_name = (file.filename or "Questionnaire").replace("\\", "/").rsplit("/", 1)[-1]
    suffix = os.path.splitext(original_name)[1].lower()
    if suffix not in (".xlsx", ".xls", ".csv"): raise HTTPException(400, "Upload an .xlsx, .xls, or .csv file")
    raw = await file.read()
    if len(raw) > 20 * 1024 * 1024: raise HTTPException(413, "Workbook exceeds 20 MB")
    fd, path = tempfile.mkstemp(suffix=suffix)
    try:
        with os.fdopen(fd, "wb") as target: target.write(raw)
        fallback_title = os.path.splitext(original_name)[0].strip() or "Imported questionnaire"
        schema = parse_upload(path, fallback_title=fallback_title)
    except Exception as exc:
        raise HTTPException(422, f"Workbook parsing failed: {exc}")
    finally:
        if os.path.exists(path): os.remove(path)
    return create_form(
        FormIn(
            title=schema.get("title") or file.filename,
            schema=schema,
            project_id=project_id,
        ),
        user,
        db,
    )

@app.get("/api/projects/{project_id}/forms")
def project_forms(project_id: int, user: User = Depends(current_user), db: Session = Depends(get_db)):
    project = db.query(Project).filter_by(id=project_id, organization_id=user.organization_id).first()
    if not project or not _project_member_access(project, user, db):
        raise HTTPException(404, "Project not found")
    query = db.query(Form).filter_by(
        organization_id=user.organization_id,
        project_id=project_id,
        active=True,
    )
    if user.role == "enumerator":
        assigned_form_ids = db.query(Assignment.form_id).filter_by(
            organization_id=user.organization_id,
            project_id=project_id,
            enumerator_id=user.id,
            status="active",
        ).filter(Assignment.form_version_id.is_not(None))
        query = query.filter(Form.id.in_(assigned_form_ids))
    rows = query.all()
    return form_data_for_forms(rows, user, db)

def _assignment_target_count(payload: dict, default: int = 0) -> int:
    value = payload.get("target_count", default)
    if isinstance(value, bool):
        raise HTTPException(422, "Interview target must be a whole number between 0 and 1000000")
    try:
        target_count = int(value)
    except (TypeError, ValueError, OverflowError) as exc:
        raise HTTPException(422, "Interview target must be a whole number between 0 and 1000000") from exc
    if str(value).strip() not in (str(target_count), f"+{target_count}") or not 0 <= target_count <= 1000000:
        raise HTTPException(422, "Interview target must be a whole number between 0 and 1000000")
    return target_count

@app.get("/api/projects/{project_id}/enumerators")
def project_enumerators(
    project_id: int,
    user: User = Depends(require_project_manager),
    db: Session = Depends(get_db),
):
    project = db.query(Project).filter_by(
        id=project_id, organization_id=user.organization_id,
    ).first()
    if not project:
        raise HTTPException(404, "Project not found")
    member_ids = db.query(ProjectMembership.user_id).filter_by(
        organization_id=user.organization_id,
        project_id=project.id,
    )
    assignment_ids = db.query(Assignment.enumerator_id).filter_by(
        organization_id=user.organization_id,
        project_id=project.id,
    )
    enumerator_ids = set(
        user_id for (user_id,) in member_ids.union(assignment_ids).all()
    )
    return [{
        "id": enumerator.id,
        "name": enumerator.full_name,
        "email": enumerator.email,
    } for enumerator in db.query(User).filter(
        User.organization_id == user.organization_id,
        User.role == "enumerator",
        User.active.is_(True),
        User.id.in_(enumerator_ids),
    ).order_by(User.full_name, User.id).all()] if enumerator_ids else []


@app.get("/api/projects/{project_id}/team-directory")
def project_team_directory(
    project_id: int,
    user: User = Depends(require_project_manager),
    db: Session = Depends(get_db),
):
    project = db.query(Project).filter_by(
        id=project_id,
        organization_id=user.organization_id,
    ).first()
    if not project:
        raise HTTPException(404, "Project not found")
    member_ids = db.query(ProjectMembership.user_id).filter_by(
        organization_id=user.organization_id,
        project_id=project.id,
    )
    return [{
        "id": member.id,
        "name": member.full_name,
        "email": member.email,
        "phone": member.phone,
        "role": member.role,
        "active": member.active,
    } for member in db.query(User).join(
        ProjectMembership,
        ProjectMembership.user_id == User.id,
    ).filter(
        User.organization_id == user.organization_id,
        User.role.in_(("enumerator", "supervisor")),
        ProjectMembership.organization_id == user.organization_id,
        ProjectMembership.project_id == project.id,
        ProjectMembership.user_id.in_(member_ids),
    ).order_by(User.role, User.full_name, User.id).all()]


@app.get("/api/projects/{project_id}/members")
def project_members(
    project_id: int,
    user: User = Depends(require_project_manager),
    db: Session = Depends(get_db),
):
    project = db.query(Project).filter_by(
        id=project_id,
        organization_id=user.organization_id,
    ).first()
    if not project:
        raise HTTPException(404, "Project not found")
    rows = db.query(ProjectMembership, User).join(
        User,
        User.id == ProjectMembership.user_id,
    ).filter(
        ProjectMembership.organization_id == user.organization_id,
        ProjectMembership.project_id == project.id,
    ).order_by(User.role, User.full_name, User.id).all()
    return [{
        "id": member.id,
        "name": member.full_name,
        "email": member.email,
        "phone": member.phone,
        "role": member.role,
        "active": member.active,
        "added_at": membership.created_at.isoformat(),
    } for membership, member in rows]


@app.put("/api/projects/{project_id}/members")
def update_project_members(
    project_id: int,
    payload: dict,
    user: User = Depends(require_project_manager),
    db: Session = Depends(get_db),
):
    if set(payload) != {"user_ids"} or not isinstance(payload["user_ids"], list):
        raise HTTPException(422, "Provide user_ids as a list of active project team members")
    requested_ids = payload["user_ids"]
    if any(type(user_id) is not int or user_id <= 0 for user_id in requested_ids):
        raise HTTPException(422, "Project team member ids must be positive integers")
    if len(set(requested_ids)) != len(requested_ids):
        raise HTTPException(422, "Project team member ids must not be duplicated")

    project = db.query(Project).filter_by(
        id=project_id,
        organization_id=user.organization_id,
    ).first()
    if not project:
        raise HTTPException(404, "Project not found")
    existing = db.query(ProjectMembership).filter_by(
        organization_id=user.organization_id,
        project_id=project.id,
    ).all()
    existing_ids = {membership.user_id for membership in existing}
    users = db.query(User).filter(
        User.organization_id == user.organization_id,
        User.id.in_(requested_ids),
    ).all() if requested_ids else []
    if len(users) != len(requested_ids):
        raise HTTPException(422, "Select team members from this workspace")
    if any(
        member.role not in {"enumerator", "supervisor"}
        or (not member.active and member.id not in existing_ids)
        for member in users
    ):
        raise HTTPException(422, "Only active enumerators and supervisors can join a project")

    existing_by_user = {membership.user_id: membership for membership in existing}
    requested_set = set(requested_ids)
    removed_ids = sorted(set(existing_by_user) - requested_set)
    added_ids = sorted(requested_set - set(existing_by_user))
    for member_id in removed_ids:
        db.delete(existing_by_user[member_id])
    for member_id in added_ids:
        db.add(ProjectMembership(
            organization_id=user.organization_id,
            project_id=project.id,
            user_id=member_id,
            added_by=user.id,
        ))
    write_audit(db, user, "project.members_updated", "project", project.id, {
        "added_user_ids": added_ids,
        "removed_user_ids": removed_ids,
    })
    db.commit()
    return project_members(project.id, user, db)


@app.get("/api/projects/{project_id}/fieldwork")
def project_fieldwork(
    project_id: int,
    user: User = Depends(current_user),
    db: Session = Depends(get_db),
):
    project = db.query(Project).filter_by(
        id=project_id,
        organization_id=user.organization_id,
    ).first()
    if not project or not _project_member_access(project, user, db):
        raise HTTPException(404, "Project not found")

    assignments_query = db.query(Assignment).filter_by(
        organization_id=user.organization_id,
        project_id=project.id,
    )
    if user.role == "enumerator":
        assignments_query = assignments_query.filter_by(enumerator_id=user.id)
    assignments = assignments_query.order_by(Assignment.id).all()
    assignment_ids = [assignment.id for assignment in assignments]
    submissions = db.query(Submission).filter(
        Submission.organization_id == user.organization_id,
        Submission.assignment_id.in_(assignment_ids),
    ).order_by(Submission.submitted_at).all() if assignment_ids else []
    by_assignment = {}
    for submission in submissions:
        by_assignment.setdefault(submission.assignment_id, []).append(submission)

    target_count = sum(max(assignment.target_count, 0) for assignment in assignments)
    submitted_count = len(submissions)
    pending_estimate = sum(
        max(assignment.target_count - len(by_assignment.get(assignment.id, [])), 0)
        for assignment in assignments
    )
    location_sync_rows = db.query(
        LocationPing.assignment_id,
        func.max(LocationPing.received_at),
    ).filter(
        LocationPing.organization_id == user.organization_id,
        LocationPing.assignment_id.in_(assignment_ids),
        LocationPing.received_at.is_not(None),
    ).group_by(LocationPing.assignment_id).all() if assignment_ids else []
    location_sync_by_assignment = dict(location_sync_rows)
    enumerator_stats_by_id = {}
    assignment_stats = []
    for assignment in assignments:
        member = db.get(User, assignment.enumerator_id)
        if member is None:
            continue
        member_submissions = by_assignment.get(assignment.id, [])
        last_submission = max(
            (item.submitted_at for item in member_submissions),
            default=None,
        )
        last_location_sync = location_sync_by_assignment.get(assignment.id)
        sync_times = [value for value in (last_submission, last_location_sync) if value]
        last_sync = max(sync_times) if sync_times else None
        approved_count = sum(item.review_status == "approved" for item in member_submissions)
        rejected_count = sum(item.review_status == "rejected" for item in member_submissions)
        assignment_stats.append({
            "assignment_id": assignment.id,
            "enumerator_id": member.id,
            "enumerator_name": member.full_name,
            "enumerator_email": member.email if user.role != "enumerator" else "",
            "assignment_status": assignment.status,
            "target_count": assignment.target_count,
            "submitted_count": len(member_submissions),
            "pending_estimate": max(assignment.target_count - len(member_submissions), 0),
            "approved_count": approved_count,
            "rejected_count": rejected_count,
            "last_sync_at": _utc_isoformat(last_sync),
            "due_at": _utc_isoformat(assignment.due_at),
        })
        stats = enumerator_stats_by_id.setdefault(member.id, {
            "enumerator_id": member.id,
            "enumerator_name": member.full_name,
            "enumerator_email": member.email if user.role != "enumerator" else "",
            "target_count": 0,
            "submitted_count": 0,
            "pending_estimate": 0,
            "approved_count": 0,
            "rejected_count": 0,
            "assignment_count": 0,
            "active_assignment_count": 0,
            "last_sync_at": None,
        })
        stats["target_count"] += assignment.target_count
        stats["submitted_count"] += len(member_submissions)
        stats["pending_estimate"] += max(assignment.target_count - len(member_submissions), 0)
        stats["approved_count"] += approved_count
        stats["rejected_count"] += rejected_count
        stats["assignment_count"] += 1
        stats["active_assignment_count"] += assignment.status == "active"
        sync_at = _utc_isoformat(last_sync)
        if sync_at and (
            stats["last_sync_at"] is None
            or datetime.fromisoformat(sync_at) > datetime.fromisoformat(stats["last_sync_at"])
        ):
            stats["last_sync_at"] = sync_at

    sync_times = [
        datetime.fromisoformat(item["last_sync_at"])
        for item in enumerator_stats_by_id.values()
        if item["last_sync_at"]
    ]
    now = datetime.now(timezone.utc)
    start_day = now.date() - timedelta(days=13)
    daily_counts = {
        (start_day + timedelta(days=offset)).isoformat(): 0
        for offset in range(14)
    }
    review_counts = {}
    quality_counts = {}
    for submission in submissions:
        submitted_at = submission.submitted_at
        if submitted_at.tzinfo is None:
            submitted_at = submitted_at.replace(tzinfo=timezone.utc)
        else:
            submitted_at = submitted_at.astimezone(timezone.utc)
        day = submitted_at.date().isoformat()
        if day in daily_counts:
            daily_counts[day] += 1
        status = submission.review_status or "pending"
        review_counts[status] = review_counts.get(status, 0) + 1
        for flag in set(submission.quality_flags or []):
            if isinstance(flag, str) and flag:
                quality_counts[flag] = quality_counts.get(flag, 0) + 1
    overdue_assignments = [
        assignment for assignment in assignments
        if assignment.status == "active"
        and assignment.due_at is not None
        and (
            assignment.due_at.replace(tzinfo=timezone.utc)
            if assignment.due_at.tzinfo is None
            else assignment.due_at.astimezone(timezone.utc)
        ) < now
    ]
    return {
        "project_id": project.id,
        "target_count": target_count,
        "unconfigured_target_assignments": sum(
            assignment.target_count == 0 for assignment in assignments
        ),
        "submitted_count": submitted_count,
        "completed_count": submitted_count,
        "pending_estimate": pending_estimate,
        "approved_count": sum(item.review_status == "approved" for item in submissions),
        "rejected_count": sum(item.review_status == "rejected" for item in submissions),
        "review_pending_count": sum(
            item.review_status in {"pending", "needs_correction"}
            for item in submissions
        ),
        "assignment_count": len(assignments),
        "active_assignment_count": sum(item.status == "active" for item in assignments),
        "paused_assignment_count": sum(item.status == "paused" for item in assignments),
        "completed_assignment_count": sum(item.status == "completed" for item in assignments),
        "overdue_assignment_count": len(overdue_assignments),
        "progress_percent": (
            min(100, round(submitted_count * 100 / target_count, 1))
            if target_count
            else None
        ),
        "last_sync_at": _utc_isoformat(max(sync_times)) if sync_times else None,
        "enumerators": list(enumerator_stats_by_id.values()),
        "assignments": assignment_stats,
        "analytics": {
            "daily_received": [
                {"date": day, "count": count}
                for day, count in sorted(daily_counts.items())
            ],
            "review_status_counts": [
                {"status": status, "count": count}
                for status, count in sorted(review_counts.items())
            ],
            "quality_flag_counts": [
                {"flag": flag, "count": count}
                for flag, count in sorted(
                    quality_counts.items(),
                    key=lambda item: (-item[1], item[0]),
                )
            ],
        },
        "metrics_source": "stored assignments, submissions, and server-received location sync records",
        "pending_estimate_is_calculated": True,
    }


@app.get("/api/projects/{project_id}/activity")
def project_activity(
    project_id: int,
    limit: int = 50,
    user: User = Depends(current_user),
    db: Session = Depends(get_db),
):
    project = db.query(Project).filter_by(
        id=project_id,
        organization_id=user.organization_id,
    ).first()
    if not project or not _project_member_access(project, user, db):
        raise HTTPException(404, "Project not found")
    limit = min(100, max(1, limit))
    assignment_query = db.query(Assignment.id).filter_by(
        organization_id=user.organization_id,
        project_id=project.id,
    )
    if user.role == "enumerator":
        assignment_query = assignment_query.filter_by(enumerator_id=user.id)
    assignment_ids = [str(value) for (value,) in assignment_query.all()]
    query = db.query(AuditLog, User).outerjoin(
        User,
        User.id == AuditLog.actor_id,
    ).filter(
        AuditLog.organization_id == user.organization_id,
        or_(
            (AuditLog.resource_type == "project")
            & (AuditLog.resource_id == str(project.id)),
            (AuditLog.resource_type == "assignment")
            & AuditLog.resource_id.in_(assignment_ids or [""]),
        ),
    )
    rows = query.order_by(AuditLog.created_at.desc(), AuditLog.id.desc()).limit(limit).all()
    return [{
        "id": event.id,
        "action": event.action,
        "resource_type": event.resource_type,
        "actor_name": actor.full_name if actor else "System",
        "created_at": event.created_at.isoformat(),
    } for event, actor in rows]


def send_assignment_notification(
    assignment: Assignment,
    project: Project | None,
    questionnaire: FormVersion | None,
    enumerator: User | None,
) -> str:
    if not enumerator or not enumerator.email_verified:
        return "skipped_unverified"
    project_name = project.name if project else "your assigned project"
    questionnaire_title = questionnaire.title if questionnaire else "your assigned questionnaire"
    due = _utc_isoformat(assignment.due_at) or "not set"
    body = (
        f"You have a CMRG Data Collect field assignment for {project_name}.\n\n"
        f"Questionnaire: {questionnaire_title}\n"
        f"Status: {assignment.status}\n"
        f"Interview target: {assignment.target_count}\n"
        f"Deadline: {due}\n\n"
        "Sign in to CMRG Data Collect to view assignment instructions and collect responses."
    )
    try:
        send_email(
            enumerator.email,
            f"CMRG field assignment: {project_name}",
            body,
            category="assignment",
        )
    except (smtplib.SMTPException, OSError, RuntimeError, ValueError) as exc:
        logger.error(
            "Assignment email notification failed assignment_id=%s error_type=%s",
            assignment.id,
            type(exc).__name__,
        )
        return "failed"
    return "sent"


@app.post("/api/projects/{project_id}/assignments")
def create_assignment(project_id: int, payload: dict, user: User = Depends(require_project_manager), db: Session = Depends(get_db)):
    if set(payload) - {"form_id", "enumerator_id", "target_count", "due_at"}:
        raise HTTPException(422, "Assignment contains unsupported fields")
    project = db.query(Project).filter_by(id=project_id, organization_id=user.organization_id).first()
    if not project: raise HTTPException(404, "Project not found")
    try: form_id, enumerator_id = int(payload.get("form_id")), int(payload.get("enumerator_id"))
    except (TypeError, ValueError): raise HTTPException(422, "A questionnaire and enumerator are required")
    form = db.query(Form).filter_by(id=form_id, organization_id=user.organization_id, active=True).first()
    enumerator = db.query(User).filter_by(id=enumerator_id, organization_id=user.organization_id, active=True).first()
    if not form or not enumerator or enumerator.role != "enumerator": raise HTTPException(422, "Select an active questionnaire and enumerator from this workspace")
    version = db.query(FormVersion).filter_by(
        form_id=form.id, version_number=form.current_version,
    ).one()
    if form.project_id not in (None, project_id): raise HTTPException(409, "Questionnaire belongs to another project")
    if form.project_id is None: form.project_id = project_id
    row = db.query(Assignment).filter_by(organization_id=user.organization_id, project_id=project_id, form_id=form_id, enumerator_id=enumerator_id).first()
    target_count = _assignment_target_count(payload, row.target_count if row else 0)
    if row:
        row.status = "active"
        row.target_count = target_count
        if "due_at" in payload:
            row.due_at = _parse_assignment_due_at(payload["due_at"])
    else:
        row = Assignment(organization_id=user.organization_id, project_id=project_id,
                         form_id=form_id, form_version_id=version.id,
                         enumerator_id=enumerator_id, assigned_by=user.id,
                         target_count=target_count,
                         due_at=_parse_assignment_due_at(payload.get("due_at")))
        db.add(row)
    membership = db.query(ProjectMembership).filter_by(
        organization_id=user.organization_id,
        project_id=project_id,
        user_id=enumerator_id,
    ).first()
    if not membership:
        db.add(ProjectMembership(
            organization_id=user.organization_id,
            project_id=project_id,
            user_id=enumerator_id,
            added_by=user.id,
        ))
    db.flush()
    pinned_version = db.get(FormVersion, row.form_version_id) if row.form_version_id else None
    write_audit(db, user, "assignment.created", "assignment", row.id, {
        "project_id": project_id, "form_id": form_id,
        "form_version_id": row.form_version_id, "enumerator_id": enumerator_id,
    })
    db.commit(); db.refresh(row)
    notification_status = send_assignment_notification(row, project, pinned_version, enumerator)
    return {"id":row.id,"project_id":row.project_id,"form_id":row.form_id,
            "form_version_id":row.form_version_id,"enumerator_id":row.enumerator_id,
            "status":row.status,"target_count":row.target_count,
            "notification_status":notification_status,
            "form_version_number":pinned_version.version_number if pinned_version else None,
            "form_title":pinned_version.title if pinned_version else form.title,
            "project_name":project.name,
            "enumerator_name":enumerator.full_name,
            "due_at":_utc_isoformat(row.due_at),
            "instructions":row.instructions,
            "instructions_updated_at":row.instructions_updated_at.isoformat() if row.instructions_updated_at else None,
            "instructions_acknowledged_at":row.instructions_acknowledged_at.isoformat() if row.instructions_acknowledged_at else None}

@app.get("/api/assignments")
def list_assignments(user: User = Depends(current_user), db: Session = Depends(get_db)):
    if user.role == "researcher":
        raise HTTPException(403, "Field assignment access required")
    query = db.query(Assignment).filter_by(organization_id=user.organization_id)
    if user.role == "enumerator": query = query.filter_by(enumerator_id=user.id)
    elif user.role == "supervisor":
        project_ids = db.query(ProjectMembership.project_id).filter_by(
            organization_id=user.organization_id,
            user_id=user.id,
        )
        query = query.filter(Assignment.project_id.in_(project_ids))
    return [{
        "id": assignment.id,
        "project_id": assignment.project_id,
        "form_id": assignment.form_id,
        "form_version_id": assignment.form_version_id,
        "form_version_number": (
            db.get(FormVersion, assignment.form_version_id).version_number
            if assignment.form_version_id and db.get(FormVersion, assignment.form_version_id)
            else None
        ),
        "enumerator_id": assignment.enumerator_id,
        "status": assignment.status,
        "target_count": assignment.target_count,
        "due_at": _utc_isoformat(assignment.due_at),
        "instructions": assignment.instructions,
        "instructions_updated_at": assignment.instructions_updated_at.isoformat() if assignment.instructions_updated_at else None,
        "instructions_acknowledged_at": assignment.instructions_acknowledged_at.isoformat() if assignment.instructions_acknowledged_at else None,
        "project_name": db.get(Project, assignment.project_id).name if db.get(Project, assignment.project_id) else "",
        "form_title": (
            db.get(FormVersion, assignment.form_version_id).title
            if assignment.form_version_id and db.get(FormVersion, assignment.form_version_id)
            else (db.get(Form, assignment.form_id).title if db.get(Form, assignment.form_id) else "")
        ),
        "enumerator_name": db.get(User, assignment.enumerator_id).full_name if db.get(User, assignment.enumerator_id) else "",
    } for assignment in query.order_by(Assignment.created_at.desc()).limit(500).all()]

@app.patch("/api/assignments/{assignment_id}")
def update_assignment(assignment_id: int, payload: dict, user: User = Depends(require_project_manager), db: Session = Depends(get_db)):
    if not payload or set(payload) - {"status", "target_count", "instructions", "due_at"}:
        raise HTTPException(422, "Provide a valid assignment status or interview target")
    row = db.query(Assignment).filter_by(id=assignment_id, organization_id=user.organization_id).first()
    if not row: raise HTTPException(404, "Assignment not found")
    changed_fields = []
    if "instructions" in payload:
        value = payload["instructions"]
        if not isinstance(value, str) or len(value) > 2000:
            raise HTTPException(422, "Instructions must be text of 2000 characters or fewer")
        instructions = value.strip()
        if instructions != row.instructions:
            row.instructions = instructions
            row.instructions_updated_at = datetime.now(timezone.utc) if instructions else None
            row.instructions_acknowledged_at = None
            changed_fields.append("instructions")
    if "status" in payload:
        if payload["status"] not in ("active", "paused", "completed"): raise HTTPException(422, "Invalid assignment status")
        if row.status != payload["status"]:
            row.status = payload["status"]
            changed_fields.append("status")
    if "target_count" in payload:
        target_count = _assignment_target_count(payload, row.target_count)
        if row.target_count != target_count:
            row.target_count = target_count
            changed_fields.append("target_count")
    if "due_at" in payload:
        due_at = _parse_assignment_due_at(payload["due_at"])
        if row.due_at != due_at:
            row.due_at = due_at
            changed_fields.append("due_at")
    write_audit(db, user, "assignment.updated", "assignment", row.id, {
        "changed_fields": changed_fields,
        "instructions_length": len(row.instructions) if "instructions" in changed_fields else None,
        "instruction_acknowledgement_reset": "instructions" in changed_fields,
    })
    db.commit(); db.refresh(row)
    notification_status = "not_needed"
    if changed_fields:
        notification_status = send_assignment_notification(
            row,
            db.get(Project, row.project_id),
            db.get(FormVersion, row.form_version_id) if row.form_version_id else None,
            db.get(User, row.enumerator_id),
        )
    return {"id":row.id,"status":row.status,"target_count":row.target_count,
            "notification_status":notification_status,
            "due_at":_utc_isoformat(row.due_at),
            "instructions":row.instructions,
            "instructions_updated_at":row.instructions_updated_at.isoformat() if row.instructions_updated_at else None,
            "instructions_acknowledged_at":row.instructions_acknowledged_at.isoformat() if row.instructions_acknowledged_at else None}

@app.post("/api/assignments/{assignment_id}/acknowledge")
def acknowledge_assignment_instructions(
    assignment_id: int,
    user: User = Depends(current_user),
    db: Session = Depends(get_db),
):
    if user.role != "enumerator":
        raise HTTPException(403, "Only the assigned enumerator can acknowledge field instructions")
    assignment = db.query(Assignment).filter_by(
        id=assignment_id,
        organization_id=user.organization_id,
        enumerator_id=user.id,
    ).first()
    if not assignment:
        raise HTTPException(404, "Assignment not found")
    if assignment.status != "active":
        raise HTTPException(409, "Instructions can only be acknowledged for active assignments")
    if not assignment.instructions:
        raise HTTPException(409, "This assignment has no instructions to acknowledge")
    if assignment.instructions_acknowledged_at is None:
        assignment.instructions_acknowledged_at = datetime.now(timezone.utc)
        write_audit(db, user, "assignment.instructions.acknowledged", "assignment", assignment.id, {
            "instructions_updated_at": assignment.instructions_updated_at.isoformat() if assignment.instructions_updated_at else None,
        })
        db.commit()
        db.refresh(assignment)
    return {
        "id": assignment.id,
        "instructions_acknowledged_at": assignment.instructions_acknowledged_at.isoformat(),
    }

@app.post("/api/submissions")
async def submit(data: SubmissionIn, user: User = Depends(current_user), db: Session = Depends(get_db)):
    if user.role == "researcher":
        raise HTTPException(403, "Researcher accounts cannot submit field interviews")
    form = db.query(Form).filter_by(id=data.form_id, organization_id=user.organization_id, active=True).first()
    if not form: raise HTTPException(404, "Questionnaire not found in this workspace")
    if data.form_version_id is None:
        version = db.query(FormVersion).filter_by(
            form_id=form.id, version_number=form.current_version,
        ).first()
    else:
        version = db.query(FormVersion).filter_by(
            id=data.form_version_id, form_id=form.id,
        ).first()
    if not version:
        raise HTTPException(409, "Questionnaire version is unavailable; download the current form and retry")
    assignment = None
    if data.assignment_id is not None and user.role != "enumerator":
        raise HTTPException(403, "Only the assigned enumerator can submit against an assignment")
    if user.role == "enumerator":
        form_assignment_query = db.query(Assignment).filter_by(
            organization_id=user.organization_id,
            form_id=form.id,
            enumerator_id=user.id,
        )
        if data.assignment_id is not None:
            assignment = form_assignment_query.filter_by(id=data.assignment_id).first()
            if assignment is None:
                raise HTTPException(403, "This assignment is not assigned to your account")
            if assignment.form_version_id != version.id:
                raise HTTPException(409, "The submission questionnaire version does not match the pinned assignment version")
            if assignment.status != "active":
                raise HTTPException(409, "This assignment is not active and cannot receive submissions")
        else:
            matching_assignments = form_assignment_query.filter_by(
                form_version_id=version.id,
                status="active",
            ).order_by(Assignment.id).limit(2).all()
            if len(matching_assignments) == 1:
                assignment = matching_assignments[0]
            elif len(matching_assignments) > 1:
                raise HTTPException(422, "Multiple active assignments match this questionnaire; include assignment_id")
            else:
                raise HTTPException(403, "This questionnaire version is not actively assigned to your account")
    submission_project_id = assignment.project_id if assignment else form.project_id
    answer_errors = validate_submission_answers(version.schema, data.answers)
    if answer_errors:
        raise HTTPException(422, detail={"message": "Answers do not match this questionnaire.", "errors": answer_errors})
    if data.idempotency_key:
        idempotent = db.query(Submission).filter_by(
            organization_id=user.organization_id,
            idempotency_key=data.idempotency_key,
        ).first()
        if idempotent:
            return {
                "id": idempotent.id,
                "form_version_id": idempotent.form_version_id,
                "assignment_id": idempotent.assignment_id,
                "project_id": idempotent.project_id,
                "duplicate": True,
                "sync_status": "already_received",
            }
    existing = db.query(Submission).filter_by(
        organization_id=user.organization_id,
        instance_id=data.instance_id,
    ).first()
    if existing:
        if (existing.enumerator_id == user.id and existing.form_id == data.form_id
                and existing.form_version_id == version.id and existing.answers == data.answers
                and existing.assignment_id == (assignment.id if assignment else None)):
            return {"id": existing.id, "form_version_id": existing.form_version_id,
                    "assignment_id": existing.assignment_id,
                    "project_id": submission_project_id,
                    "duplicate": True, "sync_status": "already_received",
                    "geofence_verified": existing.geofence_verified,
                    "location_verification": "client_reported_server_checked",
                    "quality_flags": existing.quality_flags or []}
        raise HTTPException(409, "This instance ID is already in use by another or changed interview")
    media_ids = collect_media_asset_ids(version.schema, data.answers)
    media_assets = []
    if media_ids:
        media_assets = db.query(MediaAsset).filter(MediaAsset.id.in_(media_ids)).with_for_update().all()
        if len(media_assets) != len(media_ids) or any(
            asset.organization_id != user.organization_id or asset.uploader_id != user.id
            for asset in media_assets
        ):
            raise HTTPException(403, "One or more media answers are unavailable to this account")
        if any(asset.submission_id is not None for asset in media_assets):
            raise HTTPException(409, "One or more media assets are already linked to a submission")
    verified, distance, flags = True, None, []
    if data.duration_seconds < 10: flags.append("short_interview_duration")
    if data.duration_seconds > 4 * 60 * 60: flags.append("unusually_long_interview")
    if (
        data.device_started_at is not None
        and data.device_finished_at is not None
        and data.device_finished_at < data.device_started_at
    ):
        flags.append("device_timestamp_order_inconsistent")
    if (
        data.active_duration_seconds is not None
        and data.elapsed_duration_seconds is not None
        and data.active_duration_seconds > data.elapsed_duration_seconds
    ):
        flags.append("active_duration_exceeds_elapsed")
    observed_pause_count = sum(
        event.event_type in ("interview_paused", "app_backgrounded")
        for event in data.timing_events
    )
    if data.timing_events and data.pause_count != observed_pause_count:
        flags.append("pause_count_mismatch")
    answer_hash = hashlib.sha256(json.dumps(data.answers, sort_keys=True, default=str).encode()).hexdigest()
    recent = db.query(Submission).filter(Submission.organization_id == user.organization_id, Submission.enumerator_id == user.id, Submission.submitted_at >= datetime.now(timezone.utc) - timedelta(minutes=10)).order_by(Submission.submitted_at.desc()).limit(20).all()
    if any(hashlib.sha256(json.dumps(x.answers, sort_keys=True, default=str).encode()).hexdigest() == answer_hash for x in recent): flags.append("repeated_answer_pattern")
    if recent and (datetime.now(timezone.utc) - (recent[0].submitted_at.replace(tzinfo=timezone.utc) if recent[0].submitted_at.tzinfo is None else recent[0].submitted_at)).total_seconds() < 30: flags.append("rapid_consecutive_submission")
    if data.gps_accuracy is not None and data.gps_accuracy > settings.gps_max_accuracy_meters:
        flags.append("gps_accuracy_over_policy_limit")
    if data.latitude is not None or data.longitude is not None:
        flags.append("client_location_unattested")
    if form.geofence_enabled:
        if form.target_lat is None or form.target_lon is None or form.radius_m <= 0:
            raise HTTPException(500, "Geofence configuration is invalid; contact an administrator")
        decision = check_circular_geofence(
            target_lat=form.target_lat,
            target_lon=form.target_lon,
            radius_m=form.radius_m,
            latitude=data.latitude,
            longitude=data.longitude,
            accuracy_m=data.gps_accuracy,
            captured_at=data.gps_captured_at,
            max_accuracy_m=settings.gps_max_accuracy_meters,
            max_age_seconds=settings.gps_max_age_seconds,
        )
        if not decision.accepted:
            details = {
                "form_id": form.id,
                "form_version_id": version.id,
                "project_id": form.project_id,
                "instance_id": data.instance_id,
                "reason": decision.reason,
                "latitude": data.latitude,
                "longitude": data.longitude,
                "gps_accuracy": data.gps_accuracy,
                "gps_captured_at": data.gps_captured_at.isoformat() if data.gps_captured_at else None,
                "distance_m": decision.distance_m,
                "radius_m": form.radius_m,
            }
            write_audit(db, user, "submission.geofence_rejected", "form", form.id, details)
            db.commit()
            await broadcast(user.organization_id, {
                "type": "verification",
                "status": "rejected",
                "reason": decision.reason,
                "enumerator": user.full_name,
                "form": version.title,
                "instance_id": data.instance_id,
            })
            messages = {
                "gps_missing": "A GPS position is required for this geofenced questionnaire.",
                "gps_accuracy_missing": "GPS accuracy is unavailable. Refresh your location and try again.",
                "gps_accuracy_exceeded": f"GPS accuracy must be {settings.gps_max_accuracy_meters:g} metres or better.",
                "gps_timestamp_missing_or_invalid": "The GPS capture time is missing or invalid. Refresh your location and try again.",
                "gps_timestamp_in_future": "The GPS device time is ahead of server time. Check the device clock and try again.",
                "geofence_breach": "This interview is outside the authorised geofence. The submission was not accepted.",
            }
            message = messages.get(decision.reason or "")
            if message is None:
                raise RuntimeError(f"Rejected geofence decision has no message: {decision.reason}")
            raise HTTPException(403, message)
        if decision.reason:
            flags.append(decision.reason)
            verified = False
        distance = decision.distance_m
    project = db.query(Project).filter_by(
        id=form.project_id, organization_id=user.organization_id,
    ).first() if form.project_id is not None else None
    if project and project.boundary_enforced:
        captured_at = data.gps_captured_at
        if captured_at is not None:
            captured_at = captured_at.replace(tzinfo=timezone.utc) if captured_at.tzinfo is None else captured_at.astimezone(timezone.utc)
        now = datetime.now(timezone.utc)
        rejection_reason = None
        if not project.boundary_geojson:
            raise HTTPException(500, "The enforced project boundary is missing; contact an administrator")
        if data.latitude is None or data.longitude is None or data.gps_accuracy is None or captured_at is None:
            rejection_reason = "gps_missing"
        elif data.gps_accuracy > settings.gps_max_accuracy_meters:
            rejection_reason = "gps_accuracy_exceeded"
        elif captured_at > now + timedelta(seconds=30):
            rejection_reason = "gps_timestamp_in_future"
        elif now - captured_at > timedelta(seconds=settings.gps_max_age_seconds):
            rejection_reason = "gps_timestamp_stale"
        elif not point_in_geojson_boundary(
            data.longitude,
            data.latitude,
            project.boundary_geojson,
        ):
            rejection_reason = "project_boundary_breach"
        if rejection_reason:
            write_audit(db, user, "submission.project_boundary_rejected", "project", project.id, {
                "form_id": form.id,
                "form_version_id": version.id,
                "instance_id": data.instance_id,
                "reason": rejection_reason,
                "latitude": data.latitude,
                "longitude": data.longitude,
                "gps_accuracy": data.gps_accuracy,
                "gps_captured_at": captured_at.isoformat() if captured_at else None,
            })
            db.commit()
            await broadcast(user.organization_id, {
                "type": "verification",
                "status": "rejected",
                "reason": rejection_reason,
                "enumerator": user.full_name,
                "form": version.title,
                "instance_id": data.instance_id,
            })
            messages = {
                "gps_missing": "A fresh GPS position with accuracy is required for this project boundary.",
                "gps_accuracy_exceeded": f"GPS accuracy must be {settings.gps_max_accuracy_meters:g} metres or better.",
                "gps_timestamp_in_future": "The GPS device time is ahead of server time. Check the device clock and try again.",
                "gps_timestamp_stale": "Refresh the GPS position before submitting this interview.",
                "project_boundary_breach": "This interview is outside the authorised project boundary.",
            }
            raise HTTPException(403, messages[rejection_reason])
    row = Submission(organization_id=user.organization_id, form_id=form.id,
                     project_id=submission_project_id,
                     form_version_id=version.id,
                     assignment_id=assignment.id if assignment else None,
                     enumerator_id=user.id,
                     idempotency_key=data.idempotency_key,
                     server_received_at=datetime.now(timezone.utc),
                     instance_id=data.instance_id, answers=data.answers, latitude=data.latitude,
                     longitude=data.longitude, gps_accuracy=data.gps_accuracy,
                     gps_captured_at=data.gps_captured_at,
                     duration_seconds=(
                         data.active_duration_seconds
                         if data.active_duration_seconds is not None
                         else data.duration_seconds
                     ),
                     device_started_at=data.device_started_at,
                     device_finished_at=data.device_finished_at,
                     device_submitted_at=data.device_submitted_at,
                     elapsed_duration_seconds=data.elapsed_duration_seconds,
                     active_duration_seconds=data.active_duration_seconds,
                     pause_count=observed_pause_count if data.timing_events else data.pause_count,
                     timing_events=[
                         event.model_dump(mode="json")
                         for event in data.timing_events
                     ] or None,
                     geofence_verified=verified,
                     distance_from_target_m=distance, quality_flags=flags)
    db.add(row); db.flush()
    for asset in media_assets:
        asset.submission_id = row.id
    write_audit(db, user, "submission.created", "submission", row.id, {
        "form_id": form.id,
        "form_version_id": version.id,
        "form_version_number": version.version_number,
        "assignment_id": row.assignment_id,
        "instance_id": data.instance_id,
        "gps_captured_at": data.gps_captured_at.isoformat() if data.gps_captured_at else None,
        "distance_m": distance,
        "geofence_verified": verified,
        "quality_flags": flags,
    })
    db.commit(); db.refresh(row)
    await broadcast(user.organization_id, {"type": "submission", "id": row.id, "verified": verified,
        "distance_m": distance, "quality_flags": flags, "enumerator": user.full_name,
        "form": version.title, "form_version_id": version.id})
    return {"id": row.id, "form_version_id": version.id, "assignment_id": row.assignment_id,
            "project_id": submission_project_id,
            "geofence_verified": verified, "distance_from_target_m": distance,
            "location_verification": "client_reported_server_checked",
            "quality_flags": flags}

def _location_matches(
    ping: LocationPing,
    *,
    latitude: float,
    longitude: float,
    accuracy: float | None,
    battery: int | None,
    captured_at: datetime,
    assignment_id: int | None,
) -> bool:
    stored_at = ping.captured_at
    if stored_at is not None:
        stored_at = stored_at.replace(tzinfo=timezone.utc) if stored_at.tzinfo is None else stored_at.astimezone(timezone.utc)
    return (
        ping.latitude == latitude
        and ping.longitude == longitude
        and ping.accuracy == accuracy
        and ping.battery == battery
        and stored_at == captured_at
        and ping.assignment_id == assignment_id
    )


@app.post("/api/location")
async def location(data: LocationIn, user: User = Depends(current_user), db: Session = Depends(get_db)):
    if user.role != "enumerator":
        raise HTTPException(403, "Location sharing is available to enumerator accounts only")
    if not user.tracking_enabled:
        return {"ok": False, "tracking_enabled": False, "message": "Location sharing is paused for this account"}
    received_at = datetime.now(timezone.utc)
    captured_at = data.captured_at.astimezone(timezone.utc) if data.captured_at else received_at
    if captured_at > received_at + timedelta(seconds=30):
        raise HTTPException(422, "Location timestamp is too far in the future")
    if captured_at < received_at - timedelta(minutes=10):
        raise HTTPException(422, "Older locations must use the offline history sync endpoint")
    if data.assignment_id is not None:
        assignment = db.query(Assignment).filter_by(
            id=data.assignment_id,
            organization_id=user.organization_id,
            enumerator_id=user.id,
        ).first()
        if not assignment:
            raise HTTPException(404, "Assignment not found for this enumerator")
    if data.client_id:
        existing = db.query(LocationPing).filter_by(
            user_id=user.id, client_id=data.client_id,
        ).first()
        if existing:
            if not _location_matches(
                existing,
                latitude=data.latitude,
                longitude=data.longitude,
                accuracy=data.accuracy,
                battery=data.battery,
                captured_at=captured_at,
                assignment_id=data.assignment_id,
            ):
                raise HTTPException(409, "Location ID was already used for different data")
            return {
                "ok": True,
                "duplicate": True,
                "recorded_at": _iso_timestamp(existing.recorded_at),
                "captured_at": _iso_timestamp(existing.captured_at),
            }
    ping = LocationPing(
        organization_id=user.organization_id,
        user_id=user.id,
        assignment_id=data.assignment_id,
        latitude=data.latitude,
        longitude=data.longitude,
        accuracy=data.accuracy,
        battery=data.battery,
        online=True,
        recorded_at=received_at,
        captured_at=captured_at,
        received_at=received_at,
        client_id=data.client_id,
        capture_source="live",
    )
    db.add(ping)
    try:
        db.commit()
    except IntegrityError:
        db.rollback()
        if data.client_id:
            existing = db.query(LocationPing).filter_by(
                user_id=user.id, client_id=data.client_id,
            ).first()
            if (
                existing
                and _location_matches(
                    existing,
                    latitude=data.latitude,
                    longitude=data.longitude,
                    accuracy=data.accuracy,
                    battery=data.battery,
                    captured_at=captured_at,
                    assignment_id=data.assignment_id,
                )
            ):
                return {
                    "ok": True,
                    "duplicate": True,
                    "recorded_at": _iso_timestamp(existing.recorded_at),
                    "captured_at": _iso_timestamp(existing.captured_at),
                }
        raise HTTPException(409, "Location could not be stored idempotently")
    await broadcast(user.organization_id, {"type": "location", "user_id": user.id, "name": user.full_name,
        "latitude": data.latitude, "longitude": data.longitude, "accuracy": data.accuracy,
        "battery": data.battery, "online": True, "recorded_at": captured_at.isoformat(),
        "received_at": received_at.isoformat(), "age_seconds": 0,
        "assignment_id": data.assignment_id,
        "tracking_status": "live", "sync_status": "synchronized", "role": user.role})
    return {"ok": True, "duplicate": False, "recorded_at": received_at.isoformat(),
            "captured_at": captured_at.isoformat()}


@app.post("/api/location/sync")
async def sync_location_history(
    data: LocationHistorySyncIn,
    user: User = Depends(current_user),
    db: Session = Depends(get_db),
):
    if user.role != "enumerator":
        raise HTTPException(403, "Location history sync is available to enumerator accounts only")
    if not user.tracking_enabled:
        return {
            "ok": False,
            "tracking_enabled": False,
            "accepted": 0,
            "duplicates": 0,
            "message": "Location sharing is paused for this account",
        }

    received_at = datetime.now(timezone.utc)
    inserted: list[LocationPing] = []
    duplicate_count = 0
    try:
        for point in data.points:
            captured_at = point.captured_at.astimezone(timezone.utc)
            if captured_at > received_at + timedelta(seconds=30):
                raise HTTPException(422, f"Location {point.client_id} has a future timestamp")
            if captured_at < received_at - timedelta(days=30):
                raise HTTPException(422, f"Location {point.client_id} is older than the 30-day sync window")
            if point.assignment_id is not None:
                assignment = db.query(Assignment).filter_by(
                    id=point.assignment_id,
                    organization_id=user.organization_id,
                    enumerator_id=user.id,
                ).first()
                if not assignment:
                    raise HTTPException(404, f"Assignment for location {point.client_id} was not found")
            existing = db.query(LocationPing).filter_by(
                user_id=user.id, client_id=point.client_id,
            ).first()
            if existing:
                if not _location_matches(
                    existing,
                    latitude=point.latitude,
                    longitude=point.longitude,
                    accuracy=point.accuracy,
                    battery=point.battery,
                    captured_at=captured_at,
                    assignment_id=point.assignment_id,
                ):
                    raise HTTPException(409, f"Location ID {point.client_id} was already used for different data")
                duplicate_count += 1
                continue
            ping = LocationPing(
                organization_id=user.organization_id,
                user_id=user.id,
                assignment_id=point.assignment_id,
                latitude=point.latitude,
                longitude=point.longitude,
                accuracy=point.accuracy,
                battery=point.battery,
                online=False,
                recorded_at=captured_at,
                captured_at=captured_at,
                received_at=received_at,
                client_id=point.client_id,
                capture_source="offline_sync",
            )
            db.add(ping)
            db.flush()
            inserted.append(ping)
        db.commit()
    except HTTPException:
        db.rollback()
        raise
    except IntegrityError:
        db.rollback()
        raise HTTPException(409, "Location history conflicted with another synchronization request")

    latest = max(
        inserted,
        key=lambda ping: ping.captured_at or ping.recorded_at,
        default=None,
    )
    if latest:
        status, age_seconds = _location_status(latest, received_at)
        await broadcast(
            user.organization_id,
            {
                "type": "location",
                "user_id": user.id,
                "name": user.full_name,
                "latitude": latest.latitude,
                "longitude": latest.longitude,
                "accuracy": latest.accuracy,
                "battery": latest.battery,
                "online": False,
                "recorded_at": _location_captured_at(latest).isoformat(),
                "received_at": received_at.isoformat(),
                "age_seconds": age_seconds,
                "assignment_id": latest.assignment_id,
                "tracking_status": status,
                "sync_status": "synchronized",
                "role": user.role,
            },
        )
    return {
        "ok": True,
        "tracking_enabled": True,
        "accepted": len(inserted),
        "duplicates": duplicate_count,
        "received_at": received_at.isoformat(),
    }

async def disconnect_user_sockets(org_id: int, user_id: int):
    for ws in list(sockets.get(org_id, set())):
        if socket_users.get(ws) == user_id:
            await ws.close(code=1008)


async def broadcast(org_id: int, payload: dict):
    stale = []
    recipients = list(sockets.get(org_id, set()))
    user_ids = {socket_users.get(ws) for ws in recipients}
    user_ids.discard(None)
    with SessionLocal() as db:
        users_by_id = {
            user.id: user for user in db.query(User).filter(
                User.id.in_(user_ids),
                User.organization_id == org_id,
                User.active.is_(True),
            ).all()
        } if user_ids else {}
        live_roles = {
            "supervisor", "research_manager", "situation_room_officer",
            "org_admin", "platform_admin", "super_admin",
        }
        for ws in recipients:
            recipient = users_by_id.get(socket_users.get(ws))
            if not recipient:
                stale.append(ws)
                continue
            if payload.get("type") in {"messenger_message", "messenger_read"}:
                thread_id = payload.get("thread_id")
                thread = db.get(MessengerThread, thread_id) if isinstance(thread_id, int) else None
                if not thread or not _messenger_thread_access(thread, recipient, db):
                    continue
            else:
                if recipient.role not in live_roles:
                    continue
                if recipient.role == "supervisor" and not _supervisor_assignment_access(
                    recipient,
                    payload.get("assignment_id"),
                    db,
                ):
                    continue
            try:
                await ws.send_json(payload)
            except Exception:
                stale.append(ws)
    for ws in stale: sockets.get(org_id, set()).discard(ws)
    for ws in stale: socket_users.pop(ws, None)

@app.websocket("/api/live/{org_id}")
async def live(websocket: WebSocket, org_id: int):
    await websocket.close(code=1008, reason="Live chat and video channels are not enabled")
    return
    from jose import jwt
    db = next(get_db())
    try:
        protocols = websocket.scope.get("subprotocols", [])
        token = protocols[1] if len(protocols) == 2 and protocols[0] == "cmrg-auth" else None
        token = token or websocket.cookies.get("cmrg_session")
        origin = websocket.headers.get("origin")
        trusted_origins = trusted_origin_values()
        if origin:
            normalized_origin = normalize_trusted_origin(origin)
            if normalized_origin not in trusted_origins:
                logger.warning("Live WebSocket rejected untrusted Origin: %r", origin)
                await close_live_socket(websocket)
                return
        elif token is None or protocols[0:1] != ["cmrg-auth"]:
            await close_live_socket(websocket)
            return
        if not token:
            await close_live_socket(websocket)
            return
        payload = jwt.decode(token, settings.secret_key, algorithms=["HS256"])
        user = db.get(User, int(payload["sub"]))
        token_version = payload.get("ver", 0)
        if (not user or not user.active or user.organization_id != org_id
                or type(token_version) is not int or token_version != user.token_version
                or user.role not in ("enumerator", "supervisor", "research_manager", "situation_room_officer", "org_admin", "platform_admin", "super_admin")):
            logger.warning(
                "Live WebSocket authorization rejected (user_id=%s, organization_matches=%s, role=%s, token_version=%r, stored_token_version=%r)",
                payload.get("sub"), bool(user and user.organization_id == org_id),
                user.role if user else None,
                token_version, user.token_version if user else None,
            )
            await close_live_socket(websocket)
            return
        access_decision = country_access_decision(websocket, user, db)
        if not access_decision.allowed:
            record_country_access_denial(db, user, access_decision)
            logger.warning(
                "Live WebSocket country access rejected (user_id=%s organization_id=%s reason=%s)",
                user.id, org_id, access_decision.reason,
            )
            await close_live_socket(websocket)
            return
        audit_country_access_bypass(db, user)
        if access_decision.reason == "verified_account_exception":
            audit_country_access_exception_use(db, user)
        await websocket.accept(
            subprotocol="cmrg-auth" if protocols[:1] == ["cmrg-auth"] else None,
        )
        sockets.setdefault(org_id, set()).add(websocket)
        socket_users[websocket] = user.id
        latest = {}
        ping_query = db.query(LocationPing).filter_by(organization_id=org_id)
        if user.role == "supervisor":
            ping_query = ping_query.filter(
                LocationPing.assignment_id.in_(
                    _supervisor_assignment_ids(user, db, active_only=True),
                ),
            )
        elif user.role == "enumerator":
            ping_query = ping_query.filter(LocationPing.user_id == user.id)
        pings = ping_query.order_by(
            func.coalesce(LocationPing.captured_at, LocationPing.recorded_at).desc(),
            LocationPing.id.desc(),
        ).limit(500).all()
        for p in pings:
            if p.user_id not in latest:
                person = db.get(User, p.user_id)
                if not person or person.organization_id != org_id:
                    continue
                status, age_seconds = _location_status(p, datetime.now(timezone.utc))
                latest[p.user_id] = {"type": "location", "user_id": p.user_id,
                    "assignment_id": p.assignment_id,
                    "name": person.full_name if person else "Enumerator", "latitude": p.latitude,
                    "longitude": p.longitude, "accuracy": p.accuracy, "battery": p.battery, "online": p.online,
                    "recorded_at": _location_captured_at(p).isoformat(),
                    "received_at": _iso_timestamp(p.received_at or p.recorded_at),
                    "capture_source": p.capture_source,
                    "sync_status": "synchronized", "age_seconds": age_seconds,
                    "tracking_status": status,
                    "role": person.role if person else "enumerator"}
        for item in latest.values(): await websocket.send_json(item)
        last_auth_check = time.monotonic()
        while True:
            try:
                await asyncio.wait_for(websocket.receive_text(), timeout=LIVE_AUTH_RECHECK_INTERVAL_SECONDS)
            except asyncio.TimeoutError:
                pass
            if time.monotonic() - last_auth_check >= LIVE_AUTH_RECHECK_INTERVAL_SECONDS:
                db.expire_all()
                current_user_record = db.get(User, user.id)
                if (not current_user_record or not current_user_record.active
                        or current_user_record.organization_id != org_id
                        or current_user_record.token_version != token_version
                        or current_user_record.role not in ("enumerator", "supervisor", "research_manager", "situation_room_officer", "org_admin", "platform_admin", "super_admin")):
                    await close_live_socket(websocket)
                    return
                access_decision = country_access_decision(websocket, current_user_record, db)
                if not access_decision.allowed:
                    record_country_access_denial(db, current_user_record, access_decision)
                    await close_live_socket(websocket)
                    return
                audit_country_access_bypass(db, current_user_record)
                if access_decision.reason == "verified_account_exception":
                    audit_country_access_exception_use(db, current_user_record)
                last_auth_check = time.monotonic()
    except WebSocketDisconnect:
        pass
    except Exception as exc:
        logger.exception("Live WebSocket failed (%s)", type(exc).__name__)
        await close_live_socket(websocket)
    finally:
        sockets.get(org_id, set()).discard(websocket)
        socket_users.pop(websocket, None)
        db.close()

async def close_live_socket(websocket: WebSocket):
    if websocket.application_state in (WebSocketState.CONNECTING, WebSocketState.CONNECTED):
        await websocket.close(code=1008)

def _location_captured_at(ping: LocationPing) -> datetime:
    value = ping.captured_at or ping.recorded_at
    return value.replace(tzinfo=timezone.utc) if value.tzinfo is None else value.astimezone(timezone.utc)


def _location_status(ping: LocationPing, now: datetime) -> tuple[str, int]:
    age_seconds = max(0, int((now - _location_captured_at(ping)).total_seconds()))
    if ping.capture_source == "offline_sync" and age_seconds <= LOCATION_STALE_AFTER_SECONDS:
        return "synchronized", age_seconds
    if age_seconds <= LOCATION_STALE_AFTER_SECONDS:
        return "live", age_seconds
    if age_seconds <= 300:
        return "stale", age_seconds
    return "offline", age_seconds


def _location_payload(ping: LocationPing, person: User, now: datetime) -> dict:
    status, age_seconds = _location_status(ping, now)
    return {
        "user_id": person.id,
        "name": person.full_name,
        "latitude": ping.latitude,
        "longitude": ping.longitude,
        "accuracy": ping.accuracy,
        "battery": ping.battery,
        "online": ping.online,
        "recorded_at": _location_captured_at(ping).isoformat(),
        "received_at": _iso_timestamp(ping.received_at or ping.recorded_at),
        "capture_source": ping.capture_source,
        "sync_status": "synchronized",
        "age_seconds": age_seconds,
        "tracking_status": status,
    }


def _latest_location_rows(
    db: Session,
    organization_id: int,
    assignment_ids=None,
) -> list[LocationPing]:
    ranked = db.query(
        LocationPing.id.label("ping_id"),
        func.row_number().over(
            partition_by=LocationPing.user_id,
            order_by=(
                func.coalesce(LocationPing.captured_at, LocationPing.recorded_at).desc(),
                LocationPing.id.desc(),
            ),
        ).label("position"),
    ).filter(
        LocationPing.organization_id == organization_id,
    )
    if assignment_ids is not None:
        ranked = ranked.filter(LocationPing.assignment_id.in_(assignment_ids))
    ranked = ranked.subquery()
    return db.query(LocationPing).join(
        ranked, LocationPing.id == ranked.c.ping_id,
    ).filter(ranked.c.position == 1).all()


@app.get("/api/situation-room")
def situation_room(user: User = Depends(require_supervisor), db: Session = Depends(get_db)):
    now = datetime.now(timezone.utc)
    latest = []
    assignment_ids = (
        _supervisor_assignment_ids(user, db, active_only=True)
        if user.role == "supervisor" else None
    )
    for ping in _latest_location_rows(db, user.organization_id, assignment_ids):
        person = db.get(User, ping.user_id)
        if person and person.organization_id == user.organization_id:
            latest.append(_location_payload(ping, person, now))
    return latest


@app.get("/api/situation-room/enumerators/{enumerator_id}")
def situation_room_enumerator_detail(
    enumerator_id: int,
    project_id: int | None = None,
    user: User = Depends(require_supervisor),
    db: Session = Depends(get_db),
):
    enumerator = db.query(User).filter_by(
        id=enumerator_id,
        organization_id=user.organization_id,
        role="enumerator",
        active=True,
    ).first()
    if not enumerator:
        raise HTTPException(404, "Enumerator not found")

    assignment_query = db.query(Assignment).filter_by(
        organization_id=user.organization_id,
        enumerator_id=enumerator_id,
    )
    if project_id is not None:
        project = db.query(Project).filter_by(
            id=project_id,
            organization_id=user.organization_id,
        ).first()
        if not project or not _project_data_access(project, user, db):
            raise HTTPException(404, "Project not found")
        assignment_query = assignment_query.filter_by(project_id=project_id)
    elif user.role == "supervisor":
        assignment_query = assignment_query.filter(
            Assignment.project_id.in_(_supervisor_project_ids(user, db)),
        )

    assignments = assignment_query.order_by(
        Assignment.status.asc(),
        Assignment.created_at.desc(),
    ).all()
    if not assignments:
        raise HTTPException(404, "No authorized assignment found")
    if user.role == "supervisor":
        authorized_ids = set(_supervisor_enumerator_ids(user, db, active_only=True))
        if enumerator_id not in authorized_ids:
            raise HTTPException(403, "Enumerator is outside your supervision scope")

    assignment_ids = [assignment.id for assignment in assignments]
    project_ids = {assignment.project_id for assignment in assignments}
    projects_by_id = {
        project.id: project
        for project in db.query(Project).filter(
            Project.organization_id == user.organization_id,
            Project.id.in_(project_ids),
        ).all()
    }

    now = datetime.now(timezone.utc)
    latest_ping = db.query(LocationPing).filter(
        LocationPing.organization_id == user.organization_id,
        LocationPing.user_id == enumerator_id,
        or_(
            LocationPing.assignment_id.is_(None),
            LocationPing.assignment_id.in_(assignment_ids),
        ),
    ).order_by(
        func.coalesce(LocationPing.captured_at, LocationPing.recorded_at).desc(),
        LocationPing.id.desc(),
    ).first()
    location = (
        _location_payload(latest_ping, enumerator, now)
        if latest_ping else None
    )

    submission_query = scope_submission_query(
        db.query(Submission).filter(
            Submission.organization_id == user.organization_id,
            Submission.enumerator_id == enumerator_id,
        ),
        user,
        db,
    )
    submission_query = submission_query.filter(
        or_(
            Submission.assignment_id.in_(assignment_ids),
            and_(
                Submission.assignment_id.is_(None),
                Submission.project_id.in_(project_ids),
            ),
        )
    )
    submissions = submission_query.order_by(
        Submission.submitted_at.desc(),
        Submission.id.desc(),
    ).limit(20).all()
    submission_ids = [submission.id for submission in submissions]
    media_assets = db.query(MediaAsset).filter(
        MediaAsset.organization_id == user.organization_id,
        MediaAsset.submission_id.in_(submission_ids),
    ).order_by(MediaAsset.created_at.desc()).all() if submission_ids else []

    active_assignment_ids = [
        assignment.id for assignment in assignments
        if assignment.status == "active"
    ]
    pending_submissions = submission_query.filter(
        or_(
            Submission.review_status == "pending",
            Submission.review_status.is_(None),
            Submission.review_status == "needs_correction",
        ),
    ).count()
    flagged_submissions = submission_query.filter(
        func.json_array_length(Submission.quality_flags) > 0,
    ).count()
    completed_submissions = submission_query.filter(
        Submission.review_status == "approved",
    ).count()

    assignment_rows = []
    for assignment in assignments:
        project = projects_by_id.get(assignment.project_id)
        assigned_by = db.get(User, assignment.assigned_by)
        form = db.get(Form, assignment.form_id)
        assignment_rows.append({
            "id": assignment.id,
            "project_id": assignment.project_id,
            "project_name": project.name if project else "Unassigned",
            "form_id": assignment.form_id,
            "form_title": form.title if form else "Questionnaire",
            "status": assignment.status,
            "target_count": assignment.target_count,
            "due_at": _iso_timestamp(assignment.due_at),
            "instructions": assignment.instructions,
            "acknowledged_at": _iso_timestamp(assignment.instructions_acknowledged_at),
            "assigned_by": assigned_by.full_name if assigned_by else None,
            "created_at": _iso_timestamp(assignment.created_at),
        })

    evidence_rows = [{
        "id": media.id,
        "submission_id": media.submission_id,
        "name": media.original_name,
        "content_type": media.content_type,
        "size_bytes": media.size_bytes,
        "sha256": media.sha256,
        "uploaded_at": _iso_timestamp(media.created_at),
        "audio_review_status": media.audio_review_status,
    } for media in media_assets[:20]]

    write_audit(
        db,
        user,
        "situation_room.enumerator_inspected",
        "enumerator",
        enumerator_id,
        {"project_id": project_id, "assignment_count": len(assignments)},
    )
    db.commit()
    return {
        "generated_at": now.isoformat(),
        "enumerator": {
            "id": enumerator.id,
            "name": enumerator.full_name,
            "email": enumerator.email,
            "phone": enumerator.phone,
            "tracking_enabled": enumerator.tracking_enabled,
            "tracking_status": (
                "tracking_paused" if not enumerator.tracking_enabled
                else (location["tracking_status"] if location else "no_location")
            ),
            "location": location,
        },
        "assignments": assignment_rows,
        "active_assignment_count": len(active_assignment_ids),
        "submission_activity": {
            "total": submission_query.count(),
            "completed": completed_submissions,
            "pending": pending_submissions,
            "flagged": flagged_submissions,
        },
        "recent_submissions": [{
            "id": submission.id,
            "instance_id": submission.instance_id,
            "project_id": submission.project_id,
            "assignment_id": submission.assignment_id,
            "form_id": submission.form_id,
            "review_status": submission.review_status or "pending",
            "quality_flags": submission.quality_flags or [],
            "submitted_at": _iso_timestamp(submission.submitted_at),
            "latitude": submission.latitude,
            "longitude": submission.longitude,
            "gps_accuracy": submission.gps_accuracy,
            "geofence_verified": submission.geofence_verified,
        } for submission in submissions],
        "evidence": evidence_rows,
    }

@app.get("/api/situation-room/dashboard")
def situation_room_dashboard(user: User = Depends(require_supervisor), db: Session = Depends(get_db)):
    organization_id = user.organization_id
    now = datetime.now(timezone.utc)
    assignment_ids = (
        _supervisor_assignment_ids(user, db, active_only=True)
        if user.role == "supervisor" else None
    )
    enumerator_query = db.query(User).filter_by(
        organization_id=organization_id, role="enumerator", active=True,
    )
    if user.role == "supervisor":
        enumerator_query = enumerator_query.filter(
            User.id.in_(_supervisor_enumerator_ids(user, db, active_only=True)),
        )
    enumerators = enumerator_query.order_by(User.full_name).all()

    latest_pings = _latest_location_rows(db, organization_id, assignment_ids)
    pings_by_user = {ping.user_id: ping for ping in latest_pings}
    location_rows = []
    for person in enumerators:
        ping = pings_by_user.get(person.id)
        location_data = None
        if ping:
            location_data = _location_payload(ping, person, now)
        status = "tracking_paused" if not person.tracking_enabled else (
            location_data["tracking_status"] if location_data else "no_location"
        )
        location_rows.append({
            "user_id": person.id, "name": person.full_name,
            "tracking_enabled": person.tracking_enabled, "tracking_status": status,
            "latitude": location_data["latitude"] if location_data else None,
            "longitude": location_data["longitude"] if location_data else None,
            "accuracy": location_data["accuracy"] if location_data else None,
            "battery": location_data["battery"] if location_data else None,
            "recorded_at": location_data["recorded_at"] if location_data else None,
            "received_at": location_data["received_at"] if location_data else None,
            "capture_source": location_data["capture_source"] if location_data else None,
            "sync_status": location_data["sync_status"] if location_data else None,
            "online": location_data["online"] if location_data else False,
            "age_seconds": location_data["age_seconds"] if location_data else None,
        })

    submission_query = scope_submission_query(
        db.query(Submission).filter_by(organization_id=organization_id),
        user,
        db,
    )
    total_received = submission_query.count()
    gps_captured = submission_query.filter(
        Submission.latitude.is_not(None), Submission.longitude.is_not(None),
    ).count()
    today_start = datetime.combine(
        now.date(), datetime.min.time(), tzinfo=timezone.utc,
    )
    today_submission_query = submission_query.filter(
        Submission.submitted_at >= today_start,
    )
    interviews_today = today_submission_query.count()
    active_project_query = db.query(Project).filter_by(
        organization_id=organization_id,
        status="active",
    )
    if user.role == "supervisor":
        active_project_query = active_project_query.filter(
            Project.id.in_(_supervisor_project_ids(user, db)),
        )
    active_projects = active_project_query.count()
    geofence_submission_query = scope_submission_query(
        db.query(Submission).join(Form, Form.id == Submission.form_id).filter(
            Submission.organization_id == organization_id,
            Form.geofence_enabled.is_(True),
        ),
        user,
        db,
    )
    geofence_checks = geofence_submission_query.count()
    geofence_passed = geofence_submission_query.filter(
        Submission.geofence_verified.is_(True),
    ).count()
    flagged = submission_query.filter(
        func.json_array_length(Submission.quality_flags) > 0,
    ).count()
    pending_review = submission_query.filter(
        or_(Submission.review_status == "pending", Submission.review_status.is_(None)),
    ).count()
    audio_uploaded = db.query(MediaAsset).filter_by(
        organization_id=organization_id,
    ).filter(
        MediaAsset.submission_id.in_(submission_query.with_entities(Submission.id)),
        MediaAsset.content_type.like("audio/%"),
    ).count()
    start_day = now.date() - timedelta(days=13)
    date_bucket = func.date(Submission.submitted_at)
    daily_query = scope_submission_query(
        db.query(Submission).filter(
            Submission.organization_id == organization_id,
            Submission.submitted_at >= datetime.combine(
                start_day, datetime.min.time(), tzinfo=timezone.utc,
            ),
        ),
        user,
        db,
    )
    daily_rows = daily_query.with_entities(
        date_bucket.label("day"), func.count(Submission.id),
    ).group_by(date_bucket).all()
    daily_counts = {str(day): int(count) for day, count in daily_rows}
    daily_received = [
        {
            "date": (start_day + timedelta(days=day_offset)).isoformat(),
            "count": daily_counts.get(
                (start_day + timedelta(days=day_offset)).isoformat(), 0,
            ),
        }
        for day_offset in range(14)
    ]
    review_status_counts = [
        {"status": status or "pending", "count": int(count)}
        for status, count in db.query(
            Submission.review_status, func.count(Submission.id),
        ).filter(
            Submission.id.in_(submission_query.with_entities(Submission.id)),
        ).group_by(Submission.review_status).order_by(
            Submission.review_status,
        ).all()
    ]

    submissions = submission_query.order_by(
        Submission.submitted_at.desc(), Submission.id.desc(),
    ).limit(100).all()
    form_ids = {row.form_id for row in submissions}
    version_ids = {row.form_version_id for row in submissions if row.form_version_id is not None}
    assignment_record_ids = {
        row.assignment_id for row in submissions if row.assignment_id is not None
    }
    enumerator_ids = {row.enumerator_id for row in submissions}
    forms_by_id = {form.id: form for form in db.query(Form).filter(
        Form.organization_id == organization_id, Form.id.in_(form_ids),
    ).all()} if form_ids else {}
    versions_by_id = {version.id: version for version in db.query(FormVersion).filter(
        FormVersion.id.in_(version_ids),
    ).all()} if version_ids else {}
    assignments_by_id = {assignment.id: assignment for assignment in db.query(
        Assignment,
    ).filter(
        Assignment.organization_id == organization_id,
        Assignment.id.in_(assignment_record_ids),
    ).all()} if assignment_record_ids else {}
    people_by_id = {person.id: person for person in db.query(User).filter(
        User.organization_id == organization_id, User.id.in_(enumerator_ids),
    ).all()} if enumerator_ids else {}
    project_ids = {
        assignments_by_id[row.assignment_id].project_id
        if row.assignment_id in assignments_by_id
        else (forms_by_id[row.form_id].project_id if row.form_id in forms_by_id else None)
        for row in submissions
    }
    project_ids.discard(None)
    projects_by_id = {project.id: project for project in db.query(Project).filter(
        Project.organization_id == organization_id, Project.id.in_(project_ids),
    ).all()} if project_ids else {}
    audio_counts = {}
    submission_ids = [row.id for row in submissions]
    if submission_ids:
        audio_counts = dict(db.query(
            MediaAsset.submission_id, func.count(MediaAsset.id),
        ).filter(
            MediaAsset.organization_id == organization_id,
            MediaAsset.submission_id.in_(submission_ids),
            MediaAsset.content_type.like("audio/%"),
        ).group_by(MediaAsset.submission_id).all())

    feed = []
    for row in submissions:
        form = forms_by_id.get(row.form_id)
        version = versions_by_id.get(row.form_version_id)
        assignment = assignments_by_id.get(row.assignment_id)
        source_metadata = _submission_source_metadata(row.answers)
        project_id = (
            assignment.project_id if assignment
            else (form.project_id if form else None)
        )
        project = projects_by_id.get(project_id) if project_id else None
        feed.append({
            "id": row.id, "form_title": version.title if version else (form.title if form else ""),
            "form_version_number": version.version_number if version else None,
            "project_id": project_id,
            "project_name": project.name if project else "Unassigned",
            "enumerator_id": row.enumerator_id,
            "enumerator_name": source_metadata["source_interviewer_name"] or (
                people_by_id[row.enumerator_id].full_name
                if row.enumerator_id in people_by_id else "Unknown"
            ),
            **source_metadata,
            "can_message_enumerator": (
                row.enumerator_id != user.id
                and row.enumerator_id in people_by_id
                and people_by_id[row.enumerator_id].role == "enumerator"
            ),
            "assignment_id": row.assignment_id,
            "assignment_issued_at": _iso_timestamp(assignment.created_at) if assignment else None,
            "submitted_at": _iso_timestamp(row.submitted_at),
            "device_started_at": _iso_timestamp(row.device_started_at),
            "device_finished_at": _iso_timestamp(row.device_finished_at),
            "device_submitted_at": _iso_timestamp(row.device_submitted_at),
            "elapsed_duration_seconds": row.elapsed_duration_seconds,
            "active_duration_seconds": row.active_duration_seconds,
            "duration_seconds": row.duration_seconds,
            "pause_count": row.pause_count,
            "timing_events": row.timing_events or [],
            "gps_captured": row.latitude is not None and row.longitude is not None,
            "gps_accuracy": row.gps_accuracy,
            "audio_uploaded": audio_counts.get(row.id, 0) > 0,
            "quality_flags": row.quality_flags or [],
            "review_status": row.review_status,
        })

    return {
        "generated_at": now.isoformat(),
        "stale_after_seconds": LOCATION_STALE_AFTER_SECONDS,
        "stats": {
            "total_received": total_received, "gps_captured": gps_captured,
            "audio_uploaded": audio_uploaded, "flagged": flagged,
            "active_projects": active_projects,
            "interviews_today": interviews_today,
            "pending_review": pending_review,
            "geofence_checked": geofence_checks,
            "geofence_passed": geofence_passed,
            "geofence_pass_rate": (
                round(geofence_passed * 100 / geofence_checks, 1)
                if geofence_checks else None
            ),
        },
        "analytics": {
            "daily_received": daily_received,
            "review_status_counts": review_status_counts,
        },
        "enumerators": location_rows,
        "submissions": feed,
    }


@app.get("/api/situation-room/map-data")
def situation_room_map_data(
    project_id: int | None = None,
    hours: int = 24,
    search: str | None = None,
    user: User = Depends(require_supervisor),
    db: Session = Depends(get_db),
):
    hours = min(168, max(1, hours))
    search_term = (search or "").strip()
    if len(search_term) > 120:
        raise HTTPException(422, "Map search must be 120 characters or fewer")
    project_query = db.query(Project).filter_by(
        organization_id=user.organization_id,
    )
    if user.role == "supervisor":
        project_query = project_query.filter(
            Project.id.in_(_supervisor_project_ids(user, db)),
        )
    project_options = project_query.order_by(Project.name, Project.id).limit(100).all()
    project = None
    if project_id is not None:
        project = db.query(Project).filter_by(
            id=project_id,
            organization_id=user.organization_id,
        ).first()
        if not project or not _project_data_access(project, user, db):
            raise HTTPException(404, "Project not found")
        projects = [project]
    else:
        projects = project_options

    now = datetime.now(timezone.utc)
    since = now - timedelta(hours=hours)
    assignment_ids = (
        _supervisor_assignment_ids(
            user, db, project_id=project.id if project else None, active_only=True,
        )
        if user.role == "supervisor" else None
    )
    enumerator_query = db.query(User).filter_by(
        organization_id=user.organization_id,
        role="enumerator",
        active=True,
    )
    if user.role == "supervisor":
        enumerator_query = enumerator_query.filter(
            User.id.in_(_supervisor_enumerator_ids(user, db, active_only=True)),
        )
    enumerators_by_id = {
        person.id: person
        for person in enumerator_query.all()
    }
    latest_locations = []
    for ping in _latest_location_rows(db, user.organization_id, assignment_ids):
        person = enumerators_by_id.get(ping.user_id)
        if person:
            location_data = _location_payload(ping, person, now)
            location_data["tracking_enabled"] = person.tracking_enabled
            if not person.tracking_enabled:
                location_data["tracking_status"] = "tracking_paused"
            latest_locations.append(location_data)

    history_query = db.query(LocationPing).filter(
        LocationPing.organization_id == user.organization_id,
        or_(
            LocationPing.captured_at >= since,
            (LocationPing.captured_at.is_(None)) & (LocationPing.recorded_at >= since),
        ),
    ).order_by(
        func.coalesce(LocationPing.captured_at, LocationPing.recorded_at),
        LocationPing.id,
    )
    if assignment_ids is not None:
        history_query = history_query.filter(
            LocationPing.assignment_id.in_(assignment_ids),
        )
    history_query = history_query.limit(10000)
    trails: dict[int, list[dict]] = {}
    for ping in history_query.all():
        if ping.user_id not in enumerators_by_id:
            continue
        trail = trails.setdefault(ping.user_id, [])
        if len(trail) >= 500:
            trail.pop(0)
        trail.append({
            "latitude": ping.latitude,
            "longitude": ping.longitude,
            "captured_at": _location_captured_at(ping).isoformat(),
            "capture_source": ping.capture_source,
            "sync_status": "synchronized",
        })

    submission_query = db.query(Submission, Form, User, Assignment).join(
        Form, Submission.form_id == Form.id,
    ).join(User, Submission.enumerator_id == User.id).filter(
        Submission.organization_id == user.organization_id,
        Submission.latitude.is_not(None),
        Submission.longitude.is_not(None),
        Submission.submitted_at >= since,
    ).outerjoin(Assignment, Submission.assignment_id == Assignment.id)
    scoped_submission_ids = scope_submission_query(
        db.query(Submission).filter_by(organization_id=user.organization_id),
        user,
        db,
    ).with_entities(Submission.id)
    submission_query = submission_query.filter(
        Submission.id.in_(scoped_submission_ids),
    )
    if project:
        project_assignment_ids = db.query(Assignment.id).filter_by(
            organization_id=user.organization_id,
            project_id=project.id,
        )
        submission_query = submission_query.filter(or_(
            and_(
                Submission.assignment_id.is_not(None),
                Submission.assignment_id.in_(project_assignment_ids),
            ),
            and_(
                Submission.assignment_id.is_(None),
                Form.project_id == project.id,
            ),
        ))
    if search_term:
        escaped_term = (
            search_term.replace("\\", "\\\\")
            .replace("%", "\\%")
            .replace("_", "\\_")
        )
        search_pattern = f"%{escaped_term}%"
        submission_query = submission_query.filter(or_(
            User.full_name.ilike(search_pattern, escape="\\"),
            Form.title.ilike(search_pattern, escape="\\"),
            Submission.instance_id.ilike(search_pattern, escape="\\"),
            cast(Submission.answers, String).ilike(search_pattern, escape="\\"),
        ))
    interviews = []
    for submission, form, person, assignment in submission_query.order_by(
        Submission.submitted_at.desc(),
    ).limit(500).all():
        source_metadata = _submission_source_metadata(submission.answers)
        interviews.append({
            "id": submission.id,
            "project_id": assignment.project_id if assignment else form.project_id,
            "form_id": form.id,
            "enumerator_id": person.id,
            "enumerator_name": source_metadata["source_interviewer_name"] or person.full_name,
            **source_metadata,
            "can_message_enumerator": (
                person.id != user.id and person.role == "enumerator"
            ),
            "form_title": form.title,
            "latitude": submission.latitude,
            "longitude": submission.longitude,
            "accuracy": submission.gps_accuracy,
            "captured_at": _iso_timestamp(submission.gps_captured_at),
            "submitted_at": _iso_timestamp(submission.submitted_at),
            "quality_flags": submission.quality_flags or [],
            "review_status": submission.review_status,
        })

    boundaries = [{
        "project_id": item.id,
        "project_name": item.name,
        "enforced": item.boundary_enforced,
        "geojson": item.boundary_geojson,
    } for item in projects if item.boundary_geojson]

    return {
        "generated_at": now.isoformat(),
        "hours": hours,
        "projects": [
            {"project_id": item.id, "project_name": item.name}
            for item in project_options
        ],
        "locations": latest_locations,
        "trails": [
            {"user_id": user_id, "points": points}
            for user_id, points in trails.items()
        ],
        "interviews": interviews,
        "boundaries": boundaries,
    }


@app.get("/api/submissions/{submission_id}/location")
async def submission_location_details(
    submission_id: int,
    user: User = Depends(require_supervisor),
    db: Session = Depends(get_db),
):
    submission_query = scope_submission_query(
        db.query(Submission).filter_by(organization_id=user.organization_id),
        user,
        db,
    )
    submission = submission_query.filter_by(id=submission_id).first()
    if not submission:
        raise HTTPException(404, "Submission not found")
    if submission.latitude is None or submission.longitude is None:
        raise HTTPException(409, "This submission has no GPS coordinates")

    field_metadata = _submission_source_metadata(submission.answers)
    write_audit(
        db,
        user,
        "submission.location_inspected",
        "submission",
        submission.id,
        {"has_gps": True},
    )
    db.commit()
    result = {
        "submission_id": submission.id,
        "latitude": submission.latitude,
        "longitude": submission.longitude,
        "accuracy": submission.gps_accuracy,
        "landmark": field_metadata["landmark"] or None,
        "lga": field_metadata["lga"] or None,
        "state": field_metadata["state"] or None,
        "geocoding_status": "field_reported" if field_metadata["landmark"] else "not_configured",
    }
    geocoder_url = settings.reverse_geocoder_url.strip().rstrip("/")
    if not geocoder_url:
        return result

    import httpx

    try:
        async with httpx.AsyncClient(
            timeout=5.0,
            follow_redirects=False,
        ) as client:
            response = await client.get(
                f"{geocoder_url}/reverse",
                params={
                    "lat": submission.latitude,
                    "lon": submission.longitude,
                    "format": "jsonv2",
                    "addressdetails": 1,
                    "zoom": 18,
                },
                headers={"Accept-Language": "en", "User-Agent": "CMRG-Data-Collect/1.0"},
            )
        if response.status_code >= 400:
            raise HTTPException(502, "Configured private reverse geocoder returned an error")
        geocoded = response.json()
    except HTTPException:
        raise
    except (httpx.HTTPError, ValueError) as error:
        raise HTTPException(502, "Configured private reverse geocoder is unavailable") from error

    if not isinstance(geocoded, dict):
        raise HTTPException(502, "Configured private reverse geocoder returned invalid data")
    address = geocoded.get("address")
    address = address if isinstance(address, dict) else {}
    place_name = geocoded.get("name")
    place_name = place_name.strip() if isinstance(place_name, str) else None
    street = next((
        address.get(key) for key in ("road", "pedestrian", "footway", "neighbourhood", "suburb")
        if isinstance(address.get(key), str) and address[key].strip()
    ), None)
    town = next((
        address.get(key) for key in ("city", "town", "village", "municipality", "county")
        if isinstance(address.get(key), str) and address[key].strip()
    ), None)
    display_name = geocoded.get("display_name")
    landmark = " · ".join(value for value in (place_name or street, town) if value)
    if not landmark and isinstance(display_name, str):
        landmark = display_name[:500]
    result.update({
        "landmark": landmark or result["landmark"],
        "geocoded_address": display_name[:500] if isinstance(display_name, str) else None,
        "geocoding_status": "reverse_geocoded" if landmark or display_name else "no_result",
    })
    return result


def field_incident_data(incident: FieldIncident, db: Session) -> dict:
    reporter = db.get(User, incident.reporter_id)
    reviewer = db.get(User, incident.reviewed_by) if incident.reviewed_by else None
    return {
        "id": incident.id,
        "reporter_id": incident.reporter_id,
        "reporter_name": reporter.full_name if reporter else "Unknown",
        "assignment_id": incident.assignment_id,
        "category": incident.category,
        "priority": incident.priority,
        "description": incident.description,
        "latitude": incident.latitude,
        "longitude": incident.longitude,
        "status": incident.status,
        "supervisor_note": incident.supervisor_note,
        "reviewed_by": incident.reviewed_by,
        "reviewer_name": reviewer.full_name if reviewer else None,
        "created_at": _iso_timestamp(incident.created_at),
        "updated_at": _iso_timestamp(incident.updated_at),
    }


@app.post("/api/situation-room/incidents", status_code=201)
async def create_field_incident(
    data: FieldIncidentIn,
    user: User = Depends(current_user),
    db: Session = Depends(get_db),
):
    if user.role == "researcher":
        raise HTTPException(403, "Researcher accounts cannot create field incidents")
    if user.role == "supervisor" and data.assignment_id is None:
        raise HTTPException(422, "A supervisor incident must be linked to a project assignment")
    if data.assignment_id is not None:
        assignment_query = db.query(Assignment).filter_by(
            id=data.assignment_id,
            organization_id=user.organization_id,
            status="active",
        )
        if user.role == "enumerator":
            assignment_query = assignment_query.filter(Assignment.enumerator_id == user.id)
        assignment = assignment_query.first()
        if not assignment:
            raise HTTPException(404, "Active assignment not found for this account")
        if user.role == "supervisor" and not _supervisor_media_project_access(
            user,
            db,
            assignment=assignment,
        ):
            raise HTTPException(404, "Active assignment not found for this account")
    incident = FieldIncident(
        organization_id=user.organization_id,
        reporter_id=user.id,
        assignment_id=data.assignment_id,
        category=data.category,
        priority=data.priority,
        description=data.description.strip(),
        latitude=data.latitude,
        longitude=data.longitude,
    )
    db.add(incident)
    db.flush()
    write_audit(db, user, "field_incident.reported", "field_incident", incident.id, {
        "category": incident.category,
        "priority": incident.priority,
        "assignment_id": incident.assignment_id,
    })
    db.commit()
    db.refresh(incident)
    result = field_incident_data(incident, db)
    await broadcast(user.organization_id, {"type": "field_incident", **result})
    return result


@app.get("/api/situation-room/my-incidents")
def list_my_field_incidents(
    offset: int = 0,
    limit: int = 50,
    user: User = Depends(current_user),
    db: Session = Depends(get_db),
):
    if user.role == "researcher":
        raise HTTPException(403, "Field incident access required")
    offset = max(0, offset)
    limit = min(100, max(1, limit))
    query = db.query(FieldIncident).filter_by(
        organization_id=user.organization_id,
        reporter_id=user.id,
    )
    total = query.count()
    rows = query.order_by(FieldIncident.created_at.desc(), FieldIncident.id.desc()).offset(offset).limit(limit).all()
    return {
        "items": [field_incident_data(row, db) for row in rows],
        "total": total,
        "offset": offset,
        "limit": limit,
    }


@app.get("/api/situation-room/incidents")
def list_field_incidents(
    status: str | None = None,
    offset: int = 0,
    limit: int = 50,
    user: User = Depends(require_supervisor),
    db: Session = Depends(get_db),
):
    allowed_statuses = {"open", "acknowledged", "needs_follow_up", "resolved"}
    if status and status not in allowed_statuses:
        raise HTTPException(422, "Invalid incident status filter")
    offset = max(0, offset)
    limit = min(100, max(1, limit))
    query = db.query(FieldIncident).filter_by(organization_id=user.organization_id)
    if user.role == "supervisor":
        query = query.filter(
            FieldIncident.assignment_id.in_(_supervisor_assignment_ids(user, db)),
        )
    if status:
        query = query.filter(FieldIncident.status == status)
    total = query.count()
    rows = query.order_by(FieldIncident.created_at.desc(), FieldIncident.id.desc()).offset(offset).limit(limit).all()
    return {
        "items": [field_incident_data(row, db) for row in rows],
        "total": total,
        "offset": offset,
        "limit": limit,
    }


@app.patch("/api/situation-room/incidents/{incident_id}")
async def update_field_incident(
    incident_id: int,
    data: FieldIncidentUpdateIn,
    user: User = Depends(require_supervisor),
    db: Session = Depends(get_db),
):
    incident = db.query(FieldIncident).filter_by(
        id=incident_id,
        organization_id=user.organization_id,
    ).with_for_update().first()
    if not incident:
        raise HTTPException(404, "Field incident not found")
    if user.role == "supervisor" and not _supervisor_media_project_access(
        user,
        db,
        assignment=db.query(Assignment).filter_by(
            id=incident.assignment_id,
            organization_id=user.organization_id,
        ).first() if incident.assignment_id is not None else None,
    ):
        raise HTTPException(404, "Field incident not found")
    if incident.status == "resolved" and data.status != "resolved":
        raise HTTPException(409, "Resolved incidents cannot be reopened; create a follow-up report.")
    if data.status == "resolved" and not data.supervisor_note.strip():
        raise HTTPException(422, "Add a resolution note before closing this incident.")
    previous_status = incident.status
    incident.status = data.status
    incident.supervisor_note = data.supervisor_note.strip()
    incident.reviewed_by = user.id
    incident.updated_at = datetime.now(timezone.utc)
    write_audit(db, user, "field_incident.updated", "field_incident", incident.id, {
        "previous_status": previous_status,
        "status": incident.status,
        "supervisor_note": incident.supervisor_note,
    })
    db.commit()
    db.refresh(incident)
    result = field_incident_data(incident, db)
    # Keep the originating user's field screen informed without exposing notes to other tenants.
    await broadcast(user.organization_id, {"type": "field_incident_updated", **result})
    return result


def write_audit(
    db,
    user,
    action,
    resource_type="",
    resource_id="",
    details=None,
    force_admin_log=False,
):
    db.add(AuditLog(organization_id=user.organization_id, actor_id=user.id, action=action,
                    resource_type=resource_type, resource_id=str(resource_id), details=details or {}))
    if force_admin_log or user.role in {"org_admin", "platform_admin", "super_admin"}:
        client_ip = _audit_client_ip.get()
        ip_hash = hmac.new(
            settings.session_secret.encode("utf-8"),
            client_ip.encode("utf-8"),
            hashlib.sha256,
        ).hexdigest() if client_ip else ""
        db.add(AdminAuditLog(
            organization_id=user.organization_id,
            actor_id=user.id,
            action=action[:100],
            resource_type=str(resource_type)[:80],
            resource_id=str(resource_id)[:100],
            source_ip_hash=ip_hash,
            details=_safe_audit_details(details or {}),
        ))


def _safe_audit_details(value, depth=0):
    if depth > 4:
        return "[truncated]"
    if isinstance(value, dict):
        redacted = {}
        for key, item in list(value.items())[:100]:
            normalized_key = str(key)
            if any(
                marker in normalized_key.casefold()
                for marker in ("password", "secret", "token", "authorization", "otp", "access_code")
            ):
                redacted[normalized_key[:100]] = "[redacted]"
            else:
                redacted[normalized_key[:100]] = _safe_audit_details(item, depth + 1)
        return redacted
    if isinstance(value, (list, tuple)):
        return [_safe_audit_details(item, depth + 1) for item in value[:100]]
    if isinstance(value, str):
        return value[:2000]
    if value is None or isinstance(value, (bool, int, float)):
        return value
    return str(value)[:2000]

@app.get("/api/virtual-watch")
def virtual_watch(user: User = Depends(require_supervisor), db: Session = Depends(get_db)):
    assignment_ids = (
        _supervisor_assignment_ids(user, db, active_only=True)
        if user.role == "supervisor" else None
    )
    people_query = db.query(User).filter_by(
        organization_id=user.organization_id, role="enumerator", active=True,
    )
    if user.role == "supervisor":
        people_query = people_query.filter(
            User.id.in_(_supervisor_enumerator_ids(user, db, active_only=True)),
        )
    people = people_query.all()
    latest = {}
    ping_query = db.query(LocationPing).filter_by(
        organization_id=user.organization_id,
    )
    if assignment_ids is not None:
        ping_query = ping_query.filter(LocationPing.assignment_id.in_(assignment_ids))
    pings = ping_query.order_by(
        func.coalesce(LocationPing.captured_at, LocationPing.recorded_at).desc(),
        LocationPing.id.desc(),
    ).limit(3000).all()
    for ping in pings:
        if ping.user_id not in latest: latest[ping.user_id] = ping
    submission_query = scope_submission_query(
        db.query(Submission).filter_by(organization_id=user.organization_id),
        user,
        db,
    )
    result = []
    for person in people:
        ping = latest.get(person.id)
        age = None
        if ping:
            stamp = ping.recorded_at.replace(tzinfo=timezone.utc) if ping.recorded_at.tzinfo is None else ping.recorded_at
            age = max(0, int((datetime.now(timezone.utc)-stamp).total_seconds()))
        status = "tracking_paused" if not person.tracking_enabled else ("no_location" if age is None else ("live" if age <= LOCATION_STALE_AFTER_SECONDS else ("stale" if age <= 900 else "offline")))
        person_submissions = submission_query.filter_by(enumerator_id=person.id)
        count = person_submissions.count()
        recent = person_submissions.order_by(
            Submission.submitted_at.desc(),
        ).limit(10).all()
        flags = sorted({flag for row in recent for flag in (row.quality_flags or [])})
        result.append({"user_id":person.id,"name":person.full_name,"role":person.role,"tracking_enabled":person.tracking_enabled,"tracking_status":status,"last_seen":ping.recorded_at.isoformat() if ping else None,"battery":ping.battery if ping else None,"accuracy":ping.accuracy if ping else None,"submissions_count":count,"recent_flags":flags})
    flagged = submission_query.filter(
        Submission.quality_flags.is_not(None),
    ).order_by(Submission.submitted_at.desc()).limit(100).all()
    flagged_rows = [{"id":row.id,"enumerator":(db.get(User,row.enumerator_id).full_name if db.get(User,row.enumerator_id) else "Unknown"),"flags":row.quality_flags or [],"submitted_at":row.submitted_at.isoformat()} for row in flagged if row.quality_flags]
    return {"enumerators":result,"flagged_submissions":flagged_rows,"generated_at":datetime.now(timezone.utc).isoformat()}

@app.get("/api/admin/access-requests")
def list_access_requests(offset: int = 0, limit: int = 50, status: str | None = None,
                         department: str | None = None, q: str | None = None,
                         user: User = Depends(require_admin), db: Session = Depends(get_db)):
    offset = max(0, offset)
    limit = min(100, max(1, limit))
    query = db.query(AccessRequest).filter(AccessRequest.organization_id == user.organization_id)
    allowed_statuses = {"pending_email", "pending_review", "info_requested", "approved", "rejected"}
    if status:
        if status not in allowed_statuses:
            raise HTTPException(422, "Invalid access-request status filter")
        query = query.filter(AccessRequest.status == status)
    if department:
        query = query.filter(AccessRequest.department == department)
    if q and q.strip():
        term = f"%{q.strip().lower()}%"
        query = query.filter(
            func.lower(AccessRequest.full_name).like(term)
            | func.lower(AccessRequest.email).like(term)
        )
    total = query.count()
    rows = query.order_by(AccessRequest.created_at.desc(), AccessRequest.id.desc()).offset(offset).limit(limit).all()
    return {
        "items": [{
            "id": row.id,
            "full_name": row.full_name,
            "email": row.email,
            "phone": row.phone,
            "department": row.department,
            "requested_role": row.requested_role,
            "reason": row.reason,
            "status": row.status,
            "email_verified": row.email_verified,
            "admin_note": row.admin_note,
            "created_at": row.created_at.isoformat(),
            "updated_at": row.updated_at.isoformat(),
        } for row in rows],
        "total": total,
        "offset": offset,
        "limit": limit,
    }


@app.get("/api/admin/access-requests/{request_id}/history")
def access_request_history(request_id: int, user: User = Depends(require_admin), db: Session = Depends(get_db)):
    access_request = db.query(AccessRequest).filter_by(
        id=request_id, organization_id=user.organization_id,
    ).first()
    if not access_request:
        raise HTTPException(404, "Access request not found")
    events = db.query(RegistrationRequestEvent).filter_by(
        organization_id=user.organization_id, request_id=access_request.id,
    ).order_by(RegistrationRequestEvent.created_at.asc(), RegistrationRequestEvent.id.asc()).all()
    return [{
        "id": event.id,
        "actor_id": event.actor_id,
        "action": event.action,
        "details": event.details,
        "created_at": event.created_at.isoformat(),
    } for event in events]


@app.post("/api/admin/access-requests/{request_id}/resend-verification")
def admin_resend_access_verification(request_id: int, request: Request,
                                     user: User = Depends(require_admin), db: Session = Depends(get_db)):
    access_request = db.query(AccessRequest).filter_by(
        id=request_id, organization_id=user.organization_id, status="pending_email",
    ).first()
    if not access_request:
        raise HTTPException(404, "Unverified access request not found")
    if access_request.verification_sent_at and utc_aware(access_request.verification_sent_at) > datetime.now(timezone.utc) - timedelta(seconds=60):
        raise HTTPException(429, "Please wait before resending this verification email.", headers={"Retry-After": "60"})
    token = secrets.token_urlsafe(32)
    access_request.verification_token_hash = hashlib.sha256(token.encode()).hexdigest()
    access_request.verification_expires_at = datetime.now(timezone.utc) + timedelta(hours=24)
    access_request.verification_sent_at = datetime.now(timezone.utc)
    registration_event(db, access_request, "verification.resent_by_admin", user)
    write_audit(db, user, "access_request.verification_resent", "access_request", access_request.id, {})
    try:
        send_email(
            access_request.email,
            "Verify your CMRG Data Collect access request",
            f"Confirm your email address to continue your CMRG access request:\n"
            f"{access_link(request, 'access_verification', token)}\n\nThis link expires in 24 hours.",
            category="verification",
        )
    except (smtplib.SMTPException, OSError, RuntimeError) as exc:
        db.rollback()
        logger.error("Administrator-triggered verification email failed (%s)", type(exc).__name__)
        raise HTTPException(503, "Verification email delivery failed. Please retry later.") from exc
    db.commit()
    return {"message": "Verification email sent."}


@app.post("/api/admin/access-requests/{request_id}/review")
def review_access_request(request_id: int, data: AccessRequestReviewIn,
                          user: User = Depends(require_admin), db: Session = Depends(get_db)):
    access_request = db.query(AccessRequest).filter_by(
        id=request_id, organization_id=user.organization_id,
    ).with_for_update().first()
    if not access_request:
        raise HTTPException(404, "Access request not found")
    if not access_request.email_verified or access_request.status not in {"pending_review", "info_requested"}:
        raise HTTPException(409, "Only requests awaiting administrator review can be decided.")

    note = data.note.strip()
    if data.action == "approve":
        if not data.assigned_role:
            raise HTTPException(422, "Assign an authorised CMRG role before approving this request.")
        if db.query(User).filter(func.lower(User.email) == access_request.email.lower()).first():
            raise HTTPException(409, "An account with this email already exists.")
        org = db.get(Organization, access_request.organization_id)
        if not org:
            raise HTTPException(409, "The access request is not attached to an active workspace.")
        approved_user = User(
            organization_id=org.id,
            full_name=access_request.full_name,
            email=access_request.email,
            phone=access_request.phone,
            password_hash=access_request.password_hash or "",
            access_code="".join(secrets.choice(string.digits) for _ in range(6)),
            role=data.assigned_role,
            department=data.department or access_request.department,
            email_verified=True,
            active=True,
        )
        db.add(approved_user)
        db.flush()
        access_request.status = "approved"
        access_request.admin_note = note
        access_request.password_hash = None
        registration_event(db, access_request, "request.approved", user, {
            "assigned_role": approved_user.role,
            "department": approved_user.department,
            "user_id": approved_user.id,
        })
        write_audit(db, user, "access_request.approved", "access_request", access_request.id, {
            "assigned_role": approved_user.role,
            "department": approved_user.department,
            "user_id": approved_user.id,
        })
        db.commit()
        return {"id": access_request.id, "status": access_request.status, "user_id": approved_user.id}

    access_request.admin_note = note
    if data.action == "request_info":
        if not note:
            raise HTTPException(422, "Explain what additional information is required.")
        access_request.status = "info_requested"
        action = "request.information_requested"
    else:
        access_request.status = "rejected"
        action = "request.rejected"
    registration_event(db, access_request, action, user, {"note": note})
    write_audit(db, user, f"access_request.{data.action}", "access_request", access_request.id, {"note": note})
    db.commit()
    return {"id": access_request.id, "status": access_request.status}


@app.get("/api/admin/users")
def list_users(user: User = Depends(require_admin), db: Session = Depends(get_db)):
    return [{"id": u.id, "name": u.full_name, "email": u.email, "phone": u.phone,
             "role": u.role, "department": u.department, "email_verified": u.email_verified,
             "active": u.active, "tracking_enabled": u.tracking_enabled, "created_at": u.created_at.isoformat()}
            for u in db.query(User).filter_by(organization_id=user.organization_id).order_by(User.created_at.desc()).all()]


def staff_invitation_data(invitation: StaffInvitation) -> dict:
    status = invitation.status
    if status == "pending" and utc_aware(invitation.expires_at) <= datetime.now(timezone.utc):
        status = "expired"
    return {
        "id": invitation.id,
        "name": invitation.full_name,
        "email": invitation.email,
        "phone": invitation.phone,
        "role": invitation.role,
        "department": invitation.department,
        "status": status,
        "expires_at": invitation.expires_at.isoformat(),
        "invited_by": invitation.invited_by,
        "accepted_user_id": invitation.accepted_user_id,
        "created_at": invitation.created_at.isoformat(),
        "accepted_at": invitation.accepted_at.isoformat() if invitation.accepted_at else None,
        "revoked_at": invitation.revoked_at.isoformat() if invitation.revoked_at else None,
    }


@app.get("/api/admin/staff-invitations")
def list_staff_invitations(
    offset: int = 0,
    limit: int = 50,
    user: User = Depends(require_admin),
    db: Session = Depends(get_db),
):
    offset = max(0, offset)
    limit = min(100, max(1, limit))
    query = db.query(StaffInvitation).filter_by(organization_id=user.organization_id)
    total = query.count()
    invitations = query.order_by(
        StaffInvitation.created_at.desc(),
        StaffInvitation.id.desc(),
    ).offset(offset).limit(limit).all()
    return {
        "items": [staff_invitation_data(item) for item in invitations],
        "total": total,
        "offset": offset,
        "limit": limit,
    }


@app.post("/api/admin/staff-invitations", status_code=201)
def create_staff_invitation(
    data: StaffInvitationIn,
    request: Request,
    user: User = Depends(require_admin),
    db: Session = Depends(get_db),
):
    email = str(data.email).strip().lower()
    organization = db.query(Organization).filter_by(
        id=user.organization_id,
    ).with_for_update().first()
    if not organization:
        raise HTTPException(404, "Workspace not found")
    if db.query(User).filter(func.lower(User.email) == email).first():
        raise HTTPException(409, "An account with this email already exists.")
    if db.query(AccessRequest).filter(
        AccessRequest.organization_id == user.organization_id,
        func.lower(AccessRequest.email) == email,
        AccessRequest.status.in_(("pending_email", "pending_review", "info_requested")),
    ).first():
        raise HTTPException(409, "An access request for this email is already in progress.")
    now = datetime.now(timezone.utc)
    if db.query(StaffInvitation).filter(
        StaffInvitation.organization_id == user.organization_id,
        func.lower(StaffInvitation.email) == email,
        StaffInvitation.status == "pending",
        StaffInvitation.expires_at > now,
    ).first():
        raise HTTPException(409, "A pending invitation already exists for this email.")

    token = secrets.token_urlsafe(32)
    invitation = StaffInvitation(
        organization_id=user.organization_id,
        full_name=data.full_name.strip(),
        email=email,
        phone=data.phone.strip(),
        role=data.role,
        department=data.department,
        token_hash=hashlib.sha256(token.encode()).hexdigest(),
        expires_at=now + timedelta(days=7),
        invited_by=user.id,
    )
    db.add(invitation)
    db.flush()
    write_audit(db, user, "staff_invitation.created", "staff_invitation", invitation.id, {
        "role": invitation.role,
        "department": invitation.department,
    })
    role_label = invitation.role.replace("_", " ")
    invitation_url = access_link(request, "staff_invitation", token)
    try:
        send_email(
            invitation.email,
            "You are invited to CMRG Data Collect",
            f"Hello {invitation.full_name},\n\n"
            f"A CMRG administrator invited you to {organization.name} as a {role_label} "
            f"in {invitation.department}.\n\n"
            f"Accept this individual invitation and set your password here:\n{invitation_url}\n\n"
            "The link expires in 7 days and can be used once. If you did not expect this invitation, "
            "ignore this message or contact CMRG.",
            category="staff_invitation",
        )
    except (smtplib.SMTPException, OSError, RuntimeError) as exc:
        db.rollback()
        logger.error("Staff invitation email failed category=staff_invitation error_type=%s", type(exc).__name__)
        raise HTTPException(503, "Invitation email delivery failed. No invitation was saved; retry later.") from exc
    db.commit()
    db.refresh(invitation)
    return staff_invitation_data(invitation)


@app.post("/api/admin/staff-invitations/{invitation_id}/resend")
def resend_staff_invitation(
    invitation_id: int,
    request: Request,
    user: User = Depends(require_admin),
    db: Session = Depends(get_db),
):
    invitation = db.query(StaffInvitation).filter_by(
        id=invitation_id,
        organization_id=user.organization_id,
    ).with_for_update().first()
    if not invitation:
        raise HTTPException(404, "Staff invitation not found.")
    if invitation.status != "pending":
        raise HTTPException(409, "Only pending invitations can be resent.")
    token = secrets.token_urlsafe(32)
    invitation.token_hash = hashlib.sha256(token.encode()).hexdigest()
    invitation.expires_at = datetime.now(timezone.utc) + timedelta(days=7)
    write_audit(db, user, "staff_invitation.resent", "staff_invitation", invitation.id, {})
    role_label = invitation.role.replace("_", " ")
    invitation_url = access_link(request, "staff_invitation", token)
    try:
        send_email(
            invitation.email,
            "Your CMRG Data Collect invitation",
            f"Hello {invitation.full_name},\n\n"
            f"Your invitation to join as a {role_label} in {invitation.department} is still pending.\n"
            f"Accept it and set your password here:\n{invitation_url}\n\n"
            "This link replaces any previous invitation link and expires in 7 days.",
            category="staff_invitation",
        )
    except (smtplib.SMTPException, OSError, RuntimeError) as exc:
        db.rollback()
        logger.error("Staff invitation resend failed category=staff_invitation error_type=%s", type(exc).__name__)
        raise HTTPException(503, "Invitation email delivery failed. The previous invitation remains valid.") from exc
    db.commit()
    db.refresh(invitation)
    return staff_invitation_data(invitation)


@app.delete("/api/admin/staff-invitations/{invitation_id}")
def revoke_staff_invitation(
    invitation_id: int,
    user: User = Depends(require_admin),
    db: Session = Depends(get_db),
):
    invitation = db.query(StaffInvitation).filter_by(
        id=invitation_id,
        organization_id=user.organization_id,
    ).with_for_update().first()
    if not invitation:
        raise HTTPException(404, "Staff invitation not found.")
    if invitation.status != "pending":
        raise HTTPException(409, "Only pending invitations can be revoked.")
    invitation.status = "revoked"
    invitation.revoked_at = datetime.now(timezone.utc)
    write_audit(db, user, "staff_invitation.revoked", "staff_invitation", invitation.id, {})
    db.commit()
    return {"revoked": True, "id": invitation.id}


@app.post("/api/admin/staff-import/preview")
async def preview_staff_import(
    file: UploadFile = File(...),
    user: User = Depends(require_admin),
    db: Session = Depends(get_db),
):
    payload = await file.read()
    try:
        headers, raw_rows = parse_staff_import(file.filename or "", payload)
        rows = preview_staff_rows(headers, raw_rows)
    except StaffImportError as exc:
        raise HTTPException(422, str(exc)) from exc

    existing_emails = {
        str(value).strip().lower()
        for (value,) in db.query(User.email).filter(
            User.organization_id == user.organization_id,
        ).all()
    }
    pending_emails = {
        str(value).strip().lower()
        for (value,) in db.query(StaffInvitation.email).filter(
            StaffInvitation.organization_id == user.organization_id,
            StaffInvitation.status == "pending",
        ).all()
    }
    existing_access_emails = {
        str(value).strip().lower()
        for (value,) in db.query(AccessRequest.email).filter(
            AccessRequest.organization_id == user.organization_id,
            AccessRequest.status.in_(("pending_email", "pending_review", "info_requested")),
        ).all()
    }

    for row in rows:
        if not row["valid"]:
            continue
        email = row["email"]
        if email in existing_emails:
            row["valid"] = False
            row["errors"].append("An account with this email already exists.")
        if email in pending_emails:
            row["valid"] = False
            row["errors"].append("A pending invitation already exists for this email.")
        if email in existing_access_emails:
            row["valid"] = False
            row["errors"].append("An access request is already in progress for this email.")

    valid_count = sum(1 for row in rows if row["valid"])
    return {
        "filename": file.filename,
        "rows": rows,
        "valid_count": valid_count,
        "invalid_count": len(rows) - valid_count,
    }


@app.post("/api/admin/staff-import/confirm")
def confirm_staff_import(
    payload: dict,
    request: Request,
    user: User = Depends(require_admin),
    db: Session = Depends(get_db),
):
    rows = payload.get("rows")
    if not isinstance(rows, list) or not rows:
        raise HTTPException(422, "No staff rows were supplied.")
    if len(rows) > 500:
        raise HTTPException(422, "Bulk staff imports may contain at most 500 rows.")

    normalized = []
    seen = set()
    for submitted in rows:
        if not isinstance(submitted, dict) or submitted.get("valid") is not True:
            raise HTTPException(422, "Remove invalid rows before confirming the import.")
        full_name = str(submitted.get("full_name") or "").strip()
        email = str(submitted.get("email") or "").strip().lower()
        phone = str(submitted.get("phone") or "").strip()
        role = str(submitted.get("role") or "").strip()
        department = str(submitted.get("department") or "").strip()
        if len(full_name) < 2 or len(full_name) > 160:
            raise HTTPException(422, "Every row must contain a valid full name.")
        if not re.match(r"^[^@\s]+@[^@\s]+\.[^@\s]+$", email) or len(email) > 255:
            raise HTTPException(422, "Every row must contain a valid email address.")
        if len(phone) > 40:
            raise HTTPException(422, "Every phone value must be 40 characters or fewer.")
        if role not in ASSIGNABLE_ROLE_VALUES:
            raise HTTPException(422, "Every row must contain a recognized staff role.")
        if department not in DEPARTMENTS:
            raise HTTPException(422, "Every row must contain a recognized CMRG department.")
        if email in seen:
            raise HTTPException(422, "Remove duplicate email addresses before confirming.")
        seen.add(email)
        normalized.append({
            "full_name": full_name,
            "email": email,
            "phone": phone,
            "role": role,
            "department": department,
        })

    organization = db.query(Organization).filter_by(id=user.organization_id).with_for_update().first()
    if not organization:
        raise HTTPException(404, "Workspace not found.")

    now = datetime.now(timezone.utc)
    invitations = []
    prepared = []
    for row in normalized:
        if db.query(User).filter(func.lower(User.email) == row["email"]).first():
            raise HTTPException(409, f"An account with {row['email']} already exists.")
        if db.query(AccessRequest).filter(
            AccessRequest.organization_id == user.organization_id,
            func.lower(AccessRequest.email) == row["email"],
            AccessRequest.status.in_(("pending_email", "pending_review", "info_requested")),
        ).first():
            raise HTTPException(409, f"An access request is already in progress for {row['email']}.")
        if db.query(StaffInvitation).filter(
            StaffInvitation.organization_id == user.organization_id,
            func.lower(StaffInvitation.email) == row["email"],
            StaffInvitation.status == "pending",
            StaffInvitation.expires_at > now,
        ).first():
            raise HTTPException(409, f"A pending invitation already exists for {row['email']}.")

        token = secrets.token_urlsafe(32)
        invitation = StaffInvitation(
            organization_id=user.organization_id,
            full_name=row["full_name"],
            email=row["email"],
            phone=row["phone"],
            role=row["role"],
            department=row["department"],
            token_hash=hashlib.sha256(token.encode()).hexdigest(),
            expires_at=now + timedelta(days=7),
            invited_by=user.id,
        )
        db.add(invitation)
        db.flush()
        write_audit(db, user, "staff_invitation.created", "staff_invitation", invitation.id, {
            "role": invitation.role,
            "department": invitation.department,
            "bulk_import": True,
        })
        invitations.append(invitation)
        prepared.append((invitation, token))

    db.commit()
    sent = []
    failed = []
    for invitation, token in prepared:
        invitation_url = access_link(request, "staff_invitation", token)
        try:
            send_email(
                invitation.email,
                "You are invited to CMRG Data Collect",
                f"Hello {invitation.full_name},\n\n"
                f"A CMRG administrator invited you to {organization.name} as "
                f"a {invitation.role.replace('_', ' ')} in {invitation.department}.\n\n"
                f"Accept the invitation and set your password here:\n{invitation_url}\n\n"
                "The link expires in 7 days and can be used once.",
                category="staff_invitation",
            )
            sent.append({"id": invitation.id, "email": invitation.email})
        except (smtplib.SMTPException, OSError, RuntimeError) as exc:
            logger.error(
                "Bulk staff invitation email failed category=staff_invitation "
                "invitation_id=%s error_type=%s",
                invitation.id,
                type(exc).__name__,
            )
            failed.append({"id": invitation.id, "email": invitation.email})
    return {
        "sent": sent,
        "failed": failed,
        "created_count": len(invitations),
        "sent_count": len(sent),
        "failed_count": len(failed),
    }


@app.post("/api/admin/users")
def create_user(user: User = Depends(require_admin)):
    raise HTTPException(
        410,
        "Direct account creation is closed. Create an individual staff invitation so the recipient can verify their email and set their own password.",
    )

@app.patch("/api/admin/users/{user_id}")
def update_user(user_id: int, payload: dict, background_tasks: BackgroundTasks,
                user: User = Depends(require_admin), db: Session = Depends(get_db)):
    target = db.query(User).filter_by(id=user_id, organization_id=user.organization_id).first()
    if not target: raise HTTPException(404, "User not found")
    if target.id == user.id and payload.get("active") is False: raise HTTPException(400, "You cannot deactivate your own account")
    for flag in ("active", "tracking_enabled"):
        if flag in payload and not isinstance(payload[flag], bool):
            raise HTTPException(422, f"{flag} must be true or false")
    previous_role, previous_active = target.role, target.active
    if "active" in payload and payload["active"] != target.active:
        target.active = payload["active"]
        target.token_version += 1
    if "tracking_enabled" in payload: target.tracking_enabled = payload["tracking_enabled"]
    if "role" in payload:
        if payload["role"] not in {"enumerator", "supervisor", "research_manager", "situation_room_officer", "data_analyst", "finance", "org_admin"}: raise HTTPException(422, "Invalid role")
        target.role = payload["role"]
    if "department" in payload:
        if payload["department"] not in DEPARTMENTS: raise HTTPException(422, "Invalid department")
        target.department = payload["department"]
    write_audit(db, user, "user.updated", "user", target.id, {k: payload[k] for k in ("active", "role", "department", "tracking_enabled") if k in payload})
    db.commit()
    allowed_live_roles = {"supervisor", "research_manager", "situation_room_officer", "org_admin", "platform_admin", "super_admin"}
    if (previous_active and not target.active) or (previous_role in allowed_live_roles and target.role not in allowed_live_roles):
        background_tasks.add_task(disconnect_user_sockets, target.organization_id, target.id)
    return {"ok": True}

@app.post("/api/submissions/{submission_id}/review")
def review_submission(submission_id: int, payload: dict, user: User = Depends(require_supervisor), db: Session = Depends(get_db)):
    query = db.query(Submission).filter_by(
        id=submission_id,
        organization_id=user.organization_id,
    )
    row = scope_submission_query(query, user, db).first()
    if not row: raise HTTPException(404, "Submission not found")
    status = payload.get("status")
    if status not in {"approved", "rejected", "needs_correction"}: raise HTTPException(422, "Invalid review status")
    note = str(payload.get("note", ""))[:2000]
    row.review_status, row.reviewed_by, row.review_note = status, user.id, note
    write_audit(db, user, "submission.reviewed", "submission", row.id, {"status": status, "note": note})
    db.commit(); return {"id": row.id, "review_status": row.review_status, "review_note": row.review_note}


@app.post("/api/submissions/{submission_id}/claim")
def claim_submission(submission_id: int, payload: SubmissionClaimIn, user: User = Depends(require_supervisor), db: Session = Depends(get_db)):
    row = scope_submission_query(
        db.query(Submission).filter_by(id=submission_id, organization_id=user.organization_id),
        user,
        db,
    ).first()
    if not row:
        raise HTTPException(404, "Submission not found")
    now = datetime.now(timezone.utc)
    claimed_at = row.claimed_at.replace(tzinfo=timezone.utc) if row.claimed_at and row.claimed_at.tzinfo is None else row.claimed_at
    if row.claimed_by and row.claimed_by != user.id:
        if claimed_at and claimed_at + timedelta(minutes=payload.claim_minutes) > now:
            raise HTTPException(409, "Submission is already claimed by another reviewer")
    row.claimed_by = user.id
    row.claimed_at = now
    write_audit(db, user, "submission.claimed", "submission", row.id, {"claim_minutes": payload.claim_minutes})
    db.commit()
    return {"id": row.id, "claimed_by": row.claimed_by, "claimed_at": row.claimed_at.isoformat()}


@app.post("/api/submissions/{submission_id}/resolve")
def resolve_submission(submission_id: int, payload: SubmissionResolutionIn, user: User = Depends(require_supervisor), db: Session = Depends(get_db)):
    row = scope_submission_query(
        db.query(Submission).filter_by(id=submission_id, organization_id=user.organization_id),
        user,
        db,
    ).first()
    if not row:
        raise HTTPException(404, "Submission not found")
    if payload.status == "duplicate":
        if payload.duplicate_of is None:
            raise HTTPException(422, "duplicate_of is required when status is duplicate")
        original = db.query(Submission).filter_by(
            id=payload.duplicate_of,
            organization_id=user.organization_id,
        ).first()
        if not original or original.id == row.id:
            raise HTTPException(404, "Duplicate original submission not found")
        row.duplicate_of = original.id
    if payload.status in {"rejected", "duplicate"}:
        contact_exists = db.query(SupervisorContactLog).filter_by(submission_id=row.id).first()
        if payload.contact_channel is None and contact_exists is None:
            raise HTTPException(422, "A tel/WhatsApp contact log is required before rejecting or marking duplicate")
    if payload.status in {"approved", "rejected", "duplicate"}:
        if payload.status == "approved" and row.claimed_by not in (None, user.id):
            raise HTTPException(409, "Submission is claimed by another reviewer")
    row.review_status = payload.status
    row.reviewed_by = user.id
    row.review_note = payload.resolution_note
    row.resolution_note = payload.resolution_note
    if payload.contact_channel:
        log = SupervisorContactLog(
            submission_id=row.id,
            channel=payload.contact_channel,
            outcome=payload.contact_outcome or "not_recorded",
            note=payload.contact_note,
            reviewer_id=user.id,
        )
        db.add(log)
    write_audit(db, user, "submission.resolved", "submission", row.id, {
        "status": payload.status,
        "resolution_note": payload.resolution_note,
        "duplicate_of": row.duplicate_of,
    })
    db.commit()
    return {
        "id": row.id,
        "review_status": row.review_status,
        "resolution_note": row.resolution_note,
        "duplicate_of": row.duplicate_of,
    }


@app.post("/api/submissions/{submission_id}/overrides")
def add_field_override(submission_id: int, payload: FieldOverrideIn, user: User = Depends(require_supervisor), db: Session = Depends(get_db)):
    row = scope_submission_query(
        db.query(Submission).filter_by(id=submission_id, organization_id=user.organization_id),
        user,
        db,
    ).first()
    if not row:
        raise HTTPException(404, "Submission not found")
    serialized_new = payload.new_value if isinstance(payload.new_value, str) else json.dumps(payload.new_value, ensure_ascii=False)
    serialized_old = row.answers.get(payload.question_code) if isinstance(row.answers, dict) else None
    if serialized_old is not None and not isinstance(serialized_old, str):
        serialized_old = json.dumps(serialized_old, ensure_ascii=False)
    override = FieldOverride(
        submission_id=row.id,
        question_code=payload.question_code,
        old_value=serialized_old,
        new_value=serialized_new,
        reason=payload.reason,
        edited_by=user.id,
    )
    db.add(override)
    write_audit(db, user, "submission.field_override", "submission", row.id, {
        "question_code": payload.question_code,
        "reason": payload.reason,
    })
    db.commit()
    return {"id": override.id, "submission_id": row.id, "question_code": payload.question_code}


def _masked_bank(row: EnumeratorBankDetails) -> dict:
    return {
        "enumerator_id": row.enumerator_id,
        "bank_name": row.bank_name,
        "bank_code": row.bank_code,
        "account_number_last4": row.account_number[-4:],
        "account_name": row.account_name,
    }


@app.put("/api/enumerators/{enumerator_id}/bank-details")
def save_bank_details(enumerator_id: int, payload: BankDetailsIn, user: User = Depends(require_finance), db: Session = Depends(get_db)):
    enumerator = db.query(User).filter_by(
        id=enumerator_id,
        organization_id=user.organization_id,
        role="enumerator",
    ).first()
    if not enumerator:
        raise HTTPException(404, "Enumerator not found")
    row = db.query(EnumeratorBankDetails).filter_by(
        organization_id=user.organization_id,
        enumerator_id=enumerator.id,
    ).first()
    if row is None:
        row = EnumeratorBankDetails(
            organization_id=user.organization_id,
            enumerator_id=enumerator.id,
            updated_by=user.id,
        )
        db.add(row)
    row.bank_name = payload.bank_name
    row.bank_code = payload.bank_code
    row.account_number = payload.account_number
    row.account_name = payload.account_name
    row.updated_by = user.id
    write_audit(db, user, "enumerator.bank_details.updated", "user", enumerator.id, {
        "bank_name": payload.bank_name,
        "bank_code": payload.bank_code,
        "account_number_last4": payload.account_number[-4:],
    }, force_admin_log=True)
    db.commit()
    # The full account number is never echoed back; finance already typed it.
    return _masked_bank(row)


@app.get("/api/enumerators/{enumerator_id}/bank-details")
def read_bank_details(enumerator_id: int, user: User = Depends(require_finance), db: Session = Depends(get_db)):
    row = db.query(EnumeratorBankDetails).filter_by(
        organization_id=user.organization_id,
        enumerator_id=enumerator_id,
    ).first()
    if not row:
        raise HTTPException(404, "No bank details on file")
    return _masked_bank(row)


def _payout_batch_or_404(db: Session, user: User, batch_id: int) -> PayoutBatch:
    batch = db.query(PayoutBatch).filter_by(id=batch_id, organization_id=user.organization_id).first()
    if not batch:
        raise HTTPException(404, "Payout batch not found")
    return batch


def _payout_item_or_404(db: Session, user: User, item_id: int) -> PayoutItem:
    item = db.query(PayoutItem).filter_by(id=item_id, organization_id=user.organization_id).first()
    if not item:
        raise HTTPException(404, "Payout item not found")
    return item


def _payout_batch_summary(db: Session, batch: PayoutBatch) -> dict:
    count, total, paid = db.query(
        func.count(PayoutItem.id),
        func.coalesce(func.sum(PayoutItem.amount_ngn), 0),
        func.coalesce(func.sum(case((PayoutItem.status == "paid", 1), else_=0)), 0),
    ).filter(PayoutItem.batch_id == batch.id).one()
    return {
        "id": batch.id,
        "study_id": batch.study_id,
        "wave_id": batch.wave_id,
        "status": "pending_approval" if batch.status == "unpaid" else batch.status,
        "created_by": batch.created_by,
        "approved_by": batch.approved_by,
        "approved_at": batch.approved_at.isoformat() if batch.approved_at else None,
        "item_count": int(count),
        "paid_count": int(paid),
        "total_ngn": int(total),
    }


@app.post("/api/payout-batches")
def create_payout_batch(payload: PayoutBatchIn, user: User = Depends(require_finance), db: Session = Depends(get_db)):
    wave = db.query(Wave).filter_by(id=payload.wave_id, organization_id=user.organization_id).first()
    if not wave:
        raise HTTPException(404, "Wave not found")
    if wave.rate_per_submission_ngn <= 0:
        raise HTTPException(422, "Set a rate per submission on this wave before creating a payout batch")
    # Approved, non-duplicate submissions in this wave that are not already in any batch.
    candidates = (
        db.query(Submission.id, Submission.enumerator_id)
        .join(Project, and_(Project.id == Submission.project_id, Project.organization_id == Submission.organization_id))
        .outerjoin(PayoutItem, PayoutItem.submission_id == Submission.id)
        .filter(
            Submission.organization_id == user.organization_id,
            Submission.review_status == "approved",
            Submission.duplicate_of.is_(None),
            Project.wave_id == wave.id,
            PayoutItem.id.is_(None),
        )
        .order_by(Submission.id)
        .all()
    )
    if not candidates:
        raise HTTPException(409, "No approved, unpaid submissions are available for this wave")
    batch = PayoutBatch(
        organization_id=user.organization_id,
        study_id=wave.study_id,
        wave_id=wave.id,
        status="unpaid",
        created_by=user.id,
    )
    db.add(batch)
    db.flush()
    db.add_all([
        PayoutItem(
            organization_id=user.organization_id,
            batch_id=batch.id,
            submission_id=submission_id,
            enumerator_id=enumerator_id,
            amount_ngn=wave.rate_per_submission_ngn,
            status="unpaid",
        )
        for submission_id, enumerator_id in candidates
    ])
    write_audit(db, user, "payout_batch.created", "payout_batch", batch.id, {
        "study_id": wave.study_id,
        "wave_id": wave.id,
        "submission_count": len(candidates),
        "rate_ngn": wave.rate_per_submission_ngn,
    }, force_admin_log=True)
    try:
        db.commit()
    except IntegrityError as exc:
        db.rollback()
        raise HTTPException(409, "Another batch claimed some of these submissions; retry") from exc
    db.refresh(batch)
    return _payout_batch_summary(db, batch)


@app.get("/api/payout-batches")
def list_payout_batches(user: User = Depends(require_finance), db: Session = Depends(get_db)):
    batches = db.query(PayoutBatch).filter_by(organization_id=user.organization_id).order_by(PayoutBatch.id.desc()).limit(200).all()
    return [_payout_batch_summary(db, batch) for batch in batches]


@app.get("/api/payout-batches/{batch_id}")
def get_payout_batch(batch_id: int, user: User = Depends(require_finance), db: Session = Depends(get_db)):
    batch = _payout_batch_or_404(db, user, batch_id)
    items = db.query(PayoutItem, User.full_name).join(User, User.id == PayoutItem.enumerator_id).filter(
        PayoutItem.batch_id == batch.id,
    ).order_by(PayoutItem.id).all()
    banked = {
        row[0] for row in db.query(EnumeratorBankDetails.enumerator_id).filter(
            EnumeratorBankDetails.organization_id == user.organization_id,
        ).all()
    }
    return {
        **_payout_batch_summary(db, batch),
        "items": [
            {
                "id": item.id,
                "submission_id": item.submission_id,
                "enumerator_id": item.enumerator_id,
                "enumerator_name": name,
                "amount_ngn": item.amount_ngn,
                "status": item.status,
                "held_reason": item.held_reason,
                "payment_reference": item.payment_reference,
                "has_bank_details": item.enumerator_id in banked,
            }
            for item, name in items
        ],
    }


@app.post("/api/payout-batches/{batch_id}/approve")
def approve_payout_batch(batch_id: int, user: User = Depends(require_admin), db: Session = Depends(get_db)):
    """Second signature: an administrator other than the creator releases the batch."""
    batch = _payout_batch_or_404(db, user, batch_id)
    if batch.status != "unpaid":
        raise HTTPException(409, "Batch is not awaiting approval")
    if batch.created_by == user.id:
        raise HTTPException(403, "A different administrator must approve this batch")
    if not db.query(PayoutItem.id).filter_by(batch_id=batch.id).first():
        raise HTTPException(409, "Batch has no items")
    batch.status = "approved"
    batch.approved_by = user.id
    batch.approved_at = datetime.now(timezone.utc)
    write_audit(db, user, "payout_batch.approved", "payout_batch", batch.id, {"created_by": batch.created_by}, force_admin_log=True)
    db.commit()
    return _payout_batch_summary(db, batch)


@app.post("/api/payout-items/{item_id}/mark-paid")
def mark_payout_paid(item_id: int, payload: PayoutMarkPaidIn, user: User = Depends(require_finance), db: Session = Depends(get_db)):
    item = _payout_item_or_404(db, user, item_id)
    batch = db.get(PayoutBatch, item.batch_id)
    if batch.status not in ("approved", "completed"):
        raise HTTPException(409, "Batch must be approved by a second administrator before payment")
    if item.status == "paid":
        raise HTTPException(409, "Item is already paid; paid items cannot be changed")
    if item.status == "held":
        raise HTTPException(409, "Release the hold before marking this item paid")
    item.status = "paid"
    item.payment_reference = payload.payment_reference
    item.paid_by = user.id
    item.paid_at = datetime.now(timezone.utc)
    db.flush()
    remaining = db.query(PayoutItem.id).filter(PayoutItem.batch_id == batch.id, PayoutItem.status != "paid").first()
    if remaining is None:
        batch.status = "completed"
    write_audit(db, user, "payout_item.paid", "payout_item", item.id, {
        "submission_id": item.submission_id,
        "payment_reference": payload.payment_reference,
        "amount_ngn": item.amount_ngn,
    }, force_admin_log=True)
    db.commit()
    return {"id": item.id, "status": item.status, "payment_reference": item.payment_reference, "batch_status": batch.status}


@app.post("/api/payout-items/{item_id}/hold")
def hold_payout_item(item_id: int, payload: PayoutHoldIn, user: User = Depends(require_finance), db: Session = Depends(get_db)):
    item = _payout_item_or_404(db, user, item_id)
    if item.status != "unpaid":
        raise HTTPException(409, f"Only unpaid items can be held (this item is {item.status})")
    item.status = "held"
    item.held_reason = payload.reason
    write_audit(db, user, "payout_item.held", "payout_item", item.id, {"reason": payload.reason}, force_admin_log=True)
    db.commit()
    return {"id": item.id, "status": item.status, "held_reason": item.held_reason}


@app.post("/api/payout-items/{item_id}/release")
def release_payout_item(item_id: int, user: User = Depends(require_finance), db: Session = Depends(get_db)):
    item = _payout_item_or_404(db, user, item_id)
    if item.status != "held":
        raise HTTPException(409, "Item is not on hold")
    item.status = "unpaid"
    item.held_reason = ""
    write_audit(db, user, "payout_item.released", "payout_item", item.id, {}, force_admin_log=True)
    db.commit()
    return {"id": item.id, "status": item.status}


@app.get("/api/payout-batches/{batch_id}/export.csv")
def export_payout_csv(batch_id: int, user: User = Depends(require_finance), db: Session = Depends(get_db)):
    batch = _payout_batch_or_404(db, user, batch_id)
    if batch.status != "approved":
        raise HTTPException(409, "Only an approved batch with unpaid items can be exported")
    items = db.query(PayoutItem).filter_by(batch_id=batch.id, status="unpaid").order_by(PayoutItem.enumerator_id, PayoutItem.id).all()
    if not items:
        raise HTTPException(409, "No unpaid items to export")
    totals: dict[int, list[int]] = {}
    for item in items:
        entry = totals.setdefault(item.enumerator_id, [0, 0])
        entry[0] += item.amount_ngn
        entry[1] += 1
    banks = {
        row.enumerator_id: row
        for row in db.query(EnumeratorBankDetails).filter(
            EnumeratorBankDetails.organization_id == user.organization_id,
            EnumeratorBankDetails.enumerator_id.in_(list(totals)),
        ).all()
    }
    missing = sorted(set(totals) - set(banks))
    if missing:
        # Never silently drop someone from a payment run: stop and name the gap.
        raise HTTPException(409, {
            "message": "Bank details are missing; add them or hold these enumerators' items first",
            "enumerator_ids": missing,
        })
    study_code = ""
    if batch.study_id:
        study = db.get(Study, batch.study_id)
        study_code = study.study_code if study else ""
    buf = io.StringIO(newline="")
    writer = csv.writer(buf)
    writer.writerow([
        "account_number", "account_name", "bank_name", "bank_code",
        "amount_ngn", "study_code", "approved_count",
    ])
    for enumerator_id, (amount, count) in totals.items():
        bank = banks[enumerator_id]
        writer.writerow([_spreadsheet_safe_cell(v) for v in (
            bank.account_number, bank.account_name, bank.bank_name, bank.bank_code,
            amount, study_code, count,
        )])
    write_audit(db, user, "payout_batch.exported", "payout_batch", batch.id, {
        "format": "csv", "rows": len(totals), "total_ngn": sum(v[0] for v in totals.values()),
    }, force_admin_log=True)
    db.commit()
    return StreamingResponse(
        iter([buf.getvalue()]),
        media_type="text/csv",
        headers={
            "Content-Disposition": f'attachment; filename="payout-batch-{batch.id}.csv"',
            "Cache-Control": "no-store",
        },
    )


@app.get("/api/admin/audit-logs")
def audit_logs(limit: int = 200, user: User = Depends(require_admin), db: Session = Depends(get_db)):
    limit = max(1, min(limit, 500))
    rows = db.query(AdminAuditLog).filter_by(organization_id=user.organization_id).order_by(AdminAuditLog.created_at.desc()).limit(limit).all()
    return [{"id": r.id, "actor_id": r.actor_id, "action": r.action, "resource_type": r.resource_type,
             "resource_id": r.resource_id, "details": r.details, "source_ip_hash": r.source_ip_hash,
             "created_at": r.created_at.isoformat()} for r in rows]

@app.post("/api/media")
async def upload_media(file: UploadFile = File(...), submission_id: int | None = None,
                       upload_key: str | None = FormField(None, max_length=100),
                       user: User = Depends(current_user), db: Session = Depends(get_db)):
    if user.role == "researcher":
        raise HTTPException(403, "Researcher accounts cannot upload field media")
    allowed = {"image/jpeg", "image/png", "image/webp", "audio/mpeg", "audio/mp4", "audio/x-m4a", "audio/aac", "audio/ogg", "audio/wav",
               "audio/x-wav", "audio/webm", "video/mp4", "video/webm", "video/quicktime", "application/pdf"}
    content_type = (file.content_type or "application/octet-stream").lower()
    if content_type not in allowed: raise HTTPException(415, "Unsupported media type")
    if upload_key is not None and not re.fullmatch(r"[A-Za-z0-9._:-]{1,100}", upload_key):
        raise HTTPException(422, "Invalid media upload key")
    submission = None
    if submission_id is not None:
        submission = db.query(Submission).filter_by(id=submission_id, organization_id=user.organization_id).first()
        if not submission: raise HTTPException(404, "Submission not found")
        if user.role == "enumerator":
            if submission.enumerator_id != user.id:
                raise HTTPException(403, "You can only attach media to your own interview")
        elif user.role == "supervisor":
            if not _supervisor_media_project_access(user, db, submission=submission):
                raise HTTPException(404, "Submission not found")
        else:
            raise HTTPException(403, "Submission-linked media upload is restricted to the enumerator or a project-member supervisor")
    data = await file.read(50 * 1024 * 1024 + 1)
    if len(data) > 50 * 1024 * 1024: raise HTTPException(413, "Media exceeds 50 MB")
    digest = hashlib.sha256(data).hexdigest()
    existing = None
    if upload_key is not None:
        existing = db.query(MediaAsset).filter_by(
            organization_id=user.organization_id,
            uploader_id=user.id,
            upload_key=upload_key,
        ).first()
    if existing:
        if (existing.sha256 != digest or existing.size_bytes != len(data)
                or existing.content_type != content_type):
            raise HTTPException(409, "Media upload key was already used for different content")
        return {"id": existing.id, "submission_id": existing.submission_id,
                "name": existing.original_name, "content_type": existing.content_type,
                "size_bytes": existing.size_bytes, "sha256": existing.sha256}
    ext = os.path.splitext(os.path.basename(file.filename or ""))[1].lower()
    if not re.fullmatch(r"\.[a-z0-9]{1,8}", ext): ext = mimetypes.guess_extension(content_type) or ".bin"
    stored = secrets.token_hex(20) + ext
    folder = os.path.join(settings.upload_dir, str(user.organization_id)); os.makedirs(folder, exist_ok=True)
    stored_path = os.path.join(folder, stored)
    with open(stored_path, "xb") as out: out.write(data)
    asset = MediaAsset(organization_id=user.organization_id, submission_id=submission.id if submission else None,
        uploader_id=user.id, upload_key=upload_key,
        original_name=os.path.basename(file.filename or "upload"), stored_name=stored,
        content_type=content_type, size_bytes=len(data), sha256=digest)
    try:
        db.add(asset); db.flush()
        write_audit(db, user, "media.uploaded", "media", asset.id, {"sha256": digest, "size": len(data)})
        db.commit()
    except IntegrityError as exc:
        db.rollback()
        if os.path.exists(stored_path):
            os.remove(stored_path)
        if upload_key is not None:
            existing = db.query(MediaAsset).filter_by(
                organization_id=user.organization_id,
                uploader_id=user.id,
                upload_key=upload_key,
            ).first()
            if existing and existing.sha256 == digest and existing.size_bytes == len(data) and existing.content_type == content_type:
                return {"id": existing.id, "submission_id": existing.submission_id,
                        "name": existing.original_name, "content_type": existing.content_type,
                        "size_bytes": existing.size_bytes, "sha256": existing.sha256}
        raise HTTPException(409, "Media upload could not be committed safely") from exc
    except SQLAlchemyError:
        db.rollback()
        if os.path.exists(stored_path):
            os.remove(stored_path)
        raise
    return {"id": asset.id, "submission_id": asset.submission_id, "name": asset.original_name,
            "content_type": asset.content_type, "size_bytes": asset.size_bytes, "sha256": digest}

def media_transcript_data(transcript: MediaTranscript | None) -> dict | None:
    if transcript is None:
        return None
    return {
        "id": transcript.id,
        "text": transcript.transcript_text,
        "model_name": transcript.model_name,
        "language": transcript.language,
        "language_probability": transcript.language_probability,
        "confidence_score": transcript.confidence_score,
        "no_speech_probability": transcript.no_speech_probability,
        "quality_status": transcript.quality_status,
        "quality_warning": transcript.quality_warning,
        "created_at": _iso_timestamp(transcript.created_at),
    }


@app.post("/api/media/{media_id}/transcribe")
async def transcribe_submission_media(
    media_id: int,
    user: User = Depends(require_supervisor),
    db: Session = Depends(get_db),
):
    asset = db.query(MediaAsset).filter_by(
        id=media_id,
        organization_id=user.organization_id,
    ).first()
    if not asset or not asset.submission_id or not asset.content_type.startswith("audio/"):
        raise HTTPException(404, "Uploaded interview audio not found")
    submission = db.query(Submission).filter_by(
        id=asset.submission_id,
        organization_id=user.organization_id,
    ).first()
    if not submission or (
        user.role == "supervisor"
        and not _supervisor_media_project_access(user, db, submission=submission)
    ):
        raise HTTPException(404, "Uploaded interview audio not found")

    stored_path = os.path.join(
        settings.upload_dir,
        str(user.organization_id),
        asset.stored_name,
    )
    if not os.path.isfile(stored_path):
        raise HTTPException(404, "Stored audio file is unavailable")
    digest = hashlib.sha256()
    actual_size = 0
    with open(stored_path, "rb") as media_file:
        for chunk in iter(lambda: media_file.read(1024 * 1024), b""):
            actual_size += len(chunk)
            digest.update(chunk)
    if actual_size != asset.size_bytes or digest.hexdigest() != asset.sha256:
        write_audit(db, user, "media.integrity_failed", "media", asset.id, {
            "submission_id": submission.id,
            "actual_size_bytes": actual_size,
        })
        db.commit()
        raise HTTPException(409, "Stored media failed integrity verification")

    try:
        result = await run_in_threadpool(transcribe_audio_file, stored_path)
    except ModelUnavailableError as exc:
        raise HTTPException(503, str(exc)) from exc
    except AudioDecodeError as exc:
        raise HTTPException(422, str(exc)) from exc
    except AudioDurationError as exc:
        raise HTTPException(413, str(exc)) from exc

    transcript = MediaTranscript(
        media_asset_id=asset.id,
        generated_by=user.id,
        **result,
    )
    db.add(transcript)
    db.flush()
    write_audit(db, user, "media.transcribed", "media", asset.id, {
        "submission_id": submission.id,
        "transcript_id": transcript.id,
        "model_name": transcript.model_name,
        "quality_status": transcript.quality_status,
        "confidence_score": transcript.confidence_score,
    })
    db.commit()
    db.refresh(transcript)
    return media_transcript_data(transcript)


def identity_verification_data(row: IdentityVerification, db: Session) -> dict:
    asset = db.get(MediaAsset, row.media_asset_id)
    enumerator = db.get(User, row.enumerator_id)
    return {
        "id": row.id,
        "assignment_id": row.assignment_id,
        "enumerator_id": row.enumerator_id,
        "enumerator_name": enumerator.full_name if enumerator else "",
        "media_asset_id": row.media_asset_id,
        "media_sha256": asset.sha256 if asset else None,
        "upload_key": row.upload_key,
        "latitude": row.latitude,
        "longitude": row.longitude,
        "accuracy": row.accuracy,
        "captured_at": _iso_timestamp(row.captured_at),
        "gps_captured_at": _iso_timestamp(row.gps_captured_at),
        "challenge": row.challenge,
        "consent_given": row.consent_given,
        "consented_at": _iso_timestamp(row.consented_at),
        "status": row.status,
        "created_at": _iso_timestamp(row.created_at),
        "submitted_at": _iso_timestamp(row.submitted_at),
        "reviewed_at": _iso_timestamp(row.reviewed_at),
        "reviewed_by": row.reviewed_by,
        "review_note": row.review_note,
    }


def _identity_timestamps_match(row: IdentityVerification, payload: IdentityVerificationCreateIn) -> bool:
    def as_utc(value: datetime) -> datetime:
        return value.replace(tzinfo=timezone.utc) if value.tzinfo is None else value.astimezone(timezone.utc)

    return (
        row.assignment_id == payload.assignment_id
        and row.media_asset_id == payload.media_asset_id
        and row.latitude == payload.latitude
        and row.longitude == payload.longitude
        and row.accuracy == payload.accuracy
        and as_utc(row.captured_at) == as_utc(payload.captured_at)
        and as_utc(row.gps_captured_at) == as_utc(payload.gps_captured_at)
        and row.challenge == payload.challenge
        and row.consent_given == payload.consent_given
        and as_utc(row.consented_at) == as_utc(payload.consented_at)
    )


@app.post("/api/identity-verifications")
def create_identity_verification(
    payload: IdentityVerificationCreateIn,
    user: User = Depends(current_user),
    db: Session = Depends(get_db),
):
    if user.role != "enumerator":
        raise HTTPException(403, "Identity capture is available to enumerator accounts only")
    if not payload.consent_given:
        raise HTTPException(422, "Consent is required before submitting an identity capture")

    now = datetime.now(timezone.utc)

    def as_utc(value: datetime) -> datetime:
        return value.replace(tzinfo=timezone.utc) if value.tzinfo is None else value.astimezone(timezone.utc)

    if any(as_utc(value) > now + timedelta(minutes=5) for value in (
        payload.captured_at, payload.gps_captured_at, payload.consented_at,
    )):
        raise HTTPException(422, "Identity capture timestamps cannot be in the future")

    assignment = db.query(Assignment).filter_by(
        id=payload.assignment_id,
        organization_id=user.organization_id,
        enumerator_id=user.id,
    ).first()
    if not assignment:
        raise HTTPException(404, "Assignment not found for this enumerator")

    asset = db.query(MediaAsset).filter_by(
        id=payload.media_asset_id,
        organization_id=user.organization_id,
        uploader_id=user.id,
        upload_key=payload.upload_key,
    ).first()
    if (
        not asset
        or asset.submission_id is not None
        or not asset.content_type.startswith("image/")
    ):
        raise HTTPException(404, "Uploaded selfie media not found for this capture")
    stored_path = os.path.join(
        settings.upload_dir, str(user.organization_id), asset.stored_name,
    )
    if not os.path.isfile(stored_path):
        raise HTTPException(409, "Uploaded selfie media is not available for review")

    existing = db.query(IdentityVerification).filter_by(
        organization_id=user.organization_id,
        enumerator_id=user.id,
        upload_key=payload.upload_key,
    ).first()
    if existing:
        if not _identity_timestamps_match(existing, payload):
            raise HTTPException(409, "Identity upload key was already used for different capture metadata")
        return identity_verification_data(existing, db)

    row = IdentityVerification(
        organization_id=user.organization_id,
        assignment_id=assignment.id,
        enumerator_id=user.id,
        media_asset_id=asset.id,
        upload_key=payload.upload_key,
        latitude=payload.latitude,
        longitude=payload.longitude,
        accuracy=payload.accuracy,
        captured_at=as_utc(payload.captured_at),
        gps_captured_at=as_utc(payload.gps_captured_at),
        challenge=payload.challenge,
        consent_given=True,
        consented_at=as_utc(payload.consented_at),
        status="pending_review",
        created_at=now,
    )
    db.add(row)
    try:
        db.flush()
        write_audit(db, user, "identity_verification.created", "identity_verification", row.id, {
            "assignment_id": assignment.id,
            "media_asset_id": asset.id,
            "media_sha256": asset.sha256,
            "challenge": row.challenge,
        })
        db.commit()
        db.refresh(row)
    except IntegrityError:
        db.rollback()
        existing = db.query(IdentityVerification).filter_by(
            organization_id=user.organization_id,
            enumerator_id=user.id,
            upload_key=payload.upload_key,
        ).first()
        if existing and _identity_timestamps_match(existing, payload):
            return identity_verification_data(existing, db)
        raise HTTPException(409, "Identity capture could not be committed safely")
    return identity_verification_data(row, db)


@app.get("/api/identity-verifications")
def list_identity_verifications(
    status: str | None = None,
    user: User = Depends(current_user),
    db: Session = Depends(get_db),
):
    allowed_statuses = {"pending_review", "verified", "failed", "cancelled", "expired"}
    if status is not None and status not in allowed_statuses:
        raise HTTPException(422, "Invalid identity review status")
    query = db.query(IdentityVerification).filter_by(
        organization_id=user.organization_id,
    )
    if user.role == "enumerator":
        query = query.filter_by(enumerator_id=user.id)
    elif user.role in (
        "supervisor", "research_manager", "situation_room_officer",
        "org_admin", "platform_admin", "super_admin",
    ):
        query = query.filter(IdentityVerification.submitted_at.is_not(None))
        if user.role == "supervisor":
            query = query.filter(
                IdentityVerification.assignment_id.in_(
                    _supervisor_assignment_ids(user, db),
                ),
            )
    else:
        raise HTTPException(403, "Identity verification access denied")
    if status is not None:
        query = query.filter_by(status=status)
    rows = query.order_by(IdentityVerification.created_at.desc()).limit(200).all()
    return [identity_verification_data(row, db) for row in rows]


@app.post("/api/identity-verifications/{verification_id}/submit")
def submit_identity_verification(
    verification_id: int,
    user: User = Depends(current_user),
    db: Session = Depends(get_db),
):
    if user.role != "enumerator":
        raise HTTPException(403, "Only the capture owner can submit identity verification")
    row = db.query(IdentityVerification).filter_by(
        id=verification_id,
        organization_id=user.organization_id,
        enumerator_id=user.id,
    ).with_for_update().first()
    if not row:
        raise HTTPException(404, "Identity capture not found")
    if row.status != "pending_review":
        raise HTTPException(409, "This identity capture is no longer pending review")
    if row.submitted_at is None:
        row.submitted_at = datetime.now(timezone.utc)
        write_audit(db, user, "identity_verification.submitted", "identity_verification", row.id, {
            "assignment_id": row.assignment_id,
            "media_asset_id": row.media_asset_id,
        })
        db.commit()
        db.refresh(row)
    return identity_verification_data(row, db)


@app.post("/api/identity-verifications/{verification_id}/cancel")
def cancel_identity_verification(
    verification_id: int,
    user: User = Depends(current_user),
    db: Session = Depends(get_db),
):
    if user.role != "enumerator":
        raise HTTPException(403, "Only the capture owner can cancel identity verification")
    row = db.query(IdentityVerification).filter_by(
        id=verification_id,
        organization_id=user.organization_id,
        enumerator_id=user.id,
    ).with_for_update().first()
    if not row:
        raise HTTPException(404, "Identity capture not found")
    if row.status != "pending_review":
        raise HTTPException(409, "This identity capture is no longer pending review")
    row.status = "cancelled"
    write_audit(db, user, "identity_verification.cancelled", "identity_verification", row.id)
    db.commit()
    db.refresh(row)
    return identity_verification_data(row, db)


@app.post("/api/identity-verifications/{verification_id}/review")
def review_identity_verification(
    verification_id: int,
    payload: IdentityVerificationReviewIn,
    user: User = Depends(require_supervisor),
    db: Session = Depends(get_db),
):
    row = db.query(IdentityVerification).filter_by(
        id=verification_id,
        organization_id=user.organization_id,
    ).with_for_update().first()
    if not row or row.submitted_at is None:
        raise HTTPException(404, "Submitted identity capture not found")
    if user.role == "supervisor" and not _supervisor_media_project_access(
        user,
        db,
        identity_capture=row,
    ):
        raise HTTPException(404, "Submitted identity capture not found")
    if row.status != "pending_review":
        if row.status == payload.status and row.review_note == payload.note:
            return identity_verification_data(row, db)
        raise HTTPException(409, "This identity capture has already been reviewed")
    row.status = payload.status
    row.reviewed_by = user.id
    row.reviewed_at = datetime.now(timezone.utc)
    row.review_note = payload.note.strip()
    write_audit(db, user, "identity_verification.reviewed", "identity_verification", row.id, {
        "status": row.status,
        "note": row.review_note,
    })
    db.commit()
    db.refresh(row)
    return identity_verification_data(row, db)


@app.get("/api/media/{media_id}")
def download_media(media_id: int, user: User = Depends(current_user), db: Session = Depends(get_db)):
    asset = db.query(MediaAsset).filter_by(id=media_id, organization_id=user.organization_id).first()
    if not asset: raise HTTPException(404, "Media not found")
    identity_capture = db.query(IdentityVerification).filter_by(
        media_asset_id=asset.id,
        organization_id=user.organization_id,
    ).first()
    submission = None
    if asset.submission_id is not None:
        submission = db.query(Submission).filter_by(
            id=asset.submission_id, organization_id=user.organization_id,
        ).first()
        if not submission:
            raise HTTPException(404, "Media not found")
    if user.role == "enumerator":
        if asset.uploader_id != user.id:
            raise HTTPException(403, "Media access denied")
    elif user.role not in ("supervisor", "research_manager", "situation_room_officer", "org_admin", "platform_admin", "super_admin"):
        raise HTTPException(403, "Media access denied")
    elif asset.submission_id is None and not (
        identity_capture
        and identity_capture.submitted_at is not None
        and identity_capture.status != "cancelled"
    ):
        raise HTTPException(404, "Media not found")
    if user.role == "supervisor" and not _supervisor_media_project_access(
        user,
        db,
        submission=submission,
        identity_capture=identity_capture,
    ):
        raise HTTPException(404, "Media not found")
    path = os.path.join(settings.upload_dir, str(user.organization_id), asset.stored_name)
    if not os.path.isfile(path): raise HTTPException(404, "Media file unavailable")
    actual_size = os.path.getsize(path)
    digest_matches = True
    if not asset.content_type.startswith("audio/"):
        digest = hashlib.sha256()
        with open(path, "rb") as media_file:
            for chunk in iter(lambda: media_file.read(1024 * 1024), b""):
                digest.update(chunk)
        digest_matches = digest.hexdigest() == asset.sha256
    if actual_size != asset.size_bytes or not digest_matches:
        write_audit(db, user, "media.integrity_failed", "media", asset.id, {
            "submission_id": asset.submission_id,
            "identity_verification_id": identity_capture.id if identity_capture else None,
            "actual_size_bytes": actual_size,
        })
        db.commit()
        raise HTTPException(409, "Stored media failed integrity verification")
    write_audit(db, user, "media.viewed", "media", asset.id, {
        "submission_id": asset.submission_id,
        "identity_verification_id": identity_capture.id if identity_capture else None,
        "content_type": asset.content_type,
        "size_bytes": asset.size_bytes,
    })
    db.commit()
    response_options = {
        "media_type": asset.content_type,
        "headers": {"Cache-Control": "no-store", "X-Content-Type-Options": "nosniff"},
    }
    if not asset.content_type.startswith("audio/"):
        response_options["filename"] = asset.original_name
    return FileResponse(path, **response_options)

@app.get("/api/submissions/{submission_id}/media")
def list_submission_media(submission_id: int, user: User = Depends(require_supervisor), db: Session = Depends(get_db)):
    submission = db.query(Submission).filter_by(
        id=submission_id, organization_id=user.organization_id,
    ).first()
    if not submission:
        raise HTTPException(404, "Submission not found")
    if user.role == "supervisor" and not _supervisor_media_project_access(
        user,
        db,
        submission=submission,
    ):
        raise HTTPException(404, "Submission not found")
    assets = db.query(MediaAsset).filter_by(
        submission_id=submission.id, organization_id=user.organization_id,
    ).order_by(MediaAsset.id.asc()).all()
    latest_transcripts = {}
    if assets:
        for transcript in db.query(MediaTranscript).filter(
            MediaTranscript.media_asset_id.in_([asset.id for asset in assets]),
        ).order_by(MediaTranscript.id.desc()).all():
            latest_transcripts.setdefault(transcript.media_asset_id, transcript)
    media = [{
        "id": asset.id,
        "name": asset.original_name,
        "content_type": asset.content_type,
        "size_bytes": asset.size_bytes,
        "sha256": asset.sha256,
        "audio_review_status": asset.audio_review_status,
        "audio_review_note": asset.audio_review_note,
        "audio_reviewed_at": _iso_timestamp(asset.audio_reviewed_at),
        "created_at": _iso_timestamp(asset.created_at),
        "available": os.path.isfile(os.path.join(
            settings.upload_dir, str(user.organization_id), asset.stored_name,
        )),
        "transcript": media_transcript_data(latest_transcripts.get(asset.id)),
    } for asset in assets]
    write_audit(db, user, "submission.media_listed", "submission", submission.id, {
        "media_count": len(media),
    })
    db.commit()
    return media


@app.patch("/api/media/{media_id}/review")
def review_audio_media(
    media_id: int,
    payload: AudioReviewIn,
    user: User = Depends(require_supervisor),
    db: Session = Depends(get_db),
):
    asset = db.query(MediaAsset).filter_by(
        id=media_id,
        organization_id=user.organization_id,
    ).with_for_update().first()
    if not asset or not asset.content_type.lower().startswith("audio/"):
        raise HTTPException(404, "Uploaded interview audio not found")
    submission = db.query(Submission).filter_by(
        id=asset.submission_id,
        organization_id=user.organization_id,
    ).first() if asset.submission_id is not None else None
    if not submission:
        raise HTTPException(404, "Uploaded interview audio not found")
    if user.role == "supervisor" and not _supervisor_media_project_access(
        user,
        db,
        submission=submission,
    ):
        raise HTTPException(404, "Uploaded interview audio not found")

    note = payload.note.strip()
    if (
        asset.audio_review_status == payload.status
        and asset.audio_review_note == note
    ):
        return {
            "id": asset.id,
            "audio_review_status": asset.audio_review_status,
            "audio_review_note": asset.audio_review_note,
            "audio_reviewed_at": _iso_timestamp(asset.audio_reviewed_at),
        }

    previous_status = asset.audio_review_status
    asset.audio_review_status = payload.status
    asset.audio_review_note = note
    asset.audio_reviewed_by = user.id if payload.status != "pending" else None
    asset.audio_reviewed_at = (
        datetime.now(timezone.utc) if payload.status != "pending" else None
    )
    write_audit(
        db,
        user,
        "media.audio_reviewed",
        "media",
        asset.id,
        {
            "submission_id": submission.id,
            "previous_status": previous_status,
            "status": asset.audio_review_status,
        },
        force_admin_log=True,
    )
    db.commit()
    return {
        "id": asset.id,
        "audio_review_status": asset.audio_review_status,
        "audio_review_note": asset.audio_review_note,
        "audio_reviewed_at": _iso_timestamp(asset.audio_reviewed_at),
    }


async def odk_session(client):
    base = os.getenv("ODK_CENTRAL_URL", "").rstrip("/")
    email, password = os.getenv("ODK_CENTRAL_EMAIL", ""), os.getenv("ODK_CENTRAL_PASSWORD", "")
    if not (base and email and password): raise HTTPException(503, "ODK Central credentials are not configured")
    response = await client.post(base + "/v1/sessions", json={"email": email, "password": password})
    if response.status_code >= 400: raise HTTPException(502, "ODK Central authentication failed")
    token = response.json().get("token")
    if not token: raise HTTPException(502, "ODK Central did not return a session token")
    return base, token

@app.get("/api/integrations/odk/health")
async def odk_health(user: User = Depends(require_platform_odk_access)):
    import httpx
    if not all(os.getenv(k) for k in ("ODK_CENTRAL_URL", "ODK_CENTRAL_EMAIL", "ODK_CENTRAL_PASSWORD")):
        return {"configured": False, "connected": False, "message": "Set ODK_CENTRAL_URL, ODK_CENTRAL_EMAIL and ODK_CENTRAL_PASSWORD on the server."}
    try:
        async with httpx.AsyncClient(timeout=15) as client:
            base, token = await odk_session(client)
            response = await client.get(base + "/v1/projects", headers={"Authorization": f"Bearer {token}"})
        if response.status_code >= 400: return {"configured": True, "connected": False, "status_code": response.status_code}
        return {"configured": True, "connected": True, "projects": len(response.json())}
    except (httpx.HTTPError, HTTPException) as exc:
        return {"configured": True, "connected": False, "message": str(exc)[:300]}

@app.get("/api/integrations/odk/projects")
async def odk_projects(user: User = Depends(require_platform_odk_access)):
    import httpx
    async with httpx.AsyncClient(timeout=30) as client:
        base, token = await odk_session(client)
        response = await client.get(base + "/v1/projects", headers={"Authorization": f"Bearer {token}"})
    if response.status_code >= 400: raise HTTPException(502, "ODK Central project request failed")
    return response.json()

@app.get("/api/integrations/odk/projects/{project_id}/forms")
async def odk_project_forms(project_id: int, user: User = Depends(require_platform_odk_access)):
    import httpx
    async with httpx.AsyncClient(timeout=30) as client:
        base, token = await odk_session(client)
        response = await client.get(f"{base}/v1/projects/{project_id}/forms", headers={"Authorization": f"Bearer {token}"})
    if response.status_code >= 400: raise HTTPException(502, "ODK Central form listing failed")
    return response.json()

@app.get("/api/integrations/odk/projects/{project_id}/forms/{xml_form_id}")
async def odk_form_detail(project_id: int, xml_form_id: str, user: User = Depends(require_platform_odk_access)):
    import httpx
    async with httpx.AsyncClient(timeout=30) as client:
        base, token = await odk_session(client)
        response = await client.get(f"{base}/v1/projects/{project_id}/forms/{xml_form_id}", headers={"Authorization":f"Bearer {token}", "X-Extended-Metadata":"true"})
    if response.status_code >= 400: raise HTTPException(502, "ODK Central form detail request failed")
    return response.json()

@app.get("/api/integrations/odk/projects/{project_id}/forms/{xml_form_id}/xml")
async def odk_form_xml(project_id: int, xml_form_id: str, user: User = Depends(require_platform_odk_access)):
    import httpx
    async with httpx.AsyncClient(timeout=30) as client:
        base, token = await odk_session(client)
        response = await client.get(f"{base}/v1/projects/{project_id}/forms/{xml_form_id}.xml", headers={"Authorization":f"Bearer {token}"})
    if response.status_code >= 400: raise HTTPException(502, "ODK Central form XML download failed")
    return Response(response.content, media_type=response.headers.get("content-type", "application/xml"))

@app.get("/api/integrations/odk/projects/{project_id}/forms/{xml_form_id}/submissions.csv")
async def odk_submission_csv(project_id: int, xml_form_id: str, user: User = Depends(require_platform_odk_access)):
    import httpx
    async with httpx.AsyncClient(timeout=120) as client:
        base, token = await odk_session(client)
        response = await client.get(f"{base}/v1/projects/{project_id}/forms/{xml_form_id}/submissions.csv", headers={"Authorization":f"Bearer {token}"})
    if response.status_code >= 400: raise HTTPException(502, "ODK Central submission export failed")
    return Response(response.content, media_type="text/csv", headers={"Content-Disposition":f'attachment; filename="odk-{xml_form_id}.csv"'})

@app.post("/api/integrations/odk/projects/{project_id}/forms/{xml_form_id}/submissions")
async def odk_push_submission(project_id: int, xml_form_id: str, request: Request, user: User = Depends(require_platform_odk_access)):
    import httpx
    content_type = request.headers.get("content-type", "")
    if "xml" not in content_type.lower(): raise HTTPException(415, "ODK Central requires an XML submission payload")
    payload = await request.body()
    if len(payload) > 20 * 1024 * 1024: raise HTTPException(413, "ODK submission XML exceeds 20 MB")
    async with httpx.AsyncClient(timeout=90) as client:
        base, token = await odk_session(client)
        response = await client.post(f"{base}/v1/projects/{project_id}/forms/{xml_form_id}/submissions", content=payload, headers={"Authorization":f"Bearer {token}", "Content-Type":content_type})
    if response.status_code >= 400: raise HTTPException(response.status_code if response.status_code < 500 else 502, f"ODK Central rejected the submission: {response.text[:500]}")
    return {"accepted":True, "status_code":response.status_code, "response":response.text[:1000]}

@app.get("/api/submissions")
def list_submissions(status: str | None = None, offset: int | None = None,
                     page: int | None = None, limit: int = 50, search: str | None = None,
                     user: User = Depends(require_data_access), db: Session = Depends(get_db)):
    query = db.query(Submission).filter_by(organization_id=user.organization_id)
    query = scope_submission_query(query, user, db)
    if status: query = query.filter_by(review_status=status)
    limit = max(1, min(limit, 200))
    page = max(1, page or 1)
    offset = max(0, offset) if offset is not None else (page - 1) * limit
    if search and search.strip():
        term = f"%{search.strip()[:120]}%"
        matching_form_ids = db.query(Form.id).filter(
            Form.organization_id == user.organization_id,
            Form.title.ilike(term),
        )
        matching_user_ids = db.query(User.id).filter(
            User.organization_id == user.organization_id,
            User.full_name.ilike(term),
        )
        query = query.filter(or_(
            Submission.instance_id.ilike(term),
            Submission.form_id.in_(matching_form_ids),
            Submission.enumerator_id.in_(matching_user_ids),
        ))
    rows = query.order_by(Submission.submitted_at.desc(), Submission.id.desc()).offset(
        offset,
    ).limit(limit).all()
    form_ids = {row.form_id for row in rows}
    version_ids = {row.form_version_id for row in rows if row.form_version_id is not None}
    user_ids = {row.enumerator_id for row in rows} | {
        row.reviewed_by for row in rows if row.reviewed_by is not None
    }
    assignment_ids = {row.assignment_id for row in rows if row.assignment_id is not None}
    forms_by_id = {form.id: form for form in db.query(Form).filter(
        Form.organization_id == user.organization_id, Form.id.in_(form_ids),
    ).all()} if form_ids else {}
    versions_by_id = {version.id: version for version in db.query(FormVersion).filter(
        FormVersion.id.in_(version_ids),
    ).all()} if version_ids else {}
    users_by_id = {person.id: person for person in db.query(User).filter(
        User.organization_id == user.organization_id, User.id.in_(user_ids),
    ).all()} if user_ids else {}
    assignments_by_id = {assignment.id: assignment for assignment in db.query(Assignment).filter(
        Assignment.organization_id == user.organization_id,
        Assignment.id.in_(assignment_ids),
    ).all()} if assignment_ids else {}
    return [{"id": r.id, "form_id": r.form_id, "form_version_id": r.form_version_id,
             "assignment_id": r.assignment_id,
             "form_version_number": versions_by_id[r.form_version_id].version_number
             if r.form_version_id in versions_by_id else None,
             "form_title": versions_by_id[r.form_version_id].title
             if r.form_version_id in versions_by_id else (forms_by_id[r.form_id].title if r.form_id in forms_by_id else ""),
             "project_id": assignments_by_id[r.assignment_id].project_id
             if r.assignment_id in assignments_by_id
             else (forms_by_id[r.form_id].project_id if r.form_id in forms_by_id else None),
             "enumerator_id": r.enumerator_id, "instance_id": r.instance_id,
             "answers": r.answers, "quality_flags": r.quality_flags, "review_status": r.review_status,
             "enumerator_name": users_by_id[r.enumerator_id].full_name if r.enumerator_id in users_by_id else "",
             "enumerator_email": users_by_id[r.enumerator_id].email if r.enumerator_id in users_by_id else "",
             "reviewed_by": r.reviewed_by,
             "reviewer_name": users_by_id[r.reviewed_by].full_name if r.reviewed_by in users_by_id else "",
             "latitude": r.latitude, "longitude": r.longitude, "gps_accuracy": r.gps_accuracy,
             "geofence_verified": r.geofence_verified,
             "location_verification": "client_reported_server_checked",
             "gps_captured_at": _iso_timestamp(r.gps_captured_at),
             "device_started_at": _iso_timestamp(r.device_started_at),
             "device_finished_at": _iso_timestamp(r.device_finished_at),
             "device_submitted_at": _iso_timestamp(r.device_submitted_at),
             "elapsed_duration_seconds": r.elapsed_duration_seconds,
             "active_duration_seconds": r.active_duration_seconds,
             "duration_seconds": r.duration_seconds,
             "pause_count": r.pause_count,
             "timing_events": r.timing_events or [],
             "review_note": r.review_note, "submitted_at": _iso_timestamp(r.submitted_at)} for r in rows]

def _iso_timestamp(value: datetime | None) -> str | None:
    if value is None:
        return None
    if value.tzinfo is None:
        value = value.replace(tzinfo=timezone.utc)
    return value.isoformat()

def export_rows(
    user,
    db,
    project_id: int | None = None,
    form_id: int | None = None,
    review_status: str | None = None,
    date_from: date | None = None,
    date_to: date | None = None,
    include_answers: bool = False,
):
    allowed_review_statuses = {"pending", "approved", "rejected", "needs_correction"}
    if review_status is not None and review_status not in allowed_review_statuses:
        raise HTTPException(422, "Invalid review status filter")
    if date_from is not None and date_to is not None and date_from > date_to:
        raise HTTPException(422, "Start date must not be after end date")

    query = db.query(Submission).filter_by(organization_id=user.organization_id)
    query = scope_submission_query(query, user, db)
    if project_id is not None:
        project = db.query(Project).filter_by(
            id=project_id,
            organization_id=user.organization_id,
        ).first()
        if not project or not _project_data_access(project, user, db):
            raise HTTPException(404, "Project not found")
        project_assignment_ids = db.query(Assignment.id).filter_by(
            organization_id=user.organization_id,
            project_id=project_id,
        )
        query = query.join(Form, Submission.form_id == Form.id).filter(
            Form.organization_id == user.organization_id,
            or_(
                and_(
                    Submission.assignment_id.is_not(None),
                    Submission.assignment_id.in_(project_assignment_ids),
                ),
                and_(
                    Submission.assignment_id.is_(None),
                    Form.project_id == project_id,
                ),
            ),
        )
    if form_id is not None:
        form = db.query(Form).filter_by(
            id=form_id,
            organization_id=user.organization_id,
        ).first()
        if not form:
            raise HTTPException(404, "Questionnaire not found")
        if not _form_project_access(form, user, db):
            raise HTTPException(404, "Questionnaire not found")
        if project_id is not None and form.project_id != project_id:
            raise HTTPException(422, "Questionnaire does not belong to the selected project")
        query = query.filter(Submission.form_id == form_id)
    if review_status is not None:
        query = query.filter(Submission.review_status == review_status)
    if date_from is not None:
        query = query.filter(
            Submission.submitted_at
            >= datetime.combine(date_from, datetime.min.time(), tzinfo=timezone.utc)
        )
    if date_to is not None:
        try:
            end_exclusive = date_to + timedelta(days=1)
        except OverflowError as exc:
            raise HTTPException(422, "End date is outside the supported range") from exc
        query = query.filter(
            Submission.submitted_at
            < datetime.combine(end_exclusive, datetime.min.time(), tzinfo=timezone.utc)
        )

    records = []
    submissions = query.order_by(Submission.submitted_at.asc(), Submission.id.asc()).all()
    submission_ids = {row.id for row in submissions}
    transcript_map = latest_audio_transcripts(
        db,
        user.organization_id,
        submission_ids,
    )
    form_ids = {row.form_id for row in submissions}
    version_ids = {row.form_version_id for row in submissions if row.form_version_id is not None}
    assignment_ids = {row.assignment_id for row in submissions if row.assignment_id is not None}
    user_ids = {row.enumerator_id for row in submissions}
    forms_by_id = {form.id: form for form in db.query(Form).filter(
        Form.organization_id == user.organization_id, Form.id.in_(form_ids),
    ).all()} if form_ids else {}
    versions_by_id = {version.id: version for version in db.query(FormVersion).filter(
        FormVersion.id.in_(version_ids),
    ).all()} if version_ids else {}
    users_by_id = {person.id: person for person in db.query(User).filter(
        User.organization_id == user.organization_id, User.id.in_(user_ids),
    ).all()} if user_ids else {}
    assignments_by_id = {assignment.id: assignment for assignment in db.query(Assignment).filter(
        Assignment.organization_id == user.organization_id,
        Assignment.id.in_(assignment_ids),
    ).all()} if assignment_ids else {}
    for s in submissions:
        form = forms_by_id.get(s.form_id)
        version = versions_by_id.get(s.form_version_id)
        enumerator = users_by_id.get(s.enumerator_id)
        audio_transcripts = transcript_map.get(s.id, [])
        item = {
            key: value for key, value in (s.answers or {}).items()
        }
        item.update({"submission_id": s.id, "unique_instance_id": s.instance_id,
            "form_id": s.form_id, "form_title": version.title if version else (form.title if form else ""),
            "form_version_id": s.form_version_id,
            "form_version_number": version.version_number if version else None,
            "project_id": (
                assignments_by_id[s.assignment_id].project_id
                if s.assignment_id in assignments_by_id else (form.project_id if form else None)
            ),
            "enumerator_id": s.enumerator_id,
            "enumerator_name": enumerator.full_name if enumerator else "",
            "enumerator_email": enumerator.email if enumerator else "",
            "submitted_at": _iso_timestamp(s.submitted_at),
            "review_status": s.review_status, "review_note": s.review_note,
            "latitude": s.latitude, "longitude": s.longitude,
            "gps_accuracy": s.gps_accuracy,
            "gps_captured_at": _iso_timestamp(s.gps_captured_at),
            "geofence_verified": s.geofence_verified,
            "distance_from_target_m": s.distance_from_target_m, "duration_seconds": s.duration_seconds,
            "device_started_at": _iso_timestamp(s.device_started_at),
            "device_finished_at": _iso_timestamp(s.device_finished_at),
            "device_submitted_at": _iso_timestamp(s.device_submitted_at),
            "elapsed_duration_seconds": s.elapsed_duration_seconds,
            "active_duration_seconds": s.active_duration_seconds,
            "pause_count": s.pause_count,
            "timing_events": s.timing_events or [],
            "quality_flags": ", ".join(s.quality_flags or []),
            "audio_transcript": "\n".join(
                f"[{name}] {transcript.transcript_text}"
                for name, transcript in audio_transcripts
            ),
            "audio_transcription_quality": "; ".join(
                f"{name}: {transcript.quality_status}"
                for name, transcript in audio_transcripts
            ),
            "audio_transcription_confidence": "; ".join(
                f"{name}: {transcript.confidence_score:.0%}"
                for name, transcript in audio_transcripts
            )})
        if include_answers:
            item["_answers"] = dict(s.answers or {})
        records.append(item)
    return records


def latest_audio_transcripts(db, organization_id: int, submission_ids: set[int]) -> dict:
    if not submission_ids:
        return {}
    rows = db.query(
        MediaAsset.id,
        MediaAsset.submission_id,
        MediaAsset.original_name,
        MediaTranscript,
    ).join(
        MediaTranscript,
        MediaTranscript.media_asset_id == MediaAsset.id,
    ).filter(
        MediaAsset.organization_id == organization_id,
        MediaAsset.submission_id.in_(submission_ids),
        func.lower(MediaAsset.content_type).like("audio/%"),
    ).order_by(MediaTranscript.id.desc()).all()
    latest = {}
    for media_id, submission_id, name, transcript in rows:
        latest.setdefault(media_id, (submission_id, name, transcript))
    result = {}
    for submission_id, name, transcript in latest.values():
        result.setdefault(submission_id, []).append((name, transcript))
    return result


def export_dataframe(rows):
    import pandas as pd

    safe_rows = [{
        _spreadsheet_safe_cell(key): _spreadsheet_safe_cell(
            json.dumps(value, ensure_ascii=False) if isinstance(value, (dict, list)) else value,
        )
        for key, value in row.items()
    } for row in rows]
    columns = list(safe_rows[0]) if safe_rows else [
        "submission_id", "unique_instance_id", "form_id", "form_title",
        "form_version_id", "form_version_number", "project_id",
        "enumerator_id", "enumerator_name", "enumerator_email", "submitted_at",
        "review_status", "review_note", "latitude", "longitude", "gps_accuracy",
        "gps_captured_at", "geofence_verified", "distance_from_target_m",
        "duration_seconds", "device_started_at", "device_finished_at",
        "device_submitted_at", "elapsed_duration_seconds",
        "active_duration_seconds", "pause_count", "timing_events",
        "quality_flags", "audio_transcript", "audio_transcription_quality",
        "audio_transcription_confidence",
    ]
    return pd.DataFrame(safe_rows, columns=columns)

def audit_submission_export(
    db,
    user,
    format_name: str,
    project_id: int | None,
    form_id: int | None,
    review_status: str | None,
    date_from: date | None,
    date_to: date | None,
    record_count: int,
):
    write_audit(
        db,
        user,
        "submission.exported",
        "submission_export",
        format_name,
        {
            "format": format_name,
            "project_id": project_id,
            "form_id": form_id,
            "review_status": review_status,
            "date_from": date_from.isoformat() if date_from else None,
            "date_to": date_to.isoformat() if date_to else None,
            "record_count": record_count,
        },
    )
    db.commit()


_SPREADSHEET_FORMULA = re.compile(r"^[\t\r\n ]*[=+\-@]")


def _spreadsheet_safe_cell(value):
    if isinstance(value, str) and _SPREADSHEET_FORMULA.match(value):
        return "'" + value
    return value

@app.get("/api/analysis/executive-summary")
def analyze_executive_summary(
    project_id: int,
    review_status: str | None = None,
    date_from: date | None = None,
    date_to: date | None = None,
    user: User = Depends(require_data_access),
    db: Session = Depends(get_db),
):
    allowed_review_statuses = {"pending", "approved", "rejected", "needs_correction"}
    if review_status is not None and review_status not in allowed_review_statuses:
        raise HTTPException(422, "Invalid review status filter")
    if date_from is not None and date_to is not None and date_from > date_to:
        raise HTTPException(422, "Start date must not be after end date")

    project = db.query(Project).filter_by(
        id=project_id,
        organization_id=user.organization_id,
    ).first()
    if project is None or not _project_data_access(project, user, db):
        raise HTTPException(404, "Project not found")

    project_form_ids = db.query(Form.id).filter_by(
        organization_id=user.organization_id,
        project_id=project.id,
    )
    project_assignment_ids = db.query(Assignment.id).filter_by(
        organization_id=user.organization_id,
        project_id=project.id,
    )
    query = db.query(Submission).filter(
        Submission.organization_id == user.organization_id,
        or_(
            Submission.form_id.in_(project_form_ids),
            Submission.assignment_id.in_(project_assignment_ids),
        ),
    )
    query = scope_submission_query(query, user, db)
    if review_status is not None:
        query = query.filter(Submission.review_status == review_status)
    if date_from is not None:
        query = query.filter(
            Submission.submitted_at
            >= datetime.combine(date_from, datetime.min.time(), tzinfo=timezone.utc)
        )
    if date_to is not None:
        try:
            end_exclusive = date_to + timedelta(days=1)
        except OverflowError as exc:
            raise HTTPException(422, "End date is outside the supported range") from exc
        query = query.filter(
            Submission.submitted_at
            < datetime.combine(end_exclusive, datetime.min.time(), tzinfo=timezone.utc)
        )

    statuses = ("pending", "approved", "rejected", "needs_correction")
    review_counts = {}
    quality_counts = {}
    enumerator_ids = set()
    duration_total = 0
    duration_count = 0
    short_interview_count = 0
    duplicate_pattern_count = 0
    geofence_miss_count = 0
    audio_qc_alert_count = 0
    gps_accuracy_alert_count = 0
    clustered_coordinate_count = 0
    missing_audio_submission_count = 0
    unverified_username_count = 0
    malformed_interviewer_count = 0
    region_counts = {}
    state_counts = {}
    outlet_type_counts = {"Retailer": 0, "Distributor": 0}
    audio_fields_seen = set()
    audio_fields_populated = set()
    submission_count = 0
    submission_ids = set()
    now = datetime.now(timezone.utc)
    start_day = now.date() - timedelta(days=13)
    daily_counts = {
        (start_day + timedelta(days=offset)).isoformat(): {
            status: 0 for status in statuses
        }
        for offset in range(14)
    }

    for submission in query.order_by(Submission.id.asc()).yield_per(500):
        submission_count += 1
        submission_ids.add(submission.id)
        enumerator_ids.add(submission.enumerator_id)
        status = submission.review_status or "pending"
        review_counts[status] = review_counts.get(status, 0) + 1
        submitted_at = submission.submitted_at
        if submitted_at is not None:
            submitted_at = (
                submitted_at.replace(tzinfo=timezone.utc)
                if submitted_at.tzinfo is None
                else submitted_at.astimezone(timezone.utc)
            )
            day = submitted_at.date().isoformat()
            if day in daily_counts and status in statuses:
                daily_counts[day][status] += 1

        duration = submission.duration_seconds
        if isinstance(duration, (int, float)) and duration >= 0:
            duration_total += duration
            duration_count += 1

        raw_flags = submission.quality_flags
        flags = {
            flag for flag in raw_flags
            if isinstance(flag, str) and flag
        } if isinstance(raw_flags, list) else set()
        for flag in flags:
            quality_counts[flag] = quality_counts.get(flag, 0) + 1
        gps_accuracy_alert_count += "gps_accuracy_over_policy_limit" in flags
        clustered_coordinate_count += "clustered_gps_coordinates" in flags
        missing_audio_submission_count += any(
            flag.startswith("missing_audio_reference_") for flag in flags
        )
        unverified_username_count += "unverified_import_username" in flags
        malformed_interviewer_count += bool(
            {"malformed_interviewer_entry", "missing_interviewer_name"} & flags
        )
        short_interview_count += "short_interview_duration" in flags
        duplicate_pattern_count += "repeated_answer_pattern" in flags
        geofence_miss_count += (
            not submission.geofence_verified
            or any("geofence" in flag and flag != "geofence_verified" for flag in flags)
        )
        review_note = (submission.review_note or "").casefold()
        audio_qc_alert_count += (
            status == "needs_correction"
            and ("audio" in review_note or "recording" in review_note)
        )
        region = _imported_answer_value(submission.answers, "region")
        if region:
            region_counts[region] = region_counts.get(region, 0) + 1
        state = _imported_answer_value(submission.answers, "state")
        if state:
            state = state.upper()
            state_counts[state] = state_counts.get(state, 0) + 1
        outlet_code = _imported_answer_value(submission.answers, "outlet_code").upper()
        if outlet_code.startswith("R-"):
            outlet_type_counts["Retailer"] += 1
        elif outlet_code.startswith("D-"):
            outlet_type_counts["Distributor"] += 1
        if isinstance(submission.answers, dict):
            for key, value in submission.answers.items():
                normalized_key = normalize_import_header(str(key))
                if any(token in normalized_key for token in ("audio", "recording", "voice")):
                    audio_fields_seen.add(normalized_key)
                    if value is not None and str(value).strip():
                        audio_fields_populated.add(normalized_key)

    scoped_submission_ids = query.with_entities(Submission.id).subquery()
    audio_attachment_count = db.query(func.count(MediaAsset.id)).join(
        scoped_submission_ids,
        MediaAsset.submission_id == scoped_submission_ids.c.id,
    ).filter(
        MediaAsset.organization_id == user.organization_id,
        func.lower(MediaAsset.content_type).like("audio/%"),
    ).scalar() or 0
    transcript_map = latest_audio_transcripts(
        db,
        user.organization_id,
        submission_ids,
    )
    transcript_count = sum(len(items) for items in transcript_map.values())
    transcript_review_count = sum(
        transcript.quality_status == "review"
        for items in transcript_map.values()
        for _, transcript in items
    )
    stop_words = {
        "about", "after", "again", "also", "and", "are", "because", "been",
        "before", "being", "but", "can", "could", "did", "does", "during",
        "each", "for", "from", "had", "has", "have", "her", "here", "him",
        "his", "into", "its", "just", "like", "more", "most", "not", "our",
        "out", "over", "said", "she", "should", "some", "such", "than",
        "that", "the", "their", "them", "then", "there", "these", "they",
        "this", "those", "through", "under", "very", "was", "were", "what",
        "when", "where", "which", "while", "who", "will", "with", "would",
        "you", "your",
    }
    transcript_keyword_counts = {}
    for items in transcript_map.values():
        for _, transcript in items:
            for keyword in re.findall(
                r"[^\W\d_]{3,}",
                transcript.transcript_text.casefold(),
                flags=re.UNICODE,
            ):
                if keyword in stop_words:
                    continue
                transcript_keyword_counts[keyword] = (
                    transcript_keyword_counts.get(keyword, 0) + 1
                )
    transcript_keywords = [
        {"keyword": keyword, "count": count}
        for keyword, count in sorted(
            transcript_keyword_counts.items(),
            key=lambda item: (-item[1], item[0]),
        )[:10]
    ]

    approved_count = review_counts.get("approved", 0)
    approved_percent = (
        round(approved_count * 100 / submission_count, 1)
        if submission_count
        else 0
    )
    average_duration = (
        round(duration_total / duration_count, 1)
        if duration_count
        else None
    )
    summary_text = (
        f"{submission_count} submission(s) were received from "
        f"{len(enumerator_ids)} enumerator(s); {approved_count} are approved "
        f"({approved_percent}% of the filtered total)."
    )
    if region_counts:
        regional_summary = ", ".join(
            f"{region} ({count})"
            for region, count in sorted(
                region_counts.items(),
                key=lambda item: (-item[1], item[0]),
            )[:5]
        )
        summary_text += f" Regional coverage: {regional_summary}."
    outlet_summary = [
        f"{label.lower()}s ({count})"
        for label, count in outlet_type_counts.items()
        if count
    ]
    if outlet_summary:
        summary_text += f" Outlet mix: {', '.join(outlet_summary)}."
    if transcript_count:
        summary_text += f" {transcript_count} audio transcript(s) were analyzed."
        if transcript_keywords:
            summary_text += " Recurring transcript keywords: " + ", ".join(
                item["keyword"] for item in transcript_keywords[:5]
            ) + "."
    findings = []
    if transcript_review_count:
        findings.append(
            f"{transcript_review_count} audio transcript(s) have low-confidence, silent, or unintelligible-audio QC warnings."
        )
    if transcript_keywords:
        findings.append(
            "Recurring audio transcript keywords: "
            + ", ".join(
                f'{item["keyword"]} ({item["count"]})'
                for item in transcript_keywords[:5]
            )
            + "."
        )
    if short_interview_count:
        findings.append(
            f"{short_interview_count} interview(s) have a short-duration quality flag."
        )
    if duplicate_pattern_count:
        findings.append(
            f"{duplicate_pattern_count} submission(s) have a repeated-answer-pattern flag."
        )
    if geofence_miss_count:
        findings.append(
            f"{geofence_miss_count} submission(s) have a geofence verification alert."
        )
    if audio_qc_alert_count:
        findings.append(
            f"{audio_qc_alert_count} correction request(s) mention audio or recording quality."
        )
    if gps_accuracy_alert_count:
        findings.append(
            f"{gps_accuracy_alert_count} submission(s) exceed the {settings.gps_max_accuracy_meters:g} m GPS accuracy policy limit."
        )
    if clustered_coordinate_count:
        findings.append(
            f"{clustered_coordinate_count} submission(s) share a clustered GPS coordinate."
        )
    if missing_audio_submission_count:
        findings.append(
            f"{missing_audio_submission_count} submission(s) have at least one missing audio reference."
        )
    if unverified_username_count:
        findings.append(
            f"{unverified_username_count} imported submission(s) use a username marked not yet authenticated."
        )
    if malformed_interviewer_count:
        findings.append(
            f"{malformed_interviewer_count} submission(s) have a missing or malformed interviewer name/phone entry."
        )
    unpopulated_audio_fields = sorted(audio_fields_seen - audio_fields_populated)
    if unpopulated_audio_fields:
        findings.append(
            "No values were supplied for audio reference field(s) "
            + ", ".join(unpopulated_audio_fields)
            + "; the source cannot distinguish intentionally optional audio from omitted references."
        )
    if not submission_count:
        summary_text = "No submissions match this project and the selected filters."
    if not findings:
        findings = ["No server-generated quality or audio-QC alerts were recorded for the selected filters."]

    write_audit(
        db, user, "analysis.executive_summary.generated", "project", project.id,
        {
            "review_status": review_status,
            "date_from": date_from.isoformat() if date_from else None,
            "date_to": date_to.isoformat() if date_to else None,
            "submission_count": submission_count,
        },
    )
    db.commit()
    return {
        "project_id": project.id,
        "project_name": project.name,
        "project_code": project.project_code,
        "generated_at": now.isoformat(),
        "submission_count": submission_count,
        "enumerator_count": len(enumerator_ids),
        "approved_count": approved_count,
        "approved_percent": approved_percent,
        "average_duration_seconds": average_duration,
        "audio_attachment_count": int(audio_attachment_count),
        "audio_transcript_count": transcript_count,
        "audio_transcript_review_count": transcript_review_count,
        "audio_transcript_keywords": transcript_keywords,
        "audio_qc_alert_count": audio_qc_alert_count,
        "short_interview_count": short_interview_count,
        "duplicate_pattern_count": duplicate_pattern_count,
        "geofence_miss_count": geofence_miss_count,
        "gps_accuracy_alert_count": gps_accuracy_alert_count,
        "clustered_coordinate_count": clustered_coordinate_count,
        "missing_audio_submission_count": missing_audio_submission_count,
        "unverified_username_count": unverified_username_count,
        "malformed_interviewer_count": malformed_interviewer_count,
        "unpopulated_audio_fields": unpopulated_audio_fields,
        "regional_distribution": [
            {"label": region, "count": count}
            for region, count in sorted(
                region_counts.items(),
                key=lambda item: (-item[1], item[0]),
            )
        ],
        "state_distribution": [
            {"label": state, "count": count}
            for state, count in sorted(
                state_counts.items(),
                key=lambda item: (-item[1], item[0]),
            )
        ],
        "outlet_type_counts": [
            {"label": label, "count": count}
            for label, count in outlet_type_counts.items()
            if count
        ],
        "review_status_counts": [
            {"status": status, "count": count}
            for status, count in sorted(review_counts.items())
        ],
        "quality_flag_counts": [
            {"flag": flag, "count": count}
            for flag, count in sorted(
                quality_counts.items(),
                key=lambda item: (-item[1], item[0]),
            )
        ],
        "review_status_by_day": [
            {"date": day, **counts}
            for day, counts in sorted(daily_counts.items())
        ],
        "findings": findings,
        "summary_text": summary_text,
        "metrics_source": "stored project submissions, review notes, media metadata, and server-generated quality flags",
        "analysis_method": "Deterministic local aggregates and transcript keyword frequencies; no external AI service is used.",
    }

@app.get("/api/analysis/frequency")
def analyze_frequency(
    form_id: int,
    question: str,
    project_id: int | None = None,
    version_id: int | None = None,
    review_status: str | None = None,
    date_from: date | None = None,
    date_to: date | None = None,
    user: User = Depends(require_data_access),
    db: Session = Depends(get_db),
):
    form, selected_version, schema, query = _analysis_context(
        form_id, project_id, version_id, review_status, date_from, date_to, user, db,
    )
    selected_version_id = selected_version.id if selected_version else None
    fields = schema.get("fields", [])
    fields_by_name = {
        item["name"]: item
        for item in fields
        if isinstance(item, dict) and isinstance(item.get("name"), str)
    } if isinstance(fields, list) else {}
    field = fields_by_name.get(question)
    if field is None or field.get("type") not in {"select", "select_multiple"}:
        raise HTTPException(404, "Choice question not found in this questionnaire")

    total_submissions = 0
    excluded_version_count = 0
    value_counts = {}
    answered_count = 0
    invalid_answer_count = 0
    for submission in query.order_by(Submission.id.asc()).yield_per(500):
        if submission.form_version_id != selected_version_id:
            excluded_version_count += 1
            continue
        response_field = field
        total_submissions += 1
        allowed_values = {
            str(choice["value"])
            for choice in response_field.get("choices", [])
            if isinstance(choice, dict) and choice.get("value") is not None
        } if isinstance(response_field.get("choices", []), list) else set()
        answer = (submission.answers or {}).get(question)
        if answer is None or answer == "":
            continue
        if response_field.get("type") == "select_multiple":
            valid_answer = isinstance(answer, list) and all(
                isinstance(value, str) and value in allowed_values for value in answer
            )
            response_values = answer if valid_answer else []
        else:
            valid_answer = isinstance(answer, str) and answer in allowed_values
            response_values = [answer] if valid_answer else []
        if not valid_answer:
            invalid_answer_count += 1
            continue
        unique_values = {value for value in response_values if value}
        if not unique_values:
            continue
        answered_count += 1
        for value in unique_values:
            value_counts[value] = value_counts.get(value, 0) + 1
            if len(value_counts) > 500:
                raise HTTPException(
                    422,
                    "This question has more than 500 distinct responses; frequency output was not truncated.",
                )

    labels = {}
    for choice in field.get("choices", []) if isinstance(field.get("choices", []), list) else []:
        if not isinstance(choice, dict):
            continue
        value = choice.get("value", choice.get("name"))
        if value is not None:
            labels[str(value)] = str(choice.get("label") or value)
    values = []
    for value, count in sorted(value_counts.items(), key=lambda item: (-item[1], item[0])):
        values.append({
            "value": value,
            "label": labels.get(value, value),
            "count": count,
            "percent": round(count / answered_count * 100, 2) if answered_count else 0,
        })

    write_audit(
        db, user, "analysis.frequency.generated", "form", form.id,
        {
            "project_id": project_id,
            "version_id": selected_version_id,
            "question": question,
            "review_status": review_status,
            "date_from": date_from.isoformat() if date_from else None,
            "date_to": date_to.isoformat() if date_to else None,
            "answered_count": answered_count,
        },
    )
    db.commit()
    return {
        "form_id": form.id,
        "version_id": selected_version_id,
        "version_number": selected_version.version_number if selected_version else None,
        "question": question,
        "question_label": str(field.get("label") or question),
        "question_type": field.get("type"),
        "total_submissions": total_submissions,
        "answered_count": answered_count,
        "missing_count": total_submissions - answered_count - invalid_answer_count,
        "invalid_answer_count": invalid_answer_count,
        "excluded_version_count": excluded_version_count,
        "selection_count": sum(value_counts.values()),
        "percentage_denominator": "answered respondents",
        "values": values,
    }

@app.get("/api/analysis/crosstab")
def analyze_crosstab(
    form_id: int,
    row_question: str,
    column_question: str,
    project_id: int | None = None,
    version_id: int | None = None,
    review_status: str | None = None,
    date_from: date | None = None,
    date_to: date | None = None,
    user: User = Depends(require_data_access),
    db: Session = Depends(get_db),
):
    if row_question == column_question:
        raise HTTPException(422, "Choose two different questions for a cross-tabulation")

    form, selected_version, schema, query = _analysis_context(
        form_id, project_id, version_id, review_status, date_from, date_to, user, db,
    )
    selected_version_id = selected_version.id if selected_version else None
    fields = schema.get("fields", [])
    fields_by_name = {
        item["name"]: item
        for item in fields
        if isinstance(item, dict) and isinstance(item.get("name"), str)
    } if isinstance(fields, list) else {}
    row_field = fields_by_name.get(row_question)
    column_field = fields_by_name.get(column_question)
    if (row_field is None or column_field is None
            or row_field.get("type") != "select"
            or column_field.get("type") != "select"):
        raise HTTPException(404, "Both questions must be single-choice fields in this questionnaire")

    total_submissions = 0
    excluded_version_count = 0
    missing_count = 0
    invalid_answer_count = 0
    row_counts = {}
    column_counts = {}
    cell_counts = {}
    for submission in query.order_by(Submission.id.asc()).yield_per(500):
        if submission.form_version_id != selected_version_id:
            excluded_version_count += 1
            continue
        total_submissions += 1
        answers = submission.answers or {}
        row_value = answers.get(row_question)
        column_value = answers.get(column_question)
        if (row_value is None or row_value == ""
                or column_value is None or column_value == ""):
            missing_count += 1
            continue
        row_choices = row_field.get("choices", [])
        column_choices = column_field.get("choices", [])
        row_allowed = {
            str(choice.get("value", choice.get("name")))
            for choice in row_choices if isinstance(choice, dict)
            and choice.get("value", choice.get("name")) is not None
        } if isinstance(row_choices, list) else set()
        column_allowed = {
            str(choice.get("value", choice.get("name")))
            for choice in column_choices if isinstance(choice, dict)
            and choice.get("value", choice.get("name")) is not None
        } if isinstance(column_choices, list) else set()
        if (not isinstance(row_value, str) or row_value not in row_allowed
                or not isinstance(column_value, str) or column_value not in column_allowed):
            invalid_answer_count += 1
            continue
        cell = (row_value, column_value)
        row_counts[row_value] = row_counts.get(row_value, 0) + 1
        column_counts[column_value] = column_counts.get(column_value, 0) + 1
        cell_counts[cell] = cell_counts.get(cell, 0) + 1
        if (len(row_counts) > 100 or len(column_counts) > 100
                or len(cell_counts) > 10000):
            raise HTTPException(
                422,
                "Cross-tabulation exceeds the category/cell limit; results were not truncated.",
            )

    def category_data(question_field, counts):
        labels = {
            str(choice.get("value", choice.get("name"))): str(
                choice.get("label") or choice.get("value", choice.get("name")),
            )
            for choice in question_field.get("choices", [])
            if isinstance(choice, dict)
            and choice.get("value", choice.get("name")) is not None
        } if isinstance(question_field.get("choices", []), list) else {}
        return [{
            "value": value,
            "label": labels.get(value, value),
            "count": counts[value],
        } for value in sorted(counts)]

    columns = category_data(column_field, column_counts)
    rows = []
    for row in category_data(row_field, row_counts):
        row_cells = []
        for column in columns:
            count = cell_counts.get((row["value"], column["value"]), 0)
            row_cells.append({
                **column,
                "count": count,
                "row_percent": round(count / row["count"] * 100, 2) if row["count"] else 0,
            })
        rows.append({**row, "cells": row_cells})
    write_audit(
        db, user, "analysis.crosstab.generated", "form", form.id,
        {
            "project_id": project_id,
            "version_id": selected_version_id,
            "row_question": row_question,
            "column_question": column_question,
            "review_status": review_status,
            "date_from": date_from.isoformat() if date_from else None,
            "date_to": date_to.isoformat() if date_to else None,
            "analyzed_count": sum(cell_counts.values()),
        },
    )
    db.commit()
    return {
        "form_id": form.id,
        "version_id": selected_version_id,
        "version_number": selected_version.version_number if selected_version else None,
        "row_question": row_question,
        "row_question_label": str(row_field.get("label") or row_question),
        "column_question": column_question,
        "column_question_label": str(column_field.get("label") or column_question),
        "total_submissions": total_submissions,
        "analyzed_count": sum(cell_counts.values()),
        "missing_count": missing_count,
        "invalid_answer_count": invalid_answer_count,
        "excluded_version_count": excluded_version_count,
        "percentage_denominator": "row respondents",
        "columns": columns,
        "rows": rows,
    }

@app.get("/api/analysis/numeric-summary")
def analyze_numeric_summary(
    form_id: int,
    question: str,
    project_id: int | None = None,
    version_id: int | None = None,
    histogram_bins: int = 10,
    review_status: str | None = None,
    date_from: date | None = None,
    date_to: date | None = None,
    user: User = Depends(require_data_access),
    db: Session = Depends(get_db),
):
    import math
    import statistics
    from collections import Counter

    if not 1 <= histogram_bins <= 50:
        raise HTTPException(422, "Histogram bins must be between 1 and 50")
    form, selected_version, schema, query = _analysis_context(
        form_id, project_id, version_id, review_status, date_from, date_to, user, db,
    )
    selected_version_id = selected_version.id if selected_version else None
    fields = schema.get("fields", [])
    fields_by_name = {
        item["name"]: item
        for item in fields
        if isinstance(item, dict) and isinstance(item.get("name"), str)
    } if isinstance(fields, list) else {}
    question_field = fields_by_name.get(question)
    if question_field is None or question_field.get("type") != "number":
        raise HTTPException(404, "Numeric question not found in this questionnaire")

    values = []
    total_submissions = 0
    excluded_version_count = 0
    missing_count = 0
    invalid_answer_count = 0
    for submission in query.order_by(Submission.id.asc()).yield_per(500):
        if submission.form_version_id != selected_version_id:
            excluded_version_count += 1
            continue
        total_submissions += 1
        answer = (submission.answers or {}).get(question)
        if answer is None or answer == "":
            missing_count += 1
            continue
        if isinstance(answer, bool):
            invalid_answer_count += 1
            continue
        try:
            value = float(answer)
        except (TypeError, ValueError, OverflowError):
            invalid_answer_count += 1
            continue
        if not math.isfinite(value):
            invalid_answer_count += 1
            continue
        values.append(value)
        if len(values) > 100000:
            raise HTTPException(
                422,
                "Numeric analysis is limited to 100,000 valid responses per request.",
            )

    counts = Counter(values)
    highest_frequency = max(counts.values(), default=0)
    modal_values = [value for value, count in counts.items() if count == highest_frequency]
    has_tied_mode = len(modal_values) > 1
    try:
        mean = statistics.fmean(values) if values else None
        median = statistics.median(values) if values else None
    except OverflowError as exc:
        raise HTTPException(422, "Numeric summary exceeds the supported range.") from exc
    if ((mean is not None and not math.isfinite(mean))
            or (median is not None and not math.isfinite(median))):
        raise HTTPException(422, "Numeric summary exceeds the supported range.")
    minimum = min(values) if values else None
    maximum = max(values) if values else None
    first_quartile = None
    third_quartile = None
    iqr = None
    outlier_count = 0
    if len(values) >= 2:
        quartiles = statistics.quantiles(
            sorted(values),
            n=4,
            method="inclusive",
        )
        first_quartile, third_quartile = quartiles[0], quartiles[2]
        iqr = third_quartile - first_quartile
        lower_fence = first_quartile - 1.5 * iqr
        upper_fence = third_quartile + 1.5 * iqr
        outlier_count = sum(
            value < lower_fence or value > upper_fence
            for value in values
        )
    histogram = []
    if values:
        span = maximum - minimum
        if not math.isfinite(span):
            raise HTTPException(422, "Numeric histogram exceeds the supported range.")
        if span == 0:
            histogram = [{
                "start": minimum,
                "end": maximum,
                "label": f"{minimum:g}",
                "count": len(values),
                "percent": 100.0,
            }]
        else:
            width = span / histogram_bins
            if width <= 0:
                raise HTTPException(422, "Numeric histogram exceeds the supported range.")
            histogram = [{
                "start": minimum + index * width,
                "end": maximum if index == histogram_bins - 1 else minimum + (index + 1) * width,
                "count": 0,
            } for index in range(histogram_bins)]
            for value in values:
                index = min(histogram_bins - 1, int((value - minimum) / width))
                histogram[index]["count"] += 1
            for item in histogram:
                item["label"] = f"{item['start']:.3g}-{item['end']:.3g}"
                item["percent"] = round(item["count"] / len(values) * 100, 2)

    result = {
        "form_id": form.id,
        "version_id": selected_version_id,
        "version_number": selected_version.version_number if selected_version else None,
        "question": question,
        "question_label": str(question_field.get("label") or question),
        "total_submissions": total_submissions,
        "answered_count": len(values),
        "missing_count": missing_count,
        "invalid_answer_count": invalid_answer_count,
        "excluded_version_count": excluded_version_count,
        "mean": round(mean, 6) if mean is not None else None,
        "median": median,
        "mode": None if has_tied_mode or not modal_values else modal_values[0],
        "mode_tied": has_tied_mode,
        "mode_frequency": highest_frequency,
        "minimum": minimum,
        "maximum": maximum,
        "first_quartile": first_quartile,
        "third_quartile": third_quartile,
        "interquartile_range": iqr,
        "potential_outlier_count": outlier_count,
        "outlier_method": "1.5x IQR fences; records are not modified",
        "histogram_bins": histogram,
    }
    write_audit(
        db, user, "analysis.numeric_summary.generated", "form", form.id,
        {
            "project_id": project_id,
            "version_id": selected_version_id,
            "question": question,
            "review_status": review_status,
            "date_from": date_from.isoformat() if date_from else None,
            "date_to": date_to.isoformat() if date_to else None,
            "answered_count": len(values),
        },
    )
    db.commit()
    return result

@app.get("/api/analysis/numeric-relationship")
def analyze_numeric_relationship(
    form_id: int,
    x_question: str,
    y_question: str,
    version_id: int | None = None,
    project_id: int | None = None,
    bins: int = 10,
    review_status: str | None = None,
    date_from: date | None = None,
    date_to: date | None = None,
    user: User = Depends(require_data_access),
    db: Session = Depends(get_db),
):
    import math

    if x_question == y_question:
        raise HTTPException(422, "Choose two different numeric questions")
    if not 1 <= bins <= 20:
        raise HTTPException(422, "Scatter bins must be between 1 and 20")
    form, selected_version, schema, query = _analysis_context(
        form_id, project_id, version_id, review_status, date_from, date_to, user, db,
    )
    selected_version_id = selected_version.id if selected_version else None
    fields = schema.get("fields", [])
    fields_by_name = {
        item["name"]: item
        for item in fields
        if isinstance(item, dict) and isinstance(item.get("name"), str)
    } if isinstance(fields, list) else {}
    x_field = fields_by_name.get(x_question)
    y_field = fields_by_name.get(y_question)
    if (x_field is None or y_field is None
            or x_field.get("type") != "number"
            or y_field.get("type") != "number"):
        raise HTTPException(404, "Both questions must be numeric fields in this questionnaire version")

    pairs = []
    total_submissions = 0
    excluded_version_count = 0
    missing_count = 0
    invalid_answer_count = 0
    for submission in query.order_by(Submission.id.asc()).yield_per(500):
        if submission.form_version_id != selected_version_id:
            excluded_version_count += 1
            continue
        total_submissions += 1
        answers = submission.answers or {}
        x_value = answers.get(x_question)
        y_value = answers.get(y_question)
        if x_value is None or x_value == "" or y_value is None or y_value == "":
            missing_count += 1
            continue
        try:
            if isinstance(x_value, bool) or isinstance(y_value, bool):
                raise ValueError("Boolean is not numeric")
            x_number = float(x_value)
            y_number = float(y_value)
        except (TypeError, ValueError, OverflowError):
            invalid_answer_count += 1
            continue
        if not math.isfinite(x_number) or not math.isfinite(y_number):
            invalid_answer_count += 1
            continue
        pairs.append((x_number, y_number))
        if len(pairs) > 100000:
            raise HTTPException(
                422,
                "Numeric relationship analysis is limited to 100,000 valid pairs.",
            )

    points = []
    suppressed_cell_count = 0
    privacy_suppressed = len(pairs) < 20
    if pairs and not privacy_suppressed:
        x_min = min(pair[0] for pair in pairs)
        x_max = max(pair[0] for pair in pairs)
        y_min = min(pair[1] for pair in pairs)
        y_max = max(pair[1] for pair in pairs)
        x_span = x_max - x_min
        y_span = y_max - y_min
        if not math.isfinite(x_span) or not math.isfinite(y_span):
            raise HTTPException(422, "Numeric relationship exceeds the supported range.")
        cells = {}
        for x_number, y_number in pairs:
            x_index = min(
                bins - 1,
                int((x_number - x_min) / x_span * bins) if x_span else 0,
            )
            y_index = min(
                bins - 1,
                int((y_number - y_min) / y_span * bins) if y_span else 0,
            )
            cell = cells.setdefault((x_index, y_index), [0, 0.0, 0.0])
            cell[0] += 1
            cell[1] += x_number
            cell[2] += y_number
        for (x_index, y_index), (count, x_total, y_total) in sorted(cells.items()):
            if count < 5:
                suppressed_cell_count += 1
                continue
            points.append({
                "x": round(x_total / count, 6),
                "y": round(y_total / count, 6),
                "count": count,
            })

    write_audit(
        db, user, "analysis.numeric_relationship.generated", "form", form.id,
        {
            "project_id": project_id,
            "version_id": selected_version_id,
            "x_question": x_question,
            "y_question": y_question,
            "pair_count": len(pairs),
            "suppressed_cell_count": suppressed_cell_count,
            "privacy_suppressed": privacy_suppressed,
        },
    )
    db.commit()
    return {
        "form_id": form.id,
        "version_id": selected_version_id,
        "version_number": selected_version.version_number if selected_version else None,
        "x_question": x_question,
        "x_question_label": str(x_field.get("label") or x_question),
        "y_question": y_question,
        "y_question_label": str(y_field.get("label") or y_question),
        "total_submissions": total_submissions,
        "pair_count": len(pairs),
        "missing_count": missing_count,
        "invalid_answer_count": invalid_answer_count,
        "excluded_version_count": excluded_version_count,
        "privacy_suppressed": privacy_suppressed,
        "suppressed_cell_count": suppressed_cell_count,
        "points": points,
    }


@app.get("/api/analysis/geographic")
def analyze_geographic(
    form_id: int,
    version_id: int | None = None,
    project_id: int | None = None,
    grid_degrees: float = 0.1,
    review_status: str | None = None,
    date_from: date | None = None,
    date_to: date | None = None,
    user: User = Depends(require_data_access),
    db: Session = Depends(get_db),
):
    import math

    if not 0.01 <= grid_degrees <= 1.0:
        raise HTTPException(422, "Geographic grid size must be between 0.01 and 1.0 degrees")
    form, selected_version, _, query = _analysis_context(
        form_id, project_id, version_id, review_status, date_from, date_to, user, db,
    )
    selected_version_id = selected_version.id if selected_version else None

    coordinate_pairs = []
    total_submissions = 0
    excluded_version_count = 0
    missing_count = 0
    invalid_coordinate_count = 0
    for submission in query.order_by(Submission.id.asc()).yield_per(500):
        if submission.form_version_id != selected_version_id:
            excluded_version_count += 1
            continue
        total_submissions += 1
        latitude = submission.latitude
        longitude = submission.longitude
        if latitude is None or longitude is None:
            missing_count += 1
            continue
        try:
            lat = float(latitude)
            lon = float(longitude)
        except (TypeError, ValueError, OverflowError):
            invalid_coordinate_count += 1
            continue
        if not (-90 <= lat <= 90 and -180 <= lon <= 180):
            invalid_coordinate_count += 1
            continue
        coordinate_pairs.append((lat, lon))
        if len(coordinate_pairs) > 100000:
            raise HTTPException(
                422,
                "Geographic analysis is limited to 100,000 located submissions.",
            )

    privacy_suppressed = len(coordinate_pairs) < 20
    cells = {}
    suppressed_cell_count = 0
    if coordinate_pairs and not privacy_suppressed:
        for lat, lon in coordinate_pairs:
            lat_index = math.floor(lat / grid_degrees)
            lon_index = math.floor(lon / grid_degrees)
            cell = cells.setdefault((lat_index, lon_index), [0, 0.0, 0.0])
            cell[0] += 1
            cell[1] += lat
            cell[2] += lon

    points = []
    if not privacy_suppressed:
        for (lat_index, lon_index), (count, lat_total, lon_total) in sorted(cells.items()):
            if count < 5:
                suppressed_cell_count += 1
                continue
            points.append({
                "latitude": round(lat_total / count, 6),
                "longitude": round(lon_total / count, 6),
                "count": count,
            })

    write_audit(
        db, user, "analysis.geographic.generated", "form", form.id,
        {
            "project_id": project_id,
            "version_id": selected_version_id,
            "grid_degrees": grid_degrees,
            "located_count": len(coordinate_pairs),
            "privacy_suppressed": privacy_suppressed,
            "suppressed_cell_count": suppressed_cell_count,
        },
    )
    db.commit()
    return {
        "form_id": form.id,
        "version_id": selected_version_id,
        "version_number": selected_version.version_number if selected_version else None,
        "grid_degrees": grid_degrees,
        "total_submissions": total_submissions,
        "located_count": len(coordinate_pairs),
        "missing_count": missing_count,
        "invalid_coordinate_count": invalid_coordinate_count,
        "excluded_version_count": excluded_version_count,
        "privacy_suppressed": privacy_suppressed,
        "suppressed_cell_count": suppressed_cell_count,
        "points": points,
    }


def require_study_reader(user: User = Depends(current_user)) -> User:
    if user.role not in ("research_manager", "finance", "org_admin", "platform_admin", "super_admin"):
        raise HTTPException(403, "Study access required")
    return user


@app.post("/api/clients", status_code=201)
def create_client(payload: ClientIn, user: User = Depends(require_project_manager), db: Session = Depends(get_db)):
    if db.query(CmrClient).filter_by(organization_id=user.organization_id, code=payload.code).first():
        raise HTTPException(409, "Client code already exists")
    row = CmrClient(organization_id=user.organization_id, code=payload.code, name=payload.name)
    db.add(row)
    write_audit(db, user, "client.created", "client", payload.code, {"name": payload.name})
    db.commit()
    db.refresh(row)
    return {"id": row.id, "code": row.code, "name": row.name}


@app.get("/api/clients")
def list_clients(user: User = Depends(require_study_reader), db: Session = Depends(get_db)):
    rows = db.query(CmrClient).filter_by(organization_id=user.organization_id).order_by(CmrClient.name).all()
    return [{"id": r.id, "code": r.code, "name": r.name} for r in rows]


@app.get("/api/studies")
def list_studies(user: User = Depends(require_study_reader), db: Session = Depends(get_db)):
    studies = db.query(Study).filter_by(organization_id=user.organization_id).order_by(Study.study_code).all()
    waves = db.query(Wave).filter_by(organization_id=user.organization_id).order_by(Wave.wave_code).all()
    by_study: dict[int, list] = {}
    for w in waves:
        by_study.setdefault(w.study_id, []).append({
            "id": w.id, "wave_code": w.wave_code, "name": w.name,
            "rate_per_submission_ngn": w.rate_per_submission_ngn,
        })
    return [
        {"id": s.id, "client_id": s.client_id, "study_code": s.study_code, "name": s.name,
         "waves": by_study.get(s.id, [])}
        for s in studies
    ]


@app.put("/api/projects/{project_id}/wave")
def set_project_wave(project_id: int, payload: ProjectWaveIn, user: User = Depends(require_project_manager), db: Session = Depends(get_db)):
    """Link a project to a wave: the wave's rate then governs payouts for its approved submissions."""
    project = db.query(Project).filter_by(id=project_id, organization_id=user.organization_id).first()
    if not project:
        raise HTTPException(404, "Project not found")
    if payload.wave_id is not None:
        if not db.query(Wave).filter_by(id=payload.wave_id, organization_id=user.organization_id).first():
            raise HTTPException(404, "Wave not found")
    if project.wave_id != payload.wave_id:
        already_paid_into = (
            db.query(PayoutItem.id)
            .join(Submission, Submission.id == PayoutItem.submission_id)
            .filter(Submission.project_id == project.id)
            .first()
        )
        if already_paid_into:
            raise HTTPException(409, "This project already has payout items; its wave can no longer change")
    previous = project.wave_id
    project.wave_id = payload.wave_id
    write_audit(db, user, "project.wave_set", "project", project.id, {"from": previous, "to": payload.wave_id})
    db.commit()
    return {"project_id": project.id, "wave_id": project.wave_id}


@app.get("/api/finance/enumerators")
def finance_enumerators(user: User = Depends(require_finance), db: Session = Depends(get_db)):
    """Roster for entering bank details. Reports only whether details exist, never the details."""
    banked = {r[0] for r in db.query(EnumeratorBankDetails.enumerator_id).filter_by(organization_id=user.organization_id).all()}
    rows = db.query(User).filter_by(organization_id=user.organization_id, role="enumerator", active=True).order_by(User.full_name).all()
    return [{"id": r.id, "name": r.full_name, "has_bank_details": r.id in banked} for r in rows]


@app.get("/api/payout-tracker")
def payout_tracker(
    project_id: int | None = None,
    status: str | None = None,
    user: User = Depends(require_finance),
    db: Session = Depends(get_db),
):
    allowed_statuses = {None, "paid", "unpaid", "held"}
    if status not in allowed_statuses:
        raise HTTPException(422, "Invalid payout status")

    query = db.query(PayoutItem).filter(
        PayoutItem.organization_id == user.organization_id,
    )
    if project_id is not None:
        project = db.query(Project).filter_by(
            id=project_id,
            organization_id=user.organization_id,
        ).first()
        if not project:
            raise HTTPException(404, "Project not found")
        submission_ids = db.query(Submission.id).filter_by(
            organization_id=user.organization_id,
            project_id=project_id,
        )
        query = query.filter(PayoutItem.submission_id.in_(submission_ids))

    items = query.all()
    person_ids = {item.enumerator_id for item in items}
    people = {
        person.id: person
        for person in db.query(User).filter(
            User.organization_id == user.organization_id,
            User.id.in_(person_ids),
        ).all()
    } if person_ids else {}
    bank_details = {
        row.enumerator_id: row
        for row in db.query(EnumeratorBankDetails).filter(
            EnumeratorBankDetails.organization_id == user.organization_id,
            EnumeratorBankDetails.enumerator_id.in_(person_ids),
        ).all()
    } if person_ids else {}

    aggregate = {}
    for item in items:
        person = people.get(item.enumerator_id)
        if not person:
            continue
        row = aggregate.setdefault(item.enumerator_id, {
            "enumerator_id": item.enumerator_id,
            "enumerator_name": person.full_name,
            "paid_count": 0,
            "unpaid_count": 0,
            "held_count": 0,
            "paid_ngn": 0,
            "unpaid_ngn": 0,
            "held_ngn": 0,
            "last_payment_reference": None,
            "last_paid_at": None,
        })
        if item.status == "paid":
            row["paid_count"] += 1
            row["paid_ngn"] += item.amount_ngn
            if item.payment_reference:
                row["last_payment_reference"] = item.payment_reference
            if item.paid_at and (
                row["last_paid_at"] is None
                or item.paid_at.isoformat() > row["last_paid_at"]
            ):
                row["last_paid_at"] = item.paid_at.isoformat()
        elif item.status == "held":
            row["held_count"] += 1
            row["held_ngn"] += item.amount_ngn
        else:
            row["unpaid_count"] += 1
            row["unpaid_ngn"] += item.amount_ngn

    roster = []
    for row in aggregate.values():
        bank = bank_details.get(row["enumerator_id"])
        row["has_bank_details"] = bank is not None
        row["bank_name"] = bank.bank_name if bank else None
        row["account_number_last4"] = bank.account_number[-4:] if bank else None
        row["account_name"] = bank.account_name if bank else None
        if status == "paid" and row["paid_count"] == 0:
            continue
        if status == "held" and row["held_count"] == 0:
            continue
        if status == "unpaid" and row["unpaid_count"] == 0:
            continue
        roster.append(row)
    roster.sort(
        key=lambda row: (
            row["enumerator_name"].casefold(),
            row["enumerator_id"],
        )
    )
    return {
        "generated_at": datetime.now(timezone.utc).isoformat(),
        "project_id": project_id,
        "status": status or "all",
        "people": roster,
        "totals": {
            "paid_ngn": sum(row["paid_ngn"] for row in roster),
            "unpaid_ngn": sum(row["unpaid_ngn"] for row in roster),
            "held_ngn": sum(row["held_ngn"] for row in roster),
            "paid_people": sum(row["paid_count"] > 0 for row in roster),
            "unpaid_people": sum(row["unpaid_count"] > 0 for row in roster),
            "held_people": sum(row["held_count"] > 0 for row in roster),
        },
    }


@app.post("/api/studies")
def create_study(payload: dict, user: User = Depends(require_project_manager), db: Session = Depends(get_db)):
    code = str(payload.get("study_code", "")).strip()
    name = str(payload.get("name", "")).strip()
    client_id = payload.get("client_id")
    if not code or not name or not client_id:
        raise HTTPException(422, "client_id, study_code and name are required")
    client = db.query(CmrClient).filter_by(id=client_id, organization_id=user.organization_id).first()
    if not client:
        raise HTTPException(404, "Client not found")
    if db.query(Study).filter_by(organization_id=user.organization_id, study_code=code).first():
        raise HTTPException(409, "Study code already exists")
    row = Study(organization_id=user.organization_id, client_id=client.id, study_code=code, name=name)
    db.add(row)
    db.commit()
    db.refresh(row)
    return {"id": row.id, "study_code": row.study_code, "name": row.name, "client_id": row.client_id}


@app.post("/api/studies/{study_id}/waves")
def create_wave(study_id: int, payload: dict, user: User = Depends(require_project_manager), db: Session = Depends(get_db)):
    study = db.query(Study).filter_by(id=study_id, organization_id=user.organization_id).first()
    if not study:
        raise HTTPException(404, "Study not found")
    code = str(payload.get("wave_code", "")).strip()
    name = str(payload.get("name", "")).strip()
    try:
        rate = int(payload.get("rate_per_submission_ngn", 0))
    except (TypeError, ValueError):
        raise HTTPException(422, "rate_per_submission_ngn must be a whole number of naira")
    if not code or not name or rate < 0 or rate > 10_000_000:
        raise HTTPException(422, "wave_code, name and a rate between 0 and 10,000,000 naira are required")
    if db.query(Wave).filter_by(study_id=study.id, wave_code=code).first():
        raise HTTPException(409, "Wave code already exists")
    row = Wave(
        organization_id=user.organization_id,
        study_id=study.id,
        wave_code=code,
        name=name,
        rate_per_submission_ngn=rate,
    )
    db.add(row)
    db.commit()
    db.refresh(row)
    return {"id": row.id, "study_id": row.study_id, "wave_code": row.wave_code,
            "name": row.name, "rate_per_submission_ngn": row.rate_per_submission_ngn}


@app.post("/api/admin/backup")
def create_backup(user: User = Depends(require_platform_backup_access), db: Session = Depends(get_db)):
    try:
        encryption_key = decode_backup_key(settings.backup_encryption_key)
    except ValueError as exc:
        raise HTTPException(503, str(exc)) from exc
    try:
        filename, size_bytes = create_encrypted_backup(
            settings.resolved_database_url,
            settings.upload_dir,
            os.path.abspath(os.getenv(
                "BACKUP_DIR",
                str(Path(settings.upload_dir).parent / "backups"),
            )),
            settings.backup_temp_dir,
            encryption_key,
            db,
        )
    except BackupError as exc:
        raise HTTPException(503, str(exc)) from exc
    write_audit(db, user, "database.backup.created", "backup", filename,
                {"size_bytes": size_bytes, "encrypted": True, "includes_media": True})
    db.commit()
    return {"created": True, "filename": filename, "size_bytes": size_bytes, "encrypted": True,
            "includes_media": True, "download_url": f"/api/admin/backups/{filename}"}

@app.get("/api/admin/backups/{filename}")
def download_backup(filename: str, user: User = Depends(require_platform_backup_access)):
    if not re.fullmatch(r"cmrg-fieldops-\d{8}-\d{6}-\d{6}\.tar\.gz\.enc", filename):
        raise HTTPException(400, "Invalid encrypted backup filename")
    path = os.path.join(os.path.abspath(os.getenv("BACKUP_DIR", "./backups")), filename)
    if os.path.islink(path):
        raise HTTPException(400, "Backup file must not be a symbolic link")
    if not os.path.isfile(path):
        raise HTTPException(404, "Backup not found")
    return FileResponse(path, filename=filename, media_type="application/octet-stream")

@app.post("/api/projects/{project_id}/submissions/import")
async def import_project_submissions(
    project_id: int,
    file: UploadFile = File(...),
    user: User = Depends(require_data_import),
    db: Session = Depends(get_db),
):
    project = db.query(Project).filter_by(
        id=project_id,
        organization_id=user.organization_id,
    ).first()
    if project is None or not _project_data_access(project, user, db):
        raise HTTPException(404, "Project not found")

    payload = await file.read(MAX_IMPORT_BYTES + 1)
    if len(payload) > MAX_IMPORT_BYTES:
        raise HTTPException(413, "CSV and Excel imports must be 20 MB or smaller.")
    try:
        headers, parsed_rows = parse_import_file(file.filename or "", payload)
        schema, prepared_rows, mapped_columns, scrubbed_count = prepare_import_rows(
            headers,
            parsed_rows,
            project.id,
            settings.gps_max_accuracy_meters,
        )
    except ImportFileError as exc:
        raise HTTPException(422, str(exc)) from exc

    instance_ids = [row.instance_id for row in prepared_rows]
    existing_rows = []
    for offset in range(0, len(instance_ids), 500):
        existing_rows.extend(db.query(
            Submission.instance_id, Submission.form_id,
        ).filter(
            Submission.organization_id == user.organization_id,
            Submission.instance_id.in_(instance_ids[offset:offset + 500]),
        ).all())
    existing_ids = {row.instance_id for row in existing_rows}
    new_rows = [
        row for row in prepared_rows
        if row.instance_id not in existing_ids
    ]
    duplicate_count = len(prepared_rows) - len(new_rows)

    if not new_rows:
        write_audit(
            db, user, "submission.imported", "project", project.id,
            {
                "imported_count": 0,
                "duplicate_count": duplicate_count,
                "source_sha256": hashlib.sha256(payload).hexdigest(),
            },
        )
        db.commit()
        return {
            "project_id": project.id,
            "form_id": existing_rows[0].form_id if existing_rows else None,
            "imported_count": 0,
            "duplicate_count": duplicate_count,
            "aligned_row_count": sum(row.alignment_repaired for row in parsed_rows),
            "scrubbed_reference_count": scrubbed_count,
            "mapped_columns": mapped_columns,
            "quality_flag_counts": [],
            "warnings": ["All supplied rows were already imported; no records were changed."],
        }

    source_digest = hashlib.sha256(payload).hexdigest()
    form_title = (
        f"Import: {safe_import_title(file.filename or '')} ({source_digest[:8]})"
    )[:240]
    schema["title"] = form_title
    schema["data_import_only"] = True
    form = Form(
        organization_id=user.organization_id,
        title=form_title,
        schema=schema,
        project_id=project.id,
        active=True,
    )
    db.add(form)
    db.flush()
    version = FormVersion(
        form_id=form.id,
        version_number=1,
        title=form_title,
        schema=schema,
        created_by=user.id,
    )
    db.add(version)
    db.flush()

    imported_submissions = []
    for row in new_rows:
        imported_submissions.append(Submission(
            organization_id=user.organization_id,
            form_id=form.id,
            form_version_id=version.id,
            enumerator_id=user.id,
            instance_id=row.instance_id,
            answers=row.answers,
            latitude=row.latitude,
            longitude=row.longitude,
            gps_accuracy=row.gps_accuracy,
            duration_seconds=row.duration_seconds,
            device_started_at=row.device_started_at,
            device_finished_at=row.device_finished_at,
            device_submitted_at=row.submitted_at,
            elapsed_duration_seconds=row.duration_seconds,
            quality_flags=row.quality_flags,
            submitted_at=row.submitted_at,
            review_status="needs_correction" if row.quality_flags else "pending",
        ))
    db.add_all(imported_submissions)
    db.flush()

    quality_counts = {}
    for row in new_rows:
        for flag in row.quality_flags:
            quality_counts[flag] = quality_counts.get(flag, 0) + 1
    write_audit(
        db, user, "submission.imported", "project", project.id,
        {
            "form_id": form.id,
            "imported_count": len(new_rows),
            "duplicate_count": duplicate_count,
            "source_sha256": source_digest,
            "aligned_row_count": sum(row.alignment_repaired for row in parsed_rows),
            "scrubbed_reference_count": scrubbed_count,
            "quality_flag_counts": quality_counts,
        },
    )
    try:
        db.commit()
    except IntegrityError as exc:
        db.rollback()
        raise HTTPException(
            409,
            "One or more imported instance identifiers already exist; refresh the project and retry.",
        ) from exc
    await broadcast(user.organization_id, {
        "type": "submissions_imported",
        "project_id": project.id,
        "count": len(new_rows),
    })

    warnings = []
    aligned_count = sum(row.alignment_repaired for row in parsed_rows)
    if aligned_count:
        warnings.append(
            f"{aligned_count} row(s) had omitted blank columns that were aligned using validated GPS and outlet-code fields."
        )
    if scrubbed_count:
        warnings.append(
            f"{scrubbed_count} external SurveyCTO reference(s) were replaced with local demo paths; no audio binaries were included."
        )
    audio_fields = [
        field["name"] for field in schema["fields"]
        if any(token in field["name"] for token in ("audio", "recording", "voice"))
    ]
    unpopulated_audio_fields = [
        key for key in audio_fields
        if not any(str(row.answers.get(key, "")).strip() for row in new_rows)
    ]
    if unpopulated_audio_fields:
        warnings.append(
            "No audio references were present in these column(s): "
            + ", ".join(unpopulated_audio_fields)
            + "; the source file cannot distinguish intentionally optional audio from missing audio."
        )
    if audio_fields:
        warnings.append(
            "Audio references are not playable attachments unless the corresponding media files are uploaded separately."
        )
    return {
        "project_id": project.id,
        "form_id": form.id,
        "form_title": form.title,
        "imported_count": len(new_rows),
        "duplicate_count": duplicate_count,
        "aligned_row_count": aligned_count,
        "scrubbed_reference_count": scrubbed_count,
        "mapped_columns": mapped_columns,
        "quality_flag_counts": [
            {"flag": flag, "count": count}
            for flag, count in sorted(quality_counts.items())
        ],
        "warnings": warnings,
    }

@app.get("/api/submissions/export.xlsx")
def export_xlsx(
    project_id: int | None = None,
    form_id: int | None = None,
    review_status: str | None = None,
    date_from: date | None = None,
    date_to: date | None = None,
    user: User = Depends(require_data_access),
    db: Session = Depends(get_db),
):
    import pandas as pd
    from openpyxl.styles import Font, PatternFill
    from openpyxl.utils import get_column_letter

    rows = export_rows(
        user, db, project_id, form_id, review_status, date_from, date_to,
    )
    buf = io.BytesIO()
    with pd.ExcelWriter(buf, engine="openpyxl") as writer:
        export_dataframe(rows).to_excel(writer, index=False, sheet_name="Submissions")
        worksheet = writer.sheets["Submissions"]
        worksheet.freeze_panes = "A2"
        if worksheet.max_row and worksheet.max_column:
            worksheet.auto_filter.ref = worksheet.dimensions
            for cell in worksheet[1]:
                cell.fill = PatternFill("solid", fgColor="C8102E")
                cell.font = Font(color="FFFFFF", bold=True)
            sample_last_row = min(worksheet.max_row, 51)
            for column_index in range(1, worksheet.max_column + 1):
                max_length = max(
                    (
                        len(str(worksheet.cell(row=row_index, column=column_index).value or ""))
                        for row_index in range(1, sample_last_row + 1)
                    ),
                    default=0,
                )
                worksheet.column_dimensions[
                    get_column_letter(column_index)
                ].width = min(max(max_length + 2, 12), 48)
    audit_submission_export(
        db, user, "xlsx", project_id, form_id, review_status, date_from, date_to, len(rows),
    )
    buf.seek(0)
    return StreamingResponse(buf, media_type="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet",
        headers={"Content-Disposition": 'attachment; filename="field-submissions.xlsx"'})

@app.get("/api/submissions/export.csv")
def export_csv(
    project_id: int | None = None,
    form_id: int | None = None,
    review_status: str | None = None,
    date_from: date | None = None,
    date_to: date | None = None,
    user: User = Depends(require_data_access),
    db: Session = Depends(get_db),
):
    rows = export_rows(
        user, db, project_id, form_id, review_status, date_from, date_to,
    )
    buf = io.StringIO()
    export_dataframe(rows).to_csv(buf, index=False)
    audit_submission_export(
        db, user, "csv", project_id, form_id, review_status, date_from, date_to, len(rows),
    )
    return StreamingResponse(iter([buf.getvalue()]), media_type="text/csv",
        headers={"Content-Disposition": 'attachment; filename="field-submissions.csv"'})


def _statistical_export_schemas(
    db: Session,
    user: User,
    rows: list[dict],
    requested_form_id: int | None,
) -> dict[int, list[dict]]:
    form_ids = {row["form_id"] for row in rows if row.get("form_id") is not None}
    if requested_form_id is not None:
        form_ids.add(requested_form_id)
    if not form_ids:
        return {}

    forms = db.query(Form).filter(
        Form.organization_id == user.organization_id,
        Form.id.in_(form_ids),
    ).all()
    versions_by_id = {}
    version_ids = {
        row["form_version_id"]
        for row in rows
        if row.get("form_version_id") is not None
    }
    if version_ids:
        versions = db.query(FormVersion).join(
            Form,
            Form.id == FormVersion.form_id,
        ).filter(
            Form.organization_id == user.organization_id,
            FormVersion.id.in_(version_ids),
        ).order_by(
            FormVersion.form_id.asc(),
            FormVersion.version_number.asc(),
            FormVersion.id.asc(),
        ).all()
    elif requested_form_id is not None:
        versions = db.query(FormVersion).filter_by(
            form_id=requested_form_id,
        ).order_by(FormVersion.version_number.asc()).all()
    else:
        versions = []
    for version in versions:
        versions_by_id.setdefault(version.form_id, []).append(version)

    result = {}
    for form in forms:
        form_versions = versions_by_id.get(form.id, [])
        if form_versions:
            result[form.id] = [{
                "version_id": version.id,
                "version_number": version.version_number,
                "schema": version.schema,
            } for version in form_versions]
        else:
            result[form.id] = [{
                "version_id": None,
                "schema": form.schema,
            }]
    return result


def _export_statistical_file(
    format_name: str,
    project_id: int | None,
    form_id: int | None,
    review_status: str | None,
    date_from: date | None,
    date_to: date | None,
    user: User,
    db: Session,
):
    rows = export_rows(
        user, db, project_id, form_id, review_status, date_from, date_to,
        include_answers=True,
    )
    schemas = _statistical_export_schemas(db, user, rows, form_id)
    try:
        content = write_statistical_export(rows, schemas, format_name)
    except StatisticalExportError as exc:
        raise HTTPException(422, str(exc)) from exc

    audit_submission_export(
        db, user, format_name, project_id, form_id, review_status,
        date_from, date_to, len(rows),
    )
    extension = "sav" if format_name == "sav" else "dta"
    media_type = (
        "application/x-spss-sav"
        if format_name == "sav"
        else "application/x-stata-dta"
    )
    return Response(
        content=content,
        media_type=media_type,
        headers={
            "Content-Disposition":
                f'attachment; filename="field-submissions.{extension}"',
            "Cache-Control": "no-store",
        },
    )


@app.get("/api/submissions/export.sav")
def export_sav(
    project_id: int | None = None,
    form_id: int | None = None,
    review_status: str | None = None,
    date_from: date | None = None,
    date_to: date | None = None,
    user: User = Depends(require_data_access),
    db: Session = Depends(get_db),
):
    return _export_statistical_file(
        "sav", project_id, form_id, review_status, date_from, date_to, user, db,
    )


@app.get("/api/submissions/export.dta")
def export_dta(
    project_id: int | None = None,
    form_id: int | None = None,
    review_status: str | None = None,
    date_from: date | None = None,
    date_to: date | None = None,
    user: User = Depends(require_data_access),
    db: Session = Depends(get_db),
):
    return _export_statistical_file(
        "dta", project_id, form_id, review_status, date_from, date_to, user, db,
    )


_EXPORT_METADATA_COLUMNS = [
    "submission_id", "unique_instance_id", "form_id", "form_version_id",
    "project_id", "enumerator_id", "submitted_at", "server_received_at",
    "review_status", "flag_reason", "resolution_note", "duplicate_of",
    "latitude", "longitude", "gps_accuracy", "gps_captured_at",
]


def _dedicated_submission_export_rows(
    db: Session,
    user: User,
    cleaned: bool,
    project_id: int | None = None,
    form_id: int | None = None,
    form_version_id: int | None = None,
):
    query = db.query(Submission).filter_by(organization_id=user.organization_id)
    if project_id is not None:
        query = query.filter(Submission.project_id == project_id)
    if form_id is not None:
        query = query.filter(Submission.form_id == form_id)
    pinned_order: list[str] = []
    if form_version_id is not None:
        version = (
            db.query(FormVersion)
            .join(Form, Form.id == FormVersion.form_id)
            .filter(FormVersion.id == form_version_id, Form.organization_id == user.organization_id)
            .first()
        )
        if not version:
            raise HTTPException(404, "Form version not found")
        query = query.filter(Submission.form_version_id == version.id)
        pinned_order = [
            f["name"] for f in (version.schema or {}).get("fields", [])
            if isinstance(f, dict) and f.get("name")
        ]
    submissions = scope_submission_query(query, user, db).order_by(
        Submission.submitted_at.asc(), Submission.id.asc(),
    ).all()
    question_codes = set()
    for row in submissions:
        question_codes.update((row.answers or {}).keys())
    overrides = {}
    if submissions:
        for override in db.query(FieldOverride).filter(
            FieldOverride.submission_id.in_([row.id for row in submissions])
        ).order_by(FieldOverride.edited_at.asc(), FieldOverride.id.asc()).all():
            overrides.setdefault(override.submission_id, {})[override.question_code] = (
                override.new_value
            )
    metadata = list(_EXPORT_METADATA_COLUMNS)
    # Pinned form version: columns follow the questionnaire's own order, so a
    # later edit to the form can never shift or reorder an earlier export.
    # Codes not in the schema (legacy/imported) are appended alphabetically.
    stable_questions = [c for c in pinned_order if c in question_codes or form_version_id is not None]
    stable_questions += sorted(question_codes - set(stable_questions))
    # A question code equal to a metadata column must not overwrite it.
    column_for = {
        code: (f"answer_{code}" if code in metadata else code)
        for code in stable_questions
    }
    output = []
    for row in submissions:
        values = dict(row.answers or {})
        if cleaned:
            values.update(overrides.get(row.id, {}))
        item = {
            "submission_id": row.id,
            "unique_instance_id": row.instance_id,
            "form_id": row.form_id,
            "form_version_id": row.form_version_id,
            "project_id": row.project_id,
            "enumerator_id": row.enumerator_id,
            "submitted_at": _iso_timestamp(row.submitted_at),
            "server_received_at": _iso_timestamp(row.server_received_at),
            "review_status": row.review_status,
            "flag_reason": row.flag_reason,
            "resolution_note": row.resolution_note,
            "duplicate_of": row.duplicate_of,
            "latitude": row.latitude,
            "longitude": row.longitude,
            "gps_accuracy": row.gps_accuracy,
            "gps_captured_at": _iso_timestamp(row.gps_captured_at),
        }
        for code in stable_questions:
            value = values.get(code)
            if value is None:
                cell = ""
            elif isinstance(value, (dict, list)):
                cell = json.dumps(value, ensure_ascii=False)
            else:
                cell = value
            item[column_for[code]] = cell
        item = {_spreadsheet_safe_cell(k): _spreadsheet_safe_cell(v) for k, v in item.items()}
        output.append((item, [_spreadsheet_safe_cell(c) for c in metadata + [column_for[c] for c in stable_questions]]))
    return output


@app.get("/api/submissions/export.raw.csv")
def export_raw_csv(
    project_id: int | None = None, form_id: int | None = None, form_version_id: int | None = None,
    user: User = Depends(require_data_access), db: Session = Depends(get_db),
):
    return _stream_stable_submission_csv(db, user, False, project_id, form_id, form_version_id)


@app.get("/api/submissions/export.cleaned.csv")
def export_cleaned_csv(
    project_id: int | None = None, form_id: int | None = None, form_version_id: int | None = None,
    user: User = Depends(require_data_access), db: Session = Depends(get_db),
):
    return _stream_stable_submission_csv(db, user, True, project_id, form_id, form_version_id)


def _stream_stable_submission_csv(
    db: Session, user: User, cleaned: bool,
    project_id: int | None = None, form_id: int | None = None, form_version_id: int | None = None,
):
    rows = _dedicated_submission_export_rows(db, user, cleaned, project_id, form_id, form_version_id)
    buf = io.StringIO(newline="")
    if not rows:
        writer = csv.DictWriter(buf, fieldnames=_EXPORT_METADATA_COLUMNS)
        writer.writeheader()
    else:
        columns = rows[0][1]
        writer = csv.DictWriter(buf, fieldnames=columns, extrasaction="ignore")
        writer.writeheader()
        for item, _ in rows:
            writer.writerow(item)
    write_audit(db, user, "submission_export", "submissions", "", {
        "format": "cleaned_csv" if cleaned else "raw_csv",
        "row_count": len(rows),
    })
    db.commit()
    kind = "cleaned" if cleaned else "raw"
    return StreamingResponse(
        iter([buf.getvalue()]),
        media_type="text/csv",
        headers={
            "Content-Disposition": f'attachment; filename="field-submissions-{kind}.csv"',
            "Cache-Control": "no-store",
        },
    )

@app.get("/api/submissions/export.json")
def export_json(
    project_id: int | None = None,
    form_id: int | None = None,
    review_status: str | None = None,
    date_from: date | None = None,
    date_to: date | None = None,
    user: User = Depends(require_data_access),
    db: Session = Depends(get_db),
):
    rows = export_rows(
        user, db, project_id, form_id, review_status, date_from, date_to,
    )
    response = JSONResponse(
        content={"submissions": rows},
        headers={"Content-Disposition": 'attachment; filename="field-submissions.json"'},
    )
    audit_submission_export(
        db, user, "json", project_id, form_id, review_status, date_from, date_to, len(rows),
    )
    return response

@app.get("/api/submissions/export.geojson")
def export_geojson(
    project_id: int | None = None,
    form_id: int | None = None,
    review_status: str | None = None,
    date_from: date | None = None,
    date_to: date | None = None,
    user: User = Depends(require_data_access),
    db: Session = Depends(get_db),
):
    rows = export_rows(
        user, db, project_id, form_id, review_status, date_from, date_to,
    )
    features = []
    for row in rows:
        latitude = row.get("latitude")
        longitude = row.get("longitude")
        geometry = None
        if latitude is not None and longitude is not None:
            geometry = {
                "type": "Point",
                "coordinates": [longitude, latitude],
            }
        features.append({
            "type": "Feature",
            "geometry": geometry,
            "properties": row,
        })
    response = JSONResponse(
        content={"type": "FeatureCollection", "features": features},
        headers={"Content-Disposition": 'attachment; filename="field-submissions.geojson"'},
    )
    audit_submission_export(
        db, user, "geojson", project_id, form_id, review_status, date_from, date_to, len(rows),
    )
    return response

def _append_export_xml_value(parent, name: str, value):
    import xml.etree.ElementTree as ET

    element = ET.SubElement(parent, "field", {"name": str(name)})
    if value is None:
        element.set("null", "true")
    elif isinstance(value, dict):
        element.set("type", "object")
        for child_name, child_value in value.items():
            _append_export_xml_value(element, str(child_name), child_value)
    elif isinstance(value, list):
        element.set("type", "array")
        for child_value in value:
            _append_export_xml_value(element, "item", child_value)
    elif isinstance(value, bool):
        element.set("type", "boolean")
        element.text = "true" if value else "false"
    elif isinstance(value, (int, float)):
        element.set("type", "number")
        element.text = str(value)
    else:
        element.set("type", "string")
        element.text = str(value)

@app.get("/api/submissions/export.xml")
def export_xml(
    project_id: int | None = None,
    form_id: int | None = None,
    review_status: str | None = None,
    date_from: date | None = None,
    date_to: date | None = None,
    user: User = Depends(require_data_access),
    db: Session = Depends(get_db),
):
    import xml.etree.ElementTree as ET

    rows = export_rows(
        user, db, project_id, form_id, review_status, date_from, date_to,
    )
    root = ET.Element("submissions")
    for row in rows:
        submission = ET.SubElement(root, "submission")
        for name, value in row.items():
            _append_export_xml_value(submission, name, value)
    content = ET.tostring(root, encoding="utf-8", xml_declaration=True)
    response = Response(
        content=content,
        media_type="application/xml",
        headers={"Content-Disposition": 'attachment; filename="field-submissions.xml"'},
    )
    audit_submission_export(
        db, user, "xml", project_id, form_id, review_status, date_from, date_to, len(rows),
    )
    return response


@app.get("/api/submissions/export.zip")
def export_submission_media_zip(
    project_id: int | None = None,
    form_id: int | None = None,
    review_status: str | None = None,
    date_from: date | None = None,
    date_to: date | None = None,
    user: User = Depends(require_data_access),
    db: Session = Depends(get_db),
):
    import csv
    import zipfile

    rows = export_rows(
        user, db, project_id, form_id, review_status, date_from, date_to,
    )
    submission_ids = {
        int(row["submission_id"])
        for row in rows
        if row.get("submission_id") is not None
    }
    assets = db.query(MediaAsset).filter(
        MediaAsset.organization_id == user.organization_id,
        MediaAsset.submission_id.in_(submission_ids),
    ).order_by(MediaAsset.submission_id, MediaAsset.id).all() if submission_ids else []

    archive_file = tempfile.SpooledTemporaryFile(
        max_size=10 * 1024 * 1024,
        mode="w+b",
    )
    media_index = io.StringIO(newline="")
    media_writer = csv.writer(media_index)
    media_writer.writerow([
        "submission_id",
        "media_id",
        "original_name",
        "content_type",
        "size_bytes",
        "sha256",
        "archive_path",
    ])
    organization_media_dir = (
        Path(settings.upload_dir).resolve() / str(user.organization_id)
    )

    try:
        with zipfile.ZipFile(
            archive_file,
            mode="w",
            compression=zipfile.ZIP_STORED,
            allowZip64=True,
        ) as archive:
            csv_buffer = io.StringIO()
            export_dataframe(rows).to_csv(csv_buffer, index=False)
            archive.writestr(
                "submissions.csv",
                csv_buffer.getvalue().encode("utf-8-sig"),
                compress_type=zipfile.ZIP_DEFLATED,
            )
            for asset in assets:
                stored_name = asset.stored_name
                if (
                    not stored_name
                    or os.path.basename(stored_name) != stored_name
                    or "/" in stored_name
                    or "\\" in stored_name
                ):
                    raise HTTPException(409, "Stored media has an invalid filename")
                media_path = organization_media_dir / stored_name
                if media_path.is_symlink():
                    raise HTTPException(409, "Stored media cannot be safely exported")
                try:
                    resolved_media_path = media_path.resolve(strict=True)
                    if (
                        organization_media_dir not in resolved_media_path.parents
                        or not resolved_media_path.is_file()
                    ):
                        raise HTTPException(409, "Stored media cannot be safely exported")
                    digest = hashlib.sha256()
                    actual_size = 0
                    with resolved_media_path.open("rb") as media_file:
                        for chunk in iter(
                            lambda: media_file.read(1024 * 1024),
                            b"",
                        ):
                            digest.update(chunk)
                            actual_size += len(chunk)
                except FileNotFoundError as error:
                    raise HTTPException(
                        409,
                        f"Stored media for submission {asset.submission_id} is unavailable",
                    ) from error
                if actual_size != asset.size_bytes or digest.hexdigest() != asset.sha256:
                    raise HTTPException(
                        409,
                        f"Stored media for submission {asset.submission_id} failed integrity verification",
                    )

                safe_name = os.path.basename(
                    asset.original_name.replace("\\", "/"),
                )
                safe_name = re.sub(r"[^A-Za-z0-9._-]+", "_", safe_name).strip("._")
                safe_name = safe_name[:180] or "attachment"
                archive_path = f"media/{asset.submission_id}/{asset.id}_{safe_name}"
                archive.write(
                    resolved_media_path,
                    archive_path,
                    compress_type=zipfile.ZIP_STORED,
                )
                media_writer.writerow([
                    asset.submission_id,
                    asset.id,
                    _spreadsheet_safe_cell(asset.original_name),
                    _spreadsheet_safe_cell(asset.content_type),
                    asset.size_bytes,
                    asset.sha256,
                    archive_path,
                ])
            if assets:
                archive.writestr(
                    "media/index.csv",
                    media_index.getvalue().encode("utf-8-sig"),
                    compress_type=zipfile.ZIP_DEFLATED,
                )
    except Exception:
        archive_file.close()
        raise

    audit_submission_export(
        db, user, "zip", project_id, form_id, review_status, date_from, date_to,
        len(rows),
    )
    archive_file.seek(0)

    def stream_archive():
        try:
            while True:
                chunk = archive_file.read(1024 * 1024)
                if not chunk:
                    break
                yield chunk
        finally:
            archive_file.close()

    return StreamingResponse(
        stream_archive(),
        media_type="application/zip",
        headers={
            "Content-Disposition": 'attachment; filename="field-submissions-media.zip"',
            "Cache-Control": "no-store",
            "X-Content-Type-Options": "nosniff",
        },
    )


_frontend_static_dir = Path(__file__).resolve().parent / "static"


@app.get("/install", include_in_schema=False)
def install_page():
    index = _frontend_static_dir / "index.html"
    if not index.is_file():
        raise HTTPException(503, "The mobile installer page is unavailable")
    return FileResponse(index, media_type="text/html")


def _latest_android_release() -> Path | None:
    return _latest_release(".apk")


def _latest_windows_release() -> Path | None:
    return _latest_release(".zip")


def _latest_release(suffix: str) -> Path | None:
    release_dir = Path(settings.upload_dir).parent / "releases"
    if not release_dir.is_dir():
        return None
    files = [
        path for path in release_dir.glob(f"*{suffix}")
        if path.is_file() and not path.is_symlink()
    ]
    return max(files, key=lambda path: path.stat().st_mtime, default=None)


@app.get("/api/install/release")
def install_release_info():
    release = _latest_android_release()
    if release is None:
        return {"available": False}
    return {
        "available": True,
        "filename": release.name,
        "size_bytes": release.stat().st_size,
        "download_url": "/install/latest.apk",
    }


@app.get("/install/latest.apk")
def download_latest_android_release():
    release = _latest_android_release()
    if release is None:
        raise HTTPException(404, "No Android release APK is available")
    return FileResponse(
        release,
        media_type="application/vnd.android.package-archive",
        filename=release.name,
        headers={"Cache-Control": "no-store", "X-Content-Type-Options": "nosniff"},
    )


@app.get("/api/install/windows-release")
def windows_install_release_info():
    release = _latest_windows_release()
    if release is None:
        return {"available": False}
    return {
        "available": True,
        "filename": release.name,
        "size_bytes": release.stat().st_size,
        "download_url": "/install/windows.zip",
    }


@app.get("/install/windows.zip")
def download_latest_windows_release():
    release = _latest_windows_release()
    if release is None:
        raise HTTPException(404, "No Windows desktop release ZIP is available")
    return FileResponse(
        release,
        media_type="application/zip",
        filename=release.name,
        headers={"Cache-Control": "no-store", "X-Content-Type-Options": "nosniff"},
    )


if _frontend_static_dir.is_dir():
    app.mount(
        "/",
        StaticFiles(directory=str(_frontend_static_dir), html=True),
        name="frontend",
    )
