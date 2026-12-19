# CMRG Stabilization Handover

## Architecture

```text
Web PWA (React/Vite) ─┐
                      ├─ HTTPS/REST ─> FastAPI
Flutter (Android/iOS) ┘                 ├─ PostgreSQL/SQLite
                                      ├─ Alembic migrations
                                      ├─ encrypted local media
                                      └─ encrypted backups

Offline queue:
Flutter/React -> encrypted local queue -> stable instance/idempotency key
             -> POST /api/media -> POST /api/submissions
             -> server timestamps + immutable raw answers

Review and payout:
Submission -> flag/claim -> supervisor contact log -> resolution/override
           -> approved submission -> payout ledger -> manual paid status -> bank CSV
```

CMRG is the internal workspace owner. A client owns studies; studies contain
waves; waves link projects/forms and payout rates. Form updates create immutable
form versions. Submissions reference the form version selected at capture.

## Exact environment keys

Use `fieldops_platform/.env.example` as the production template. Core keys:

```text
POSTGRES_PASSWORD=
SECRET_KEY=
SESSION_SECRET=
OWNER_EMAIL=
BOOTSTRAP_ADMIN_TOKEN=
PUBLIC_APP_URL=
CORS_ORIGINS=
ENVIRONMENT=production
DEBUG=false
PUBLIC_HOSTNAME=
DATABASE_URL=
DATABASE_REQUIRE_TLS=true
DATABASE_POOL_SIZE=5
DATABASE_MAX_OVERFLOW=5
DATABASE_POOL_TIMEOUT_SECONDS=30
UPLOAD_DIR=
BACKUP_ENCRYPTION_KEY=
BACKUP_TEMP_DIR=
BACKUP_INTERVAL_SECONDS=86400
BACKUP_RETRY_SECONDS=300
BACKUP_RETENTION_DAYS=30
BACKUP_MAX_AGE_SECONDS=172800
REGISTRATION_ADMIN_EMAIL=
SMTP_HOST=
SMTP_PORT=587
SMTP_SECURE=true
SMTP_USER=
SMTP_PASSWORD=
SMTP_FROM_NAME=CMRG Data Collect
SMTP_FROM_EMAIL=
SMTP_AUTH_REQUIRED=true
SMTP_STARTTLS=false
TRUSTED_PROXY_IPS=
COUNTRY_CODE_HEADER=CF-IPCountry
COUNTRY_ACCESS_EMERGENCY_BYPASS=false
ALLOW_PUBLIC_WORKSPACE_REGISTRATION=false
ODK_CENTRAL_URL=
ODK_CENTRAL_EMAIL=
ODK_CENTRAL_PASSWORD=
SMS_WEBHOOK_URL=
TWILIO_ACCOUNT_SID=
TWILIO_AUTH_TOKEN=
TWILIO_FROM_NUMBER=
AUTH_RATE_LIMIT_PER_MINUTE=12
API_RATE_LIMIT_PER_MINUTE=300
OPENAI_API_KEY=
OPENAI_QUESTIONNAIRE_MODEL=gpt-4o-mini
GEMINI_API_KEY=
GEMINI_QUESTIONNAIRE_MODEL=gemini-2.0-flash
GROQ_API_KEY=
GROQ_QUESTIONNAIRE_MODEL=llama-3.3-70b-versatile
```

Generate independent high-entropy secrets. Never commit `.env` files or the
generated secret/keystore values.

## Local setup

Backend:

```powershell
cd fieldops_platform\backend
.venv\Scripts\activate
pip install -r requirements.txt
python -m alembic upgrade head
python -m uvicorn app.main:app --reload --host 127.0.0.1 --port 8000
```

Web:

```powershell
cd fieldops_platform\frontend
npm ci
npm run dev
npm run build
npm test
```

Flutter:

```powershell
cd fieldops_platform\flutter_app
flutter pub get
flutter test
flutter analyze
flutter build apk
```

Docker/PostgreSQL:

```powershell
cd fieldops_platform
docker compose --env-file .env up -d db migrate api web caddy
docker compose ps
```

## Backup and restore test

1. Create an encrypted backup:
   `POST /api/admin/backup` with a platform backup-authorised account.
2. Download with `GET /api/admin/backups/{filename}`.
3. Provision an isolated PostgreSQL database and copy the backup/restore scripts
   plus media volume to it.
4. Run `deploy/restore_cmrg.sh` or `deploy/restore_cmrg.ps1` from the deployment
   package in a disposable environment.
5. Start only the API and verify migrations, login, one submission, one media
   record, one approved submission, raw export and cleaned export.
6. Compare row counts and checksums before and after restore. The test is not
   passed until a real restore completes and a second operator repeats it.

## Estimated monthly raw infrastructure

These are planning ranges, not quotations:

