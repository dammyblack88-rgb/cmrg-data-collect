import ipaddress
import re
from dataclasses import dataclass
from datetime import datetime, timezone

from fastapi import HTTPException
from sqlalchemy.orm import Session
from starlette.requests import Request
from starlette.websockets import WebSocket

from .config import settings
from .models import AuditLog, CountryAccessException, CountryAccessPolicy, User
from .rate_limit import is_trusted_proxy_address, parse_trusted_proxy_networks
from .schemas import ISO_ALPHA2_CODES

_bypass_audited_users: set[tuple[int, int]] = set()
_exception_audited_users: set[tuple[int, int, str]] = set()


@dataclass(frozen=True)
class CountryAccessDecision:
    allowed: bool
    country: str | None
    mode: str
    reason: str | None = None


def verified_request_country(request: Request | WebSocket) -> str | None:
    client = request.client
    if not client:
        return None
    try:
        peer = ipaddress.ip_address(client.host)
    except ValueError:
        return None
    networks = parse_trusted_proxy_networks(settings.trusted_proxy_ips)
    if not is_trusted_proxy_address(peer, networks):
        return None
    country = request.headers.get(settings.country_code_header, "").strip().upper()
    return country if re.fullmatch(r"[A-Z]{2}", country) and country in ISO_ALPHA2_CODES else None


def country_is_allowed(country: str | None, mode: str, countries: set[str]) -> bool:
    if not country:
        return False
    if mode == "allow":
        return country in countries
    if mode == "deny":
        return country not in countries
    return False


def country_access_decision(
    request: Request | WebSocket,
    user: User,
    db: Session,
) -> CountryAccessDecision:
    policy = db.get(CountryAccessPolicy, user.organization_id)
    if not policy or not policy.enabled:
        return CountryAccessDecision(True, None, policy.mode if policy else "allow")
    if settings.country_access_emergency_bypass:
        return CountryAccessDecision(True, None, policy.mode, "emergency_bypass")
    exception = db.get(CountryAccessException, (user.organization_id, user.id))
    if exception:
        expires_at = exception.expires_at
        if expires_at.tzinfo is None:
            expires_at = expires_at.replace(tzinfo=timezone.utc)
        if expires_at > datetime.now(timezone.utc):
            return CountryAccessDecision(True, None, policy.mode, "verified_account_exception")
    country = verified_request_country(request)
    if not country:
        return CountryAccessDecision(False, None, policy.mode, "country_unverified")
    if not country_is_allowed(country, policy.mode, set(policy.countries or [])):
        return CountryAccessDecision(False, country, policy.mode, "country_restricted")
    return CountryAccessDecision(True, country, policy.mode)


def record_country_access_denial(
    db: Session,
    user: User,
    decision: CountryAccessDecision,
) -> None:
    db.add(AuditLog(
        organization_id=user.organization_id,
        actor_id=user.id,
        action="auth.country_access.denied",
        resource_type="country_access",
        resource_id=str(user.id),
        details={
            "country": decision.country or "unknown",
            "mode": decision.mode,
            "reason": decision.reason or "country_restricted",
        },
    ))
    db.commit()


def audit_country_access_bypass(db: Session, user: User) -> None:
    policy = db.get(CountryAccessPolicy, user.organization_id)
    key = (user.organization_id, user.id)
    if (
        not settings.country_access_emergency_bypass
        or not policy
        or not policy.enabled
        or key in _bypass_audited_users
    ):
        return
    db.add(AuditLog(
        organization_id=user.organization_id,
        actor_id=user.id,
        action="auth.country_access.emergency_bypass",
        resource_type="country_access",
        resource_id=str(user.id),
        details={"mode": policy.mode},
    ))
    db.commit()
    _bypass_audited_users.add(key)


def audit_country_access_exception_use(db: Session, user: User) -> None:
    policy = db.get(CountryAccessPolicy, user.organization_id)
    if (
        not policy
        or not policy.enabled
        or settings.country_access_emergency_bypass
    ):
        return
    exception = db.get(CountryAccessException, (user.organization_id, user.id))
    if not exception:
        return
    expires_at = exception.expires_at
    if expires_at.tzinfo is None:
        expires_at = expires_at.replace(tzinfo=timezone.utc)
    if expires_at <= datetime.now(timezone.utc):
        return
    key = (user.organization_id, user.id, expires_at.isoformat())
    if key in _exception_audited_users:
        return
    db.add(AuditLog(
        organization_id=user.organization_id,
        actor_id=user.id,
        action="auth.country_access.exception_used",
        resource_type="country_access",
        resource_id=str(user.id),
        details={"expires_at": expires_at.isoformat()},
    ))
    db.commit()
    _exception_audited_users.add(key)


def enforce_country_access(request: Request, user: User, db: Session) -> None:
    decision = country_access_decision(request, user, db)
    if not decision.allowed:
        record_country_access_denial(db, user, decision)
        if decision.reason == "country_unverified":
            raise HTTPException(
                status_code=403,
                detail="Access denied because your country could not be verified. Contact a CMRG administrator.",
            )
        raise HTTPException(
            status_code=403,
            detail="Access denied by the CMRG country access policy.",
        )
    audit_country_access_bypass(db, user)
    if decision.reason == "verified_account_exception":
        audit_country_access_exception_use(db, user)
