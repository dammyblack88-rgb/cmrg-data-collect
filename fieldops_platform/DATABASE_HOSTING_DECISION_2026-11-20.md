# CMRG Data Collect — database and hosting decision

**Reviewed:** 20 November 2026
**Decision:** Recommend Neon Scale for the managed PostgreSQL database, with the
existing application hosted on a CMRG-controlled DigitalOcean Droplet. This is
a target architecture only. No account, database, deployment, migration, or
payment was made or authorized.

## Executive recommendation

Use one standard PostgreSQL database on **Neon Scale**. Keep the existing
FastAPI authentication, authorization, project and submission APIs as the only
application entry point; do not enable Neon Data API, Auth, Object Storage, or
Functions. Host the existing React/FastAPI/Flutter application on an
8-GiB/4-vCPU DigitalOcean Droplet. Keep media on the application's protected
persistent storage until an approved off-site backup path is implemented.
Configure Neon PostgreSQL IP Allow to admit only the application host's
outbound IP, require TLS, and select the database region only after CMRG
approves its data-location requirements.

At current listed prices, a low-load starting estimate is about **$97/month**:

| Component | Planning amount | Basis |
|---|---:|---|
| Neon Scale PostgreSQL | ~$44/month | Neon’s low-load example: 190 CU-hours and 5 GB of database storage; actual usage varies. |
| DigitalOcean application host | $48/month | 8 GiB RAM, 4 vCPU, 160 GiB SSD Droplet. |
| Application media disk | $0 incremental initially | Included in the host disk; media is not yet on separate object storage and this is not a scale-out or off-site recovery design. |
| Off-site encrypted backup storage | ~$5/month | DigitalOcean Spaces starter allowance; backup replication is not implemented or tested. |
| Domain | ~$1–$2/month | Indicative $12–$20/year `.com` allowance; domain and registrar are unselected. |
| HTTPS certificate | $0 certificate fee | Let's Encrypt is a no-fee option; renewal monitoring and host operations remain CMRG responsibilities. |
| Central email | $0 incremental if already covered | Depends on CMRG's existing Zoho plan permitting the selected SMTP mailbox; otherwise obtain a current quote. |
| Independent monitoring | Not priced | No monitoring vendor or tested alerting service is selected. Provider dashboards alone are not verified application monitoring. |
| **Indicative starting total** | **~$98–$99/month** | Excludes taxes, variable usage, separately priced media storage, unselected monitoring, and high availability. |

This is the best-fit *managed database target*, not a production-readiness
claim. One Droplet remains an application and media-storage failure point.
There is no measured workload, PostgreSQL acceptance, or proven recovery yet.
The 10,000-project target cannot be inferred from a row-count smoke test:
concurrent enumerators, submissions, GPS traffic, attachment sizes, retention,
and report queries determine resource needs. Keep live respondent data out
until the blockers and acceptance gates below are closed.

An anticipated **$80–$150/month** maintenance/support allowance is a separate,
optional CMRG/developer agreement and is not included in the infrastructure
estimate. Including it gives a planning range of about **$178–$249/month**
before the exclusions above; it is not an application payment, subscription,
or access requirement. CMRG should own the provider accounts and pay providers
directly. See
[COMPANY_PLATFORM_HANDOVER_POLICY.md](./COMPANY_PLATFORM_HANDOVER_POLICY.md)
for the internal-platform policy and complete cost caveats.

## What is actually configured today

- The backend settings check resolved to **SQLite**. `DATABASE_URL` is unset and
  no database host is configured in the inspected local backend environment.
  No database connection was made by this check.
- Production configuration rejects SQLite and requires PostgreSQL. SQLAlchemy
  uses `psycopg`, and `Settings` can use a PostgreSQL `DATABASE_URL` or separate
  host/name/user/password fields. This task also added support for standard
  `postgresql://` provider URLs by normalizing them to the installed
  `postgresql+psycopg` driver while preserving URL query settings such as
  `sslmode`.
- Legacy organization `plan` values remain in the database for schema
  compatibility only. They are no longer returned in user profiles or used to
  restrict form publishing or submissions; there are no payment or subscription
  gates in the application.
- The generic [Docker Compose file](./docker-compose.yml) retains its bundled
  PostgreSQL 16 service and now runs a one-shot migration service before the
  API. It was not started.
- [External PostgreSQL Compose](./docker-compose.external-postgres.yml) now
  defines a separate migration profile accepting `MIGRATION_DATABASE_URL` and
  runtime services accepting `DATABASE_URL`; it does not start a database
  service. Its Compose configuration and real PostgreSQL behavior still need
  isolated validation.
- The API image now starts Uvicorn without applying migrations. Production-mode
  import no longer calls `Base.metadata.create_all` or compatibility DDL.
  Legacy SQLite bootstrap checks remain for non-production development.
  Alembic uses `MIGRATION_DATABASE_URL` when provided; a local SQLite test
  verifies that URL precedence and full migration to `0020_staff_invitations`.
