"""Store the device capture time for submission GPS evidence."""
from alembic import op
from sqlalchemy import inspect
import sqlalchemy as sa

revision = "0007_submission_gps_timestamp"
down_revision = "0006_project_assignments"
branch_labels = None
depends_on = None


def upgrade():
    columns = {column["name"] for column in inspect(op.get_bind()).get_columns("submissions")}
    if "gps_captured_at" not in columns:
        op.add_column(
            "submissions",
            sa.Column("gps_captured_at", sa.DateTime(timezone=True), nullable=True),
        )


def downgrade():
    columns = {column["name"] for column in inspect(op.get_bind()).get_columns("submissions")}
    if "gps_captured_at" in columns:
        op.drop_column("submissions", "gps_captured_at")
