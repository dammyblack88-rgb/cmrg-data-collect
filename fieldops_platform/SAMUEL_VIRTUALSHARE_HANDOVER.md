# CMRG Data Collect — Samuel / VirtualShare Technical Handover

**Prepared:** 20 November 2026
**Purpose:** Transfer the existing development build, its verified state, and
the remaining staging, testing, and production work to Samuel.
**Decision:** Continue from the existing codebase. This document is not a
production approval, deployment authorization, or claim of SurveyCTO parity.

## Executive status

CMRG Data Collect is an in-progress internal research and fieldwork platform.
Its core research workflow exists in code: administrators manage controlled
accounts; researchers create projects and versioned questionnaires; supervisors
assign published versions and targets; enumerators collect and submit
interviews; supervisors review submissions; and authorized users can analyze
and export collected data.

The application is **not production-ready**. There is no verified CMRG-hosted
service or production database. PostgreSQL migration, real email delivery,
authenticated browser acceptance, physical Android/iOS acceptance, external
backup recovery, independent security/privacy sign-off, and realistic
concurrency testing remain unverified. Do not enter live respondent data.

### Critical transfer facts

- The working application repository is
  `fieldops_platform`, inside the workspace
  `C:\Users\acer\Downloads\CMRG_DATA_COLLECT_v1.4.0_connected_workflow`.
- This workspace started from `master` at base commit `117b3eb` and contained
  implementation work not present in that base. This handover's release commit
  includes the reviewed `fieldops_platform` changes. Verify its exact commit,
  branch, and remote publication status before Samuel clones; do not assume the
  GitHub default `main` branch already contains it.
- Preserve the current worktree. Do not reset, clean, overwrite, or migrate it
  while preparing the transfer. Review `git status` and secret-scan changes
  before deciding what to commit or share.
- `CMRGDATACOLLECTFLUTTER` at the workspace root is a **separate, empty nested
  Git repository** at commit `11910cd`, branch `main`, with no configured
  remote and no application source beyond its README. It is not the Flutter
  app to build. The active Flutter application is
  [`flutter_app/`](./flutter_app/) inside `fieldops_platform`.
- The existing ignored `.env.staging` is a legacy local staging file. It is
  not confirmed production configuration and the current isolated staging
  runbook does not use it. `.env.staging.isolated` is absent. Never send any
  environment file or credential through VirtualShare.
- A tracked backend example previously contained a Zoho SMTP credential. Its
  current example values were blanked, but removal from the working copy does
  not erase Git history. Revoke that Zoho app password and issue a new one
  before using Zoho. Never put the replacement in a tracked file or this
  handover.

## Application and infrastructure stack

```text
Enumerator browser/PWA or Flutter client
                  |
           HTTPS reverse proxy
                  |
    Nginx frontend + /api and WebSocket proxy
                  |
             FastAPI API
              /       \
     PostgreSQL     protected media volume
       (target)       encrypted backup worker
```

