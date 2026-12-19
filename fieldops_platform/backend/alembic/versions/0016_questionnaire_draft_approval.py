"""Add an additive questionnaire draft review lifecycle."""
from alembic import op
import sqlalchemy as sa


revision = "0016_questionnaire_draft_approval"
down_revision = "0015_human_review_identity"
branch_labels = None
depends_on = None


def upgrade():
    if "questionnaire_drafts" in sa.inspect(op.get_bind()).get_table_names():
        return

    op.create_table(
        "questionnaire_drafts",
        sa.Column("id", sa.Integer(), primary_key=True),
        sa.Column("organization_id", sa.Integer(), sa.ForeignKey("organizations.id"), nullable=False),
        sa.Column("form_id", sa.Integer(), sa.ForeignKey("forms.id"), nullable=True),
        sa.Column("project_id", sa.Integer(), sa.ForeignKey("projects.id"), nullable=True),
        sa.Column("base_version_id", sa.Integer(), sa.ForeignKey("form_versions.id"), nullable=True),
        sa.Column("title", sa.String(length=240), nullable=False),
        sa.Column("schema", sa.JSON(), nullable=False),
        sa.Column("geofence_enabled", sa.Boolean(), nullable=False, server_default=sa.false()),
        sa.Column("target_lat", sa.Float(), nullable=True),
        sa.Column("target_lon", sa.Float(), nullable=True),
        sa.Column("radius_m", sa.Float(), nullable=False, server_default="500"),
        sa.Column("status", sa.String(length=24), nullable=False, server_default="draft"),
        sa.Column("review_note", sa.String(length=2000), nullable=False, server_default=""),
        sa.Column("created_by", sa.Integer(), sa.ForeignKey("users.id"), nullable=False),
        sa.Column("updated_by", sa.Integer(), sa.ForeignKey("users.id"), nullable=False),
        sa.Column("submitted_by", sa.Integer(), sa.ForeignKey("users.id"), nullable=True),
        sa.Column("reviewed_by", sa.Integer(), sa.ForeignKey("users.id"), nullable=True),
        sa.Column("approved_by", sa.Integer(), sa.ForeignKey("users.id"), nullable=True),
        sa.Column("published_by", sa.Integer(), sa.ForeignKey("users.id"), nullable=True),
        sa.Column("published_version_id", sa.Integer(), sa.ForeignKey("form_versions.id"), nullable=True),
        sa.Column("created_at", sa.DateTime(timezone=True), nullable=False),
        sa.Column("updated_at", sa.DateTime(timezone=True), nullable=False),
        sa.Column("submitted_at", sa.DateTime(timezone=True), nullable=True),
        sa.Column("reviewed_at", sa.DateTime(timezone=True), nullable=True),
        sa.Column("approved_at", sa.DateTime(timezone=True), nullable=True),
        sa.Column("published_at", sa.DateTime(timezone=True), nullable=True),
    )
    op.create_index("ix_questionnaire_drafts_organization_id", "questionnaire_drafts", ["organization_id"])
    op.create_index("ix_questionnaire_drafts_form_id", "questionnaire_drafts", ["form_id"])
    op.create_index("ix_questionnaire_drafts_project_id", "questionnaire_drafts", ["project_id"])
    op.create_index(
        "ix_questionnaire_drafts_org_status",
        "questionnaire_drafts",
        ["organization_id", "status"],
    )
    op.create_index(
        "ix_questionnaire_drafts_form_status",
        "questionnaire_drafts",
        ["form_id", "status"],
    )


def downgrade():
    # Keep draft history and approval audit data; a rollback must not erase it.
    pass
