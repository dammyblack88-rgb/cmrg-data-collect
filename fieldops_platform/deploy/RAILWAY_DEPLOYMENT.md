# CMRG Data Collect on Railway

## Status and boundaries

This prepares the existing app for an independently owned Railway deployment.
It does not create an account, connect GitHub, provision services, subscribe to
a paid plan, copy production data, or send email. Those actions need an
authorized CMRG operator and billing approval. Staging must pass before any
production environment is deployed.

The existing backend and frontend Dockerfiles remain the build definitions.
Railway's current Infrastructure as Code (IaC) file is
`.railway/railway.ts`; do not use a new `railway.json`/`railway.toml`, as
Railway has deprecated Config as Code for new services.

## Proposed services

| Service | Exposure and role | Persistent data |
| --- | --- | --- |
| `web` | Public Railway HTTPS domain; serves the PWA and proxies `/api`, uploads, downloads, and `/api/live` to the private API | None |
| `api` | Private FastAPI service on port 8000; Alembic pre-deploy migration and `/api/health` check | Railway volume mounted at `/data`, for uploaded media and runtime secrets |
| `postgres` | Private Railway PostgreSQL service, separate in staging and production | Railway-managed database volume and backups |
| `mailpit` | Staging-only private SMTP sink; no public domain and no production mail | Synthetic test messages only; disposable |

No separate worker is currently required. Email delivery is synchronous and the
API itself handles uploads and audio transcription. The existing backup
scheduler expects shared local media files; Railway volumes cannot be attached
to both API and worker services, so do not deploy that scheduler as a second
service with this layout. Use Railway's database and volume backups and test
restore. An object-storage adapter would be needed before horizontally scaling
the API or moving media to a bucket.

The web service uses `API_HOST` to resolve the API over Railway private
networking. Requests stay same-origin for browser cookies and CSRF handling;
the WebSocket route is proxied with upgrade headers. Native mobile builds can
use the public `web` HTTPS hostname plus `/api`, which the same proxy forwards.
The API is not made public.

## Deployment preparation

1. An authorized operator creates or selects a Railway workspace and authorizes
   access to `dammyblack88-rgb/cmrg-data-collect`. For staging preparation, use
   only Railway's no-card trial; do not upgrade or enter payment details. The
   trial supports up to five services, enough for staging's PostgreSQL, API,
   web, and Mailpit services. Staging's API volume is capped at 500 MB to fit
   the trial limit. Trial credits are temporary; keep only synthetic data in
   this environment.
2. Install Node.js 22+ and Railway CLI **5.42.1 or newer**, authenticate, then
   from `fieldops_platform` install the IaC package:

   ```sh
   npm ci --prefix .railway
   railway login
   ```

3. Create an empty Railway project. Create a persistent `staging` environment
   (separate from the default `production` environment). Select the Europe
   region `europe-west4` for staging and its database/storage services. Install
   Railway's GitHub App for the authorized repository and select branch
   `master`. Before deploying, ensure the selected commit contains the reviewed
   deployment changes; local uncommitted changes are not present on GitHub.
   Never add `staging-secrets/` or private keys to a commit.
4. From `fieldops_platform`, link the CLI to the new project and the `staging`
   environment, then inspect the plan before applying:

   ```sh
   railway link
   railway config plan
   railway config apply
   ```

   Review that the staging plan only adds `postgres`, `api-data` (500 MB), `api`,
   `web`, and `mailpit`. Do not approve any deletion, replacement, production
   resource, or unexpected volume change. Mailpit is private and has no public
   domain.
5. Generate a Railway HTTPS domain for `web`. Keep the API private. Verify the
   backend private hostname is available as `api.RAILWAY_PRIVATE_DOMAIN` and
   that the web service's `API_HOST` reference resolves to it. Verify the web
   target port is 80 and the API target port is 8000.
