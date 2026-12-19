from pydantic import BaseModel, Field, ConfigDict, EmailStr, SecretStr, field_validator, model_validator
from typing import Any, Literal
from datetime import datetime


def _validate_bcrypt_password(password: str) -> str:
    if len(password.encode("utf-8")) > 72:
        raise ValueError("Password must not exceed 72 UTF-8 bytes")
    return password


DEPARTMENTS = (
    "Research and Project Management",
    "Field Operations",
    "Data Processing and Analytics",
    "Situation Room",
    "Quality Assurance",
    "Administration",
    "IT and Technical Support",
)

REQUESTED_ROLES = (
    "Enumerator",
    "Field Supervisor",
    "Research Manager",
    "Researcher / Survey Author",
    "Data Analyst",
    "Situation Room Officer",
    "Administrator",
)

ASSIGNABLE_ROLES = (
    "enumerator",
    "supervisor",
    "research_manager",
    "researcher",
    "situation_room_officer",
    "data_analyst",
    "finance",
    "org_admin",
)


def _validate_strong_password(password: str) -> str:
    _validate_bcrypt_password(password)
    if (len(password) < 12 or not any(char.isupper() for char in password)
            or not any(char.islower() for char in password)
            or not any(char.isdigit() for char in password)
            or not any(not char.isalnum() for char in password)):
        raise ValueError("Password must be at least 12 characters and include uppercase, lowercase, a number, and a symbol")
    return password


class RegisterIn(BaseModel):
    organization_name: str = Field(min_length=2, max_length=160)
    organization_slug: str = Field(min_length=2, max_length=100, pattern=r"^[a-z0-9-]+$")
    full_name: str = Field(min_length=2, max_length=160)
    email: str = Field(min_length=5, max_length=255)
    phone: str = Field(default="", max_length=40)
    department: str = ""
    role: str = "enumerator"
    bootstrap_token: str = Field(default="", max_length=128)
    invite_code: str = Field(default="", max_length=64)
    password: str = Field(min_length=10, max_length=72)

    @field_validator("password")
    @classmethod
    def password_fits_bcrypt(cls, password: str) -> str:
        return _validate_bcrypt_password(password)

    @field_validator("department")
    @classmethod
    def valid_department(cls, department: str) -> str:
        if department and department not in DEPARTMENTS:
            raise ValueError("Select a valid CMRG department")
        return department


class LoginIn(BaseModel):
    email: str = Field(min_length=5, max_length=255)
    password: str = Field(min_length=1, max_length=72)
    remember_device: bool = False

    @field_validator("password")
    @classmethod
    def password_fits_bcrypt(cls, password: str) -> str:
        return _validate_bcrypt_password(password)


class AccessRequestIn(BaseModel):
    full_name: str = Field(min_length=2, max_length=160)
    email: EmailStr
    confirm_email: EmailStr
    phone: str = Field(default="", max_length=40)
    department: str
    requested_role: str
    reason: str = Field(default="", max_length=2000)
    password: str = Field(min_length=12, max_length=72)
    confirm_password: str = Field(min_length=12, max_length=72)

    @model_validator(mode="after")
    def validate_confirmation_and_options(self):
        if self.email.casefold() != self.confirm_email.casefold():
            raise ValueError("Email addresses do not match")
        if self.password != self.confirm_password:
            raise ValueError("Passwords do not match")
        if self.department not in DEPARTMENTS:
            raise ValueError("Select a valid CMRG department")
        if self.requested_role not in REQUESTED_ROLES:
            raise ValueError("Select a valid requested role")
        _validate_strong_password(self.password)
        return self


class AccessVerificationIn(BaseModel):
    token: str = Field(min_length=32, max_length=256)


class AccessRequestResendIn(BaseModel):
    email: EmailStr
    password: str = Field(min_length=1, max_length=72)

    @field_validator("password")
    @classmethod
    def password_fits_bcrypt(cls, password: str) -> str:
        return _validate_bcrypt_password(password)


class AccessRequestInformationIn(AccessRequestResendIn):
    additional_information: str = Field(min_length=1, max_length=2000)


class AccessRequestReviewIn(BaseModel):
    action: Literal["approve", "reject", "request_info"]
    assigned_role: Literal[
        "enumerator",
        "supervisor",
        "research_manager",
        "researcher",
        "situation_room_officer",
        "data_analyst",
        "finance",
        "org_admin",
    ] | None = None
    department: str | None = None
    note: str = Field(default="", max_length=2000)

    @field_validator("department")
    @classmethod
    def valid_department(cls, department: str | None) -> str | None:
        if department is not None and department not in DEPARTMENTS:
            raise ValueError("Select a valid CMRG department")
        return department


