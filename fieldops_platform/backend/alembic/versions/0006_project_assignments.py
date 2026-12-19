"""Connect forms to projects and add enumerator assignments."""
from alembic import op
import sqlalchemy as sa
from sqlalchemy import inspect

revision = "0006_project_assignments"
down_revision = "0005_projects_registry"
branch_labels = None
depends_on = None

def upgrade():
    bind = op.get_bind()
    inspector = inspect(bind)
    if "forms" in inspector.get_table_names():
        cols = {c["name"] for c in inspector.get_columns("forms")}
        if "project_id" not in cols:
            op.add_column("forms", sa.Column("project_id", sa.Integer(), sa.ForeignKey("projects.id"), nullable=True))
            op.create_index("ix_forms_project_id", "forms", ["project_id"])
    if "assignments" not in inspector.get_table_names():
        op.create_table(
            "assignments",
            sa.Column("id", sa.Integer(), primary_key=True),
            sa.Column("organization_id", sa.Integer(), sa.ForeignKey("organizations.id"), nullable=False),
            sa.Column("project_id", sa.Integer(), sa.ForeignKey("projects.id"), nullable=False),
            sa.Column("form_id", sa.Integer(), sa.ForeignKey("forms.id"), nullable=False),
            sa.Column("enumerator_id", sa.Integer(), sa.ForeignKey("users.id"), nullable=False),
            sa.Column("assigned_by", sa.Integer(), sa.ForeignKey("users.id"), nullable=False),
            sa.Column("status", sa.String(20), nullable=False, server_default="active"),
            sa.Column("target_count", sa.Integer(), nullable=False, server_default="0"),
            sa.Column("due_at", sa.DateTime(timezone=True), nullable=True),
            sa.Column("created_at", sa.DateTime(timezone=True), nullable=False),
            sa.UniqueConstraint("organization_id", "project_id", "form_id", "enumerator_id", name="uq_assignment_scope"),
        )
        for name, cols in [
            ("ix_assignments_organization_id", ["organization_id"]),
            ("ix_assignments_project_id", ["project_id"]),
            ("ix_assignments_form_id", ["form_id"]),
            ("ix_assignments_enumerator_id", ["enumerator_id"]),
            ("ix_assignments_status", ["status"]),
        ]:
            op.create_index(name, "assignments", cols)

def downgrade():
    # Preserve fieldwork data; downgrade intentionally does not drop assignments.
    pass
