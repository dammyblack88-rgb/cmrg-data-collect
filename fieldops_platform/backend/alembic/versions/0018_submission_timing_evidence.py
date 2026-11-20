"""Add client-reported interview timing evidence to submissions."""
from alembic import op
import sqlalchemy as sa


revision = "0018_submission_timing_evidence"
down_revision = "0017_project_memberships"
branch_labels = None
depends_on = None


def upgrade():
    inspector = sa.inspect(op.get_bind())
    if "submissions" not in inspector.get_table_names():
        return

    existing = {column["name"] for column in inspector.get_columns("submissions")}
    columns = (
        ("device_started_at", sa.DateTime(timezone=True), True),
        ("device_finished_at", sa.DateTime(timezone=True), True),
        ("device_submitted_at", sa.DateTime(timezone=True), True),
        ("elapsed_duration_seconds", sa.Integer(), True),
        ("active_duration_seconds", sa.Integer(), True),
        ("pause_count", sa.Integer(), False),
        ("timing_events", sa.JSON(), True),
    )
    for name, column_type, nullable in columns:
        if name not in existing:
            op.add_column(
                "submissions",
                sa.Column(
                    name,
                    column_type,
                    nullable=nullable,
                    **({"server_default": "0"} if name == "pause_count" else {}),
                ),
            )


def downgrade():
    # Keep historical timing evidence if application code is rolled back.
    pass