6. Configure the `api` service variables in Railway. Keep secret values only
   in Railway's variable manager; do not put them in Git or this config:
   - Set unique random `SECRET_KEY`, `SESSION_SECRET`, and
     `BACKUP_ENCRYPTION_KEY` values, or omit them and allow the app to create
     persistent values in `/data/.secrets.json`. Back up that file as sensitive
     data; it is required to preserve sessions and decrypt app backups.
   - Use synthetic administrator and enumerator addresses ending in
     `@staging.example.invalid`; the `.invalid` domain cannot deliver to real
     recipients. Keep `ALLOW_PUBLIC_WORKSPACE_REGISTRATION=false`.
   - Set `PUBLIC_APP_URL` to the actual generated `web` URL, exactly
     `https://<generated-name>.up.railway.app`.
   - Set `CORS_ORIGINS` to that exact origin (no wildcard, trailing path, or
     unapproved domains).
   - Staging SMTP values are set by IaC to the private Mailpit service and
     STARTTLS is required. Generate a self-signed test certificate with
     `mailpit.railway.internal` as its DNS SAN. In a private temporary directory,
     run:

     ```sh
     openssl req -x509 -newkey rsa:3072 -nodes -keyout mailpit.key \
       -out mailpit.crt -sha256 -days 90 \
       -subj "/CN=mailpit.railway.internal" \
       -addext "subjectAltName=DNS:mailpit.railway.internal"
     ```

     Add the certificate contents as `MAILPIT_SMTP_TLS_CERT_PEM` on the
     `mailpit` service. Add the private key contents as
     `MAILPIT_SMTP_TLS_KEY_PEM` and mark that variable sealed. The API receives
     only the public certificate for TLS verification. Do not commit either
     file, put either value in this IaC file, or expose them in logs. The
     Mailpit service will not start until both variables are set.
7. Check the `staging` environment configuration again with `railway config
   plan`. Apply only after confirming the generated HTTPS origin, required
   secrets, SMTP certificate references, and the staging-only resource list.
   Do not apply a plan targeting `production`; production provisioning requires
   separate written approval after staging acceptance. The IaC also rejects a
   production `apply` until that approval is handled in a later reviewed change.

Staging has a 500 MB API media/runtime volume to fit the no-card trial. It is
for short-lived synthetic testing, not 10,000-project data or sustained
operation. The separate production configuration declares a 50 GB volume,
which requires a paid plan; do not provision it before separate approval.
Estimate production media storage before provisioning:
`projects × average retained media per project` plus growth and backup
headroom. 50 GB is only an initial budget, not proof it will hold 10,000
projects' media. Do not enable API replicas above one while it uses the local
volume.

## Environment variables

Managed by IaC: `ENVIRONMENT`, `DEBUG=false`, `PORT`, `DATABASE_URL`,
`MIGRATION_DATABASE_URL`, `DATA_DIR`, `UPLOAD_DIR`, `BACKUP_DIR`, pool limits,
and web `API_HOST`.

Production startup rejects a missing/non-PostgreSQL `DATABASE_URL`; legacy
split database fields and the development SQLite default cannot be used in
production. The Railway API volume is mounted at `/data`, and IaC places media
at `/data/media`. Keep that mount and the PostgreSQL service attached to each
environment. `alembic upgrade head` runs as Railway's pre-deploy command, with
the application startup migration as a second guarded check.

The migration URL currently points to the direct PostgreSQL service. If
PgBouncer is enabled later, keep app queries on the pooled `DATABASE_URL` and
set `MIGRATION_DATABASE_URL` to Railway's unpooled URL, because migrations use
session-level/advisory-lock operations.

Set per environment in Railway: `SECRET_KEY`, `SESSION_SECRET`,
`BACKUP_ENCRYPTION_KEY`, `OWNER_EMAIL`, `REGISTRATION_ADMIN_EMAIL`,
`PUBLIC_APP_URL`, `CORS_ORIGINS`, and SMTP settings. Optional integrations
(ODK, SMS, AI providers) should stay unset until separately authorized.
`CORS_ORIGINS` must contain exact trusted HTTPS origins (no wildcard, HTTP,
localhost, or loopback origins). Use different secret values for staging and production. Keep production
`BOOTSTRAP_ADMIN_TOKEN` unset except for a planned, monitored one-time use, then
remove it.

