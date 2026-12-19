# CMRG Data Collect — staging deployment runbook

## Purpose and safety boundary

**Reconciliation reviewed:** 20 November 2026. The isolated Compose
configuration and runbook are complete as preparation documents. They remain
unexecuted: PostgreSQL migration, backup/restore, SMTP delivery, authenticated
browser workflow and physical-device acceptance are not staging evidence.

This procedure prepares the existing React/FastAPI/PostgreSQL application for a
separate CMRG-controlled staging environment. Use
`docker-compose.staging.isolated.yml`, not the generic project Compose file.
Use synthetic/test records only. This is not a production deployment procedure
and does not authorize public launch or use of respondent data.

The current workspace has not completed a PostgreSQL deployment or restore
drill. Do not start the prepared stack without explicit CMRG authorization. Do
not run these steps against production, reuse existing credentials, connect the
stack to an existing CMRG/Supabase host or Docker network, or attach existing
storage. Keep every staging service, database, volume, hostname, and backup
distinct from production.

## What the repository currently provides

- `docker-compose.staging.isolated.yml` declares uniquely named staging
  services/containers, a per-run private network and volumes, and a loopback
  web port (default `18080`). PostgreSQL and API have no published host ports.
  The web service is the only published ingress.
- PostgreSQL is pinned to
  `postgres:16.16-alpine3.24@sha256:1d5b02d3a9941fbd52437db4107f8c52d6297dac553ca1e5c299ebb3756b4857`
  (multi-platform OCI manifest digest; PostgreSQL 16.16, Alpine 3.24).
  Registry metadata was checked on 2026-11-19 at
  [Docker Hub](https://hub.docker.com/v2/repositories/library/postgres/tags/16.16-alpine3.24).
  This is a pinned candidate, **not an assertion of CMRG approval**; the
  CMRG change/security owner must approve the version and digest before first
  pull. Current schema/migrations do not require PostGIS: coordinates and
  GeoJSON boundaries are handled by the application. Do not connect to the
  existing PostgreSQL 17/PostGIS service for this staging exercise.
- PostgreSQL initialization uses a dedicated bootstrap superuser only inside
  the database container and creates `cmrgdc_stage_app` as a separate
  non-superuser database owner. The API and backup service receive only the
  app password. Keep the bootstrap password in the authorized operator secret
  store; never pass it to the API, frontend, or backup container.
- For isolated account-verification and password-recovery tests, the optional
  `docker-compose.staging.mailpit.yml` overlay pins
  `axllent/mailpit:v1.34.0@sha256:23a2ef85bc50853ab3093645d1d64679afd8887e89da5e48a88940c172591a4e`.
  This is also a candidate requiring CMRG approval; its environment options
  correspond to the [upstream Mailpit configuration](https://github.com/axllent/mailpit/blob/master/cmd/root.go),
  and image metadata is available from
  [Docker Hub](https://hub.docker.com/r/axllent/mailpit/tags). Mailpit is attached
  only to the private staging network, requires STARTTLS with a staging-only
  certificate, does not publish SMTP, and publishes its message UI on loopback
  only. The UI contains verification and password-reset links and must be
  accessed only by an authorized operator.
- The API image now starts Uvicorn only. The generic local Compose stack has a
  one-shot `migrate` service that completes before the API starts. The isolated
  staging Compose service overrides the image command; its runbook explicitly
  migrates the isolated database before starting the `application` profile.
- `docker-compose.external-postgres.yml` provides a separate managed/external
  PostgreSQL path without a database service. It accepts a migration-only
  `MIGRATION_DATABASE_URL` and a runtime `DATABASE_URL`; configuration has not
  yet been exercised against a real PostgreSQL server. Copy
  `.env.external-postgres.example` to the ignored `.env`, fill values only from
  CMRG-approved secret management, and never commit the populated file.
- For an authorized staging rehearsal on an isolated host, first validate the
  populated environment without printing it:

  ```powershell
  docker compose -f docker-compose.external-postgres.yml --env-file .env config --quiet
  docker compose -f docker-compose.external-postgres.yml --env-file .env --profile migrate config --quiet
  ```

  After CMRG provides an empty, isolated PostgreSQL target and approves the
  test, run the migration job once, inspect its Alembic revision, then start
  the application services. These commands are instructions, not an
  authorization to provision a provider, connect a database, or deploy:

  ```powershell
  docker compose -f docker-compose.external-postgres.yml --env-file .env --profile migrate run --rm migrate
  docker compose -f docker-compose.external-postgres.yml --env-file .env up -d api web backup
  ```

  The migration connection must use a dedicated schema-migration identity;
  API and backup use the runtime connection. The runtime role must be granted
  the table/sequence access required by the app and backup, without schema
  ownership or superuser privileges. Prove these grants in disposable
  PostgreSQL staging before using this path.
- `.env.staging.isolated.example` is a placeholder-only template for the
  isolated Compose file. Copy it to `.env.staging.isolated`; that secret file
  is ignored by `.gitignore`. Never put real credentials in the example file
  or commit a populated environment file.
- `backend/app/backup_scheduler.py` writes encrypted backups to the uniquely
  named staging backups volume and checks the age of its last-success marker.
  This is local-volume retention, not off-site replication, alerting, or key
  escrow.
- `backend/app/backup_restore.py` restores an encrypted archive only to an empty
  PostgreSQL database and a new uploads directory. It requires `psql` and will
  refuse existing target tables or an existing upload directory.

The root `README.md` and `CMRG_ACCEPTANCE_CHECKLIST.md` in the inspected workspace
contain only NUL bytes and are not readable instructions. Use this runbook and
`STAGING_ACCEPTANCE_CHECKLIST.md` until those existing files are repaired.

## Required CMRG-provided staging inputs

Provision and document these before deployment:

1. A dedicated CMRG-authorized staging host/Docker engine with a protected
   secrets store. Do not use the currently inspected shared Docker host. A
   Compose `internal` network is not a substitute for host isolation or
   firewall rules: the staging host must have no route/permission to existing
   CMRG or Supabase database endpoints, and no existing services, volumes,
   networks, or credentials may be attached or reused. If images are built on
   the host, allow only approved container registries and dependency sources;
   the host firewall must still deny routes to all existing CMRG/Supabase
   databases. Prefer approved prebuilt, signed application images if build-time
   egress is not authorized.
2. Docker Engine with the Compose v2 plugin, permission to build images, and a
   separate host firewall/security group. Planning-only starting capacity is
   4 vCPU, 8 GiB RAM, and 100 GiB encrypted persistent storage for the database,
   uploads, backups, and build/runtime overhead. These figures are not measured
   application requirements or load-test evidence; increase storage for media
   and retention, and size production only from measured workloads.
3. A staging-only DNS name and HTTPS certificate. The Compose frontend is HTTP
   on loopback; connect it to a trusted host-based TLS reverse proxy that
   overwrites `X-Forwarded-Proto` with the external HTTPS scheme. Verify `/api/`
   and `/api/live/` proxying, including WebSocket upgrades.
4. Persistent staging disk capacity and monitoring for PostgreSQL, uploads,
   encrypted backups, and temporary backup storage.
5. Unique staging values for every variable in
   `.env.staging.isolated.example`: a run ID, unused loopback web port,
   separate PostgreSQL bootstrap and app passwords, application signing key,
   one-time bootstrap token,
   backup encryption key, synthetic owner/admin email addresses, exact HTTPS
   app/CORS origin, and a private staging mail sink or an explicitly approved
   constrained SMTP route. Never reuse production secrets.
6. A separately stored recovery copy of the backup encryption key, controlled
   by CMRG. The app does not provide key escrow or off-site backup replication.
7. CMRG-approved synthetic test accounts, a representative non-sensitive test
   instrument, and named technical/operational approvers.

`CMRG_STAGING_POSTGRES_PASSWORD` must be a URL-safe 64-character random
hexadecimal value because Compose constructs the PostgreSQL `DATABASE_URL`
from it. Keep the bootstrap password separate.

The template's exact variable names are `CMRG_STAGING_RUN_ID`,
`CMRG_STAGING_WEB_PORT`, `CMRG_STAGING_POSTGRES_PASSWORD`,
`CMRG_STAGING_POSTGRES_BOOTSTRAP_PASSWORD`,
`CMRG_STAGING_SECRET_KEY`, `CMRG_STAGING_BACKUP_ENCRYPTION_KEY`,
`CMRG_STAGING_BOOTSTRAP_ADMIN_TOKEN`, `CMRG_STAGING_OWNER_EMAIL`,
`CMRG_STAGING_REGISTRATION_ADMIN_EMAIL`, `CMRG_STAGING_PUBLIC_APP_URL`,
`CMRG_STAGING_CORS_ORIGINS`, `CMRG_STAGING_SMTP_HOST`,
`CMRG_STAGING_SMTP_PORT`, `CMRG_STAGING_SMTP_SECURE`,
`CMRG_STAGING_SMTP_USERNAME`, `CMRG_STAGING_SMTP_PASSWORD`,
`CMRG_STAGING_SMTP_FROM_NAME`, `CMRG_STAGING_SMTP_FROM_EMAIL`,
`CMRG_STAGING_SMTP_AUTH_REQUIRED`, `CMRG_STAGING_SMTP_SENDER`,
`CMRG_STAGING_SMTP_STARTTLS`, `CMRG_STAGING_TRUSTED_PROXY_IPS`,
`CMRG_STAGING_COUNTRY_CODE_HEADER`,
`CMRG_STAGING_COUNTRY_ACCESS_EMERGENCY_BYPASS`, and
`CMRG_STAGING_MAILPIT_WEB_PORT`. Optional
tuning variables are
`CMRG_STAGING_DATABASE_POOL_SIZE`, `CMRG_STAGING_DATABASE_MAX_OVERFLOW`,
`CMRG_STAGING_DATABASE_POOL_TIMEOUT_SECONDS`,
`CMRG_STAGING_AUTH_RATE_LIMIT_PER_MINUTE`,
`CMRG_STAGING_API_RATE_LIMIT_PER_MINUTE`,
`CMRG_STAGING_BACKUP_TEMPFS_SIZE`,
`CMRG_STAGING_BACKUP_INTERVAL_SECONDS`,
`CMRG_STAGING_BACKUP_RETRY_SECONDS`,
`CMRG_STAGING_BACKUP_RETENTION_DAYS`, and
`CMRG_STAGING_BACKUP_MAX_AGE_SECONDS`. The default sample SMTP host is the
optional Mailpit service. Use the overlay and generate its staging-only TLS
certificate before testing email. The base Compose file does not start Mailpit;
without the overlay, email tests require a separately approved relay that is
actually reachable from the private network. `internal: true` intentionally
blocks general egress, so an external relay cannot be made reachable by setting
an environment hostname alone. Do not weaken network isolation to solve this.

### SMTP host networking and trusted proxy addresses

SMTP hostnames are resolved from inside the API container. In the legacy
`docker-compose.yml`, `SMTP_HOST=localhost` therefore addresses the API
container itself; it does not address the Docker host or another SMTP
container. For a relay service on the same Compose network, configure that
service's DNS name and its container-side SMTP port. For the isolated staging
Mailpit overlay, the service name is `cmrgdc-staging-mailpit`, port is `1025`,
and STARTTLS plus the staging CA trust are configured by the overlay. The
Mailpit UI is only bound to loopback. With the isolated network's
`internal: true` setting, an external SMTP relay is not reachable; do not
weaken the network to make it work.

If an authorized production relay runs on the Docker host, use the platform's
host-gateway name only after the deployment administrator has verified that
route and firewall policy (Docker Desktop commonly provides
`host.docker.internal`; Linux may require an explicit host-gateway mapping).
Do not use `localhost`, disable transport encryption, bypass certificate
validation, or copy/change existing credentials as a workaround. Keep SMTP
credentials in the existing CMRG secret-management process and verify the
relay certificate and recipient flow with synthetic accounts before rollout.

Zoho production delivery uses `SMTP_HOST=smtppro.zoho.com`, `SMTP_PORT=465`,
`SMTP_SECURE=true`, and required authentication through `SMTP_USER` and
`SMTP_PASSWORD`. See [SMTP_AND_COUNTRY_ACCESS_RUNBOOK.md](./SMTP_AND_COUNTRY_ACCESS_RUNBOOK.md)
for the complete sender and country-policy configuration.

The API trusts forwarding metadata only from `TRUSTED_PROXY_IPS` (or
`CMRG_STAGING_TRUSTED_PROXY_IPS` in staging). Set this to the exact proxy IPs
or a dedicated proxy-only subnet after confirming the actual address on the
authorized host; do not use `0.0.0.0/0`, `::/0`, or a client network. Direct
connections and requests from untrusted peers cannot choose the rate-limit
address via `X-Forwarded-For`. The proxy must append the connecting peer to the
forwarded chain. Keep Uvicorn's proxy-header rewriting disabled for the API
process so the application can evaluate the raw peer. This limiter remains
per-process; multi-worker production needs an approved shared rate-limit
gateway/store.

The isolated Compose file sets `ENVIRONMENT=production` so strict startup
checks are exercised in staging. Use a unique lowercase alphanumeric
`CMRG_STAGING_RUN_ID` for every deployment; the run ID namespaces container,
network, and volume names. Replace every `REPLACE_` value and reserved
`.invalid` hostname. Configure an HTTPS `PUBLIC_APP_URL`, exact `CORS_ORIGINS`,
a private Mailpit test sink (or a separately authorized constrained relay)
with STARTTLS, a unique secret key of at least 43 characters, and a valid
URL-safe base64 backup key for 32 random bytes. The sample values intentionally
cannot be used for a real deployment.

Production-mode API import no longer creates tables or runs compatibility DDL;
those legacy SQLite bootstrap checks are restricted to non-production local
development. Alembic remains the explicit schema path. Run it against a new,
isolated staging database before starting the API and record the revision and
schema inventory. Do not apply it to an existing CMRG or production database as
part of this test. The external Compose migration service is designed to use a
separate migration URL; provision distinct migration and least-privilege
runtime roles and verify their grants before connecting a real provider.

The staging build contexts now have `.dockerignore` rules excluding environment
files, secrets, local databases, uploads/backups and generated dependencies.
The Dockerfiles still use mutable `python:3.12-slim`, `node:22-alpine`, and
`nginx:1.27-alpine` base tags. PostgreSQL and Mailpit are digest-pinned, but
application image builds are not fully reproducible until CMRG approves and
records exact digests for these base images and the dependency sources.

## Prepare and validate configuration

From `fieldops_platform`, on the authorized staging host:

1. Copy `.env.staging.isolated.example` to `.env.staging.isolated`.
   Set the non-secret shell variables `CMRG_STAGING_RUN_ID`,
   `CMRG_STAGING_WEB_PORT`, and `CMRG_STAGING_MAILPIT_WEB_PORT` to match their
   values in that file. The Compose `--env-file` option supplies container
   configuration but does not populate the current PowerShell process
   environment.
2. Populate values using the CMRG secrets manager or an approved protected
   operator environment. Do not paste secrets into chat, tickets, command logs,
   or source control. Restrict the file to the deployment operator if a local
   environment file is unavoidable.
3. Confirm the environment contains no `REPLACE_` values, no reserved
   `.invalid` hosts, and no production credentials. Check that the selected DNS
   origin matches both `CMRG_STAGING_PUBLIC_APP_URL` and the single trusted
   entry in `CMRG_STAGING_CORS_ORIGINS`.
4. Check that the selected web port is unused and that the run-specific
   container, volume, and network names do not already exist. Recheck on the
   authorized staging host immediately before deployment; never reuse an
   existing volume or network.

   Read-only preflight examples:

   ```text
   docker context show
   Get-NetTCPConnection -LocalPort $env:CMRG_STAGING_WEB_PORT -State Listen -ErrorAction SilentlyContinue
   Get-NetTCPConnection -LocalPort $env:CMRG_STAGING_MAILPIT_WEB_PORT -State Listen -ErrorAction SilentlyContinue
   Get-NetTCPConnection -LocalPort 18081 -State Listen -ErrorAction SilentlyContinue
   docker ps -a --filter "name=cmrgdc-staging-$($env:CMRG_STAGING_RUN_ID)"
   docker volume ls --filter "name=cmrgdc-staging-$($env:CMRG_STAGING_RUN_ID)"
   docker network ls --filter "name=cmrgdc-staging-$($env:CMRG_STAGING_RUN_ID)"
   ```
5. Validate interpolation without starting containers:

   ```text
   $env:CMRG_STAGING_RUN_ID = "replacewithconfiguredrunid"
   $env:CMRG_STAGING_WEB_PORT = "18080"
   $env:CMRG_STAGING_MAILPIT_WEB_PORT = "18082"
   if ($env:CMRG_STAGING_RUN_ID -notmatch '^[a-z0-9]{6,20}$') { throw "Run ID must be 6-20 lowercase alphanumeric characters" }
   $envFile = ".env.staging.isolated"
   $composeFile = "docker-compose.staging.isolated.yml"
   $mailpitComposeFile = "docker-compose.staging.mailpit.yml"
   $project = "cmrgdc-staging-$($env:CMRG_STAGING_RUN_ID)"
   docker compose -f $composeFile --project-name $project --env-file $envFile config --quiet
   docker compose -f $composeFile -f $mailpitComposeFile --project-name $project --env-file $envFile --profile application --profile mail-testing config --quiet
   ```

6. Record the source revision/image identity, configuration owner, deployment
   window, and the staging-only database/volume names. Keep a known-good prior
   application revision available for a compatibility-checked rollback.

## Isolated SMTP mail sink

The optional Mailpit overlay captures verification and password-recovery
messages without routing them to real users. It is not a production mail relay.
The image tag and digest are pinned in the overlay; CMRG approval is still
required before first pull. Do not start it during preparation. On the
authorized staging host, create a unique self-signed certificate for the
Mailpit DNS name and trust only that certificate inside the staging API
container:

```powershell
New-Item -ItemType Directory -Force .\staging-secrets\mailpit | Out-Null
openssl req -x509 -newkey rsa:3072 -sha256 -nodes -days 14 `
  -keyout .\staging-secrets\mailpit\server.key `
  -out .\staging-secrets\mailpit\server.crt `
  -subj "/CN=cmrgdc-staging-mailpit" `
  -addext "subjectAltName=DNS:cmrgdc-staging-mailpit" `
  -addext "basicConstraints=critical,CA:TRUE"
Copy-Item .\staging-secrets\mailpit\server.crt .\staging-secrets\mailpit\ca.crt
```

Apply host ACLs so only the deployment operator and Docker engine can read
`server.key`; the `.staging-secrets/` directory is ignored by Git. Confirm all
three files exist before starting the overlay. It configures SMTP on internal
port 1025 with required STARTTLS, mounts the test certificate read-only,
overrides the API SMTP host and uses `SSL_CERT_FILE` to trust the test
certificate. SMTP is not published to the host. The UI is bound to
`127.0.0.1:$env:CMRG_STAGING_MAILPIT_WEB_PORT` only and should be reached from
the host or through an authorized SSH/RDP tunnel; it contains sensitive
one-time links. The UI is unauthenticated, so do not proxy it publicly or
expose it on a non-loopback interface.

After PostgreSQL migrations succeed, run the app with both Compose files and
profiles:

```powershell
$mailpitComposeFile = "docker-compose.staging.mailpit.yml"
docker compose -f $composeFile -f $mailpitComposeFile --project-name $project --env-file $envFile --profile application --profile mail-testing up -d
docker compose -f $composeFile -f $mailpitComposeFile --project-name $project --env-file $envFile --profile application --profile mail-testing ps
```

Test email verification and password recovery only with synthetic accounts.
Verify that messages appear in the local UI and that links work over the
approved HTTPS staging origin. Mailpit stores test mail temporarily and is
limited to 200 messages; no mail-volume persistence is configured. Do not
silently disable STARTTLS or certificate verification if the test fails.

## Deploy an isolated staging stack

Only an authorized CMRG operator on the dedicated staging host may run these
commands. The `up` command creates a new staging-only PostgreSQL container and
volume and initializes its empty database. They have not been run in this
workspace.
Keep the same project name and environment file for every command:

```text
$env:CMRG_STAGING_RUN_ID = "replacewithconfiguredrunid"
$env:CMRG_STAGING_WEB_PORT = "18080"
$env:CMRG_STAGING_MAILPIT_WEB_PORT = "18082"
if ($env:CMRG_STAGING_RUN_ID -notmatch '^[a-z0-9]{6,20}$') { throw "Run ID must be 6-20 lowercase alphanumeric characters" }
$envFile = ".env.staging.isolated"
$composeFile = "docker-compose.staging.isolated.yml"
$mailpitComposeFile = "docker-compose.staging.mailpit.yml"
$project = "cmrgdc-staging-$($env:CMRG_STAGING_RUN_ID)"
docker compose -f $composeFile --project-name $project --env-file $envFile --profile application build
docker compose -f $composeFile --project-name $project --env-file $envFile up -d cmrgdc-staging-postgres
docker compose -f $composeFile --project-name $project --env-file $envFile exec -T cmrgdc-staging-postgres pg_isready -U cmrgdc_stage_app -d cmrgdc_staging
docker compose -f $composeFile --project-name $project --env-file $envFile exec -T cmrgdc-staging-postgres psql -U cmrgdc_stage_app -d cmrgdc_staging -c "SELECT version();"
docker compose -f $composeFile --project-name $project --env-file $envFile exec -T cmrgdc-staging-postgres psql -U cmrgdc_stage_app -d cmrgdc_staging -c "SELECT extname FROM pg_extension ORDER BY extname;"
docker compose -f $composeFile --project-name $project --env-file $envFile exec -T cmrgdc-staging-postgres psql -U cmrgdc_staging_bootstrap -d postgres -c "SELECT rolname, rolsuper, rolcreatedb, rolcreaterole FROM pg_roles WHERE rolname IN ('cmrgdc_staging_bootstrap', 'cmrgdc_stage_app') ORDER BY rolname;"
docker compose -f $composeFile --project-name $project --env-file $envFile --profile application run --rm --no-deps cmrgdc-staging-api alembic upgrade head
docker compose -f $composeFile --project-name $project --env-file $envFile --profile application run --rm --no-deps cmrgdc-staging-api alembic current
docker compose -f $composeFile -f $mailpitComposeFile --project-name $project --env-file $envFile --profile application --profile mail-testing up -d
docker compose -f $composeFile -f $mailpitComposeFile --project-name $project --env-file $envFile --profile application --profile mail-testing ps
docker compose -f $composeFile -f $mailpitComposeFile --project-name $project --env-file $envFile --profile application --profile mail-testing logs --tail=200 cmrgdc-staging-postgres cmrgdc-staging-api cmrgdc-staging-web cmrgdc-staging-backup cmrgdc-staging-mailpit
docker compose -f $composeFile --project-name $project --env-file $envFile --profile application exec -T cmrgdc-staging-api alembic current
```

Confirm the reported revision is `0020_staff_invitations`, the database
reports ready, `cmrgdc_stage_app` is not a superuser, and all application
services are healthy. The API image no longer runs Alembic automatically, and
production-mode import no longer creates tables or runs compatibility DDL.
Do not start the `application` profile until the explicit migration command
succeeds. Do not use `docker compose down -v`; named volumes contain the
staging database, uploads, and backup history.

Configure the approved external TLS proxy to the loopback-bound frontend, then
verify:

- `https://<staging-host>/` returns the built React app.
- `https://<staging-host>/api/health` returns healthy and checks database
  connectivity (`SELECT 1`).
- The browser can sign in and the `/api/live/` WebSocket path upgrades through
  the proxy.
- Browser CORS is restricted to the approved HTTPS staging origin.
- PostgreSQL remains private and cannot be reached from the public network.

Create the staging owner through the existing `/api/auth/register` bootstrap
flow using the configured owner email and one-time token. Verify administrative
access, then remove/rotate `BOOTSTRAP_ADMIN_TOKEN` and restart the API. Create
only synthetic test users and roles. Verify account recovery through staging
SMTP using the isolated Mailpit overlay; do not assume email configuration
works merely because startup succeeds.

## Migration and rollback safety

The checked-in Alembic graph is a single chain from `0001_baseline` through
`0020_staff_invitations`; the current head has been reached on a disposable
SQLite database. SQLite migration checks do **not** establish PostgreSQL SQL/DDL
compatibility or migration safety on populated data. Revision `0001_baseline`
creates the current SQLAlchemy metadata on a fresh database; later revisions
contain compatibility checks for older schemas. Review both paths during the
PostgreSQL rehearsal. The actual current revision of any existing CMRG database
was not inspected and must not be inferred from this source history. The
current isolated migration command runs the complete chain to head. Record
the disposable synthetic database's `alembic current` and inspect the schema
before accepting the staging run. Revision guards do not repair arbitrary
partial schemas; stop on unexpected schema before proceeding.

Before each staging release:

1. Preserve an encrypted database-and-upload backup and confirm the backup
   scheduler health marker before changing application code.
2. Review the migration scripts and release compatibility notes. Apply first to
   a fresh/isolated staging database, then perform the upgrade rehearsal on a
   disposable, synthetic-data staging snapshot.
3. Record `alembic current`, health checks, account/workflow smoke tests, and
   rollback decision with the release.

Do not use `alembic downgrade` as the routine rollback. Several downgrade
functions intentionally retain data without reversing schema changes, while
revisions `0005`, `0007`, and `0010` contain destructive downgrade operations.
After a migration, prefer a forward fix. Re-deploy an earlier application
revision only if it is confirmed compatible with the migrated schema. If data
recovery is required, restore to a *new, isolated staging database and upload
directory*, verify it, and switch staging traffic only after an operator
approves the result. Never restore over production or an existing target.

## Backup and isolated restore drill

The backup service performs encrypted local backups and retains them in the
staging Compose backup volume. In each PowerShell session, set
`CMRG_STAGING_RUN_ID` to the same non-secret value used for deployment before
running these commands. On staging:

1. Confirm backup logs show a completed encrypted archive; run the backup
   scheduler health check. To create a first synthetic staging backup
   immediately rather than wait for the daily interval, an authorized operator
   may invoke the scheduler's existing one-shot function:

   ```text
   $env:CMRG_STAGING_RUN_ID = "replacewithconfiguredrunid"
   docker compose -f docker-compose.staging.isolated.yml --project-name cmrgdc-staging-$($env:CMRG_STAGING_RUN_ID) --env-file .env.staging.isolated --profile application exec -T cmrgdc-staging-backup python -c "from app.backup_scheduler import run_backup; print(run_backup())"
   docker compose -f docker-compose.staging.isolated.yml --project-name cmrgdc-staging-$($env:CMRG_STAGING_RUN_ID) --env-file .env.staging.isolated --profile application exec -T cmrgdc-staging-backup python -m app.backup_scheduler --healthcheck
   ```

2. Confirm an archive exists in `/app/backups` and is copied by an approved,
   encrypted process to CMRG-controlled off-site storage. Separately verify
   recovery-key escrow. Neither off-site copy nor escrow is configured here.
3. Choose a unique alphanumeric `$restoreId` for this restore drill and confirm
   the encrypted `ARCHIVE` filename from the staging backup volume. Check that
   loopback port `18081`, the target database, and restore volume are unused.
   Create a uniquely named *new, empty database* in the staging PostgreSQL
   instance; do not point the command at an existing database:

   ```text
   $restoreId = "restore$(Get-Date -Format 'yyyyMMddHHmmss')"
   $restoreDb = "cmrgdc_$restoreId"
   $restoreVolume = "cmrgdc-staging-$($env:CMRG_STAGING_RUN_ID)-$restoreId-uploads"
   docker compose -f docker-compose.staging.isolated.yml --project-name cmrgdc-staging-$($env:CMRG_STAGING_RUN_ID) --env-file .env.staging.isolated exec -T cmrgdc-staging-postgres createdb -U cmrgdc_staging_bootstrap -O cmrgdc_stage_app $restoreDb
   ```

4. Set `RESTORE_DATABASE_URL` in the protected operator environment to that
   empty staging target and pass only the variable name to the container; do not
   put its value in shell history or logs. Preserve the staged backup key in the
   container's protected environment.
5. Run the existing restore command against the selected encrypted archive and
   a previously nonexistent isolated upload path. A new named volume keeps
   restored files available to a second isolated application container:

   ```text
   docker compose -f docker-compose.staging.isolated.yml --project-name cmrgdc-staging-$($env:CMRG_STAGING_RUN_ID) --env-file .env.staging.isolated --profile application run --rm --no-deps -e RESTORE_DATABASE_URL --volume "$($restoreVolume):/restore-volume" cmrgdc-staging-api python -m app.backup_restore /app/backups/ARCHIVE --target-upload-dir /restore-volume/uploads
   ```

   Construct the PostgreSQL URL with correctly encoded credentials and the
   staging-only database host. The restore tool requires `psql`, refuses a
   database with public tables, and refuses an existing upload path. The
   `$restoreVolume` must be new for every drill. Set
   `RESTORE_DATABASE_URL` in the protected operator environment to
   `postgresql+psycopg://cmrgdc_stage_app:<encoded-app-password>@cmrgdc-staging-postgres:5432/$restoreDb`;
   do not put the password in shell history or logs.
6. Start a second temporary API container against the restored database and
   volume, publishing only a loopback test port:

   ```text
   docker compose -f docker-compose.staging.isolated.yml --project-name cmrgdc-staging-$($env:CMRG_STAGING_RUN_ID) --env-file .env.staging.isolated --profile application run --rm --no-deps --publish 127.0.0.1:18081:8000 --volume "$($restoreVolume):/restore-volume" --env "DATABASE_NAME=$restoreDb" --env UPLOAD_DIR=/restore-volume/uploads cmrgdc-staging-api uvicorn app.main:app --host 0.0.0.0 --port 8000 --no-proxy-headers
   ```

   While it runs, verify `http://127.0.0.1:18081/api/health` from the staging
   host. Stop the temporary API process after the health check. Do not publish
   the restore port on a public interface.
7. Reconcile important table counts and media rows/files against the synthetic
   source snapshot and verify restored media integrity. Record elapsed restore
   time and snapshot age (RTO/RPO evidence).
8. Leave the recovery database and volume isolated until an authorized staging
   operator approves cleanup. Do not run this drill against live or production
   data, and do not use volume-pruning commands.

No PostgreSQL backup/restore has been executed in this workspace. The above is
an operator procedure, not evidence that recovery works.

## Synthetic workflow fixture and prepared checks

Create test records through the application UI/API after staging is authorized;
do not seed by direct SQL. Use a staging-only organization named
`CMRG STAGING <RUN_ID>`, a synthetic researcher, an independent questionnaire
reviewer, a project supervisor, an enumerator, and an unrelated account for
denial checks. Use `example.invalid` identities for tests that do not send
email. For verification/reset email, use an approved internal mail sink or
CMRG-controlled synthetic test mailbox; never send test mail to production
users.

Create a project `STG-<RUN_ID>` with a near-term synthetic date range. Add the
supervisor and enumerator as project members. The researcher creates a
questionnaire containing a required consent choice and a required short-text
response relevant only when consent is affirmative. Submit the draft for
independent approval, publish it, and record its immutable version ID. The
supervisor assigns that published version to the enumerator with a target of
one and a deadline. Verify the assignment keeps the recorded version after a
newer questionnaire version is published.

On an approved test device, download the assignment, complete one synthetic
interview offline, restart/reopen the app, reconnect, and synchronize. Verify
the server receipt, assignment/project attribution, exactly one submission,
supervisor review, audit event, and project/assignment progress against actual
records. Attempt a submission under another enumerator's assignment and a
review by a supervisor outside the project; both must be denied. Record each
role, record ID, status/count before and after, device/network details, and
evidence in `STAGING_ACCEPTANCE_CHECKLIST.md`.

The local API workflow regression is
`backend/tests/test_geofence_verification.py::GeofenceSubmissionTests::test_project_fieldwork_workflow_from_creation_through_supervisor_review`.
It uses in-process role overrides and temporary SQLite fixtures. Flutter's
`test/submission_sync_service_test.dart` exercises retry/acknowledgement with
test doubles, and the offline widget regression checks cached questionnaire
completion and draft recovery. These are prepared local checks, not PostgreSQL,
authenticated browser, or physical-device staging evidence. Safe commands are
listed in `STAGING_ACCEPTANCE_CHECKLIST.md`; run them from the development
workspace without staging environment variables.

## Staging load and end-to-end acceptance

The existing `backend/scripts/load_test_projects.py` is a bounded, read-only
project-list harness. It requires both explicit staging confirmations, a token,
and a staging URL; it does not exercise login, interviews, GPS, media uploads,
exports, or recovery. Start with it only after confirming the target is isolated.

Before CMRG chooses target loads, record expected enumerator count, peak
concurrency, GPS interval, media-size distribution, export sizes, and acceptable
latency/error thresholds. Then test synthetic workloads for:

- Concurrent authentication/session and assignment reads.
- Simultaneous interview submissions and idempotent retry behavior.
- GPS heartbeats and offline location batch synchronization.
- Parallel photo/audio uploads, interrupted connections, and retry.
- Situation Room live updates during submission/media activity.
- Filtered exports during expected concurrent fieldwork.
- Backup completion and isolated restore while representative synthetic data is
  present.

Do not treat the project-list harness or a SQLite portfolio smoke test as
concurrent fieldwork evidence. Run the paired enumerator-device-to-supervisor
workflow in `STAGING_ACCEPTANCE_CHECKLIST.md` on supported physical devices.

## Current workspace execution status

- **Observation date:** 2026-11-19. The Docker engine is reachable, but this
  host is not an approved isolated staging target. Read-only inspection found a
  separate CMRG application Compose project using PostgreSQL 17/PostGIS on
  `127.0.0.1:5432` with its own persistent volume, plus a Supabase Compose
  project with several containers restarting. These workloads were not queried
  or changed; do not treat the reachable port as a disposable staging database.
- The existing `.env.staging` was not modified and is not an input to the new
  isolated configuration. Do not reuse it for the staging stack.
- Base Compose configuration and the optional Mailpit overlay both passed
  `config --quiet` using only `.env.staging.isolated.example`. Static
  normalized-Compose assertions confirmed image pins, the internal network,
  no PostgreSQL/API/SMTP host ports, a non-superuser app role without the
  bootstrap password, and loopback-only Mailpit UI. These checks do not start a
  service, pull an image, or create a volume/database. Placeholder ports and run
  IDs are not reservations for an authorized staging deployment.
- No CMRG Data Collect staging containers were started. No PostgreSQL
  connection/query, migration, backup, restore, or load test was run, and no
  production or existing database was modified.
- A separate CMRG-authorized staging host or an explicitly approved isolated
  Docker engine is required. Before using it, inventory existing containers
  and volumes, confirm the staging-only database and synthetic-data boundary,
  and follow the migration runbook. Do not use the running CMRG application
  database or the unhealthy/restarting Supabase project as a substitute.

## Operator exit criteria

Do not label staging as accepted until the staging checklist has dated evidence
for PostgreSQL migration, authenticated workflow, backup and isolated restore,
physical-device offline synchronization, Situation Room review, load thresholds,
and CMRG technical/privacy/operational approvals.
