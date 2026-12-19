"""Two-person approval columns for payout batches.

Revision ID: 0028_payout_approval
Revises: 0027_stabilization_core
"""

from alembic import op
import sqlalchemy as sa


revision = "0028_payout_approval"
down_revision = "0027_stabilization_core"
branch_labels = None
depends_on = None


def upgrade():
    bind = op.get_bind()
    columns = {c["name"] for c in sa.inspect(bind).get_columns("payout_batches")}
    with op.batch_alter_table("payout_batches") as batch:
        if "approved_by" not in columns:
            batch.add_column(sa.Column("approved_by", sa.Integer(), nullable=True))
            batch.create_foreign_key("fk_payout_batches_approved_by", "users", ["approved_by"], ["id"])
        if "approved_at" not in columns:
            batch.add_column(sa.Column("approved_at", sa.DateTime(timezone=True), nullable=True))


def downgrade():
    with op.batch_alter_table("payout_batches") as batch:
        batch.drop_constraint("fk_payout_batches_approved_by", type_="foreignkey")
        batch.drop_column("approved_at")
        batch.drop_column("approved_by")
