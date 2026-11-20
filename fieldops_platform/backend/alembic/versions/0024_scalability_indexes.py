"""Add project-scoped submission indexes for larger workspaces."""
from alembic import op
import sqlalchemy as sa
from sqlalchemy import inspect, text


revision = "0024_scalability_indexes"
down_revision = "0023_media_transcripts"
branch_labels = None
depends_on = None


def _indexes(table_name: str) -> set[str]:
    inspector = inspect(op.get_bind())
    if table_name not in inspector.get_table_names():
        return set()
    return {index["name"] for index in inspector.get_indexes(table_name)}


def upgrade():
    inspector = inspect(op.get_bind())
    if "project_id" not in {
        column["name"] for column in inspector.get_columns("submissions")
    }:
        with op.batch_alter_table("submissions") as batch:
            batch.add_column(sa.Column("project_id", sa.Integer(), nullable=True))
            batch.create_foreign_key(
                "fk_submissions_project_id_projects",
                "projects",
                ["project_id"],
                ["id"],
            )
    op.get_bind().execute(text(
        "UPDATE submissions SET project_id = "
        "(SELECT project_id FROM forms WHERE forms.id = submissions.form_id) "
        "WHERE project_id IS NULL"
    ))
    op.get_bind().execute(text(
        "UPDATE submissions SET project_id = "
        "(SELECT project_id FROM assignments WHERE assignments.id = submissions.assignment_id) "
        "WHERE project_id IS NULL AND assignment_id IS NOT NULL"
    ))

    indexes_to_create = (
        ("projects", "ix_projects_org_created_at", ["organization_id", "created_at"]),
        ("submissions", "ix_submissions_org_created_at", ["organization_id", "submitted_at"]),
        ("submissions", "ix_submissions_project_id", ["project_id"]),
        ("submissions", "ix_submissions_project_status", ["project_id", "review_status"]),
        ("submissions", "ix_submissions_enumerator_project", ["enumerator_id", "project_id"]),
        ("assignments", "ix_assignments_enumerator_project", ["enumerator_id", "project_id"]),
    )
    for table_name, index_name, columns in indexes_to_create:
        if index_name not in _indexes(table_name):
            op.create_index(index_name, table_name, columns)


def downgrade():
    for table_name, index_name in (
        ("projects", "ix_projects_org_created_at"),
        ("submissions", "ix_submissions_org_created_at"),
        ("submissions", "ix_submissions_project_id"),
        ("submissions", "ix_submissions_project_status"),
        ("submissions", "ix_submissions_enumerator_project"),
        ("assignments", "ix_assignments_enumerator_project"),
    ):
        if index_name in _indexes(table_name):
            op.drop_index(index_name, table_name=table_name)
    inspector = inspect(op.get_bind())
    if "project_id" in {
        column["name"] for column in inspector.get_columns("submissions")
    }:
        with op.batch_alter_table("submissions") as batch:
            batch.drop_constraint(
                "fk_submissions_project_id_projects",
                type_="foreignkey",
            )
            batch.drop_column("project_id")
