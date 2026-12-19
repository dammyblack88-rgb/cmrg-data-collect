from logging.config import fileConfig
import os
from alembic import context
from sqlalchemy import engine_from_config, pool, text
from app.config import settings, validate_production_database
from app.db import Base
from app import models  # noqa: F401 - register all model metadata

config = context.config
if config.config_file_name:
    fileConfig(config.config_file_name)
target_metadata = Base.metadata
production = settings.environment.casefold() == "production"
runtime_database_url = settings.resolved_database_url
migration_database_url = os.getenv("MIGRATION_DATABASE_URL") or runtime_database_url
if production:
    validate_production_database(runtime_database_url)
    validate_production_database(
        migration_database_url,
        require_tls=settings.database_require_tls,
    )

def run_migrations_offline():
    context.configure(url=migration_database_url, target_metadata=target_metadata, literal_binds=True, dialect_opts={"paramstyle": "named"}, compare_type=True)
    with context.begin_transaction():
        context.run_migrations()

def run_migrations_online():
    connectable = engine_from_config({"sqlalchemy.url": migration_database_url}, prefix="sqlalchemy.", poolclass=pool.NullPool)
    with connectable.connect() as connection:
        if connection.dialect.name == "postgresql":
            connection.execute(text("CREATE TABLE IF NOT EXISTS alembic_version (version_num VARCHAR(128) NOT NULL PRIMARY KEY)"))
            connection.execute(text("ALTER TABLE alembic_version ALTER COLUMN version_num TYPE VARCHAR(128)"))
            connection.commit()
        context.configure(connection=connection, target_metadata=target_metadata, compare_type=True)
        with context.begin_transaction():
            context.run_migrations()

if context.is_offline_mode():
    run_migrations_offline()
else:
    run_migrations_online()