- Uploads are stored on the API host's local `UPLOAD_DIR` volume. The encrypted
  backup job can include a PostgreSQL dump and uploads, but writes to the
  local backup volume. Off-site replication and a PostgreSQL-plus-media restore
  drill have not been verified.
- Existing config and isolated-restore tests use test settings/temporary
  SQLite. They do not establish that the migrations, backup, restore, pool
  sizing, or authenticated workflows work against managed PostgreSQL.

Relevant implementation: [configuration](./backend/app/config.py),
[database engine](./backend/app/db.py), [backup service](./backend/app/backup_service.py),
[backup scheduler](./backend/app/backup_scheduler.py), [restore command](./backend/app/backup_restore.py),
[backend Dockerfile](./backend/Dockerfile), and
[staging runbook](./STAGING_DEPLOYMENT_RUNBOOK.md).

## Options compared

| Option | Current fit and cost evidence | Assessment |
|---|---|---|
| **SQLite** | It is the effective local default and costs nothing to run. Production validation rejects it. | Keep for local development and isolated tests only. A shared concurrent fieldwork service should use PostgreSQL; 10,000 project records alone do not make SQLite an adequate concurrent-write design. |
| **Self-managed PostgreSQL on a VM** | The existing Compose file already includes PostgreSQL 16. An 8-GiB DigitalOcean Droplet is $48/month; Spaces would add $5/month if integrated. | Lowest one-provider service count, but CMRG must own database patching, monitoring, recovery, failover, and off-site backup. The database and app would share a host failure domain. Suitable for isolated staging, not my production recommendation. |
| **DigitalOcean Managed PostgreSQL** | Single-node plans start at $15/month/1 GiB and are explicitly recommended by DigitalOcean for preliminary development/testing. HA starts at $60/month for a 2-GiB primary plus matching standby. Managed service includes SSL, daily point-in-time backups (up to 7 days), metrics, alerts, and automated failover when a standby exists. | A good same-provider alternative with a Droplet, private networking, and simple operations. However, the published plan notice says that from 30 November 2026 new Standard Edition clusters cannot add standby nodes; Advanced Edition starts at $130/month per node. I would not base a new architecture on an HA tier whose future availability is changing. |
| **Supabase PostgreSQL** | Pro starts at $25/month with one Micro compute instance (1 GiB RAM), 8 GiB database disk, and 7 days of daily backups. A 2-GiB Small compute adds $5, for about $30/month. PITR is an additional ~$100/month per 7 days. | The easiest console and a credible lower-cost option. It is usable as ordinary PostgreSQL without adopting Supabase Auth/Storage. Pro does not list the Team plan’s SLA; Team starts at $599/month. Supabase network restrictions are available, but a separate app host still needs correct address-family, TLS, and connection-string setup. |
| **Neon PostgreSQL** | Neon Scale’s published low-load example is ~$44/month for 190 CU-hours and 5 GiB. Scale offers configurable always-on compute, autoscaling, up to 30-day history, IP Allow, multi-AZ storage, and an endpoint SLA; snapshots and instant restore can add usage-based cost. | **Recommended.** It offers a production-target plan with network controls and a stated endpoint SLA at a low-load price similar to the proposed Supabase 2-GiB tier, with standard PostgreSQL connections and exportability. Usage is metered, so configure an appropriate compute maximum and billing alerts after load testing. The SLA is limited to Neon compute endpoints; it does not cover the application host or all network failures, and Neon does not provide cross-region replication. |

Prices are provider list prices observed on 20 November 2026. They are estimates,
not quotations or CMRG-approved spending. Database usage and media volume have
not been measured.

### Why not choose SQLite or a self-managed database for production?

The codebase already has a PostgreSQL configuration path and explicitly
requires PostgreSQL in production. SQLite is the local/test fallback. Running
PostgreSQL inside the same VM as the API is possible, but places the database,
uploads, and application in the same operational failure domain and leaves
patching and database recovery with CMRG. The requested goal is reliable
multi-enumerator collection, not merely storing 10,000 project rows.

### Administration for a non-programmer

A managed database is materially easier than administering PostgreSQL on a
VM, but none removes the need for a technical operator to manage secrets,
network allowlists, schema releases, and restore exercises. Supabase has the
most integrated database console and is the easiest of these options to inspect
manually. Neon Scale is manageable through its console, but its metered compute
means CMRG must set an appropriate scaling ceiling and review usage alerts.
DigitalOcean places the app and database in one control panel, though its
database plan changes make the future HA path less predictable. Self-managed
PostgreSQL has the highest ongoing operator burden.

### Vendor lock-in and privacy

