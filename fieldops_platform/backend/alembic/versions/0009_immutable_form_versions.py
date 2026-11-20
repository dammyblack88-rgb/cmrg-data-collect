"""Store immutable questionnaire schema versions and link submissions."""
from alembic import op
from sqlalchemy import inspect
import sqlalchemy as sa


revision = "0009_immutable_form_versions"
down_revision = "0008_user_token_version"
branch_labels = None
depends_on = None


def upgrade():
    bind = op.get_bind()
    inspector = inspect(bind)
    tables = set(inspector.get_table_names())

    if "forms" in tables:
        form_columns = {column["name"] for column in inspector.get_columns("forms")}
        if "current_version" not in form_columns:
            op.add_column(
                "forms",
                sa.Column("current_version", sa.Integer(), server_default="1", nullable=False),
            )

    if "form_versions" not in tables:
        op.create_table(
            "form_versions",
            sa.Column("id", sa.Integer(), primary_key=True),
            sa.Column("form_id", sa.Integer(), sa.ForeignKey("forms.id"), nullable=False),
            sa.Column("version_number", sa.Integer(), nullable=False),
            sa.Column("title", sa.String(240), nullable=False),
            sa.Column("schema", sa.JSON(), nullable=False),
            sa.Column("created_by", sa.Integer(), sa.ForeignKey("users.id"), nullable=True),
            sa.Column("created_at", sa.DateTime(timezone=True), nullable=False),
            sa.UniqueConstraint("form_id", "version_number", name="uq_form_version_number"),
        )
        op.create_index("ix_form_versions_form_id", "form_versions", ["form_id"])
        op.create_index(
            "ix_form_versions_form_created",
            "form_versions",
            ["form_id", "created_at"],
        )

    if "forms" in tables:
        forms = sa.Table("forms", sa.MetaData(), autoload_with=bind)
        versions = sa.Table("form_versions", sa.MetaData(), autoload_with=bind)
        existing_forms = sa.select(versions.c.form_id)
        rows = bind.execute(
            sa.select(forms.c.id, forms.c.title, forms.c["schema"], forms.c.created_at)
            .where(~forms.c.id.in_(existing_forms))
        ).mappings()
        for row in rows:
            bind.execute(versions.insert().values(
                form_id=row["id"],
                version_number=1,
                title=row["title"],
                schema=row["schema"],
                created_by=None,
                created_at=row["created_at"],
            ))

    if "submissions" in tables:
        submission_columns = {column["name"] for column in inspect(bind).get_columns("submissions")}
        if "form_version_id" not in submission_columns:
            if bind.dialect.name == "sqlite":
                with op.batch_alter_table("submissions") as batch:
                    batch.add_column(sa.Column("form_version_id", sa.Integer(), nullable=True))
                    batch.create_foreign_key(
                        "fk_submissions_form_version_id_form_versions",
                        "form_versions",
                        ["form_version_id"],
                        ["id"],
                    )
            else:
                op.add_column(
                    "submissions",
                    sa.Column(
                        "form_version_id",
                        sa.Integer(),
                        sa.ForeignKey("form_versions.id"),
                        nullable=True,
                    ),
                )
            op.create_index("ix_submissions_form_version_id", "submissions", ["form_version_id"])
        bind.execute(sa.text(
            "UPDATE submissions SET form_version_id = ("
            "SELECT form_versions.id FROM form_versions "
            "WHERE form_versions.form_id = submissions.form_id "
            "AND form_versions.version_number = 1"
            ") WHERE form_version_id IS NULL"
        ))

    if "assignments" in tables:
        assignment_columns = {column["name"] for column in inspect(bind).get_columns("assignments")}
        if "form_version_id" not in assignment_columns:
            if bind.dialect.name == "sqlite":
                with op.batch_alter_table("assignments") as batch:
                    batch.add_column(sa.Column("form_version_id", sa.Integer(), nullable=True))
                    batch.create_foreign_key(
                        "fk_assignments_form_version_id_form_versions",
                        "form_versions",
                        ["form_version_id"],
                        ["id"],
                    )
            else:
                op.add_column(
                    "assignments",
                    sa.Column(
                        "form_version_id",
                        sa.Integer(),
                        sa.ForeignKey("form_versions.id"),
                        nullable=True,
                    ),
                )
            op.create_index("ix_assignments_form_version_id", "assignments", ["form_version_id"])
        bind.execute(sa.text(
            "UPDATE assignments SET form_version_id = ("
            "SELECT form_versions.id FROM form_versions "
            "JOIN forms ON forms.id = form_versions.form_id "
            "WHERE forms.id = assignments.form_id "
            "AND form_versions.version_number = forms.current_version"
            ") WHERE form_version_id IS NULL"
        ))


def downgrade():
    # Keep version history and submission references; dropping them would lose audit context.
    pass
