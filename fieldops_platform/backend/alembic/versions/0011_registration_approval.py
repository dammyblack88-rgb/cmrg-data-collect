"""Add CMRG staff access requests, verification and password recovery."""
from alembic import op
import sqlalchemy as sa
from app.config import settings


revision = "0011_registration_approval"
down_revision = "0010_idempotent_media_uploads"
branch_labels = None
depends_on = None


def upgrade():
    inspector = sa.inspect(op.get_bind())
    user_columns = {column["name"] for column in inspector.get_columns("users")}
    if "department" not in user_columns:
        op.add_column(
            "users",
            sa.Column("department", sa.String(80), nullable=False, server_default=""),
        )
    if "email_verified" not in user_columns:
        op.add_column(
            "users",
            sa.Column("email_verified", sa.Boolean(), nullable=False, server_default=sa.true()),
        )

    tables = set(inspector.get_table_names())
    if "access_requests" not in tables:
        op.create_table(
            "access_requests",
            sa.Column("id", sa.Integer(), primary_key=True),
            sa.Column("organization_id", sa.Integer(), sa.ForeignKey("organizations.id"), nullable=False),
            sa.Column("full_name", sa.String(160), nullable=False),
            sa.Column("email", sa.String(255), nullable=False),
            sa.Column("phone", sa.String(40), nullable=False, server_default=""),
            sa.Column("password_hash", sa.String(255), nullable=True),
            sa.Column("department", sa.String(80), nullable=False),
            sa.Column("requested_role", sa.String(80), nullable=False),
            sa.Column("reason", sa.String(2000), nullable=False, server_default=""),
            sa.Column("status", sa.String(30), nullable=False, server_default="pending_email"),
            sa.Column("email_verified", sa.Boolean(), nullable=False, server_default=sa.false()),
            sa.Column("verification_token_hash", sa.String(64), nullable=True),
            sa.Column("verification_expires_at", sa.DateTime(timezone=True), nullable=True),
            sa.Column("verification_sent_at", sa.DateTime(timezone=True), nullable=True),
            sa.Column("admin_note", sa.String(2000), nullable=False, server_default=""),
            sa.Column("created_at", sa.DateTime(timezone=True), nullable=False, server_default=sa.func.now()),
            sa.Column("updated_at", sa.DateTime(timezone=True), nullable=False, server_default=sa.func.now()),
        )
    if "ix_access_requests_organization_id" not in {
        index["name"] for index in sa.inspect(op.get_bind()).get_indexes("access_requests")
    }:
        op.create_index("ix_access_requests_organization_id", "access_requests", ["organization_id"])
    if "ix_access_requests_status" not in {
        index["name"] for index in sa.inspect(op.get_bind()).get_indexes("access_requests")
    }:
        op.create_index("ix_access_requests_status", "access_requests", ["status"])
    if "ix_access_requests_email" not in {
        index["name"] for index in sa.inspect(op.get_bind()).get_indexes("access_requests")
    }:
        op.create_index("ix_access_requests_email", "access_requests", ["email"])
    op.create_index(
        "ix_access_requests_org_status_created",
        "access_requests",
        ["organization_id", "status", "created_at"],
        if_not_exists=True,
    )
    op.create_index(
        "ix_access_requests_email_status",
        "access_requests",
        ["email", "status"],
        if_not_exists=True,
    )

    if "registration_request_events" not in tables:
        op.create_table(
            "registration_request_events",
            sa.Column("id", sa.Integer(), primary_key=True),
            sa.Column("organization_id", sa.Integer(), sa.ForeignKey("organizations.id"), nullable=False),
            sa.Column("request_id", sa.Integer(), sa.ForeignKey("access_requests.id"), nullable=False),
            sa.Column("actor_id", sa.Integer(), sa.ForeignKey("users.id"), nullable=True),
            sa.Column("action", sa.String(80), nullable=False),
            sa.Column("details", sa.JSON(), nullable=False),
            sa.Column("created_at", sa.DateTime(timezone=True), nullable=False, server_default=sa.func.now()),
        )
        op.create_index("ix_registration_request_events_organization_id", "registration_request_events", ["organization_id"])
        op.create_index("ix_registration_request_events_request_id", "registration_request_events", ["request_id"])
        op.create_index("ix_registration_request_events_actor_id", "registration_request_events", ["actor_id"])
        op.create_index("ix_registration_request_events_action", "registration_request_events", ["action"])

    if "password_reset_tokens" not in tables:
        op.create_table(
            "password_reset_tokens",
            sa.Column("id", sa.Integer(), primary_key=True),
            sa.Column("user_id", sa.Integer(), sa.ForeignKey("users.id"), nullable=False),
            sa.Column("token_hash", sa.String(64), nullable=False, unique=True),
            sa.Column("expires_at", sa.DateTime(timezone=True), nullable=False),
            sa.Column("consumed", sa.Boolean(), nullable=False, server_default=sa.false()),
            sa.Column("created_at", sa.DateTime(timezone=True), nullable=False, server_default=sa.func.now()),
        )
        op.create_index("ix_password_reset_tokens_user_id", "password_reset_tokens", ["user_id"])
        op.create_index("ix_password_reset_tokens_token_hash", "password_reset_tokens", ["token_hash"])

    connection = op.get_bind()
    existing = connection.execute(
        sa.text("SELECT id FROM organizations WHERE slug = :slug"),
        {"slug": "cmrg"},
    ).first()
    if not existing:
        connection.execute(
            sa.text(
                "INSERT INTO organizations "
                "(name, slug, owner_email, internal_cmrg, logo_url, primary_color, join_code_hash, plan, created_at) "
                "VALUES (:name, :slug, :owner_email, :internal_cmrg, :logo_url, :primary_color, :join_code_hash, :plan, CURRENT_TIMESTAMP)"
            ),
            {
                "name": "Communication and Marketing Research Group Limited",
                "slug": "cmrg",
                "owner_email": settings.owner_email.lower(),
                "internal_cmrg": True,
                "logo_url": "",
                "primary_color": "#D91E2A",
                "join_code_hash": "",
                "plan": "enterprise",
            },
        )


def downgrade():
    # Keep registration records and verified accounts through application downgrades.
    pass