Keep the application on SQLAlchemy/Alembic and the PostgreSQL wire protocol.
Use Neon only as the database host, and retain FastAPI for authentication,
tenant checks, assignment enforcement, and every respondent-data API. Native
PostgreSQL dumps provide a standard export route. Do not enable provider APIs
or move authentication, files, or business logic into a provider-specific
product without a separate CMRG decision. Choose a region and data-processing
terms before any personal data is created there.

Neon's IP Allow feature restricts PostgreSQL connections, not every optional
Neon service. That is why this design leaves those services disabled. Keep
database credentials server-side, use a dedicated least-privilege application
role, and restrict the allowlist to the app host's fixed egress IP.

## Blockers to address before connecting any managed database

1. **Verify migration/runtime role separation.** The app image, explicit
   migration profile and external-PostgreSQL configuration now separate schema
   deployment from API startup. Test PostgreSQL grants, fresh install, upgrade,
   restart and rollback in an isolated database. Keep API/backup runtime roles
   least-privilege and use a separate migration identity.
2. **Validate the external-PostgreSQL deployment configuration.** A separate
   Compose file now avoids the bundled database and requires distinct migration
   and runtime URLs with TLS as recommended in the environment template. It
   still needs static Compose validation with the new template and an authorized
   staging test against the selected provider.
3. **Make media recoverable independently.** Add a protected off-site copy of
   the existing encrypted database-and-upload archive (for example,
   S3-compatible object storage), retain the backup key separately under CMRG
   control, alert on missed backups, and test a PostgreSQL-plus-media restore.
   Database-provider backups alone do not cover the app's local uploads.
4. **Prove PostgreSQL behavior.** On an isolated, empty staging database, test
   every Alembic migration, application restart, backup and restore, connection
   limits, and the complete synthetic-data workflow. No such test was run here.
5. **Size and load-test.** Define expected concurrent enumerators, submission
   rate, GPS ping rate, attachment sizes, retention, and export workload. The
   default SQLAlchemy pool is 5 connections plus up to 5 overflow *per API
   process*, plus the backup worker. Set pool sizes and Neon compute limits
   from measured results, not the 10,000-project count.
6. **Close service availability and privacy controls.** A single app Droplet is
   not highly available; decide if CMRG requires a second app instance and
   load balancer. Approve the region, data retention, access/audit policy,
   incident owner, and recovery-point/recovery-time targets before live data.

## Safe implementation plan

1. CMRG approves the provider, data region, and monthly budget. An account,
   billing method, credentials, or organization authorization is needed only
   when provisioning begins; none was requested or performed here.
2. Validate the provider-neutral external-PostgreSQL Compose path and
   migration/runtime-role separation, preserving the existing local SQLite and
   local-PostgreSQL workflows.
3. Add encrypted off-site backup replication and a restore acceptance test
   using synthetic data and a new isolated target.
4. Provision a CMRG-controlled staging project and app host only after approval.
   Apply migrations only to the isolated, empty staging database after an
   operator explicitly authorizes that test.
5. Run representative PostgreSQL workflow, privacy, restore, and load tests.
   Adjust compute/pool sizing from measured concurrency; do not extrapolate
   production readiness from a successful migration or chart test.
6. Consider live-data use only after CMRG signs off on security/privacy,
   mobile-device, recovery, capacity, and operational acceptance.

## Verification performed for this evaluation

- Runtime settings inspection: SQLite effective backend; no explicit
  `DATABASE_URL` or remote host. The check did not print secrets or connect to a
  database.
- `python -m pytest -q tests/test_config.py tests/test_backup_restore.py`:
  **10 passed, 16 subtests passed**. Restore coverage in these tests is SQLite,
  not PostgreSQL.
- `python -m alembic heads`: `0020_staff_invitations (head)`. This is
  a static migration-graph check, not a database migration.
- A focused settings change and regression test now normalize standard
  `postgresql://` URLs to the installed psycopg driver and preserve TLS query
  options. No database URL, migration state, Docker service, cloud account, or
  production environment was changed.

## Official provider sources

- [Neon pricing](https://neon.com/pricing) and [plan details](https://neon.com/docs/introduction/plans)
- [Neon high availability](https://neon.com/docs/introduction/high-availability), [IP Allow](https://neon.com/docs/introduction/ip-allow), and [endpoint SLA](https://neon.com/docs/legal/sla)
- [Supabase pricing](https://supabase.com/pricing), [database backups](https://supabase.com/docs/guides/platform/backups), and [PostgreSQL connections](https://supabase.com/docs/guides/database/connecting-to-postgres)
- [DigitalOcean PostgreSQL pricing](https://docs.digitalocean.com/products/databases/postgresql/details/pricing/) and [managed PostgreSQL features](https://docs.digitalocean.com/products/databases/postgresql/details/features/)
- [DigitalOcean Droplet pricing](https://www.digitalocean.com/pricing/droplets) and [Spaces pricing](https://www.digitalocean.com/pricing/spaces-object-storage)
