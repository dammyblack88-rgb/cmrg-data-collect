"""Persist reviewed audio verification status."""
from alembic import op
import sqlalchemy as sa
from sqlalchemy import inspect


revision = "0026_audio_review_status"
down_revision = "0025_security_controls"
branch_labels = None
depends_on = None


def upgrade():
    columns = {
        column["name"]
        for column in inspect(op.get_bind()).get_columns("media_assets")
    }
    if "audio_review_status" not in columns:
        op.add_column(
            "media_assets",
            sa.Column(
                "audio_review_status",
                sa.String(length=20),
                nullable=False,
                server_default="pending",
            ),
        )
    if "audio_review_note" not in columns:
        op.add_column(
            "media_assets",
            sa.Column(
                "audio_review_note",
                sa.String(length=1000),
                nullable=False,
                server_default="",
            ),
        )
    if "audio_reviewed_by" not in columns:
        op.add_column(
            "media_assets",
            sa.Column(
                "audio_reviewed_by",
                sa.Integer(),
                sa.ForeignKey("users.id"),
                nullable=True,
            ),
        )
    if "audio_reviewed_at" not in columns:
        op.add_column(
            "media_assets",
            sa.Column("audio_reviewed_at", sa.DateTime(timezone=True), nullable=True),
        )


def downgrade():
    # Keep review decisions as audit evidence during application rollback.
    pass
