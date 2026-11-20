"""Add indexed project registry for multi-project research portfolios."""
from alembic import op
import sqlalchemy as sa
from sqlalchemy import inspect

revision = "0005_projects_registry"
down_revision = "0004_workspace_invitation_security"
branch_labels = None
depends_on = None

def upgrade():
    # The baseline migration uses current SQLAlchemy metadata on fresh databases.
    # In that case the projects table already exists; make this migration idempotent.
    bind = op.get_bind()
    inspector = inspect(bind)
    if "projects" in inspector.get_table_names():
        existing = {item["name"] for item in inspector.get_indexes("projects")}
        if "ix_projects_org_status_created" not in existing:
            op.create_index("ix_projects_org_status_created", "projects", ["organization_id", "status", "created_at"])
        return
    op.create_table(
        "projects",
        sa.Column("id", sa.Integer(), primary_key=True),
        sa.Column("organization_id", sa.Integer(), sa.ForeignKey("organizations.id"), nullable=False),
        sa.Column("project_code", sa.String(length=64), nullable=False),
        sa.Column("name", sa.String(length=240), nullable=False),
        sa.Column("description", sa.String(length=2000), nullable=False, server_default=""),
        sa.Column("status", sa.String(length=24), nullable=False, server_default="draft"),
        sa.Column("metadata_json", sa.JSON(), nullable=False),
        sa.Column("created_by", sa.Integer(), sa.ForeignKey("users.id"), nullable=False),
        sa.Column("created_at", sa.DateTime(timezone=True), nullable=False),
        sa.Column("updated_at", sa.DateTime(timezone=True), nullable=False),
        sa.UniqueConstraint("organization_id", "project_code", name="uq_org_project_code"),
    )
    op.create_index("ix_projects_organization_id", "projects", ["organization_id"])
    op.create_index("ix_projects_name", "projects", ["name"])
    op.create_index("ix_projects_status", "projects", ["status"])
    op.create_index("ix_projects_created_by", "projects", ["created_by"])
    op.create_index("ix_projects_created_at", "projects", ["created_at"])
    op.create_index("ix_projects_org_status_created", "projects", ["organization_id", "status", "created_at"])

def downgrade():
    op.drop_index("ix_projects_org_status_created", table_name="projects")
    for name in ("ix_projects_created_at", "ix_projects_created_by", "ix_projects_status", "ix_projects_name", "ix_projects_organization_id"):
        op.drop_index(name, table_name="projects")
    op.drop_table("projects")
