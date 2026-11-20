"""Add organisation invitation-code hash for controlled enumerator onboarding."""
from alembic import op
from sqlalchemy import inspect

revision = "0004_workspace_invitation_security"
down_revision = "0003_submission_review"
branch_labels = None
depends_on = None


def upgrade():
    inspector = inspect(op.get_bind())
    if "organizations" not in inspector.get_table_names():
        return
    columns = {column["name"] for column in inspector.get_columns("organizations")}
    if "join_code_hash" not in columns:
        op.execute("ALTER TABLE organizations ADD COLUMN join_code_hash VARCHAR(64) NOT NULL DEFAULT ''")


def downgrade():
    # Keep the column to avoid breaking live invitations and old database rollback.
    pass
