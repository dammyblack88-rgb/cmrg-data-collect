"""Add submission review workflow columns for older installations."""
from alembic import op
from sqlalchemy import inspect

revision = "0003_submission_review"
down_revision = "0002_tracking_enabled"
branch_labels = None
depends_on = None


def upgrade():
    inspector = inspect(op.get_bind())
    if "submissions" not in inspector.get_table_names():
        return
    columns = {column["name"] for column in inspector.get_columns("submissions")}
    if "review_status" not in columns:
        op.execute("ALTER TABLE submissions ADD COLUMN review_status VARCHAR(20) NOT NULL DEFAULT 'pending'")
    if "reviewed_by" not in columns:
        op.execute("ALTER TABLE submissions ADD COLUMN reviewed_by INTEGER")
    if "review_note" not in columns:
        op.execute("ALTER TABLE submissions ADD COLUMN review_note VARCHAR(2000) NOT NULL DEFAULT ''")


def downgrade():
    # Intentionally non-destructive: retain review history and avoid data loss.
    pass
