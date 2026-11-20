"""Add project dispatch and direct field messaging."""
from alembic import op
import sqlalchemy as sa
from sqlalchemy import inspect


revision = "0021_field_messenger"
down_revision = "0020_staff_invitations"
branch_labels = None
depends_on = None


def upgrade():
    existing_tables = set(inspect(op.get_bind()).get_table_names())
    messenger_tables = {
        "messenger_threads",
        "messenger_thread_members",
        "messenger_messages",
        "messenger_message_reads",
    }
    if messenger_tables.issubset(existing_tables):
        thread_columns = {
            column["name"]
            for column in inspect(op.get_bind()).get_columns("messenger_threads")
        }
        if "direct_key" not in thread_columns:
            op.add_column(
                "messenger_threads",
                sa.Column("direct_key", sa.String(length=64), nullable=True),
            )
        index_names = {
            index["name"]
            for index in inspect(op.get_bind()).get_indexes("messenger_threads")
        }
        if "uq_messenger_direct_thread" not in index_names:
            op.create_index(
                "uq_messenger_direct_thread",
                "messenger_threads",
                ["organization_id", "project_id", "direct_key"],
                unique=True,
                sqlite_where=sa.text("kind = 'support_direct'"),
                postgresql_where=sa.text("kind = 'support_direct'"),
            )
        return

    op.create_table(
        "messenger_threads",
        sa.Column("id", sa.Integer(), primary_key=True),
        sa.Column("organization_id", sa.Integer(), sa.ForeignKey("organizations.id"), nullable=False),
        sa.Column("project_id", sa.Integer(), sa.ForeignKey("projects.id"), nullable=False),
        sa.Column("kind", sa.String(length=24), nullable=False),
        sa.Column("direct_key", sa.String(length=64), nullable=True),
        sa.Column("title", sa.String(length=160), nullable=False, server_default=""),
        sa.Column("created_by", sa.Integer(), sa.ForeignKey("users.id"), nullable=False),
        sa.Column("created_at", sa.DateTime(timezone=True), nullable=False, server_default=sa.func.now()),
        sa.Column("updated_at", sa.DateTime(timezone=True), nullable=False, server_default=sa.func.now()),
    )
    op.create_index("ix_messenger_threads_organization_id", "messenger_threads", ["organization_id"])
    op.create_index("ix_messenger_threads_project_id", "messenger_threads", ["project_id"])
    op.create_index("ix_messenger_threads_kind", "messenger_threads", ["kind"])
    op.create_index("ix_messenger_threads_updated_at", "messenger_threads", ["updated_at"])
    op.create_index(
        "ix_messenger_threads_org_updated",
        "messenger_threads",
        ["organization_id", "updated_at"],
    )
    op.create_index(
        "uq_messenger_project_channel",
        "messenger_threads",
        ["organization_id", "project_id"],
        unique=True,
        sqlite_where=sa.text("kind = 'project_broadcast'"),
        postgresql_where=sa.text("kind = 'project_broadcast'"),
    )
    op.create_index(
        "uq_messenger_direct_thread",
        "messenger_threads",
        ["organization_id", "project_id", "direct_key"],
        unique=True,
        sqlite_where=sa.text("kind = 'support_direct'"),
        postgresql_where=sa.text("kind = 'support_direct'"),
    )

    op.create_table(
        "messenger_thread_members",
        sa.Column("id", sa.Integer(), primary_key=True),
        sa.Column("thread_id", sa.Integer(), sa.ForeignKey("messenger_threads.id"), nullable=False),
        sa.Column("user_id", sa.Integer(), sa.ForeignKey("users.id"), nullable=False),
        sa.Column("last_read_at", sa.DateTime(timezone=True), nullable=True),
        sa.Column("created_at", sa.DateTime(timezone=True), nullable=False, server_default=sa.func.now()),
        sa.UniqueConstraint("thread_id", "user_id", name="uq_messenger_thread_member"),
    )
    op.create_index("ix_messenger_thread_members_thread_id", "messenger_thread_members", ["thread_id"])
    op.create_index("ix_messenger_thread_members_user_id", "messenger_thread_members", ["user_id"])
    op.create_index(
        "ix_messenger_thread_members_user",
        "messenger_thread_members",
        ["user_id", "thread_id"],
    )

    op.create_table(
        "messenger_messages",
        sa.Column("id", sa.Integer(), primary_key=True),
        sa.Column("organization_id", sa.Integer(), sa.ForeignKey("organizations.id"), nullable=False),
        sa.Column("thread_id", sa.Integer(), sa.ForeignKey("messenger_threads.id"), nullable=False),
        sa.Column("sender_id", sa.Integer(), sa.ForeignKey("users.id"), nullable=False),
        sa.Column("client_id", sa.String(length=100), nullable=False),
        sa.Column("body", sa.String(length=4000), nullable=False, server_default=""),
        sa.Column("photo_path", sa.String(length=500), nullable=True),
        sa.Column("photo_mime", sa.String(length=80), nullable=True),
        sa.Column("latitude", sa.Float(), nullable=True),
        sa.Column("longitude", sa.Float(), nullable=True),
        sa.Column("created_at", sa.DateTime(timezone=True), nullable=False, server_default=sa.func.now()),
        sa.UniqueConstraint("thread_id", "sender_id", "client_id", name="uq_messenger_message_client_id"),
    )
    op.create_index("ix_messenger_messages_organization_id", "messenger_messages", ["organization_id"])
    op.create_index("ix_messenger_messages_thread_id", "messenger_messages", ["thread_id"])
    op.create_index("ix_messenger_messages_sender_id", "messenger_messages", ["sender_id"])
    op.create_index(
        "ix_messenger_messages_thread_created",
        "messenger_messages",
        ["thread_id", "created_at"],
    )

    op.create_table(
        "messenger_message_reads",
        sa.Column("id", sa.Integer(), primary_key=True),
        sa.Column("message_id", sa.Integer(), sa.ForeignKey("messenger_messages.id"), nullable=False),
        sa.Column("user_id", sa.Integer(), sa.ForeignKey("users.id"), nullable=False),
        sa.Column("read_at", sa.DateTime(timezone=True), nullable=False, server_default=sa.func.now()),
        sa.UniqueConstraint("message_id", "user_id", name="uq_messenger_message_read"),
    )
    op.create_index("ix_messenger_message_reads_message_id", "messenger_message_reads", ["message_id"])
    op.create_index("ix_messenger_message_reads_user_id", "messenger_message_reads", ["user_id"])
    op.create_index(
        "ix_messenger_message_reads_user_message",
        "messenger_message_reads",
        ["user_id", "message_id"],
    )


def downgrade():
    # Message and receipt history is intentionally retained during rollback.
    pass
