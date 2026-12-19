# Changelog

## 2026-12-19

- Payouts: two-person batch approval, immutable paid items, hold/release, per-enumerator bank CSV, masked bank details, admin-audited money events (migration 0028).
- Added client/study/wave/project-wave APIs, finance roster, and a Payouts tab.
- Raw/cleaned exports: formula-safe, metadata-collision-safe, optional `form_version_id` column pinning.
- Tests: backend 224 passing (+22), frontend 77 passing (+6); PostgreSQL 16 migration and concurrency verified.

- Added fixed and expression-driven dynamic repeat rows to Flutter's existing assigned-questionnaire screen, including nested repeats, mixed normal/repeat groups, row add/remove controls, and `repeat-name: [row-map, ...]` answer serialization.
- Added a bounded Dart XLSForm evaluator for `${name}`, current `.`, `position()`, boolean/arithmetic/comparison operators, selection/count/coalescing, numeric/string helpers, and basic date functions. Relevance, required expressions, constraints, calculations, and dynamic choice filters now update as answers change.
- Unsupported expression syntax stays read-only; photo/audio inside repeat rows and full XLSForm/XForm compatibility remain unsupported. Repeat counts are capped at 100.
- Extended the existing backend submission validator to evaluate supported dynamic repeat counts and require the matching number of rows without replacing routes or persistence.
- Verification: `flutter analyze` passed; `flutter test` passed all 79 tests; backend `python -m pytest -q` passed 75 tests and 20 subtests (one upstream deprecation warning). Real instrument/device/staging acceptance remains outstanding.

## Development release-readiness work — 18 November 2026

- Added support for basic CMRG `gps` questionnaire questions with fresh foreground device fixes, per-question coordinates/accuracy/capture-time answers, draft autosave, and required-answer validation. This is not a claim of full ODK `geopoint` support.
- Added explicit foreground GPS capture for Flutter interview submissions, including permission/error states, coordinates, device-reported accuracy, UTC capture time, and server-validated geofence submissions. GPS metadata is part of the encrypted immutable outbox payload; no background tracking or spoofing protection is claimed.
- Added an encrypted native Flutter submission outbox with immutable payloads, stable instance-ID reuse, transactional draft cleanup, connectivity/app-resume foreground retry, per-user serialized sync, visible permanent-error handling, and explicit unchanged retries.
- Added outbox/store/service regressions for account isolation, duplicate and changed payloads, retryable versus needs-attention errors, server acknowledgement cleanup, and retry after supervisor action.
- Verification: Flutter analysis passed, all 45 Flutter tests passed, and Flutter Web release plus Android debug APK builds passed. Physical-device operation, authenticated staging submission, crash/restart recovery, and background delivery remain unverified.
- React PWA account-scoped offline records, questionnaire caches, profile data, and queued media now use passphrase-derived WebCrypto AES-GCM encryption; account-owned legacy data migrates on unlock and ownerless legacy data is surfaced rather than silently attributed.
- Added a `fake-indexeddb` test-only dependency and automated media tests for ciphertext-at-rest, owner separation, wrong-key rejection, uploaded receipt metadata, owned legacy migration, and ownerless legacy-media retention.
- Upgraded Vite to 6.4.6 to address earlier Vite/esbuild advisories and restricted Vite dev/preview servers to loopback. At the time of this 18 November entry, `npm audit` reported four high-severity findings through the Vite → tinyglobby/fdir → picomatch chain; the later 19 November audit is recorded in [BUILD_VERIFICATION.md](./BUILD_VERIFICATION.md).
- Added the npm lockfile and changed the frontend image build to `npm ci`; a clean install followed by the frontend tests and production build passed.
- Verification: frontend suite 37 passed, production build passed, and browser IndexedDB/WebCrypto smoke checks passed for ciphertext storage, round trip, wrong-key rejection, owner isolation, owned legacy media migration, and detection/retention of ownerless legacy media. Physical-device/browser-restart and independent security acceptance remain outstanding.
- Flutter native enumerators now cache their assignment snapshot and opened pinned questionnaire versions in `flutter_secure_storage`; offline fallback is limited to network/timeout failures, and server authorization errors remain fail-closed. Automated tests cover version/user isolation, offline form opening, draft retention after failed submit, and no fallback on HTTP 403.
- Verification: Flutter analysis passed, 25 Flutter tests passed, and Flutter Web release plus Android debug APK builds passed. Offline login after app restart and automatic submission queue/sync are still unimplemented.
- Replaced the isolated encryption probe with per-user encrypted Drift databases for native Flutter assignment snapshots, pinned questionnaire versions, and interview drafts using `sqlite3` 3.9.1/SQLite3MultipleCiphers. Random 256-bit keys are stored separately through `flutter_secure_storage`; existing secure key-value cache entries migrate only after encrypted persistence succeeds, and missing keys for existing databases fail closed.
- Added host-native tests for encrypted bytes, correct-key reopen, wrong/missing-key rejection, account isolation, schema upgrade, and legacy-cache migration. Flutter analysis passed, all 36 tests passed, and Flutter Web release plus Android debug APK builds passed. Android device key lifecycle, encrypted media, and a durable transactional submission outbox remain outstanding.

