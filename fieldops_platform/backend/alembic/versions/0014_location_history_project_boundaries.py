"""Persist synchronized GPS history and project polygon boundaries."""
from alembic import op
import sqlalchemy as sa


revision = "0014_location_history_project_boundaries"
down_revision = "0013_assignment_instructions"
branch_labels = None
depends_on = None


def upgrade():
    inspector = sa.inspect(op.get_bind())
    tables = set(inspector.get_table_names())

    if "projects" in tables:
        columns = {column["name"] for column in inspector.get_columns("projects")}
        if "boundary_geojson" not in columns:
            op.add_column(
                "projects",
                sa.Column("boundary_geojson", sa.JSON(), nullable=True),
            )
        if "boundary_enforced" not in columns:
            op.add_column(
                "projects",
                sa.Column(
                    "boundary_enforced",
                    sa.Boolean(),
                    nullable=False,
                    server_default=sa.false(),
                ),
            )

    if "location_pings" in tables:
        columns = {
            column["name"]
            for column in inspector.get_columns("location_pings")
        }
        additions = (
            ("assignment_id", sa.Column("assignment_id", sa.Integer(), nullable=True)),
            ("captured_at", sa.Column("captured_at", sa.DateTime(timezone=True), nullable=True)),
            ("received_at", sa.Column("received_at", sa.DateTime(timezone=True), nullable=True)),
            (
                "client_id",
                sa.Column("client_id", sa.String(length=100), nullable=True),
            ),
            (
                "capture_source",
                sa.Column(
                    "capture_source",
                    sa.String(length=24),
                    nullable=False,
                    server_default="live",
                ),
            ),
        )
        for name, column in additions:
            if name not in columns:
                if (
                    name == "assignment_id"
                    and "assignments" in tables
                    and op.get_bind().dialect.name != "sqlite"
                ):
                    column = sa.Column(
                        name,
                        sa.Integer(),
                        sa.ForeignKey("assignments.id"),
                        nullable=True,
                    )
                op.add_column("location_pings", column)

        op.execute(
            sa.text(
                "UPDATE location_pings "
                "SET captured_at = recorded_at WHERE captured_at IS NULL"
            )
        )
        op.execute(
            sa.text(
                "UPDATE location_pings "
                "SET received_at = recorded_at WHERE received_at IS NULL"
            )
        )

        indexes = {
            index["name"] for index in sa.inspect(op.get_bind()).get_indexes("location_pings")
        }
        if "uq_location_user_client" not in indexes:
            op.create_index(
                "uq_location_user_client",
                "location_pings",
                ["user_id", "client_id"],
                unique=True,
            )
        if "ix_location_org_user_captured" not in indexes:
            op.create_index(
                "ix_location_org_user_captured",
                "location_pings",
                ["organization_id", "user_id", "captured_at"],
            )
        if "ix_location_pings_assignment_id" not in indexes:
            op.create_index(
                "ix_location_pings_assignment_id",
                "location_pings",
                ["assignment_id"],
            )


def downgrade():
    # Keep collected location history and boundary data during rollback.
    pass