| Layer | Current implementation | Important boundary |
|---|---|---|
| Web client | React 18, Vite 6, JavaScript/JSX; installable PWA. Nginx serves the production bundle and proxies `/api/` and live WebSockets. | Vite is a local development server, not a production host. In development it proxies `/api` to local FastAPI. Production uses a same-origin API proxy by default. |
| Research analytics UI | Recharts; Leaflet/React-Leaflet for geographic display; jsPDF and AutoTable for PDF reporting. | Charts use API aggregates, but PostgreSQL/authenticated-browser acceptance is still required. |
| API | Python 3.12, FastAPI, Pydantic Settings, SQLAlchemy 2, Uvicorn. Authenticated API enforces account, role, workspace/project, assignment, questionnaire-version, submission and media permissions. | Treat the API as the authority for access checks. Do not move respondent access control into frontend-only code. |
| Database | SQLite is the local/test fallback. SQLAlchemy supports PostgreSQL through psycopg; production settings reject SQLite. Alembic migrations currently have head `0020_staff_invitations`. | External-PostgreSQL Compose accepts distinct migration/runtime URLs but still needs staging verification. Generic Compose retains its bundled PostgreSQL 16 option. |
| Mobile | Flutter application under `flutter_app/`; Flutter Web and Android build paths, Drift/SQLite (`sqlite3mc`), secure storage, connectivity, GPS, maps, image/audio support. | Prior builds/tests are not physical-device acceptance. Android release signing and iOS/macOS/Xcode build/release remain outstanding. |
| Media | Organization-scoped uploads in an API volume; retry/idempotency and ownership checks exist. | No separately operated object-storage service or tested scale-out media design. |
| Backups | Encrypted PostgreSQL-and-upload archive tooling, local scheduler, retention/health marker and restore command. | Local backup volume is not off-site replication; key escrow, alerts and PostgreSQL/media restore evidence remain outstanding. |
| Email | Central backend SMTP sender supports Zoho implicit SSL and isolated STARTTLS testing. | The actual local `.env.staging` uses loopback SMTP with no credentials, not Zoho. No real Zoho delivery is verified. Mailpit is prepared but not started. |
| Integrations | ODK Central bridge/configuration and SMS provider configuration points exist. | Leave integrations disabled unless separately approved/configured. Full ODK sync/attachments and actual SMS delivery are not complete. |
| Deployment files | Generic and external-PostgreSQL Compose paths; isolated staging Compose plus optional Mailpit overlay; staging runbook. | No CMRG staging stack was started. Do not attach this work to another CMRG/Supabase Docker/database environment. |

Pinned dependency lists are in
[`backend/requirements.txt`](./backend/requirements.txt),
[`frontend/package.json`](./frontend/package.json), and
[`flutter_app/pubspec.yaml`](./flutter_app/pubspec.yaml).

## Implemented capabilities and evidence status

Status definitions: **Implemented in development** means source and some local
automated coverage exist; it does not mean deployed or accepted end-to-end.

