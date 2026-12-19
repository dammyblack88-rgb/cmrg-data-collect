"""Add administrative MFA, sessions, lockouts, and immutable audit events."""
from alembic import op
import sqlalchemy as sa
from sqlalchemy import inspect


revision = "0025_security_controls"
down_revision = "0024_scalability_indexes"
branch_labels = None
depends_on = None


def upgrade():
    inspector = inspect(op.get_bind())
    def create_index_if_missing(table_name, index_name, columns):
        current = inspect(op.get_bind())
        names = {index["name"] for index in current.get_indexes(table_name)}
        if index_name not in names:
            op.create_index(index_name, table_name, columns)

    user_columns = {column["name"] for column in inspector.get_columns("users")}
    if "totp_enabled" not in user_columns:
        op.add_column(
            "users",
            sa.Column("totp_enabled", sa.Boolean(), nullable=False, server_default=sa.false()),
        )
    if "totp_secret_encrypted" not in user_columns:
        op.add_column(
            "users",
            sa.Column("totp_secret_encrypted", sa.Text(), nullable=True),
        )
    if "totp_pending_secret_encrypted" not in user_columns:
        op.add_column(
            "users",
            sa.Column("totp_pending_secret_encrypted", sa.Text(), nullable=True),
        )
    if "totp_recovery_hashes" not in user_columns:
        op.add_column(
            "users",
            sa.Column("totp_recovery_hashes", sa.JSON(), nullable=True),
        )
    existing_tables = set(inspector.get_table_names())
    if "login_attempt_lockouts" not in existing_tables:
        op.create_table(
            "login_attempt_lockouts",
            sa.Column("id", sa.Integer(), primary_key=True),
            sa.Column("scope", sa.String(length=12), nullable=False),
            sa.Column("key_hash", sa.String(length=64), nullable=False),
            sa.Column("failed_attempts", sa.Integer(), nullable=False, server_default="0"),
            sa.Column("window_started_at", sa.DateTime(timezone=True), nullable=False),
            sa.Column("locked_until", sa.DateTime(timezone=True), nullable=True),
            sa.Column("updated_at", sa.DateTime(timezone=True), nullable=False),
            sa.UniqueConstraint("scope", "key_hash", name="uq_login_lockout_scope_hash"),
        )
    if "ix_login_lockouts_locked_until" not in {
        index["name"] for index in inspector.get_indexes("login_attempt_lockouts")
    }:
        op.create_index(
            "ix_login_lockouts_locked_until",
            "login_attempt_lockouts",
            ["locked_until"],
        )
    existing_tables = set(inspect(op.get_bind()).get_table_names())
    if "admin_mfa_challenges" not in existing_tables:
        op.create_table(
            "admin_mfa_challenges",
            sa.Column("id", sa.Integer(), primary_key=True),
            sa.Column("user_id", sa.Integer(), sa.ForeignKey("users.id"), nullable=False),
            sa.Column("challenge_hash", sa.String(length=64), nullable=False),
            sa.Column("expires_at", sa.DateTime(timezone=True), nullable=False),
            sa.Column("consumed_at", sa.DateTime(timezone=True), nullable=True),
            sa.UniqueConstraint("challenge_hash", name="uq_admin_mfa_challenge_hash"),
        )
    create_index_if_missing("admin_mfa_challenges", "ix_admin_mfa_challenges_user_id", ["user_id"])
    create_index_if_missing(
        "admin_mfa_challenges",
        "ix_admin_mfa_challenges_expiry",
        ["expires_at"],
    )
    existing_tables = set(inspect(op.get_bind()).get_table_names())
    if "admin_web_sessions" not in existing_tables:
        op.create_table(
            "admin_web_sessions",
            sa.Column("id", sa.Integer(), primary_key=True),
            sa.Column("user_id", sa.Integer(), sa.ForeignKey("users.id"), nullable=False),
            sa.Column("session_hash", sa.String(length=64), nullable=False),
            sa.Column("created_at", sa.DateTime(timezone=True), nullable=False),
            sa.Column("last_activity_at", sa.DateTime(timezone=True), nullable=False),
            sa.Column("expires_at", sa.DateTime(timezone=True), nullable=False),
            sa.Column("revoked_at", sa.DateTime(timezone=True), nullable=True),
            sa.UniqueConstraint("session_hash", name="uq_admin_web_session_hash"),
        )
    create_index_if_missing("admin_web_sessions", "ix_admin_web_sessions_user_id", ["user_id"])
    create_index_if_missing(
        "admin_web_sessions",
        "ix_admin_web_sessions_user_expiry",
        ["user_id", "expires_at"],
    )
    existing_tables = set(inspect(op.get_bind()).get_table_names())
    if "admin_audit_logs" not in existing_tables:
        op.create_table(
            "admin_audit_logs",
            sa.Column("id", sa.Integer(), primary_key=True),
            sa.Column("organization_id", sa.Integer(), sa.ForeignKey("organizations.id"), nullable=True),
            sa.Column("actor_id", sa.Integer(), sa.ForeignKey("users.id"), nullable=True),
            sa.Column("action", sa.String(length=100), nullable=False),
            sa.Column("resource_type", sa.String(length=80), nullable=False, server_default=""),
            sa.Column("resource_id", sa.String(length=100), nullable=False, server_default=""),
            sa.Column("source_ip_hash", sa.String(length=64), nullable=False, server_default=""),
            sa.Column("details", sa.JSON(), nullable=False),
            sa.Column("created_at", sa.DateTime(timezone=True), nullable=False),
        )
    create_index_if_missing("admin_audit_logs", "ix_admin_audit_logs_organization_id", ["organization_id"])
    create_index_if_missing("admin_audit_logs", "ix_admin_audit_logs_actor_id", ["actor_id"])
    create_index_if_missing("admin_audit_logs", "ix_admin_audit_logs_action", ["action"])
    create_index_if_missing(
        "admin_audit_logs",
        "ix_admin_audit_org_created",
        ["organization_id", "created_at"],
    )
    create_index_if_missing(
        "admin_audit_logs",
        "ix_admin_audit_actor_created",
        ["actor_id", "created_at"],
    )

    dialect = op.get_bind().dialect.name
    if dialect == "sqlite":
        op.execute("DROP TRIGGER IF EXISTS prevent_admin_audit_update")
        op.execute("DROP TRIGGER IF EXISTS prevent_admin_audit_delete")
        op.execute(
            """
            CREATE TRIGGER prevent_admin_audit_update
            BEFORE UPDATE ON admin_audit_logs
            BEGIN
              SELECT RAISE(ABORT, 'admin_audit_logs is append-only');
            END
            """
        )
        op.execute(
            """
            CREATE TRIGGER prevent_admin_audit_delete
            BEFORE DELETE ON admin_audit_logs
            BEGIN
              SELECT RAISE(ABORT, 'admin_audit_logs is append-only');
            END
            """
        )
    elif dialect == "postgresql":
        op.execute(
            """
            CREATE FUNCTION prevent_admin_audit_mutation() RETURNS trigger AS $$
            BEGIN
              RAISE EXCEPTION 'admin_audit_logs is append-only';
            END;
            $$ LANGUAGE plpgsql
            """
        )
        op.execute(
            """
            CREATE TRIGGER prevent_admin_audit_update
            BEFORE UPDATE OR DELETE ON admin_audit_logs
            FOR EACH ROW EXECUTE FUNCTION prevent_admin_audit_mutation()
            """
        )


def downgrade():
    # Keep security metadata and audit data intact. Downgrading application
    # code must never destroy MFA settings or immutable audit evidence.
    pass
