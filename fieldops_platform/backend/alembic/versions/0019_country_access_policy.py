"""Add administrator-managed country access policies."""
from alembic import op
import sqlalchemy as sa


revision = "0019_country_access_policy"
down_revision = "0018_submission_timing_evidence"
branch_labels = None
depends_on = None


def upgrade():
    existing = set(sa.inspect(op.get_bind()).get_table_names())
    if "country_access_policies" not in existing:
        op.create_table(
            "country_access_policies",
            sa.Column(
                "organization_id",
                sa.Integer(),
                sa.ForeignKey("organizations.id"),
                primary_key=True,
            ),
            sa.Column("enabled", sa.Boolean(), nullable=False),
            sa.Column("mode", sa.String(length=10), nullable=False),
            sa.Column("countries", sa.JSON(), nullable=False),
            sa.Column("updated_by", sa.Integer(), sa.ForeignKey("users.id"), nullable=True),
            sa.Column("updated_at", sa.DateTime(timezone=True), nullable=False),
        )
    if "country_access_exceptions" not in existing:
        op.create_table(
            "country_access_exceptions",
            sa.Column(
                "organization_id",
                sa.Integer(),
                sa.ForeignKey("organizations.id"),
                primary_key=True,
            ),
            sa.Column(
                "user_id",
                sa.Integer(),
                sa.ForeignKey("users.id"),
                primary_key=True,
            ),
            sa.Column("reason", sa.String(length=500), nullable=False),
            sa.Column("expires_at", sa.DateTime(timezone=True), nullable=False),
            sa.Column("approved_by", sa.Integer(), sa.ForeignKey("users.id"), nullable=False),
            sa.Column("created_at", sa.DateTime(timezone=True), nullable=False),
        )


def downgrade():
    # Keep administrator policy data if application code is rolled back.
    pass
