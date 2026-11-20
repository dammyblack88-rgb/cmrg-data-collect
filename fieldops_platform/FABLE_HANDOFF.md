# CMRG Data Collect — Fable handoff

## Purpose

Continue the existing CMRG Data Collect application toward a safe, tested production release. This is a working development build, **not** an approved production system. Do not describe it as production-ready or use live respondent data until the release gates below have evidence and the CMRG owner signs off.

## Product and brand constraints

- Keep the existing CMRG brand identity. Do not redraw, replace, recolour, or invent a logo or app icon. The visible application wordmark uses the existing blue `C`/`FC` marks; preserve those. `frontend/public/icon.svg` is the PWA icon and must remain byte-for-byte unchanged.
- The market-interview photo supplied by CMRG is `frontend/public/market-interview.jpg`. Keep it as the landing and sign-in visual unless CMRG supplies a replacement.
- Preserve the current application purpose and working project → questionnaire → assignment → collection → submission/review flows.
- The frontend is React/Vite; the API is FastAPI/SQLAlchemy; PostgreSQL is the intended production database. Keep API compatibility and additive migrations unless an explicitly reviewed migration is needed.
- The current entry point is `/` and development frontend command is `npm run dev` from `frontend`.

## Frontend work already prepared

- Responsive marketing page based on the CMRG reference: market-photo hero, six-step fieldwork loop, product capabilities and clear console actions.
- Redesigned sign-in/workspace/enumerator screens. Existing login, workspace registration, invitation-code and OTP paths are retained.
- Short CMRG-branded intro animation with reduced-motion support; shown once per browser tab so route changes do not repeatedly block the interface.
- Changing an enumerator's phone number clears the prior OTP code and verification state; OTP and account-mode screens were checked in a browser.
- Existing blue CMRG wordmark marks are retained in the landing, authentication, intro and console. The PWA icon remains unchanged in `icon.svg`.

Relevant files: `frontend/src/MarketingLandingPage.jsx`, `frontend/src/MarketingLandingPage.css`, `frontend/src/AuthPage.jsx`, `frontend/src/IntroSplash.jsx`, `frontend/src/App.jsx`, `frontend/public/market-interview.jpg`.

## Verified locally

- `npm test` — 32/32 frontend tests passed, including active interview time, fresh GPS capture, rejected-submission recovery, partial media-cleanup recovery, offline draft recovery and transient/permanent media retry behavior.
- `npm run build` — production Vite build passed.
- `python -m pytest -q` from `backend` — 55 passed, 1 upstream Starlette deprecation warning, 17 subtests passed. The suite includes XLSForm validation, authentication/session revocation, geofence/API authorization, tenant-isolation, media retry idempotency, live Situation Room heartbeat/dashboard isolation, backup restore, and backup scheduler tests.
- `python -m compileall -q app alembic tests scripts` from `backend` — passed.
- A fresh disposable SQLite database migrated through Alembic `0010_idempotent_media_uploads`.
- The existing encrypted-backup API test now restores a complete SQLite database and uploaded media into new isolated paths and checks the restored media row/file.
- PostgreSQL connection settings preserve reserved password characters; production validation rejects SQLite and missing PostgreSQL credentials.
- `docker compose --env-file .env.example config --quiet` — passed.
- PostgreSQL execution was not run: the Docker engine was unavailable and no local PostgreSQL service was listening. A PostgreSQL offline-SQL generation attempt also stops at the existing schema-aware migration that inspects a live connection; it is not PostgreSQL migration evidence.
- The new scheduled-backup Compose service is configured with startup backup, retries, local encrypted retention and a last-success health check. Off-site backup is not configured and this container has not been run.
- A read-only staging load harness is available at `backend/scripts/load_test_projects.py`; it has not been run against a seeded PostgreSQL staging system.
- No Android/iOS device was available for airplane-mode, crash/restart, media-recovery or shared-device acceptance.
- API HTTP errors are surfaced separately from connection loss; a rejected interview remains in the local queue and is not reported as successfully submitted. There is not yet a dedicated correction/resume workflow for rejected queue entries.
- Active interviews now autosave answers to the workspace/user-scoped browser draft store. The unit test covers draft replacement and queued-submission preservation; this does not prove browser/device durability or encryption.
- Media is saved to IndexedDB before upload, transient failures retry, and successful uploads persist receipts and send a stable idempotency key. A server/API regression proves same-content retries return one asset; real interrupted uploads and mobile recovery are untested.
- Browser questionnaire caches, drafts/submission queues, and new IndexedDB media entries are scoped to workspace and user. Logout clears in-memory respondent state. Legacy global localStorage records are not loaded or synced because their owner is unknown. The service worker no longer handles `/api/` requests and activation removes its prior app cache. These are account-separation safeguards, **not encryption**; same-profile local access and XSS risks remain, and browser/shared-device behavior still needs testing.
- The live WebSocket sends its access token as a negotiated subprotocol, not as a URL query parameter. Disabled/downgraded users are disconnected locally and their authorization is rechecked against the database at least every 15 seconds across workers. Reverse-proxy/header logging and real deployment behavior still need review.
- Landing page and supplied hero image returned HTTP 200 and rendered in the browser.
- Browser smoke check confirmed an edited phone number invalidates a previously verified OTP, and the existing CMRG icon loads.
- Visible branding was restored to the pre-redesign blue `C`/`FC` marks after review; do not replace them with the red PWA icon.