- Production PostgreSQL configuration now builds SQLAlchemy URLs from separately supplied connection fields, safely handling special characters in database passwords; production startup rejects SQLite.
- Added connection-pool settings and a separate Compose backup runner with startup scheduling, retry delay, encrypted local retention and backup-success health checks.
- Added an isolated restore command that authenticates encrypted archives, rejects unsafe members and non-empty restore targets, and restores database plus uploads.
- Offline interview answers autosave to the account-scoped draft store. Media is persisted locally before upload, uses bounded transient retries and receipts, and sends a stable idempotency key to the server.
- Added server-enforced media idempotency and migration `0010_idempotent_media_uploads`.
- Configured the Vite development server to proxy API and live WebSocket traffic to the local backend.
- Connected the enumerator PWA's permission-gated 15-second GPS heartbeat to a Situation Room dashboard with a 90-second stale threshold, live map, submission feed, GPS/audio metrics and review flags.
- Added supervisor-only, workspace-scoped dashboard data; the operational feed excludes respondent answers.
- Added focused regressions for tenant boundaries, PostgreSQL URL configuration, SQLite database/media restore, scheduled-backup health/retention, offline draft recovery, and media retries.
- Verification: backend 55 passed + 17 subtests; frontend 32 passed; frontend production build, Python compile, fresh SQLite migration through `0010`, and Compose configuration validation passed.
- Docker engine/PostgreSQL, off-site backup, real-device, vulnerability/penetration, and concurrent PostgreSQL load tests remain outstanding.

## v1.4.0 — connected project, questionnaire and assignment workflow
- Added nullable project ownership to questionnaires.
- Added tenant-scoped enumerator assignment records with target counts, status controls and audit events.
- Added APIs to list project questionnaires, create/list/update assignments.
- Added assignment-aware questionnaire visibility for enumerators and server-side submission authorization when a form is actively assigned.
- Connected the project screen to questionnaire assignment and the questionnaire builder to project selection.
- Added additive Alembic migration `0006_project_assignments`; downgrade intentionally preserves assignment data.

# Changelog

## Development hardening — 18 November 2026

- GPS questions now request a fresh high-accuracy device fix and save coordinates with accuracy and capture time; invalid or unavailable fixes cannot be recorded as placeholder answers.
- Queued interviews are retried automatically after account-scoped offline records finish loading when the device is online.
- Added an Upload queue for pending interviews. Permanent 4xx failures remain visible and are not automatically retried; enumerators can create a correction copy while preserving the original and clearing GPS answers.
- Accepted submissions with partial local media cleanup resume cleanup without posting the interview again.
- Interview duration now counts foreground active time, pauses while hidden, and persists with draft autosaves.
- Focused GPS/recovery regressions pass; frontend suite: 32 passed; production Vite build passed.
- Added immutable questionnaire schema snapshots, an administrator publish/version-history interface and version-aware offline submission queues.
- Pinned assignments to the version active when assigned; paused or completed assignments no longer expose/accept forms. Reassignment explicitly moves an assignment to the current version.
- Added additive Alembic migration `0009_immutable_form_versions`; legacy forms, submissions and assignments are backfilled to version 1.
- Closed a duplicate WebSocket-close race during local and cross-worker authorization revocation.
- Full backend test suite: 39/39 passed; backend application, migration and test compilation passed.
- Frontend tests: 21/21 passed; production Vite build passed.
- A disposable legacy SQLite migration drill verified version snapshot creation and submission/assignment linkage. PostgreSQL migration execution remains outstanding.

## v1.3.0 — CMRG public site and project portfolio foundation
- Added responsive CMRG public marketing homepage with matching red/black brand system and in-app sign-in/console entry.
- Added a visual no-code questionnaire builder for common field question types while retaining XLSForm import and advanced JSON schema editing.
- Added tenant-scoped research project registry APIs and Projects workspace screen.
- Added unique project codes, lifecycle statuses, bounded pagination and compound indexes for large project portfolios.
- Added Alembic migration `0005_projects_registry`; tested fresh SQLite migration to head.
- Verified 10,000-row local SQLite project registry insert/page smoke test. This is not a production load-test certification.

# Development changes — 18 November 2026

## 1.2.0 development update

