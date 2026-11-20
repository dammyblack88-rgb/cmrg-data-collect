# Railway deployment

The repository root now contains a single-service Docker build: React is built
into the FastAPI image, `/api/*` remains the API, and the SPA is served from the
same origin. `railway.json` points Railway at that root `Dockerfile` and uses
`/api/health` as its health check.

## Required Railway resources

This repository cannot provision Railway resources or set account-level
permissions by itself. Before exposing the service:

1. Create a Railway PostgreSQL service and reference its `DATABASE_URL` in the
   application service.
2. Attach a persistent volume to the application service, mounted at `/data`.
   The container must be able to write to that mount. Runtime signing/session
   secrets are stored in `/data/.secrets.json`; uploads, backups, and releases
   are stored under `/data/media`, `/data/backups`, and `/data/releases`.
3. Generate a Railway HTTPS domain. `RAILWAY_PUBLIC_DOMAIN` is used to add the
   deployed origin to CORS when Railway supplies it.

The image starts with `ENVIRONMENT=production` and `DATA_DIR=/data`. Startup
rejects SQLite and automatically upgrades PostgreSQL through the current
Alembic head before serving requests. No SMTP, email verification, owner email,
bootstrap token, or manually generated JWT/session/backup keys are required for
startup or signup.

Generated secrets persist only while the `/data` volume remains attached and
intact. Back up `.secrets.json` using CMRG-approved secret escrow; losing it
invalidates existing sessions and makes backups encrypted with the old backup
key unrecoverable. Do not copy it into source control or expose it in logs.

## First account and access

Keep the deployment private until the designated owner creates the first
account. The first registration is atomically promoted to `super_admin`;
subsequent registrations are either activated as enumerators with an
administrator-issued workspace join code or saved for administrator approval.
The first-user rule is intentionally first-come-first-served, so a publicly
reachable, unclaimed deployment could be claimed by an unintended user.
Signup, workspace-code enrollment, and administrator approval do not call
SMTP. Legacy email-based password recovery and optional notification features
may still need an email provider if those features are used.

## App routes and Android installer

- `/` serves the React Situation Room/PWA.
- `/api/*` serves the FastAPI application.
- `/install` serves the mobile installer page and QR code.
- `/install/latest.apk` downloads the most recently modified `.apk` in
  `/data/releases/`. Upload the approved APK to that directory on the persistent
  volume; the repository does not include or build a release APK as part of the
  Railway image.
- Media responses support HTTP byte ranges. Audio in the Situation Room uses a
  native streaming element instead of first downloading the complete file.

The Flutter app can save a server origin in device secure storage. Use the
Railway HTTPS domain, or supply `--dart-define=API_BASE_URL=https://...` when
building. Release builds reject non-HTTPS server URLs.

## Scalability and remaining validation

Project and submission APIs support bounded `page`, `limit`, and `search`
parameters while retaining the existing `offset` behavior. Enumerators only
receive forms with active assignments. Migration `0024_scalability_indexes`
adds project/status, organization/creation-time, and enumerator/project indexes
and backfills each submission's project association.

These changes do **not** certify 10,000-project or concurrent-fieldwork
capacity. The API's in-process rate limiter and live WebSocket state are not
shared across replicas. Before real field deployment, run authenticated
PostgreSQL load tests, configure shared rate limiting and cross-replica live
messaging, test backup/restore and volume recovery, and complete Android/iOS
and offline synchronization acceptance.
