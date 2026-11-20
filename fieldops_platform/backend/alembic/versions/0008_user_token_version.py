"""Revoke existing sessions after a password change."""
from alembic import op
from sqlalchemy import inspect
import sqlalchemy as sa


revision = "0008_user_token_version"
down_revision = "0007_submission_gps_timestamp"
branch_labels = None
depends_on = None


def upgrade():
    columns = {column["name"] for column in inspect(op.get_bind()).get_columns("users")}
    if "token_version" not in columns:
        op.add_column(
            "users",
            sa.Column("token_version", sa.Integer(), server_default="0", nullable=False),
        )


def downgrade():
    pass