| Capability | Current evidence/status | Still needed |
|---|---|---|
| Controlled sign-up and staff access | Email verification and administrator approval exist. Individual admin invitations are implemented with seven-day expiry, single-use token hashes, role assignment, resend/revoke, and recipient password setup. Domain membership alone grants no access. Deactivation/reactivation preserves historical records. The supplied staff list was not imported or emailed. | Authenticated administrator/invitee browser workflow; real SMTP delivery; PostgreSQL persistence test; account-recovery and revocation acceptance. |
| Projects and team roles | Project lifecycle, organization/workspace scoping, project membership, team management, and APIs exist. | Validate every role in a deployed synthetic-data workflow and tenant-isolation denial tests against PostgreSQL. |
| Questionnaire design and versioning | Visual builder, supported common question types, import/editor support, immutable questionnaire versions and assignment version pins exist. | Full CMRG XLSForm/XForms compatibility matrix: translations, unsupported types, repeats/groups, advanced relevance/choice filters/calculations/constraints, validation, approval, publish/rollback. Compare representative instruments with ODK/Enketo. |
| Assignment and collection | Assignments connect project, questionnaire/version, enumerator, target, status and instructions. Server checks assignment ownership and questionnaire version when accepting submissions. | Online/offline browser/device workflow, target/progress reconciliation, corrections/resume behavior and full supervisor acceptance. |
| Offline collection | PWA drafts/queues/media retry and Flutter encrypted local store/outbox foundations exist. | Physical airplane-mode, restart, storage pressure, account switching, failed sync recovery, interrupted media upload and duplicate prevention on supported devices. Background delivery is not guaranteed. |
| Submission review | Approve/reject/request-correction APIs/UI and audit records exist. | Deployed role-specific review, correction/resubmission loop, and audit/export acceptance. |
| Interview GPS/geofencing | Interview-level GPS capture, timestamp/accuracy checks, project/form geofence validation and review flags exist. Country-based access is separate. | Real GPS/device acceptance, location permission/accuracy tests, offline delayed-sync tests, and approved privacy/consent/retention policy. |
| Situation Room | Supervisor-scoped map/roster, location freshness, GPS/submission summaries, metadata-only feed, WebSockets, movement/location evidence and project boundaries exist. | Paired device-to-supervisor real-device workflow, connectivity/reconnect, stale/paused/no-permission scenarios and authorization testing against staging. This is not a tamper-proof live surveillance or fraud-intelligence system. |
| Interview timing and quality | Client-reported start/finish/active duration/pause evidence, server receipt time and review flags exist. | Client events are not independently tamper-evident server events. Live supervisor timing stream, project duration baselines and validated fraud/risk scoring are not complete. Offline delay must not be treated as fraud by itself. |
| Research dashboard and analysis | API-backed project/fieldwork summaries, question-level distributions, frequency charts, pie/doughnut, bar/stacked, line/area, numeric summaries/histograms, privacy-binned scatter, cross-tab/pivot views and geographic aggregates are implemented. Synthetic submissions were stored through the API and SQLite test-query results were compared with frequency/cross-tab/numeric outputs. Geographic bins suppress small cohorts/cells. | PostgreSQL query and permission tests; authenticated browser workflow; correctness on representative instruments, missing values and all response types; performance for large projects. |
| Reports and exports | Existing raw CSV/XLSX/JSON and GeoJSON exports; aggregate CSV/PDF reports. | Aggregate XLSX, configurable report builder/automated reporting, broader free-text/statistical analysis, and permission/privacy acceptance remain incomplete. |
| Country-based access | Per-organization disabled-by-default allow/deny policy and administrator controls exist; intended default allow-list includes Nigeria. Trusted-proxy validation and emergency bypass logic exist. | Do not activate until the actual trusted proxy and overwritten geo-country header are verified. Keep `COUNTRY_ACCESS_EMERGENCY_BYPASS=false`. Confirm live policy only after authorized database staging. |
| SMTP/email notifications | Central sender for verification, reset, approval, assignment and system messages; safe error logging; Zoho port 465 implicit SSL supported. | Rotate the exposed historical app password, configure replacement in protected secrets, verify approved sender, then perform controlled delivery testing. No real messages are claimed. |
| Backups and recovery | Encrypted local archive and restore tooling. | Off-site copy, separate key escrow/recovery, alerts, PostgreSQL and media restore drill, retention/deletion policy and measured RPO/RTO. |
| Payments and account gates | Internal, payment-free access. No payment gateway or subscription gate is intended. Legacy plan column remains for compatibility and is not an entitlement. | Keep payment requirements out of application access and the handover process. |
| Scale | No proof of the 10,000+ project objective or concurrent field operations. | Define concurrent enumerators, submission/GPS rates, attachment sizes, export workload and measurable SLOs; run a realistic PostgreSQL load and recovery test. |

## Verified work versus unverified claims

### Most recent relevant local evidence

- Full backend suite: **155 passed, 49 subtests passed**. The access,
  invitation, geofence, and account-lifecycle module passed **69 tests, 8
  subtests**. SMTP delivery was mocked. One upstream Starlette/AnyIO
  deprecation warning remains.
- Fresh disposable SQLite migration chain reached
  `0020_staff_invitations` and created the invitation table. No existing or
  production database was migrated.
- Frontend: latest recorded **59 tests passed** and `npm run build` succeeded;
  Vite reported a large-chunk warning. Run them again on the exact transferred
  revision.
- Flutter: the latest broad local checkpoint recorded **97 tests passed**,
  analyzer passed and a debug Android APK/Web build passed. No physical device,
  signed Android release or iOS build was verified.
- Local synthetic analytics API workflow tests compared aggregates with
  persisted SQLite test records. This does not verify PostgreSQL or production
  workload.
- Alembic static head is `0020_staff_invitations`; this is not evidence that
  PostgreSQL accepts the migration chain.

### Not verified

