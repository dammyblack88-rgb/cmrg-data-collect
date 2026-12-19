"""Add human-review identity capture records."""
from alembic import op
import sqlalchemy as sa


revision = "0015_human_review_identity"
down_revision = "0014_location_history_project_boundaries"
branch_labels = None
depends_on = None


def upgrade():
    if "identity_verifications" in sa.inspect(op.get_bind()).get_table_names():
        return

    op.create_table(
        "identity_verifications",
        sa.Column("id", sa.Integer(), primary_key=True),
        sa.Column("organization_id", sa.Integer(), sa.ForeignKey("organizations.id"), nullable=False),
        sa.Column("assignment_id", sa.Integer(), sa.ForeignKey("assignments.id"), nullable=False),
        sa.Column("enumerator_id", sa.Integer(), sa.ForeignKey("users.id"), nullable=False),
        sa.Column("media_asset_id", sa.Integer(), sa.ForeignKey("media_assets.id"), nullable=False),
        sa.Column("upload_key", sa.String(length=100), nullable=False),
        sa.Column("latitude", sa.Float(), nullable=False),
        sa.Column("longitude", sa.Float(), nullable=False),
        sa.Column("accuracy", sa.Float(), nullable=False),
        sa.Column("captured_at", sa.DateTime(timezone=True), nullable=False),
        sa.Column("gps_captured_at", sa.DateTime(timezone=True), nullable=False),
        sa.Column("challenge", sa.String(length=24), nullable=False),
        sa.Column("consent_given", sa.Boolean(), nullable=False),
        sa.Column("consented_at", sa.DateTime(timezone=True), nullable=False),
        sa.Column(
            "status",
            sa.String(length=24),
            nullable=False,
            server_default="pending_review",
        ),
        sa.Column("created_at", sa.DateTime(timezone=True), nullable=False),
        sa.Column("submitted_at", sa.DateTime(timezone=True), nullable=True),
        sa.Column("reviewed_by", sa.Integer(), sa.ForeignKey("users.id"), nullable=True),
        sa.Column("reviewed_at", sa.DateTime(timezone=True), nullable=True),
        sa.Column("review_note", sa.String(length=2000), nullable=False, server_default=""),
        sa.CheckConstraint(
            "status IN ('pending_review', 'verified', 'failed', 'cancelled', 'expired')",
            name="ck_identity_verification_status",
        ),
        sa.CheckConstraint(
            "challenge IN ('blink', 'turn_head', 'hold_still')",
            name="ck_identity_verification_challenge",
        ),
        sa.UniqueConstraint(
            "organization_id",
            "enumerator_id",
            "upload_key",
            name="uq_identity_verification_upload_key",
        ),
        sa.UniqueConstraint("media_asset_id", name="uq_identity_verification_media_asset"),
    )
    op.create_index(
        "ix_identity_verifications_organization_id",
        "identity_verifications",
        ["organization_id"],
    )
    op.create_index(
        "ix_identity_verifications_assignment_id",
        "identity_verifications",
        ["assignment_id"],
    )
    op.create_index(
        "ix_identity_verifications_enumerator_id",
        "identity_verifications",
        ["enumerator_id"],
    )
    op.create_index(
        "ix_identity_verifications_media_asset_id",
        "identity_verifications",
        ["media_asset_id"],
    )
    op.create_index(
        "ix_identity_verifications_status",
        "identity_verifications",
        ["status"],
    )
    op.create_index(
        "ix_identity_verifications_org_status_submitted",
        "identity_verifications",
        ["organization_id", "status", "submitted_at"],
    )


def downgrade():
    # Keep identity records and review history when rolling back application code.
    pass
