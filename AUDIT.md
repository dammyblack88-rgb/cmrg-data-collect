# CMRG Field Data Collection Audit

## Scope

This audit covers `fieldops_platform/frontend`, `fieldops_platform/backend`,
`fieldops_platform/flutter_app`, migrations, deployment files, and repository
documentation. It is a source and configuration audit, not a substitute for
authenticated staging tests or independent security, privacy, and legal review.

## 1. Stack and connections

| Layer | Stack | Connection |
|---|---|---|
| Web | React 18, Vite, PWA/service worker | Calls FastAPI through `VITE_API_URL`; uses bearer/CSRF/session controls |
| Mobile | Flutter/Dart, Drift/SQLite with encrypted native storage | Calls FastAPI; queues submissions/media in local encrypted SQLite |
| Backend | Python/FastAPI, SQLAlchemy, Alembic | Serves web/mobile APIs, validation, auth, audit and media files |
| Database | SQLite for development; PostgreSQL supported/targeted | Alembic migrations under `backend/alembic/versions` |
| Media/storage | Server filesystem upload directory; encrypted database backups | `UPLOAD_DIR`, media routes, backup scripts |
| Deploy | Docker Compose, Caddy, Railway, Nginx | Frontend Nginx/container; backend FastAPI container |

Core flow: Flutter or web client -> FastAPI -> PostgreSQL/SQLite -> upload directory;
PWA and Flutter cache offline data locally. The React app consumes REST APIs and
historically also opened WebSockets for live location/submission updates.

## 2. Mock data, hardcoded values, and swallowed errors

### Confirmed core mock/demo areas
- `frontend/src/App.jsx`: `demo` is a local default questionnaire schema used by
  builder/preview initialization.
- `frontend/src/App.jsx`: local state initializes several sample builder fields
  and may keep data only in browser storage before server persistence.
- `frontend/src/MarketingLandingPage.jsx`: product imagery and marketing copy
  are static assets/copy, not field data.
- `frontend/src/helpAssistant.js`: local help-response library; explicitly
  limited to canned local guidance, not live AI.
- `frontend/src/analysisData.js`: generated/example chart and analysis data
  helpers must not be connected to an official dataset until server-backed.
- Hardcoded `plan="internal"` remains for legacy database compatibility only;
  it is not a billing tier or entitlement gate.
- Existing `.env`, database, secret, and keystore files are present in the
  repository/worktree and must be rotated/quarantined before production.

### Swallowed or weak error areas
- Multiple React `catch {}`/offline fallbacks treat storage/network failures as
  `light` or use stale local state; direct failures must remain visible.
- Several Flutter `catch (_)` paths restore local state or clear sessions after
  authentication/storage problems; these need telemetry and explicit retry UX.
- Dynamic expression evaluation converts failures into expression-error states
  instead of rejecting a submission. Missing field metadata can therefore make
  a broken skip rule look like no answer.
- Legacy import/export paths can silently coerce numbers, dates, or identifiers
  unless row-level validation is shown.

## 3. End-to-end flow

Target: client -> study -> wave -> pinned form version -> offline queue ->
idempotent submission sync -> server timestamps/GPS/media -> Situation Room ->
manual review/contact log/cleaned override -> payout batch -> CSV export.

Current implementation:

1. Organization/workspace and Project exist; form versions are immutable in
   `form_versions`.
2. Flutter stores drafts/submissions/media in encrypted Drift/SQLite queues.
3. Sync sends media before submission and retries stable ids/keys.
4. Backend `/api/submissions` checks the pinned form version, assignment,
   answers, geofence, GPS metadata and idempotent instance identity.
5. Situation Room loads submissions, location, incidents and review actions.
6. Raw/cleaned exports exist; payout and override persistence is now additive
   and must be completed/tested against real migrations.
7. No live bank transfer is implemented. Payout is ledger/CSV only.

## 4. Blockers and risks

P0:
- Existing application still contains chat/messenger and live WebSocket code;
  it is outside this stabilization scope and must be removed/quarantined.
- `field_messenger_screen.dart`, `FieldMessenger.jsx`, Flutter socket adapters,
  backend messenger tables/routes, and WebSocket routes violate the strict
  no-chat/no-live-communication scope.
- Form skip logic must be tested with repeat, relevance, required-expression,
  blank/null/zero and `do-not-know`/`refused` semantics on both clients.
- Ambiguous/zero rate, wave mapping or approved-only payout can lead to underpay
  or accidental pay; payout creation must require explicit wave rate and review.
- Bank details must remain out of enumerator peers and Situation Room payloads.
- Existing database backups/media/secrets in the worktree are a secret/privacy
  incident and must not be deployed or shared.

P1:
- SurveyCTO-level XLSForm coverage is not proven (calculation, repeats, ranks,
  select filters, languages, constraints and server-derived calculations).
- Stable export columns change for new question codes unless export is based on
  a pinned form version; CSV column design requires lock-step tests.
- Background sync differs across Android/iOS/desktop; app-close/reboot recovery
  is queue-based but not yet validated in real devices.
- Attachment resumability is limited to full-object retry; no byte-range resume.
- Duplicate detection is instance/idempotency-based; pattern flags are only
  heuristic and must never hard-delete records.

P1 security/data:
- Old/development databases and secret-like JSON may contain personal data.
- Existing role names include legacy and extra roles; role matrix must be
  frozen to enumerator, situation_room/supervisor, dp/data_analyst, finance,
  admin and platform admin as needed.

## 5. Quarantine/delete list

Quarantine first; do not ship until explicit owner approval:
- `frontend/src/FieldMessenger.jsx`, `frontend/src/FieldMessenger.css`
- `flutter_app/lib/field_messenger_screen.dart`
- `flutter_app/lib/data/messenger_*`
- `flutter_app/lib/data/drift_field_messenger_store.dart`
- `backend/app` messenger models/routes/imports and migration 0021/0022
- `main.py` WebSocket/live endpoints and frontend WebSocket connection
- AI chat/help assistant UI and AI questionnaire builder endpoints (scope
  prohibits AI chatbot/questionnaire builder); keep only static field guide.
- Virtual watch/live video routes/components and TURN/provider references.
- Agent marketplace, white-label, pricing/subscription/billing code/documentation
  (none of the live source currently implements a payment gateway).
- Build artifacts, `.venv`, `node_modules`, `dist`, SQLite databases and release
  keystores should never be source-controlled.
