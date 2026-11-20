"""Support idempotent media-upload retries."""
from alembic import op
import sqlalchemy as sa


revision = "0010_idempotent_media_uploads"
down_revision = "0009_immutable_form_versions"
branch_labels = None
depends_on = None


def upgrade():
    columns = {column["name"] for column in sa.inspect(op.get_bind()).get_columns("media_assets")}
    if "upload_key" not in columns:
        op.add_column("media_assets", sa.Column("upload_key", sa.String(100), nullable=True))
    indexes = {index["name"] for index in sa.inspect(op.get_bind()).get_indexes("media_assets")}
    if "uq_media_upload_key" not in indexes:
        op.create_index(
            "uq_media_upload_key",
            "media_assets",
            ["organization_id", "uploader_id", "upload_key"],
            unique=True,
        )


def downgrade():
    indexes = {index["name"] for index in sa.inspect(op.get_bind()).get_indexes("media_assets")}
    if "uq_media_upload_key" in indexes:
        op.drop_index("uq_media_upload_key", table_name="media_assets")
    columns = {column["name"] for column in sa.inspect(op.get_bind()).get_columns("media_assets")}
    if "upload_key" in columns:
        op.drop_column("media_assets", "upload_key")