See `SURVEYCTO_COMPARISON.md` for a sourced feature comparison and CMRG-specific additions.
- Backend `python -m compileall` passed during the preceding review. Full authenticated API integration tests, PostgreSQL coverage, and real-device/browser testing remain outstanding.

Re-run the frontend build and tests after each change. Add focused regression tests for any security, sync, validation, or workflow fix.

## Must-close release blockers

1. **Production signing key deployment:** startup rejects keys shorter than 43 characters, low-diversity strings, and published `REPLACE_`/`replace-` placeholders. Configure and protect a unique cryptographically generated key, and verify the actual deployment environment.
2. **Offline respondent-data protection:** queues and new media are now account-scoped, but browser data remains unencrypted and available to scripts/device-profile users. Validate the isolation through browser/device switching tests, address legacy unscoped IndexedDB items through a controlled recovery plan, and define device security/retention. Do not claim encryption without sound key management.
3. **Complete server-side submission validation:** the API validates answer keys/types, static and bounded dynamic required rules, relevance/constraints/calculations/choice filters, fixed repeat counts, repeat shape and media ownership against the immutable questionnaire version pinned to the assignment/submission. Unsupported expressions and dynamic repeat counts fail closed. Calculated answers are required when a calculation is defined. The evaluator is still only a bounded XLSForm subset; establish a compatibility contract and compare representative forms against ODK Collect/Enketo before field use. After publishing a new version, explicitly reassign active work only after queued old-version interviews have synced.
4. **Recoverability:** a Compose backup service now schedules encrypted PostgreSQL-and-media archives with retry, local retention and a last-success health check. An authenticated restore command rejects unsafe archive members and non-empty destinations; a local SQLite database-and-media restore test passed. The scheduler has not run against PostgreSQL, restore is not PostgreSQL-certified, and production still requires scheduled off-site retention, alert delivery, separate backup-key escrow, protected staging sizing/monitoring, and a staged PostgreSQL restore drill with row/media reconciliation. Existing plaintext backup files are still not automatically removed.
5. **Production deployment/security evidence:** configure HTTPS and trusted origins, remove bootstrap secrets after setup, scan application/dependency/container images, test authorization and tenant isolation, and document privacy, retention, incident response, and operational monitoring.

## Product capabilities that need a release decision

- Read `SURVEYCTO_COMPARISON.md` for the source-checked SurveyCTO comparison and the attached anti-fraud enhancement audit. Geofencing now rejects out-of-radius submissions and audits/notifies connected supervisors; it remains one form-level circle. Stale in-area GPS is accepted with a review flag so delayed offline work is not discarded. Selfie check-in, GPS spoof detection, impossible-travel detection, project-specific policies/overrides, and risk-scored incident handling are not implemented.
- Situation Room now receives permission-gated enumerator heartbeats, shows a tenant-scoped live map, marks locations stale after 90 seconds, and summarizes submissions, GPS, uploaded audio and review flags without exposing answers in its operations feed. Automated API/WebSocket regressions cover live delivery, pause behavior, freshness and tenant isolation. Virtual Watch still lacks project filters, assignment progress and risk investigations; real logged-in browser and Android/iOS device behavior remain unverified. Do not describe this as verified live fraud prevention.
- The in-browser and server-side XLSForm evaluators are bounded subsets, not a complete ODK/XForms runtime. Specify a tested compatibility contract and compare representative CMRG forms against ODK Collect/Enketo; reject forms that cannot be represented faithfully.
- The ODK Central endpoints are a proxy bridge, not proven bidirectional/background synchronization. Automatic pulls, attachment transfer, idempotency and conflict recovery require implementation and tests if ODK interoperability is a launch requirement.
- Finish and test offline drafts, queued submission recovery, media upload resumption and shared-device/account switching on real Android and iOS devices. Add an enumerator correction/resume workflow for server-rejected queued interviews; do not resubmit with stale location evidence. The app is a PWA, not a native store application.
- Confirm questionnaire-version rollout procedures; assignment target progress, supervisor correction/resubmission and native mobile distribution still need a launch decision.
- Use paginated submissions and bounded/streamed exports as data volumes grow. The SQLite 10,000-project smoke check is not a PostgreSQL/concurrent fieldwork benchmark; load-test the agreed enumerator, request and media-upload targets.
- Configure real SMS provider credentials/routes and verify expiry, retry limits and abuse protection with a controlled account.

## Suggested Fable execution order

1. Reproduce the app locally; inspect all relevant API, database, PWA and deployment code before editing.
2. Fix the security/reliability blockers above first, with focused automated tests and migrations where needed.
3. Run authenticated API integration tests against disposable SQLite and PostgreSQL environments. Do not use production respondent data for testing.
4. Complete offline/media recovery, representative XLSForm compatibility and the agreed ODK/SMS/device workflows.
5. Add operational deployment, backup/restore and monitoring procedures; execute clean-deployment and load tests in staging.
6. Update `README.md`, `BUILD_VERIFICATION.md` and `CMRG_ACCEPTANCE_CHECKLIST.md` with commands, measured results, remaining limitations and evidence. Do not turn unchecked items into claims.

## Commands

Frontend:

```powershell
cd frontend
npm install
npm test
npm run build
```

Backend, after installing `backend/requirements.txt` in a disposable development environment:

```powershell
cd backend
python -m compileall -q app alembic
python -m pytest -q tests
```

Run the authenticated integration tests, migrations, deployment checks, PostgreSQL load tests and restore drills that you add for the relevant release gates. Never run destructive database resets against a live or shared database.
