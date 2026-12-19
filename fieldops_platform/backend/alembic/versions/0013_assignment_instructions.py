"""Add auditable instructions to enumerator assignments."""
from alembic import op
import sqlalchemy as sa


revision = "0013_assignment_instructions"
down_revision = "0012_field_incidents"
branch_labels = None
depends_on = None


def upgrade():
    inspector = sa.inspect(op.get_bind())
    if "assignments" not in inspector.get_table_names():
        return
    columns = {column["name"] for column in inspector.get_columns("assignments")}
    if "instructions" not in columns:
        op.add_column(
            "assignments",
            sa.Column("instructions", sa.String(length=2000), nullable=False, server_default=""),
        )
    if "instructions_updated_at" not in columns:
        op.add_column(
            "assignments",
            sa.Column("instructions_updated_at", sa.DateTime(timezone=True), nullable=True),
        )
    if "instructions_acknowledged_at" not in columns:
        op.add_column(
            "assignments",
            sa.Column("instructions_acknowledged_at", sa.DateTime(timezone=True), nullable=True),
        )


def downgrade():
    # Preserve operational instruction and acknowledgement history.
    pass