No hosted deployment; no live Zoho delivery; no PostgreSQL staging migration
or restore; no authenticated browser UAT with separate real role accounts; no
physical Android/iOS workflow; no off-site backup restore; no penetration test
or formal privacy/legal sign-off; no measured 10,000-project/concurrent
fieldwork load result; no SurveyCTO certification or full feature-parity claim.

## Environment and secret handling

### Correct configuration model

`backend/app/config.py` accepts either:

1. `DATABASE_URL` (standard PostgreSQL URLs are normalized to the installed
   psycopg driver), **or**
2. `DATABASE_HOST`, `DATABASE_PORT`, `DATABASE_NAME`, `DATABASE_USER`, and
   `DATABASE_PASSWORD`.

If neither database method is set, direct local development falls back to
`sqlite:///./fieldops.db`. Production mode rejects SQLite. The generic
`docker-compose.yml` does not use a provided `DATABASE_URL`; it requires
`POSTGRES_PASSWORD` for its bundled Postgres container and injects `DATABASE_HOST=db`
and the separate database fields into the API and backup worker. Do not set
made-up provider values or assume a production database exists.

### Local/staging/production separation

- Local direct backend development: default/explicit `ENVIRONMENT=development`,
  loopback services, disposable test data. Never use live respondent data.
- Existing `.env.staging`: ignored, legacy local config. It contains
  `ENVIRONMENT=production` (which activates strict production startup
  validation), but its SMTP, origin and CORS entries are not approved
  production values. It is not the current isolated Compose env file.
- Isolated staging: the runbook requires a separately approved host and a
  unique `.env.staging.isolated` copied from its example. That file is
  currently absent. It must use unique staging secrets and synthetic data.
  Staging also sets application `ENVIRONMENT=production` intentionally so
  production validation runs against staging settings.
- The new [external-PostgreSQL environment template](./.env.external-postgres.example)
  is placeholder-only. Copy it to ignored `.env` only on an approved isolated
  host; no real CMRG domain, database endpoint, proxy, or credential is
  available in this workspace.
- Production: not configured. Requires company-approved hosting, DNS/TLS,
  database, secrets, monitoring, recovery, security and acceptance approvals.

The `.gitignore` rules exclude `.env`, `.env.staging`,
`.env.staging.isolated`, `backend/.env`, and staging secret directories.
Example files are tracked templates and must contain placeholders/blank
credentials only. Confirm ignore/tracked status again before transfer.

### Country and GPS settings

- Keep country policy disabled until the authorized staging proxy is known and
  its header behavior is tested. `TRUSTED_PROXY_IPS` must contain only verified
  immediate proxy addresses/CIDRs. Do not use wildcard or untrusted client
  headers.
- Keep `COUNTRY_ACCESS_EMERGENCY_BYPASS=false`; do not activate country
  restrictions as part of routine deployment.
- Interview GPS defaults are `GPS_MAX_ACCURACY_METERS=100` and
  `GPS_MAX_AGE_SECONDS=300`. Preserve them unless measured field acceptance
  justifies an approved change. Do not confuse these with country-level
  access rules.
- Leave `ODK_CENTRAL_*`, `SMS_WEBHOOK_URL`, and `TWILIO_*` empty unless the
  integrations are authorized, configured and tested.
- Frontend `/api` is same-origin behind Nginx in Compose. Vite development
  proxies API and WebSocket calls to FastAPI on port 8000; the default target is
  `127.0.0.1`. If the API must bind to a private LAN address for phone testing,
  set `CMRG_DEV_API_PROXY_TARGET` to that API origin and leave `VITE_API_URL`
  unset so browser session cookies remain same-origin. CORS should list only
  the exact browser origins needed; never use `*` in production.

### Credential incident/action

A Zoho app password was present in a tracked backend example before it was
sanitized. Assume it is exposed even though the current example is blank.
**Required before SMTP use:** revoke that app password at Zoho, create a new
app-specific password, keep it only in CMRG-controlled secrets management or
an ignored environment file, and verify that no populated `.env` is included
in a VirtualShare package. This report deliberately contains no credentials.

## Recommended production target (not provisioned)

