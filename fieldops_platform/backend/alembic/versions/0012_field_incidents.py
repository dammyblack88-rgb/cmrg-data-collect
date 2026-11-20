"""Add auditable field incident reporting and supervisor triage."""
from alembic import op
import sqlalchemy as sa


revision = "0012_field_incidents"
down_revision = "0011_registration_approval"
branch_labels = None
depends_on = None


def upgrade():
    inspector = sa.inspect(op.get_bind())
    if "field_incidents" not in inspector.get_table_names():
        op.create_table(
            "field_incidents",
            sa.Column("id", sa.Integer(), primary_key=True),
            sa.Column("organization_id", sa.Integer(), sa.ForeignKey("organizations.id"), nullable=False),
            sa.Column("reporter_id", sa.Integer(), sa.ForeignKey("users.id"), nullable=False),
            sa.Column("assignment_id", sa.Integer(), sa.ForeignKey("assignments.id"), nullable=True),
            sa.Column("category", sa.String(32), nullable=False),
            sa.Column("priority", sa.String(16), nullable=False, server_default="normal"),
            sa.Column("description", sa.String(2000), nullable=False),
            sa.Column("latitude", sa.Float(), nullable=True),
            sa.Column("longitude", sa.Float(), nullable=True),
            sa.Column("status", sa.String(24), nullable=False, server_default="open"),
            sa.Column("supervisor_note", sa.String(2000), nullable=False, server_default=""),
            sa.Column("reviewed_by", sa.Integer(), sa.ForeignKey("users.id"), nullable=True),
            sa.Column("created_at", sa.DateTime(timezone=True), nullable=False, server_default=sa.func.now()),
            sa.Column("updated_at", sa.DateTime(timezone=True), nullable=False, server_default=sa.func.now()),
        )
    existing_indexes = {index["name"] for index in sa.inspect(op.get_bind()).get_indexes("field_incidents")}
    indexes = (
        ("ix_field_incidents_organization_id", ["organization_id"]),
        ("ix_field_incidents_reporter_id", ["reporter_id"]),
        ("ix_field_incidents_assignment_id", ["assignment_id"]),
        ("ix_field_incidents_status", ["status"]),
        ("ix_field_incidents_org_status_created", ["organization_id", "status", "created_at"]),
        ("ix_field_incidents_reporter_created", ["reporter_id", "created_at"]),
    )
    for name, columns in indexes:
        if name not in existing_indexes:
            op.create_index(name, "field_incidents", columns)


def downgrade():
    # Incident reports are operational evidence and are intentionally retained.
    pass