class StaffInvitationIn(BaseModel):
    full_name: str = Field(min_length=2, max_length=160)
    email: EmailStr
    phone: str = Field(default="", max_length=40)
    role: Literal[
        "enumerator",
        "supervisor",
        "research_manager",
        "researcher",
        "situation_room_officer",
        "data_analyst",
        "finance",
        "org_admin",
    ]
    department: str

    @field_validator("department")
    @classmethod
    def valid_department(cls, department: str) -> str:
        if department not in DEPARTMENTS:
            raise ValueError("Select a valid CMRG department")
        return department


class StaffInvitationAcceptIn(BaseModel):
    token: str = Field(min_length=32, max_length=256)
    password: str = Field(min_length=12, max_length=72)
    confirm_password: str = Field(min_length=12, max_length=72)

    @model_validator(mode="after")
    def validate_password(self):
        if self.password != self.confirm_password:
            raise ValueError("Passwords do not match")
        _validate_strong_password(self.password)
        return self


class PasswordResetRequestIn(BaseModel):
    email: EmailStr


class PasswordResetIn(BaseModel):
    token: str = Field(min_length=32, max_length=256)
    password: str = Field(min_length=12, max_length=72)
    confirm_password: str = Field(min_length=12, max_length=72)

    @model_validator(mode="after")
    def validate_confirmation_and_strength(self):
        if self.password != self.confirm_password:
            raise ValueError("Passwords do not match")
        _validate_strong_password(self.password)
        return self


class FormIn(BaseModel):
    model_config = ConfigDict(populate_by_name=True)

    title: str = Field(min_length=2, max_length=240)
    schema_data: dict[str, Any] = Field(alias="schema")
    geofence_enabled: bool = False
    target_lat: float | None = Field(default=None, ge=-90, le=90)
    target_lon: float | None = Field(default=None, ge=-180, le=180)
    radius_m: float = Field(default=500, gt=0, le=100000)
    project_id: int | None = Field(default=None, gt=0)


class QuestionnaireSchemaValidationIn(BaseModel):
    model_config = ConfigDict(populate_by_name=True)

    schema_data: dict[str, Any] = Field(alias="schema")


class QuestionnaireAIGenerateIn(BaseModel):
    brief: str = Field(min_length=10, max_length=5000)

    @field_validator("brief")
    @classmethod
    def brief_must_not_be_blank(cls, brief: str) -> str:
        brief = brief.strip()
        if len(brief) < 10:
            raise ValueError("Research brief must contain at least 10 non-whitespace characters")
        return brief


class QuestionnaireAIProviderSettingsIn(BaseModel):
    provider: Literal["local", "gemini", "groq", "openai", "custom"]
    model: str = Field(default="", max_length=120)
    base_url: str = Field(default="", max_length=2048)
    api_key: SecretStr | None = None
    clear_api_key: bool = False

    @field_validator("model")
    @classmethod
    def model_must_be_trimmed(cls, value: str) -> str:
        return value.strip()

    @field_validator("base_url")
    @classmethod
    def base_url_must_be_trimmed(cls, value: str) -> str:
        return value.strip()

    @field_validator("api_key")
    @classmethod
    def api_key_must_be_bounded(cls, value: SecretStr | None) -> SecretStr | None:
        if value is None:
            return None
        normalized = value.get_secret_value().strip()
        if not normalized or len(normalized) > 4096:
            raise ValueError("API keys must contain between 1 and 4096 characters")
        return SecretStr(normalized)


class FormVersionIn(BaseModel):
    model_config = ConfigDict(populate_by_name=True)

    title: str | None = Field(default=None, min_length=2, max_length=240)
    schema_data: dict[str, Any] | None = Field(default=None, alias="schema")

class QuestionnaireDraftCreateIn(BaseModel):
    model_config = ConfigDict(populate_by_name=True)

    title: str = Field(min_length=2, max_length=240)
    schema_data: dict[str, Any] = Field(alias="schema")
    geofence_enabled: bool = False
    target_lat: float | None = Field(default=None, ge=-90, le=90)
    target_lon: float | None = Field(default=None, ge=-180, le=180)
    radius_m: float = Field(default=500, gt=0, le=100000)
    project_id: int | None = Field(default=None, gt=0)