Administrator TOTP/MFA is supported by the application; require every
privileged account to enroll and verify it during staging acceptance before
granting access to live respondent data.

## Email without CMRG's existing provider/domain

No CMRG mail infrastructure or sending-domain permission is assumed. Choose
and authorize a new transactional email provider and an independently
controlled sender domain before trying real delivery. Requirements:

- Account access and billing approval by CMRG.
- A provider that supports authenticated SMTP with TLS/STARTTLS (or a vetted
  application integration), bounce/delivery visibility, and password reset /
  verification traffic.
- A sender mailbox/domain CMRG is authorized to control; publish the provider's
  SPF and DKIM DNS records and a DMARC policy before production sending.
- Keep provider credentials in Railway secrets, set `SMTP_HOST`, `SMTP_PORT`,
  `SMTP_USER`, `SMTP_PASSWORD`, `SMTP_FROM_NAME`, `SMTP_FROM_EMAIL`,
  `SMTP_AUTH_REQUIRED=true`, and the appropriate `SMTP_SECURE` /
  `SMTP_STARTTLS` values.
- Verify staging only with synthetic users and approved test recipients; test
  access request, approval/rejection notifications, invitation, verification,
  resend, password reset, and expired/invalid token rejection.

For cloud staging before choosing a provider, CMRG must authorize either a
private Mailpit service in the Railway staging environment or a provider
account restricted to test recipients. The existing Mailpit Compose overlay
is only a local/authorized-host test sink and is not network-connected to
Railway. It is not a production delivery provider. Do not use a CMRG sending
domain or send real invitations without authorization.

## Data migration and recovery

The current external hosting/database is inaccessible and no data export was
provided. The first Railway staging and production databases will therefore be
independent and empty; no existing data can be safely copied or compatibility
certified yet.

If CMRG later authorizes and supplies a data export:

1. Record source engine/version, schema revision, row counts, media count/bytes,
   and checksums. Take a source-consistent database backup and a separate
   encrypted media backup. Retain the originals unchanged.
2. Restore the backup to a separate, isolated staging database, never to the
   production database. If the source is SQLite, make a verified copy and use a
   tested PostgreSQL conversion/import procedure; do not point Alembic at an
   uninspected live database.
3. Compare the source Alembic revision. Back up the staging target, run
   `alembic upgrade head`, validate constraints, indexes, counts, ownership,
   and media SHA-256 receipts; test representative exports and duplicate
   submission protection.
4. Rehearse restore and the full auth/offline/upload flows against that restored
   staging copy. Obtain CMRG sign-off before any production import.
5. Schedule a cutover window. Take final consistent database/media backups,
   repeat the staging-verified import into production, validate totals and
   checksums before opening access, and retain the prior backups for rollback.

Railway's scheduled PostgreSQL-volume backups and `api-data` volume backups
must be enabled separately in each environment. Use daily snapshots with an
approved retention policy, and rehearse restoring both database and media
volumes to isolated replacement services. Database and media snapshots are
not automatically a single atomic cross-service backup.

## Staging acceptance gates

Do not launch production until each item has a recorded pass:

1. The Railway `api` health endpoint returns 200 and Alembic is at `head`.
2. HTTPS PWA login, first-owner registration, staff access request/review,
   invitation, email verification/resend, and password reset work with
   synthetic accounts. Inspect each captured message through Mailpit's private
   API; do not expose Mailpit publicly or forward messages to an external
   provider.
3. Authenticated CRUD, RBAC, questionnaire publish, offline queue recovery,
   duplicate prevention, submission/media upload, downloads, exports, and
   failure/retry behavior pass.
4. Upload a photograph and audio clip, record returned media receipts, redeploy
   both services, and verify byte hashes and access remain unchanged.
5. Situation Room and messenger WebSockets connect through the `web` hostname,
   exchange authorized events, and reconnect after a service restart.
6. Test mobile PWA widths and a release-mode Flutter client configured to the
   `web` HTTPS origin plus `/api`.
7. Restore a database snapshot and a media-volume snapshot into isolated
   replacement services; compare data and media checksums.
