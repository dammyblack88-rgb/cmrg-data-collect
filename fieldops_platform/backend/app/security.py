from datetime import datetime, timedelta, timezone
from jose import jwt, JWTError
from passlib.context import CryptContext
from fastapi import Cookie, Depends, HTTPException, Request
from fastapi.security import OAuth2PasswordBearer
from sqlalchemy.orm import Session
from .config import settings
from .db import get_db
from .models import User
from .country_access import enforce_country_access

pwd = CryptContext(schemes=["bcrypt"], deprecated="auto")
oauth2 = OAuth2PasswordBearer(tokenUrl="/api/auth/login", auto_error=False)

def hash_password(password: str) -> str:
    return pwd.hash(password)

def verify_password(password: str, hashed: str) -> bool:
    return pwd.verify(password, hashed)

def make_token(user_id: int, token_version: int = 0, remember_device: bool = False) -> str:
    expiry = datetime.now(timezone.utc) + (timedelta(days=30) if remember_device else timedelta(hours=12))
    return jwt.encode({"sub": str(user_id), "ver": token_version, "exp": expiry}, settings.secret_key, algorithm="HS256")

def current_user(request: Request,
                 token: str | None = Depends(oauth2),
                 cmrg_session: str | None = Cookie(default=None),
                 db: Session = Depends(get_db)) -> User:
    token = token or cmrg_session
    if not token:
        raise HTTPException(status_code=401, detail="Invalid or expired session")
    try:
        payload = jwt.decode(token, settings.secret_key, algorithms=["HS256"])
        user = db.get(User, int(payload["sub"]))
    except (JWTError, ValueError, KeyError):
        raise HTTPException(status_code=401, detail="Invalid or expired session")
    token_version = payload.get("ver", 0)
    if not user or not user.active or type(token_version) is not int or token_version != user.token_version:
        raise HTTPException(status_code=401, detail="Account unavailable")
    enforce_country_access(request, user, db)
    return user

def require_admin(user: User = Depends(current_user)) -> User:
    if user.role not in ("org_admin", "platform_admin", "super_admin"):
        raise HTTPException(status_code=403, detail="Administrator access required")
    return user