class QuestionnaireDraftUpdateIn(BaseModel):
    model_config = ConfigDict(populate_by_name=True)

    title: str | None = Field(default=None, min_length=2, max_length=240)
    schema_data: dict[str, Any] | None = Field(default=None, alias="schema")
    project_id: int | None = Field(default=None, gt=0)


class QuestionnaireDraftReviewIn(BaseModel):
    note: str = Field(min_length=1, max_length=2000)


class InterviewTimingEventIn(BaseModel):
    event_id: str = Field(min_length=8, max_length=100, pattern=r"^[A-Za-z0-9._:-]+$")
    event_type: Literal[
        "questionnaire_opened",
        "interview_started",
        "interview_paused",
        "interview_resumed",
        "app_backgrounded",
        "app_resumed",
        "draft_recovered",
        "answer_activity",
        "interview_completed",
        "submission_queued",
    ]
    occurred_at: datetime
    context: str | None = Field(default=None, max_length=160)

    @field_validator("occurred_at")
    @classmethod
    def occurred_at_must_include_timezone(cls, value: datetime) -> datetime:
        if value.utcoffset() is None:
            raise ValueError("Timing event timestamps must include a timezone")
        return value


class SubmissionIn(BaseModel):
    idempotency_key: str | None = Field(default=None, min_length=8, max_length=100)
    form_id: int = Field(gt=0)
    form_version_id: int | None = Field(default=None, gt=0)
    assignment_id: int | None = Field(default=None, gt=0)
    instance_id: str = Field(min_length=8, max_length=100)
    answers: dict[str, Any]
    latitude: float | None = Field(default=None, ge=-90, le=90)
    longitude: float | None = Field(default=None, ge=-180, le=180)
    gps_accuracy: float | None = Field(default=None, ge=0, le=100000)
    gps_captured_at: datetime | None = None
    duration_seconds: int = Field(default=0, ge=0, le=604800)
    device_started_at: datetime | None = None
    device_finished_at: datetime | None = None
    device_submitted_at: datetime | None = None
    elapsed_duration_seconds: int | None = Field(default=None, ge=0, le=604800)
    active_duration_seconds: int | None = Field(default=None, ge=0, le=604800)
    pause_count: int = Field(default=0, ge=0, le=10000)
    timing_events: list[InterviewTimingEventIn] = Field(
        default_factory=list,
        max_length=1000,
    )

    @field_validator(
        "device_started_at",
        "device_finished_at",
        "device_submitted_at",
    )
    @classmethod
    def device_timestamps_must_include_timezone(
        cls,
        value: datetime | None,
    ) -> datetime | None:
        if value is not None and value.utcoffset() is None:
            raise ValueError("Device timestamps must include a timezone")
        return value

    @model_validator(mode="after")
    def timing_event_ids_must_be_unique(self):
        event_ids = [event.event_id for event in self.timing_events]
        if len(event_ids) != len(set(event_ids)):
            raise ValueError("Interview timing event IDs must be unique")
        return self


class SubmissionClaimIn(BaseModel):
    claim_minutes: int = Field(default=20, ge=5, le=120)


class SubmissionResolutionIn(BaseModel):
    status: Literal["pending", "flagged", "approved", "rejected", "duplicate"]
    resolution_note: str = Field(min_length=1, max_length=2000)
    duplicate_of: int | None = Field(default=None, gt=0)
    contact_channel: Literal["tel", "whatsapp"] | None = None
    contact_outcome: str = Field(default="", max_length=32)
    contact_note: str = Field(default="", max_length=2000)

    @model_validator(mode="after")
    def duplicate_requires_original(self):
        if self.status == "duplicate" and self.duplicate_of is None:
            raise ValueError("duplicate_of is required when status is duplicate")
        return self


class FieldOverrideIn(BaseModel):
    question_code: str = Field(min_length=1, max_length=200)
    new_value: Any = None
    reason: str = Field(min_length=1, max_length=2000)


class BankDetailsIn(BaseModel):
    bank_name: str = Field(min_length=2, max_length=160)
    bank_code: str = Field(min_length=1, max_length=20)
    account_number: str = Field(min_length=10, max_length=10, pattern=r"^\d{10}$")
    account_name: str = Field(min_length=2, max_length=240)


class ClientIn(BaseModel):
    code: str = Field(min_length=1, max_length=64, pattern=r"^[A-Za-z0-9][A-Za-z0-9._-]*$")
    name: str = Field(min_length=1, max_length=240)

    @field_validator("name")
    @classmethod
    def _strip_name(cls, value: str) -> str:
        value = value.strip()
        if not value:
            raise ValueError("name must not be blank")
        return value


