"""Link QC dispatch messages to the submission they reference."""
from alembic import op
import sqlalchemy as sa
from sqlalchemy import inspect


revision = "0022_messenger_submission_reference"
down_revision = "0021_field_messenger"
branch_labels = None
depends_on = None


def upgrade():
    inspector = inspect(op.get_bind())
    if "messenger_messages" not in inspector.get_table_names():
        raise RuntimeError("Messenger tables must exist before adding submission references")

    columns = {column["name"] for column in inspector.get_columns("messenger_messages")}
    if "submission_id" not in columns:
        with op.batch_alter_table("messenger_messages") as batch_op:
            batch_op.add_column(
                sa.Column(
                    "submission_id",
                    sa.Integer(),
                    sa.ForeignKey(
                        "submissions.id",
                        name="fk_messenger_messages_submission_id_submissions",
                        ondelete="SET NULL",
                    ),
                    nullable=True,
                ),
            )

    index_names = {
        index["name"]
        for index in inspect(op.get_bind()).get_indexes("messenger_messages")
    }
    if "ix_messenger_messages_submission_id" not in index_names:
        op.create_index(
            "ix_messenger_messages_submission_id",
            "messenger_messages",
            ["submission_id"],
        )


def downgrade():
    # Keep QC message history intact during rollback.
    pass