| Item | Estimate |
|---|---:|
| Small managed compute (API + web) | $20-$80 |
| PostgreSQL 1-2 GiB, low traffic | $25-$70 |
| Media object/filesystem/backup storage | $5-$40 |
| Off-site encrypted backup storage | $5-$30 |
| Monitoring/log retention/domain/TLS | $10-$30 |
| **Planning total** | **$65-$250/month** |

Revalidate provider rates, data-egress, support, multi-AZ and retention before
purchase. Mobile data, devices and staff are operational costs outside the
application bill.

## Future transfer-provider integration

No Paystack, Flutterwave or Monnify API is part of this stabilization branch.
When a provider is selected, put it behind a provider interface and separate
initiated/confirmed/failed ledger states. The provider adapter must:

1. Run in a dedicated service using provider credentials from secrets.
2. Require two-person approval: one finance initiator and one administrator.
3. Never expose account details to enumerators or Situation Room users.
4. Store immutable provider request IDs, webhook signatures and payment
   references. Never change a payout item's amount after approval.
5. Use idempotency keys and reconcile provider state before marking `paid`.
6. Add provider-specific tests with sandbox credentials only.

## Status update, 19 December 2026

Closed in this pass (all verified; see "How it was verified"):

- **P0 bank security / P1 payout approval.** Payout batches now need a second
  administrator's approval (the creator can never approve). Money can only be
  marked paid on an approved batch, paid items are immutable, held items must be
  released first, and a batch completes only when every item is paid. The bank
  CSV is one row per enumerator with correct counts, refuses to export if any
  enumerator lacks bank details (it never silently drops someone), and neutralises
  spreadsheet formulas. Account numbers are never echoed back (last 4 only), and
  every money event is mirrored into the admin audit log. Migration
  `0028_payout_approval`.
- **Payouts were unreachable.** Nothing in the app could create a client or link
  a project to a wave, so no batch could ever contain anything. Added
  `POST/GET /api/clients`, `GET /api/studies`, `PUT /api/projects/{id}/wave`
  (locked once payouts exist) and `GET /api/finance/enumerators`, plus a
  **Payouts** tab (finance, administrators, research managers).
- **P0 export stability (partly).** Raw/cleaned CSV cells and headers are
  formula-safe; a question code equal to a metadata column (e.g. `latitude`) no
  longer overwrites it (exported as `answer_latitude`); `?form_version_id=`
  pins column order to that questionnaire version; empty exports keep the full
  header.
- **P1 PostgreSQL.** The full migration chain (to 0028) applies on PostgreSQL 16;
  the payout module and an 8-way concurrent batch-creation test pass on it
  (run with `CMRG_TEST_DATABASE_URL=postgresql+psycopg://...`).

Still open, in order: real-device offline acceptance (P0); XLSForm skip/required
parity review per form version (P0); quarantine of messenger / live WebSocket /
virtual-watch code (P0, deliberately not touched: the owner asked for a chatbot
and dispatch messenger earlier, so removing them is an owner decision);
byte-range media resume; semantic duplicate review; independent security and
privacy review; a real backup-restore drill by a second operator; production
secrets, domain, HTTPS, SMTP and Play Store signing (CMRG-owned).

Operational note: because approval needs a second administrator, production
needs at least two `org_admin` accounts plus one `finance` account.

## Known gaps ranked by risk

1. **P0 — Remove/quarantine chat, live channel and virtual watch code.** Backend
   WebSocket live channel and legacy messenger routes currently remain in source;
   the stabilization middleware rejects HTTP messenger/live paths and the live
   WebSocket closes immediately.
2. **P0 — Real-device offline acceptance.** Crash/reboot/retry tests are
   automated on host; Android/iOS permission and background sync need field
   testing.
3. **P0 — Skip/required semantics.** Both web and Flutter expression engines
   must be compared against the exact pinned form version for every repeat,
   relevance and constraint edge case.
4. **P0 — Export stability.** Dedicated raw/cleaned CSV endpoints need a pinned
   question-code union and Excel/text-only validation.
5. **P0 — Bank security.** Finance/admin APIs exist but UI, detailed audit tests
   and peer/role leakage tests must be completed.
6. **P1 — Payout approval workflow.** Ledger and unique submission constraint
   exist; UI and two-person approval/queue/hold workflows remain.
7. **P1 — PostgreSQL restore/load testing.** Run full migration and concurrent
   retry tests against PostgreSQL.
8. **P1 — Media resume.** Full-object retry is implemented; byte-range resume
   and interrupted large-video recovery are not.
9. **P1 — Duplicate detection.** Idempotency and instance uniqueness are
   implemented; semantic duplicate review remains a supervisor decision.
10. **P2 — XLSForm feature parity.** Repeats/languages/constraints/cascades and
    server calculations need broader vector and live form tests.

## Out of scope

No payment gateway, pricing/subscription tier, live chat, WebSocket dispatcher,
WebRTC, live video, marketplace, white-label SaaS, AI chatbot, AI questionnaire
builder, or drag-and-drop canvas is part of this stabilization branch.