8. Run a staged load test with 10,000 logical projects and CMRG-approved peak
   concurrent users. Measure p95 latency, database connections, queue/error
   rates, and storage. The existing project/submission indexes are a useful
   baseline, not evidence that the target has already passed.

“10,000 projects” is a record-count target, not a concurrency or media-capacity
specification. Current code includes project-scoped indexes, but no 10,000
project Railway load test or PostgreSQL restore rehearsal has run. The API is
kept at one replica because local media uses a single-writer volume. After
measured staging results, scaling beyond that requires an application storage
adapter to object storage (or a supported shared storage design) and a
separate concurrency/connection-pool review.

## Staging and production cost estimates

Pricing checked 2026-11-24 against Railway's published rates. Resource usage is
billed by measured CPU/RAM per second, volume storage by GB-month, and egress
by GB. Estimates are planning scenarios, not quotes; actual staging cost must
be read from the Railway usage page after deployment. The no-card trial has a
one-time $5 credit for up to 30 days and stops services when it expires or the
credit is exhausted. No paid plan is authorized for staging. The estimate below
is a full-month run rate, not the expected trial invoice.

### Staging-only run rate

| Assumed always-on service use | RAM | Average CPU | Approx. compute / month |
| --- | ---: | ---: | ---: |
| Staging API | 0.5 GB | 0.25 vCPU | $10 |
| Staging web | 0.25 GB | 0.1 vCPU | $4.50 |
| Staging PostgreSQL | 1 GB | 0.2 vCPU | $14 |
| Staging Mailpit | 0.25 GB | 0.05 vCPU | $3.50 |
| **Staging compute estimate** | | | **$32** |

The staging API and PostgreSQL volumes are each capped at 0.5 GB
($0.15/month combined), making the full-month staging usage estimate about
**$32.15 before egress**. The trial's $5 credit would cover about five days at
this assumed always-on rate; actual consumption can differ. The trial has no
subscription charge, but it is temporary and its volumes are deleted 30 days
after trial-credit expiration unless the account is upgraded. Do not upgrade
without separate approval.

### Production-only planning scenario (not authorized)

| Assumed always-on service use | RAM | Average CPU | Approx. compute / month |
| --- | ---: | ---: | ---: |
| Production API (one replica) | 1 GB | 0.5 vCPU | $20 |
| Production web (two replicas) | 1 GB total | 0.4 vCPU total | $18 |
| Production PostgreSQL | 2 GB | 0.5 vCPU | $30 |
| **Production compute estimate** | | | **$68** |

With 50 GB for API data and an assumed 5 GB PostgreSQL volume, storage adds
about $8.25/month. The scenario totals about **$76.25/month before egress,
backup growth, provider email, or tax**, under the $97/month production
estimate. Pro is required for the configured 50 GB volume; its $20/month plan
fee includes $20 of measured resource usage, so the approximate invoice under
this scenario is still $76.25, not $96.25. Verify the Railway usage estimator
and obtain approval before creating any production resources.

The earlier ~$97 figure was a combined staging + production resource estimate.
With staging Mailpit added and the reduced staging volume, the updated
always-on combined scenario is approximately $108.40/month before egress and
backups. It is not approval to spend. A lower-cost production option is one
web replica instead of two (about $9/month less under these assumptions), at
the cost of reduced web availability. Lowering the production volume or
database/compute allocation may also reduce cost, but must be based on measured
media growth and passing capacity/recovery tests; no 10,000-project capacity
claim is made. Object storage could lower storage rates, but the current app
does not support it and that would require a separately reviewed application
change.

## Railway references

- [Railway Infrastructure as Code](https://docs.railway.com/infrastructure-as-code)
- [Dockerfile builds](https://docs.railway.com/builds/dockerfiles)
- [Monorepo deployments](https://docs.railway.com/deployments/monorepo)
- [PostgreSQL](https://docs.railway.com/databases/postgresql)
- [PostgreSQL backups](https://docs.railway.com/volumes/backups)
- [Volumes and limits](https://docs.railway.com/volumes/reference)
- [WebSocket networking limits](https://docs.railway.com/networking/public-networking/specs-and-limits)
- [Railway pricing](https://railway.com/pricing)
