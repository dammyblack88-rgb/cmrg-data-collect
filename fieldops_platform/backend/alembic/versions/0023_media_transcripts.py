"""Persist local speech-to-text results for uploaded interview audio."""
from alembic import op
import sqlalchemy as sa
from sqlalchemy import inspect


revision = "0023_media_transcripts"
down_revision = "0022_messenger_submission_reference"
branch_labels = None
depends_on = None


def upgrade():
    inspector = inspect(op.get_bind())
    if "media_transcripts" not in inspector.get_table_names():
        op.create_table(
            "media_transcripts",
            sa.Column("id", sa.Integer(), primary_key=True),
            sa.Column(
                "media_asset_id",
                sa.Integer(),
                sa.ForeignKey("media_assets.id", ondelete="CASCADE"),
                nullable=False,
            ),
            sa.Column("generated_by", sa.Integer(), sa.ForeignKey("users.id"), nullable=False),
            sa.Column("model_name", sa.String(length=80), nullable=False),
            sa.Column("transcript_text", sa.Text(), nullable=False),
            sa.Column("language", sa.String(length=24), nullable=True),
            sa.Column("language_probability", sa.Float(), nullable=True),
            sa.Column("confidence_score", sa.Float(), nullable=False),
            sa.Column("no_speech_probability", sa.Float(), nullable=False),
            sa.Column("quality_status", sa.String(length=24), nullable=False),
            sa.Column("quality_warning", sa.String(length=500), nullable=False, server_default=""),
            sa.Column(
                "created_at",
                sa.DateTime(timezone=True),
                nullable=False,
                server_default=sa.func.now(),
            ),
        )
    indexes = {
        index["name"]
        for index in inspect(op.get_bind()).get_indexes("media_transcripts")
    }
    if "ix_media_transcripts_asset_created" not in indexes:
        op.create_index(
            "ix_media_transcripts_asset_created",
            "media_transcripts",
            ["media_asset_id", "created_at"],
        )


def downgrade():
    # Transcript history is retained during rollback, like other audit-linked data.
    pass
