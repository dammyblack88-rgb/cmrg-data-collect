"""Add study/wave, review, cleaning, and payout persistence.

Revision ID: 0027_stabilization_core
Revises: 0026_audio_review_status
"""

from alembic import op
import sqlalchemy as sa


revision = "0027_stabilization_core"
down_revision = "0026_audio_review_status"
branch_labels = None
depends_on = None


def upgrade():
    bind = op.get_bind()
    inspector = sa.inspect(bind)
    existing_tables = set(inspector.get_table_names())

    if "cmrg_clients" not in existing_tables:
        op.create_table(
        "cmrg_clients",
        sa.Column("id", sa.Integer(), nullable=False),
        sa.Column("organization_id", sa.Integer(), nullable=False),
        sa.Column("code", sa.String(length=64), nullable=False),
        sa.Column("name", sa.String(length=240), nullable=False),
        sa.Column("created_at", sa.DateTime(timezone=True), nullable=False),
        sa.ForeignKeyConstraint(["organization_id"], ["organizations.id"]),
        sa.PrimaryKeyConstraint("id"),
        sa.UniqueConstraint("organization_id", "code", name="uq_cmrg_client_org_code"),
        )
    if "studies" not in existing_tables:
        op.create_table(
        "studies",
        sa.Column("id", sa.Integer(), nullable=False),
        sa.Column("organization_id", sa.Integer(), nullable=False),
        sa.Column("client_id", sa.Integer(), nullable=False),
        sa.Column("study_code", sa.String(length=64), nullable=False),
        sa.Column("name", sa.String(length=240), nullable=False),
        sa.Column("created_at", sa.DateTime(timezone=True), nullable=False),
        sa.ForeignKeyConstraint(["organization_id"], ["organizations.id"]),
        sa.ForeignKeyConstraint(["client_id"], ["cmrg_clients.id"]),
        sa.PrimaryKeyConstraint("id"),
        sa.UniqueConstraint("organization_id", "study_code", name="uq_study_org_code"),
        )
    if "study_waves" not in existing_tables:
        op.create_table(
        "study_waves",
        sa.Column("id", sa.Integer(), nullable=False),
        sa.Column("organization_id", sa.Integer(), nullable=False),
        sa.Column("study_id", sa.Integer(), nullable=False),
        sa.Column("wave_code", sa.String(length=64), nullable=False),
        sa.Column("name", sa.String(length=240), nullable=False),
        sa.Column("rate_per_submission_ngn", sa.Integer(), nullable=False),
        sa.Column("created_at", sa.DateTime(timezone=True), nullable=False),
        sa.ForeignKeyConstraint(["organization_id"], ["organizations.id"]),
        sa.ForeignKeyConstraint(["study_id"], ["studies.id"]),
        sa.PrimaryKeyConstraint("id"),
        sa.UniqueConstraint("study_id", "wave_code", name="uq_study_wave_code"),
        )

    project_columns = {column["name"] for column in sa.inspect(bind).get_columns("projects")}
    if "wave_id" not in project_columns:
        op.add_column("projects", sa.Column("wave_id", sa.Integer(), nullable=True))
        op.create_foreign_key("fk_projects_wave_id", "projects", "study_waves", ["wave_id"], ["id"])

    submission_columns = {column["name"] for column in sa.inspect(bind).get_columns("submissions")}
    if "idempotency_key" not in submission_columns:
        op.add_column("submissions", sa.Column("idempotency_key", sa.String(length=100), nullable=True))
    if "server_received_at" not in submission_columns:
        op.add_column("submissions", sa.Column("server_received_at", sa.DateTime(timezone=True), nullable=True))
    if "claimed_by" not in submission_columns:
        op.add_column("submissions", sa.Column("claimed_by", sa.Integer(), nullable=True))
        op.create_foreign_key("fk_submission_claimed_by", "submissions", "users", ["claimed_by"], ["id"])
    if "claimed_at" not in submission_columns:
        op.add_column("submissions", sa.Column("claimed_at", sa.DateTime(timezone=True), nullable=True))
    if "flag_reason" not in submission_columns:
        op.add_column("submissions", sa.Column("flag_reason", sa.String(length=2000), nullable=False, server_default=""))
    if "resolution_note" not in submission_columns:
        op.add_column("submissions", sa.Column("resolution_note", sa.String(length=2000), nullable=False, server_default=""))
    if "duplicate_of" not in submission_columns:
        op.add_column("submissions", sa.Column("duplicate_of", sa.Integer(), nullable=True))
        op.create_foreign_key("fk_submission_duplicate_of", "submissions", "submissions", ["duplicate_of"], ["id"])
    submission_unique_names = {item["name"] for item in sa.inspect(bind).get_unique_constraints("submissions")}
    if "uq_org_submission_idempotency" not in submission_unique_names:
        op.create_unique_constraint("uq_org_submission_idempotency", "submissions", ["organization_id", "idempotency_key"])

    if "field_overrides" not in existing_tables:
        op.create_table(
        "field_overrides",
        sa.Column("id", sa.Integer(), nullable=False),
        sa.Column("submission_id", sa.Integer(), nullable=False),
        sa.Column("question_code", sa.String(length=200), nullable=False),
        sa.Column("old_value", sa.Text(), nullable=True),
        sa.Column("new_value", sa.Text(), nullable=True),
        sa.Column("reason", sa.Text(), nullable=False),
        sa.Column("edited_by", sa.Integer(), nullable=False),
        sa.Column("edited_at", sa.DateTime(timezone=True), nullable=False),
        sa.ForeignKeyConstraint(["submission_id"], ["submissions.id"], ondelete="CASCADE"),
        sa.ForeignKeyConstraint(["edited_by"], ["users.id"]),
        sa.PrimaryKeyConstraint("id"),
        sa.UniqueConstraint("submission_id", "question_code", "edited_at", name="uq_field_override_event"),
        )
    if "supervisor_contact_logs" not in existing_tables:
        op.create_table(
        "supervisor_contact_logs",
        sa.Column("id", sa.Integer(), nullable=False),
        sa.Column("submission_id", sa.Integer(), nullable=False),
        sa.Column("channel", sa.String(length=16), nullable=False),
        sa.Column("outcome", sa.String(length=32), nullable=False),
        sa.Column("note", sa.Text(), nullable=False),
        sa.Column("reviewer_id", sa.Integer(), nullable=False),
        sa.Column("created_at", sa.DateTime(timezone=True), nullable=False),
        sa.ForeignKeyConstraint(["submission_id"], ["submissions.id"], ondelete="CASCADE"),
        sa.ForeignKeyConstraint(["reviewer_id"], ["users.id"]),
        sa.PrimaryKeyConstraint("id"),
        )
    if "enumerator_bank_details" not in existing_tables:
        op.create_table(
        "enumerator_bank_details",
        sa.Column("id", sa.Integer(), nullable=False),
        sa.Column("organization_id", sa.Integer(), nullable=False),
        sa.Column("enumerator_id", sa.Integer(), nullable=False),
        sa.Column("bank_name", sa.String(length=160), nullable=False),
        sa.Column("bank_code", sa.String(length=20), nullable=False),
        sa.Column("account_number", sa.String(length=10), nullable=False),
        sa.Column("account_name", sa.String(length=240), nullable=False),
        sa.Column("updated_by", sa.Integer(), nullable=False),
        sa.Column("created_at", sa.DateTime(timezone=True), nullable=False),
        sa.Column("updated_at", sa.DateTime(timezone=True), nullable=False),
        sa.ForeignKeyConstraint(["organization_id"], ["organizations.id"]),
        sa.ForeignKeyConstraint(["enumerator_id"], ["users.id"]),
        sa.ForeignKeyConstraint(["updated_by"], ["users.id"]),
        sa.PrimaryKeyConstraint("id"),
        sa.UniqueConstraint("enumerator_id", name="uq_enumerator_bank_details_user"),
        )
    if "payout_batches" not in existing_tables:
        op.create_table(
        "payout_batches",
        sa.Column("id", sa.Integer(), nullable=False),
        sa.Column("organization_id", sa.Integer(), nullable=False),
        sa.Column("study_id", sa.Integer(), nullable=True),
        sa.Column("wave_id", sa.Integer(), nullable=True),
        sa.Column("status", sa.String(length=16), nullable=False),
        sa.Column("created_by", sa.Integer(), nullable=False),
        sa.Column("created_at", sa.DateTime(timezone=True), nullable=False),
        sa.ForeignKeyConstraint(["organization_id"], ["organizations.id"]),
        sa.ForeignKeyConstraint(["study_id"], ["studies.id"]),
        sa.ForeignKeyConstraint(["wave_id"], ["study_waves.id"]),
        sa.ForeignKeyConstraint(["created_by"], ["users.id"]),
        sa.PrimaryKeyConstraint("id"),
        )
    if "payout_items" not in existing_tables:
        op.create_table(
        "payout_items",
        sa.Column("id", sa.Integer(), nullable=False),
        sa.Column("organization_id", sa.Integer(), nullable=False),
        sa.Column("batch_id", sa.Integer(), nullable=False),
        sa.Column("submission_id", sa.Integer(), nullable=False),
        sa.Column("enumerator_id", sa.Integer(), nullable=False),
        sa.Column("amount_ngn", sa.Integer(), nullable=False),
        sa.Column("status", sa.String(length=16), nullable=False),
        sa.Column("held_reason", sa.String(length=500), nullable=False, server_default=""),
        sa.Column("payment_reference", sa.String(length=160), nullable=True),
        sa.Column("paid_by", sa.Integer(), nullable=True),
        sa.Column("paid_at", sa.DateTime(timezone=True), nullable=True),
        sa.Column("created_at", sa.DateTime(timezone=True), nullable=False),
        sa.ForeignKeyConstraint(["organization_id"], ["organizations.id"]),
        sa.ForeignKeyConstraint(["batch_id"], ["payout_batches.id"]),
        sa.ForeignKeyConstraint(["submission_id"], ["submissions.id"]),
        sa.ForeignKeyConstraint(["enumerator_id"], ["users.id"]),
        sa.ForeignKeyConstraint(["paid_by"], ["users.id"]),
        sa.PrimaryKeyConstraint("id"),
        sa.UniqueConstraint("submission_id", name="uq_payout_item_submission"),
        )


def downgrade():
    op.drop_table("payout_items")
    op.drop_table("payout_batches")
    op.drop_table("enumerator_bank_details")
    op.drop_table("supervisor_contact_logs")
    op.drop_table("field_overrides")
    op.drop_constraint("uq_org_submission_idempotency", "submissions", type_="unique")
    op.drop_constraint("fk_submission_duplicate_of", "submissions", type_="foreignkey")
    op.drop_constraint("fk_submission_claimed_by", "submissions", type_="foreignkey")
    op.drop_column("submissions", "duplicate_of")
    op.drop_column("submissions", "resolution_note")
    op.drop_column("submissions", "flag_reason")
    op.drop_column("submissions", "claimed_at")
    op.drop_column("submissions", "claimed_by")
    op.drop_column("submissions", "server_received_at")
    op.drop_column("submissions", "idempotency_key")
    op.drop_constraint("fk_projects_wave_id", "projects", type_="foreignkey")
    op.drop_column("projects", "wave_id")
    op.drop_table("study_waves")
    op.drop_table("studies")
    op.drop_table("cmrg_clients")