class ProjectWaveIn(BaseModel):
    wave_id: int | None = Field(default=None, gt=0)  # null detaches the project


class PayoutBatchIn(BaseModel):
    """A payout batch is always tied to one wave, whose rate fixes every amount."""
    wave_id: int = Field(gt=0)


class PayoutMarkPaidIn(BaseModel):
    payment_reference: str = Field(min_length=1, max_length=160)

    @field_validator("payment_reference")
    @classmethod
    def _strip_reference(cls, value: str) -> str:
        value = value.strip()
        if not value:
            raise ValueError("payment_reference must not be blank")
        return value


class PayoutHoldIn(BaseModel):
    reason: str = Field(min_length=1, max_length=500)

    @field_validator("reason")
    @classmethod
    def _strip_reason(cls, value: str) -> str:
        value = value.strip()
        if not value:
            raise ValueError("reason must not be blank")
        return value


class MessengerDirectThreadIn(BaseModel):
    project_id: int | None = Field(default=None, gt=0)
    enumerator_id: int = Field(gt=0)


class MessengerMessageIn(BaseModel):
    client_id: str = Field(
        min_length=8,
        max_length=100,
        pattern=r"^[A-Za-z0-9._:-]+$",
    )
    body: str = Field(default="", max_length=4000)
    photo_base64: str | None = Field(default=None, max_length=2800000)
    photo_mime: Literal["image/jpeg", "image/png", "image/webp"] | None = None
    latitude: float | None = Field(default=None, ge=-90, le=90, allow_inf_nan=False)
    longitude: float | None = Field(default=None, ge=-180, le=180, allow_inf_nan=False)
    submission_id: int | None = Field(default=None, gt=0)

    @model_validator(mode="after")
    def validate_attachments(self):
        if (self.latitude is None) != (self.longitude is None):
            raise ValueError("Provide both GPS coordinates or neither")
        if (self.photo_base64 is None) != (self.photo_mime is None):
            raise ValueError("Photo data and image content type must be provided together")
        if (
            not self.body.strip()
            and self.photo_base64 is None
            and self.latitude is None
            and self.submission_id is None
        ):
            raise ValueError("A message must include text, a photo, a GPS pin, or a submission reference")
        return self


class LocationIn(BaseModel):
    latitude: float = Field(ge=-90, le=90)
    longitude: float = Field(ge=-180, le=180)
    accuracy: float | None = Field(default=None, ge=0, le=100000)
    battery: int | None = Field(default=None, ge=0, le=100)
    captured_at: datetime | None = None
    client_id: str | None = Field(default=None, min_length=8, max_length=100, pattern=r"^[A-Za-z0-9._:-]+$")
    assignment_id: int | None = Field(default=None, gt=0)

    @field_validator("captured_at")
    @classmethod
    def captured_at_must_include_timezone(cls, value: datetime | None) -> datetime | None:
        if value is not None and value.utcoffset() is None:
            raise ValueError("Location timestamps must include a timezone.")
        return value


class LocationHistoryPointIn(BaseModel):
    client_id: str = Field(min_length=8, max_length=100, pattern=r"^[A-Za-z0-9._:-]+$")
    latitude: float = Field(ge=-90, le=90)
    longitude: float = Field(ge=-180, le=180)
    accuracy: float | None = Field(default=None, ge=0, le=100000)
    battery: int | None = Field(default=None, ge=0, le=100)
    captured_at: datetime
    assignment_id: int | None = Field(default=None, gt=0)

    @field_validator("captured_at")
    @classmethod
    def captured_at_must_include_timezone(cls, value: datetime) -> datetime:
        if value.utcoffset() is None:
            raise ValueError("Location timestamps must include a timezone.")
        return value


class IdentityVerificationCreateIn(BaseModel):
    assignment_id: int = Field(gt=0)
    media_asset_id: int = Field(gt=0)
    upload_key: str = Field(min_length=1, max_length=100, pattern=r"^[A-Za-z0-9._:-]+$")
    latitude: float = Field(ge=-90, le=90, allow_inf_nan=False)
    longitude: float = Field(ge=-180, le=180, allow_inf_nan=False)
    accuracy: float = Field(ge=0, le=100000, allow_inf_nan=False)
    captured_at: datetime
    gps_captured_at: datetime
    challenge: Literal["blink", "turn_head", "hold_still"]
    consent_given: bool
    consented_at: datetime

    @field_validator("captured_at", "gps_captured_at", "consented_at")
    @classmethod
    def timestamps_must_include_timezone(cls, value: datetime) -> datetime:
        if value.utcoffset() is None:
            raise ValueError("Identity capture timestamps must include a timezone.")
        return value


