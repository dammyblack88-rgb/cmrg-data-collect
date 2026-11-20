"""Add project-scoped supervisor and enumerator membership."""
from alembic import op
import sqlalchemy as sa


revision = "0017_project_memberships"
down_revision = "0016_questionnaire_draft_approval"
branch_labels = None
depends_on = None


def upgrade():
    bind = op.get_bind()
    inspector = sa.inspect(bind)
    if "project_memberships" not in inspector.get_table_names():
        op.create_table(
            "project_memberships",
            sa.Column("id", sa.Integer(), primary_key=True),
            sa.Column(
                "organization_id",
                sa.Integer(),
                sa.ForeignKey("organizations.id"),
                nullable=False,
            ),
            sa.Column(
                "project_id",
                sa.Integer(),
                sa.ForeignKey("projects.id"),
                nullable=False,
            ),
            sa.Column(
                "user_id",
                sa.Integer(),
                sa.ForeignKey("users.id"),
                nullable=False,
            ),
            sa.Column(
                "added_by",
                sa.Integer(),
                sa.ForeignKey("users.id"),
                nullable=False,
            ),
            sa.Column("created_at", sa.DateTime(timezone=True), nullable=False),
            sa.UniqueConstraint(
                "project_id",
                "user_id",
                name="uq_project_membership_user",
            ),
        )
        op.create_index(
            "ix_project_memberships_organization_id",
            "project_memberships",
            ["organization_id"],
        )
        op.create_index(
            "ix_project_memberships_project_id",
            "project_memberships",
            ["project_id"],
        )
        op.create_index(
            "ix_project_memberships_user_id",
            "project_memberships",
            ["user_id"],
        )
        op.create_index(
            "ix_project_memberships_org_user",
            "project_memberships",
            ["organization_id", "user_id"],
        )

    tables = set(inspector.get_table_names())
    if "submissions" in tables:
        submission_columns = {
            column["name"] for column in inspector.get_columns("submissions")
        }
        if "assignment_id" not in submission_columns:
            op.add_column(
                "submissions",
                sa.Column(
                    "assignment_id",
                    sa.Integer(),
                    sa.ForeignKey("assignments.id"),
                    nullable=True,
                ),
            )
        submission_indexes = {
            index["name"] for index in inspector.get_indexes("submissions")
        }
        if "ix_submissions_assignment_id" not in submission_indexes:
            op.create_index(
                "ix_submissions_assignment_id",
                "submissions",
                ["assignment_id"],
            )


def downgrade():
    # Keep project membership history and avoid deleting operational assignments.
    pass
