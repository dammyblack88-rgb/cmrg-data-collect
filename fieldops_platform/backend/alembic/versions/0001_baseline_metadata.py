"""Baseline schema for new CMRG Data Collect installations.

Existing installations should first run the additive compatibility checks in app.main,
then stamp this baseline. Never downgrade this baseline on a database with live data.
"""
from alembic import op
from app.db import Base
from app import models  # noqa
revision = '0001_baseline'
down_revision = None
branch_labels = None
depends_on = None

def upgrade():
    bind = op.get_bind()
    Base.metadata.create_all(bind=bind, checkfirst=True)

def downgrade():
    # Intentionally non-destructive: production data must not be dropped by downgrade.
    pass