- Added bounded safe XPath/XLSForm expression evaluator and browser-side relevance, constraint, calculation and cascading-choice support.
- Added repeat-group row persistence in interview answers, including nested group/repeat answer structures and minimum repeat counts.
- Expanded XLSForm importer to preserve repeat counts, choice metadata columns and label/hint translations.
- Added IndexedDB offline media queue and sync-time media upload.
- Expanded ODK Central bridge to form details, form XML retrieval, submission CSV export and XML submission forwarding.
- Added Twilio SMS support alongside the existing custom SMS webhook.
- Added enumerator self-service OTP registration UI and password-change endpoint/UI.
- Added team creation and account activation controls, self-service location-sharing consent and administrator tracking controls.
- Added Virtual Watch dashboard, battery reporting where supported, tracking status and additional interview quality flags.
- Added additive Alembic migrations, backup creation/download endpoints, per-IP rate limiting and production secret/CORS checks.
- Added configurable organisation name, colour and logo URL settings.

## Verification

- Backend Python syntax compilation: passed.
- Backend XLSForm importer tests: passed (1 test module).
- Alembic fresh SQLite upgrade: passed.
- Alembic upgrade against a simulated older SQLite schema missing the new tracking column: passed.
- Frontend expression engine: 8/8 Node tests passed.
- JSX/JavaScript syntax transpilation check: passed for App.jsx and new JS modules.
- Route smoke check: passed using temporary test doubles for unavailable JWT/password libraries; actual cryptographic integration was not exercised in this environment.
- Full frontend production build and real dependency-backed API/auth tests were not run because package installation could not reach the package registry.


## v1.2.1 — release-candidate hardening

- Hardened XLSForm expression handling: unsupported relevance and constraint expressions no longer silently pass validation.
- Corrected empty-string versus numeric-zero equality handling.
- Added parent-answer scope for expressions inside repeat rows and normalised absolute data references to question names in the supported subset.
- Repeat groups without a fixed numeric repeat_count now start empty and can be populated by the enumerator; fixed repeat counts are bounded to 100 initial rows.
- Added regression tests for repeat calculations, parent references, path references and unsupported-expression failures.
- Restricted full shared-database backup creation and download to platform/super administrators.
- Added strict boolean validation for user activation and tracking controls.
- Added Pydantic bounds for coordinates, GPS accuracy, battery, form radius, submission duration and identity fields.
- Added a production nginx frontend image, security headers, frontend health check, API health check and Docker Compose production defaults.
- Expanded backend XLSForm malformed-group regression coverage.

This is a release-candidate hardening update, not a production certification. Full XForms parity, real ODK/SMS provider tests, production frontend build, device testing, load testing, security assessment and restore drills remain required.
- Added an Alembic migration for submission review columns on pre-existing databases.
- Cached previously downloaded questionnaire definitions for offline reopening, retained the interview start time across drafts, and stopped offline time from inflating interview-duration fraud flags.
- Added an upload receipt to the IndexedDB media queue so a media file already uploaded during a failed submission retry is not uploaded again.
- Added a client-side sync lock to prevent multiple automatic sync loops from sending the same queue concurrently.
- Added Pydantic request-schema tests for GPS, battery, geofence and submission-duration bounds.
- Closed a critical workspace-enrolment gap: public workspace creation is disabled by default, the platform-owner account requires a separate bootstrap token, existing workspaces cannot be joined through public workspace signup, and enumerator self-registration requires both phone OTP and an administrator-generated invitation code.

## v1.4.0 verification notes
- Added authenticated AES-256-GCM encrypted database-plus-media backup archives, protected temporary staging configuration and a decryption CLI.
- Production startup now requires a valid backup encryption key and protected backup staging path; plaintext legacy backup filenames are rejected by the download endpoint.
- Added regression coverage for platform-admin-only backup access, encryption-key failures, tamper detection, SQLite snapshot integrity and media inclusion.
- Added immediate live-socket revocation when a supervisor is deactivated or downgraded.
- Added periodic database authorization checks so sockets on other API workers also close after account deactivation or supervisor-role removal.
- Added additive user token-version migration so password changes revoke prior HTTP and WebSocket sessions while preserving the current browser session.
- Added persistent per-phone OTP resend cooldown and serialized verification/registration challenge access.
- Added server-side evaluation for a bounded set of dynamic XLSForm relevance, constraints, calculations and choice filters; unsupported expressions fail closed.
- Preserved and evaluated dynamic XLSForm required rules in the browser and server; unsupported required expressions fail closed.
- Required calculated answers to be present and match the server evaluation; unsupported dynamic repeat counts fail closed.
- Corrected case-insensitive XLSForm false truth values and adjacent-reference subtraction in both expression evaluators.
- Full backend test suite: 39/39 passed; backend compilation passed.
- Frontend tests: 21/21 passed and the production Vite build passed after the latest frontend changes.
- Disposable SQLite migration checks passed through `0009_immutable_form_versions`, including a legacy-data backfill drill.
- PostgreSQL backup/restore, scheduled off-site retention, key escrow, production restore drills, load/security testing and real-device testing remain outstanding.