class IdentityVerificationReviewIn(BaseModel):
    status: Literal["verified", "failed", "expired"]
    note: str = Field(default="", max_length=2000)


class AudioReviewIn(BaseModel):
    status: Literal["verified", "issue", "pending"]
    note: str = Field(default="", max_length=1000)


class LocationHistorySyncIn(BaseModel):
    points: list[LocationHistoryPointIn] = Field(min_length=1, max_length=100)


class ProjectBoundaryIn(BaseModel):
    geojson: dict[str, Any]
    enforce: bool = False


class FieldIncidentIn(BaseModel):
    assignment_id: int | None = Field(default=None, gt=0)
    category: Literal["safety", "respondent", "access", "technology", "gps", "other"]
    priority: Literal["low", "normal", "high", "urgent"] = "normal"
    description: str = Field(min_length=5, max_length=2000)
    latitude: float | None = Field(default=None, ge=-90, le=90)
    longitude: float | None = Field(default=None, ge=-180, le=180)

    @model_validator(mode="after")
    def gps_coordinates_must_be_a_pair(self):
        if (self.latitude is None) != (self.longitude is None):
            raise ValueError("Provide both GPS coordinates or neither")
        return self


class FieldIncidentUpdateIn(BaseModel):
    status: Literal["acknowledged", "needs_follow_up", "resolved"]
    supervisor_note: str = Field(default="", max_length=2000)


ISO_ALPHA2_CODES = frozenset(
    "AD AE AF AG AI AL AM AO AQ AR AS AT AU AW AX AZ "
    "BA BB BD BE BF BG BH BI BJ BL BM BN BO BQ BR BS BT BV BW BY BZ "
    "CA CC CD CF CG CH CI CK CL CM CN CO CR CU CV CW CX CY CZ "
    "DE DJ DK DM DO DZ EC EE EG EH ER ES ET FI FJ FK FM FO FR "
    "GA GB GD GE GF GG GH GI GL GM GN GP GQ GR GS GT GU GW GY "
    "HK HM HN HR HT HU ID IE IL IM IN IO IQ IR IS IT JE JM JO JP "
    "KE KG KH KI KM KN KP KR KW KY KZ LA LB LC LI LK LR LS LT LU LV LY "
    "MA MC MD ME MF MG MH MK ML MM MN MO MP MQ MR MS MT MU MV MW MX MY MZ "
    "NA NC NE NF NG NI NL NO NP NR NU NZ OM PA PE PF PG PH PK PL PM PN PR PS PT PW PY "
    "QA RE RO RS RU RW SA SB SC SD SE SG SH SI SJ SK SL SM SN SO SR SS ST SV SX SY SZ "
    "TC TD TF TG TH TJ TK TL TM TN TO TR TT TV TW TZ UA UG UM US UY UZ "
    "VA VC VE VG VI VN VU WF WS YE YT ZA ZM ZW"
    .split()
)


class CountryAccessPolicyIn(BaseModel):
    enabled: bool = False
    mode: Literal["allow", "deny"] = "allow"
    countries: list[str] = Field(default_factory=lambda: ["NG"], max_length=len(ISO_ALPHA2_CODES))

    @field_validator("countries")
    @classmethod
    def validate_countries(cls, countries: list[str]) -> list[str]:
        normalized = [country.strip().upper() for country in countries]
        if any(country not in ISO_ALPHA2_CODES for country in normalized):
            raise ValueError("Countries must use valid ISO 3166-1 alpha-2 codes")
        if len(normalized) != len(set(normalized)):
            raise ValueError("Country codes must be unique")
        return normalized

    @model_validator(mode="after")
    def enabled_allow_list_must_not_be_empty(self):
        if self.enabled and self.mode == "allow" and not self.countries:
            raise ValueError("An enabled allow-list must contain at least one country")
        return self


class CountryAccessExceptionIn(BaseModel):
    expires_at: datetime
    reason: str = Field(min_length=10, max_length=500)

    @field_validator("reason")
    @classmethod
    def normalize_exception_reason(cls, reason: str) -> str:
        normalized = reason.strip()
        if len(normalized) < 10:
            raise ValueError("Explain why this account needs a temporary country access exception")
        return normalized
