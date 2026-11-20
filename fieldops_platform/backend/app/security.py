import hashlib
import time
from datetime import datetime, timedelta, timezone
from jose import jwt, JWTError
from passlib.context import CryptContext
from fastapi import Cookie, Depends, HTTPException, Request
from fastapi.security import OAuth2PasswordBearer
from sqlalchemy import update
from sqlalchemy.orm import Session
from .config import settings
from .db import SessionLocal, get_db
from .models import AdminWebSession, User
from .country_access import enforce_country_access

pwd = CryptContext(schemes=["bcrypt"], deprecated="auto")
oauth2 = OAuth2PasswordBearer(tokenUrl="/api/auth/login", auto_error=False)

def hash_password(password: str) -> str:
    return pwd.hash(password)

def verify_password(password: str, hashed: str) -> bool:
    return pwd.verify(password, hashed)

def make_token(
    user_id: int,
    token_version: int = 0,
    remember_device: bool = False,
    web_session_id: str | None = None,
) -> str:
    expiry = datetime.now(timezone.utc) + (timedelta(days=30) if remember_device else timedelta(hours=12))
    payload = {"sub": str(user_id), "ver": token_version, "exp": expiry}
    if web_session_id:
        payload["wsid"] = web_session_id
    return jwt.encode(payload, settings.secret_key, algorithm="HS256")

def current_user(request: Request,
                 token: str | None = Depends(oauth2),
                 cmrg_session: str | None = Cookie(default=None),
                 db: Session = Depends(get_db)) -> User:
    token = token or cmrg_session
    if not token:
        raise HTTPException(status_code=401, detail="Invalid or expired session")
    try:
        payload = jwt.decode(token, settings.secret_key, algorithms=["HS256"])
        if payload.get("purpose") == "admin_totp_challenge":
            raise HTTPException(status_code=401, detail="A completed sign-in is required")
        user = db.get(User, int(payload["sub"]))
    except (JWTError, ValueError, KeyError):
        raise HTTPException(status_code=401, detail="Invalid or expired session")
    token_version = payload.get("ver", 0)
    if not user or not user.active or type(token_version) is not int or token_version != user.token_version:
        raise HTTPException(status_code=401, detail="Account unavailable")
    web_session_id = payload.get("wsid")
    is_admin = user.role in ("org_admin", "platform_admin", "super_admin")
    if request.headers.get("x-cmrg-client") == "web" and is_admin and not web_session_id:
        raise HTTPException(status_code=401, detail="Administrator web session is unavailable")
    if web_session_id is not None:
        if not isinstance(web_session_id, str) or not is_admin:
            raise HTTPException(status_code=401, detail="Invalid administrator web session")
        session_hash = hashlib.sha256(web_session_id.encode("utf-8")).hexdigest()
        admin_session = db.query(AdminWebSession).filter_by(
            user_id=user.id,
            session_hash=session_hash,
            revoked_at=None,
        ).first()
        now = datetime.now(timezone.utc)
        if (
            not admin_session
            or _as_utc(admin_session.expires_at) <= now
            or _as_utc(admin_session.last_activity_at) + timedelta(minutes=15) <= now
        ):
            raise HTTPException(status_code=401, detail="Administrator session expired")
        request.state.admin_web_session_id = web_session_id
        activity_value = request.headers.get("x-cmrg-user-activity", "")
        try:
            activity_at = datetime.fromtimestamp(int(activity_value) / 1000, timezone.utc)
        except (ValueError, OverflowError):
            activity_at = None
        if activity_at and abs((now - activity_at).total_seconds()) <= 60:
            with SessionLocal() as activity_db:
                activity_db.execute(
                    update(AdminWebSession)
                    .where(
                        AdminWebSession.id == admin_session.id,
                        AdminWebSession.revoked_at.is_(None),
                    )
                    .values(last_activity_at=now)
                )
                activity_db.commit()
    enforce_country_access(request, user, db)
    return user


def _as_utc(value: datetime) -> datetime:
    return value.replace(tzinfo=timezone.utc) if value.tzinfo is None else value

def require_admin(user: User = Depends(current_user)) -> User:
    if user.role not in ("org_admin", "platform_admin", "super_admin"):
        raise HTTPException(status_code=403, detail="Administrator access required")
    return user
