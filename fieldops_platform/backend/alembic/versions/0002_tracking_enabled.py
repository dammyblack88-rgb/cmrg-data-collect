"""Add enumerator location-sharing control without destructive changes."""
from alembic import op
from sqlalchemy import inspect
revision = '0002_tracking_enabled'
down_revision = '0001_baseline'
branch_labels = None
depends_on = None

def upgrade():
    inspector = inspect(op.get_bind())
    if 'users' in inspector.get_table_names():
        cols = {c['name'] for c in inspector.get_columns('users')}
        if 'tracking_enabled' not in cols:
            op.execute("ALTER TABLE users ADD COLUMN tracking_enabled BOOLEAN NOT NULL DEFAULT TRUE")

def downgrade():
    # Intentionally retain the column to avoid destructive rollback on production data.
    pass