The existing architecture decision recommends a CMRG-controlled application
host with managed PostgreSQL (Neon Scale was the preferred evaluation option)
and private TLS connectivity. The estimate in the decision document is
approximately **$98–$99/month** for a low-load starting plan, excluding
variable usage, taxes, separately integrated media storage, unselected
monitoring, HA and real workload sizing. This is a planning estimate, not a
quote or approval. CMRG must own accounts and provider billing.

Before using any managed database:

1. The source now separates production API startup from schema changes and
   provides external-PostgreSQL Compose with distinct migration/runtime URLs.
   Verify these paths and their database grants against an isolated staging
   PostgreSQL service before any existing database is considered.
2. Enforce database TLS, private network/IP rules, least privilege and
   connection pool ceilings based on measured concurrency.
3. Choose region, data processing terms, retention, recovery objective, and
   media treatment with CMRG before storing personal data.
4. Add off-site encrypted media/database backup replication and a restore drill.

## Work plan for Samuel

### Phase 0 — Safe takeover (first)

- Obtain the complete `fieldops_platform` working tree, including modified and
  untracked implementation files. Do not rely on the current remote branch
  alone; the reported working changes are not published from this worktree.
- Confirm transfer integrity with `git status`, compare source files and review
  the current branch/base commit. Preserve all prior changes; do not run
  `git reset`, `git clean`, or broad database cleanup.
- Run a secret scan before packaging. Exclude `.env*` secrets, uploads,
  databases, backups, build output, and user data. Rotate the Zoho credential
  described above.
- Decide with CMRG who owns GitHub, VirtualShare access, cloud/DNS/email
  accounts and the release process. The empty nested
  `CMRGDATACOLLECTFLUTTER` repository has no remote and should not be treated
  as the application until its purpose is clarified.
- Read this handover, `DEVELOPMENT_STATUS.md`,
  `STAGING_DEPLOYMENT_RUNBOOK.md`, `STAGING_ACCEPTANCE_CHECKLIST.md`,
  `DATABASE_HOSTING_DECISION_2026-11-20.md`, and
  `SMTP_AND_COUNTRY_ACCESS_RUNBOOK.md`.

### Phase 1 — Reproduce the safe local baseline

- Install only from the checked-in Python, npm and Flutter lock/manifests.
- Run backend unit/regression suites, frontend tests/build, Flutter analyze/tests,
  migration head check, and a fresh disposable SQLite migration.
- Record exact revision, commands, results, warnings and environment. Do not
  point local tests at an existing CMRG/Supabase/PostgreSQL database.
- Review every pending change and test failure before committing. Do not claim
  the broad suite passed based only on previously recorded results.

### Phase 2 — Close deployment blockers

- Provision an isolated, CMRG-authorized synthetic-data staging host; do not
  use the shared host identified in the runbook or any existing database.
- Obtain CMRG-provided origin, TLS/reverse-proxy details, database credentials,
  approved sender, SMTP secret, owner/admin contacts and region decision. Never
  guess addresses or secrets.
- Implement one-shot migrations and external PostgreSQL configuration; verify
  clean install, upgrade, restart, error handling and rollback on a new empty
  staging database.
- Configure and validate same-origin API/WebSocket proxy and exact CORS origins.
  Keep country access disabled; leave emergency bypass false.
- Use Mailpit/private staging mail first. Then test Zoho only after credential
  rotation and explicit authorization.
- Configure private upload storage, backup key handling, off-site replication,
  backup alerts and isolated restore.
- With explicit CMRG staging approval, run the migration profile once against
  the new empty staging database, inspect `alembic current`, then start API/web/
  backup as described in `STAGING_DEPLOYMENT_RUNBOOK.md`. Do not run these
  commands against existing CMRG, Supabase or production databases.

### Phase 3 — Test end-to-end and on devices

- Create synthetic accounts for owner/admin, researcher, independent
  questionnaire reviewer, supervisor, enumerator and unrelated tenant/project
  user. Verify positive and denial cases.
- Walk the full loop: invite/verify/login; project/team; questionnaire
  validate/review/publish/version; assignment/target; online collection;
  offline draft/media; restart/reconnect/idempotent sync; server validation;
  supervisor review/correction; analytics reconciliation; CSV/XLSX/PDF/GeoJSON
  export; audit inspection.
- Use real approved Android hardware for GPS, geofence, airplane mode,
  encrypted draft/outbox, app restart, media retry, and Situation Room
  confirmation. Add iOS only if CMRG scopes it; physical iOS testing/build
  requires macOS/Xcode.
- Record device, OS, build, network, GPS accuracy/timestamps, test IDs, server
  acknowledgements and recovery evidence. Do not include respondent data or
  credentials in screenshots/logs.
- Validate aggregate figures against PostgreSQL query results, not only
  hardcoded chart examples or SQLite fixtures.

### Phase 4 — Security, recovery, and capacity acceptance

- Commission independent security/privacy review; close findings. Review
  secrets, cookies, CSRF, CORS, WebSockets, tenant/role boundaries, rate
  limiting, media authorization, audit retention, logs, dependency/container
  scanning and incident response.
- CMRG approves consent, GPS, selfie/media, retention/deletion, access review,
  breach notification, data residency and managed-device policy.
- Define workload targets first: concurrent enumerators, submission rate,
  GPS pings, upload size/rate, exports, data retention and response/error
  thresholds.
- Test PostgreSQL under realistic concurrency, including media retries,
  exports, Situation Room traffic, backups and recovery. Reconcile all test
  submissions/media; measure latency, connection use, error rates, RPO and RTO.
  A 10,000-project row-count test is not a concurrency test.
- Complete the staging acceptance form with evidence, defects, rollback
  triggers and named technical, operations, privacy and CMRG approvers.

### Phase 5 — Release decision

- Produce signed/reproducible release artifacts and a change/rollback plan.
- Confirm support/on-call ownership, monitoring, account recovery, backup
  restore responsibility and CMRG cost/account ownership.
- CMRG decides whether to approve a limited pilot. Production/live respondent
  use and replacement of SurveyCTO require separate explicit approvals and
  evidence; neither is implied by passing tests.
- Keep SurveyCTO active through a documented parallel pilot. Only the
  authorized CMRG contract owner may cancel it after the migration, workflow,
  device, data reconciliation, restore and rollback evidence is accepted.

## Handover references

- [Development status](./DEVELOPMENT_STATUS.md)
- [Current readiness report](./CMRG_HANDOVER_READINESS_REPORT.md)
- [Staging deployment runbook](./STAGING_DEPLOYMENT_RUNBOOK.md)
- [Staging acceptance checklist](./STAGING_ACCEPTANCE_CHECKLIST.md)
- [Database/hosting decision and estimates](./DATABASE_HOSTING_DECISION_2026-11-20.md)
- [Zoho SMTP and country access runbook](./SMTP_AND_COUNTRY_ACCESS_RUNBOOK.md)
- [Company platform and no-payment handover policy](./COMPANY_PLATFORM_HANDOVER_POLICY.md)
- [Compose deployment](./docker-compose.yml)
- [External PostgreSQL Compose](./docker-compose.external-postgres.yml)
- [External PostgreSQL environment template](./.env.external-postgres.example)
- [Isolated staging Compose](./docker-compose.staging.isolated.yml)
- [Backend configuration](./backend/app/config.py)
- [Alembic migration directory](./backend/alembic/versions/)
- [Flutter application](./flutter_app/)

## Final recommendation

Samuel should take over the **existing `fieldops_platform` codebase and its
complete current working changes**, first preserving and reviewing the source,
then making a protected synthetic-data PostgreSQL staging environment
deployable and testable. Do not start with a production deployment, a database
migration on existing data, a rewrite, or the empty nested Flutter repository.
Production status should be considered only after every required staging,
device, security/privacy, backup/restore and load acceptance gate has recorded
evidence and CMRG has approved the release.
