# CMRG Data Collect — Development and readiness status

Updated: 2026-11-20

## Current Railway deployment status

The dated sections below record earlier implementation increments and may
describe behavior that has since changed. The current signup path promotes the
first registrant to owner, accepts an enumerator workspace code without SMTP,
and otherwise queues the request for administrator approval. Railway uses
startup PostgreSQL migrations and persistent generated secrets on `/data`;
deployment still requires a linked PostgreSQL service, mounted volume, and
domain. See [RAILWAY_DEPLOYMENT.md](./RAILWAY_DEPLOYMENT.md) for setup and
remaining release gates. This work has not been deployed or certified for
production.

## CMRG Ltd brand, field guides, and data-backed coverage — 20 November 2026

- Applied the CMRG Ltd (`RC37852`) coral/black/white identity across the
  Flutter field app and React Situation Room, including vector logos,
  light/dark mode controls, and a lightweight native/web data-matrix animation.
- Added role-oriented mobile and web field guides. The mobile app uses native
  animation only; no video is bundled in its APK. The React site can stream
  optional promotional clips on demand when approved media is configured.
  `/install` provides Android APK and iOS Add to Home Screen guidance; there is
  no separate native desktop or iOS App Store build.
- Replaced the Situation Room's decorative coverage globe with counts from
  its server-returned project, GPS-location, and GPS-tagged submission data.
  Enumerator position visibility still depends on explicit location sharing,
  permissions, and connectivity; it is not guaranteed after app termination.
- Flutter automated verification: `flutter analyze` passed and **116 tests
  passed**. Backend **177 tests passed** and React **65 tests passed** in the
  preceding full-suite run. The React production bundle built, with Vite's
  existing large-chunk advisory. These are local automated checks, not a
  deployment or authenticated field-work acceptance test.
- Built the signed universal Android APK and copied it to
  `C:\Users\acer\Desktop\CMRG_Data_Collect.apk` (**98,952,038 bytes**,
  SHA-256
  `6F961F49116F5D9EC6E322BA270AB7FF2B9727C9DA78574571FAE4725B7DDC38`).
  It contains `armeabi-v7a`, `arm64-v8a`, and `x86_64`; manifest minSdk is 24
  and targetSdk is 34. v1/v2/v3 signature checks passed. The local
  self-signed certificate is not production-key approval, and no physical
  device installation was performed. The existing Wi-Fi installer page and
  APK endpoint both returned HTTP 200 and serve the same hash on the current
  office LAN (`http://192.168.0.149:8080/install.html`); that private IP is
  network-specific and may change.
- Local browser checks confirmed the responsive sign-in, persisted light/dark
  appearance after reload, and the Android/iOS `/install` instructions. The
  unauthenticated Vite preview had no API service, so release discovery
  returned HTTP 500; authenticated Situation Room operations were not
  verified in that preview.
- Still not production-ready: Railway/PostgreSQL startup and migration
  acceptance, real authenticated cross-platform workflow, media uploads,
  concurrent fieldwork/load, backup/restore, Android/iOS device acceptance,
  and independent security/privacy review remain required. Do not treat
  automated test counts or a release APK as certification.

## PostgreSQL deployment separation — 20 November 2026

- Production API import no longer creates tables, runs legacy compatibility
  DDL, or inserts the CMRG workspace. The legacy schema bootstrap remains
  limited to non-production local development. First administrator bootstrap
  or a verified access request creates the organization through the existing
  request transaction.
- The backend image now starts Uvicorn only. Generic local Compose has a
  one-shot migration job before API startup. Alembic accepts
  `MIGRATION_DATABASE_URL` independently from the runtime `DATABASE_URL`.
- Added `docker-compose.external-postgres.yml`, which does not launch a
  database and separates the migration and application database URLs. Added
  `.env.external-postgres.example` as a secret-free template. It explicitly
  leaves optional ODK/SMS blank and country restrictions inactive. No domain,
  database credential, proxy address, or production secret was invented.
- Automated verification: startup/migration/config/email tests **16 passed,
  16 subtests**; migration URL test migrated a disposable SQLite database
  through `0020_staff_invitations`; production import test confirmed the API
  imports without connecting to a PostgreSQL endpoint; external Compose
  `config --quiet` passed without starting services.
- Full backend suite: **155 passed, 49 subtests passed**. Focused results
  include fieldwork/geofence/invitation **69 passed, 8 subtests**, country
  access API **9 passed**, and production-config/migration/email **16 passed,
  20 subtests**. One upstream Starlette/AnyIO deprecation warning remains.
- Frontend **59 passed** and production bundle built (existing >500 kB chunk
  warning); Flutter **97 passed**. These are local automated results only.
- PostgreSQL grants, fresh/upgrade migration, rollback, restore, live email,
  authenticated browser, physical devices, monitoring, privacy/security signoff
  and concurrent fieldwork remain unverified. No staging/production services
  or databases were started or changed.

## Controlled staff access — 20 November 2026

- Before this increment, applicant email verification and administrator
  approval APIs and user role/status APIs existed, but their access-request
  review and staff-management screens were not mounted in the application.
  Email-domain membership was not used as authorization.
- Mounted the access-request review and staff directory screens. An authorized
  administrator can now invite one person at a time with an assigned role,
  resend or revoke an invitation, change a user's role, and deactivate or
  reactivate an account. Deactivation preserves submissions and audit history.
- Invitations expire after seven days, store only a token hash, and are
  single-use. The recipient verifies the invited address and sets their own
  password. Legacy direct account creation through `POST /api/admin/users` is
  closed; the endpoint returns HTTP 410 and directs administrators to the
  verified invitation flow.
- Company email addresses do not confer access. Uninvited applicants must
  complete email verification and receive administrator approval; enumerators
  may use personal email providers. The optional staff address list supplied
  for reference was not imported, used to create accounts, or emailed.
- The additive Alembic migration is `0020_staff_invitations`. The complete
  migration chain reached this revision on a disposable SQLite database and
  created the invitation table. No existing or production database was
  migrated.
- Verification: the access, invitation, geofence, and account-lifecycle test
  module passed (**69 tests, 8 subtests**). Invitation delivery failure is
  mocked; SMTP credentials, real delivery, PostgreSQL migration, authenticated
  browser workflow, deployment, and physical-device acceptance remain
  unverified. One upstream Starlette/AnyIO deprecation warning remains.

## Internal company platform and no-payment-access policy — 20 November 2026

- Confirmed there are no Paystack, Flutterwave, Stripe, checkout, or other
  payment integrations in the backend/frontend source.
- Removed plan-based form publishing and monthly submission checks that could
  return HTTP 402. The user profile no longer exposes the legacy plan label,
  the settings page no longer displays it, and new organization records use an
  `internal` model default. The existing database column remains for schema
  compatibility; no database migration or deletion was performed.
- Authentication, account approval, roles, project permissions, and security
  checks remain in force; these are not payment conditions.
- Added
  [COMPANY_PLATFORM_HANDOVER_POLICY.md](./COMPANY_PLATFORM_HANDOVER_POLICY.md)
  covering CMRG account ownership, SimeonJrStudios recognition, optional
  support terms, estimated operating costs, and the 10,000+ project objective.
  Updated the scope, hosting-cost comparison, and handover-readiness report.
- Regression tests prove a legacy Starter workspace can publish a questionnaire
  above five active forms and accept its 1,001st monthly submission; the user
  profile omits the tier.
- Verification: fieldwork/backend regression file **62 passed, 8 subtests
  passed**; frontend **59 passed** and production build passed. Vite still warns
  that the largest JavaScript chunk exceeds 500 kB.
- The 10,000+ project and concurrent-fieldwork objective remains unverified.
  PostgreSQL load tests, dedicated media storage, off-site backup replication,
  and production deployment remain outstanding. No service was purchased or
  activated.

## Research analytics and reporting increment — 20 November 2026

- Backend full suite: **119 passed, 44 subtests passed**. One upstream
  Starlette/AnyIO deprecation warning remains.
- React: **59 tests passed** and production Vite build passed. Vite warns that
  the main JavaScript chunk exceeds 500 kB; production bundle splitting or
  performance acceptance has not been completed.
- A new API workflow test stores synthetic survey answers through
  `POST /api/submissions`, then compares frequency, cross-tab and numeric
  aggregates with the persisted SQLite test records. It does not substitute for
  PostgreSQL staging or authenticated browser acceptance.
- The Analysis Centre now offers version/project/review/date-scoped frequency
  bars/pie/doughnut, cross-tab grouped/stacked charts and pivot tables,
  numeric summaries/histograms, privacy-binned numeric scatter plots, and
  privacy-binned geographic maps, and aggregate PDF/CSV reports. Project fieldwork charts use API-returned
  submission, review, quality-flag and enumerator-target aggregates.
- Geographic analysis uses 0.1-degree aggregate grid cells, suppresses cohorts
  below 20 located submissions, and suppresses individual cells below five.
  A synthetic API-workflow test verifies real submitted coordinates are binned
  and counted against the stored submissions.
- Recharts, jsPDF and jsPDF-AutoTable are integrated at the previously
  reviewed MIT-licensed versions. Existing raw submission CSV/XLSX/JSON and
  GeoJSON exports remain separate from the new aggregate analysis reports.
- Not delivered in this increment: aggregate XLSX reports, a custom report
  builder, broad statistics/free-text analysis, administrative choropleths,
  PostgreSQL performance/permission acceptance, or a full authenticated UI
  workflow. Scatter cohorts below 20 and cells below five are suppressed.
- No production database, migration, deployment, Docker service, respondent
  record, or external provider was used.

## Previously verified comprehensive state — 20 November 2026

- Backend full suite at that milestone: **116 passed, 44 subtests passed**.
- React at that milestone: **53 tests passed** and production Vite build passed.
- npm audit: **0 vulnerabilities** across 121 lock-graph dependencies.
- Flutter: **97 tests passed**, `flutter analyze` passed, and debug APK built
  successfully.
- `python -m pip check`: no broken requirements.
- New security regressions were added: project enumerator/team directories now
  expose only project membership/assignment identities, and every ODK
  Central health/list/detail/XML/submission route is restricted to platform
  or super administrators rather than workspace organization administrators.
  Shared ODK credentials are not exposed through organization-admin routes.
- Submission-linked media writes now allow only the owning enumerator or a
  project-member supervisor; data analysts and unrelated staff receive 403/404.
  Production startup validates `ODK_CENTRAL_URL` as HTTPS without credentials,
  query strings or fragments. Runtime TLS/secret delivery still requires the
  actual staging environment and is not claimed verified.
- Isolated staging Compose configuration is validated statically. No Docker
  service or database was started and no existing environment/credential was
  changed.
- No Android or iOS physical device was available. Actual map download,
  airplane-mode reopen, physical GPS capture, app restart, internet reconnection,
  and device synchronization remain deliberately unexecuted.

## Interview timing and activity evidence — 20 November 2026

- Flutter now tracks explicit interview pause/resume and app-background/resume
  events, records first answer activity per question path without recording the
  answer value, checkpoints elapsed foreground-active time every 30 seconds,
  and restores saved interviews in a paused state. The encrypted draft and
  immutable submission outbox preserve stable event IDs and device timestamps.
- The FastAPI submission model and additive migration
  `0018_submission_timing_evidence` retain device start, finish and submit
  times, elapsed and active durations, pause count, and reported event details.
  `submitted_at` remains the separate server-side receipt timestamp. Situation
  Room and authorized submission CSV/XLSX/JSON exports now expose those fields;
  submission export audit logging and existing project scoping are preserved.
- Timestamp-order, active-versus-elapsed, and pause-count inconsistencies are
  review flags only. Client timestamps are self-reported; delayed offline sync
  is not treated as misconduct. The timeline is currently stored as a
  submission-time snapshot, not an independently tamper-evident server event
  ledger, and active events are not streamed to supervisors before submission.
- The timing clock, pause/resume transitions, draft/outbox persistence, request
  serialization, schema validation, API persistence, Situation Room payload,
  and exports have automated tests. Fresh disposable SQLite migration through
  `0018_submission_timing_evidence` passed; PostgreSQL staging remains unrun.
- Missing from this increment: project-specific expected interview durations,
  a live active-interview timeline, server receipt timestamps for each event,
  device-clock spoof detection, a trustworthy activity/fraud score, and
  authenticated browser acceptance. A force-stop may lose activity since the
  last lifecycle/checkpoint write; only physical Android acceptance can
  quantify this behavior.

## Offline map and GPS verification — 2026-11-20

- Saved Flutter native map regions now retain the enumerator ID plus de-duplicated
  project and assignment IDs in their local metadata. GPS queue rows already
  retain authenticated user ID and assignment ID; the server derives the
  project and verifies the assignment belongs to that enumerator.
- Flutter targeted offline map/location tests passed (13 tests), including
  encrypted queue close/reopen, duplicate client-ID rejection, failed live
  capture persistence, batch sync, duplicate receipt handling and failed-sync
  retry retention. Full Flutter suite passed (92 tests); `flutter analyze`
  found no issues.
- Actual device verification remains unimplemented: `flutter devices` found
  Windows, Chrome and Edge only. No Android or iOS physical device was
  connected, so approved-area download, airplane-mode reopening, physical GPS
  capture, process/device restart, reconnection sync and real duplicate
  retry behavior are not claimed.
- No replacement map or GPS engine was added, no large map dataset was
  downloaded, and no paid/external service was deployed.

## Project authorization, proxy rate limiting and SMTP handover — 2026-11-20

- Full backend suite: **114 passed, 41 subtests passed**, with one upstream
  Starlette/AnyIO deprecation warning.
- Project-boundary JSON and GeoJSON reads now require project membership or an
  active enumerator assignment. Supervisors see only member-project forms,
  drafts, submissions, exports, analysis, boundaries, incidents, identity
  reviews, location trails and Situation Room summaries. Enumerators see only
  actively assigned, pinned questionnaire versions. Organization-wide manager,
  analyst and administrator access remains explicit.
- Corrected supervisor submission scoping so an assigned submission is
  authorized by its assignment's project, not by a possibly different form
  project. Project-filtered exports and map interviews use assignment
  attribution where available.
- Situation Room HTTP and live WebSocket data now use the supervisor's project
  memberships and assignment IDs. Incident create/list/update, questionnaire
  review, codebook/version reads, and identity verification listing/review use
  the same project boundary. No schema or database migration was added.
- Rate-limit client identification now ignores forwarding headers from direct
  or untrusted peers. Only `X-Forwarded-For` received from explicit
  `TRUSTED_PROXY_IPS` CIDRs is considered; the trusted chain is traversed from
  the nearest hop, malformed chains fall back to the immediate peer, and
  unrestricted `/0` ranges are rejected. Compose passes the proxy setting
  explicitly, and managed Uvicorn launches disable automatic proxy rewriting.
- The generic SMTP settings were inspected by variable/reference only; no
  `.env` credential value was read or changed. `SMTP_HOST=localhost` inside
  the API container points back to that container, not the host or a separate
  relay. The runbook now documents using an in-network relay service name or
  an explicitly authorized host gateway, preserving STARTTLS/certificate
  checks, and keeping credentials in the existing secrets process.
- Targeted authorization and rate-limit regression tests passed (10 tests,
  3 subtests). Full backend suite, Compose static validation and SMTP runtime
  delivery remain to be verified for this increment. Rate limiting is still
  in-memory per process; multi-worker deployments require a shared gateway or
  store. No Docker service, database, migration, production setting, or
  production credential was touched.

## Staging handover review — 2026-11-19

- Pinned the isolated staging PostgreSQL candidate to PostgreSQL **16.16 /
  Alpine 3.24**, exact OCI digest
  `sha256:1d5b02d3a9941fbd52437db4107f8c52d6297dac553ca1e5c299ebb3756b4857`.
  This is a reproducible candidate, not an approved CMRG image; approval is
  required before first pull. Current migrations do not require PostGIS.
- Separated the database bootstrap superuser from the API/backup database
  owner. The application role is initialized as `NOSUPERUSER`, with no
  database/role creation or replication privileges. A first-use init SQL file
  creates the dedicated staging database; it applies only to a new empty,
  run-specific PostgreSQL volume.
- Added an opt-in Mailpit Compose overlay pinned to version 1.34.0 and an OCI
  digest. It requires STARTTLS, confines SMTP to the isolated Docker network,
  exposes only its unauthenticated message UI on loopback, and trusts a
  deployment-specific test certificate only in the staging API. The overlay
  and PostgreSQL candidate both require CMRG approval.
- Added backend/frontend `.dockerignore` rules to keep environment files,
  secrets, local databases, uploads/backups and build artifacts out of build
  contexts; no image build was performed to runtime-test these exclusions.
- Updated the deployment/migration runbooks and acceptance register with exact
  image identity, host/Docker isolation, non-superuser role checks, SMTP
  certificate setup, migration history/unknown existing revision, startup DDL
  warning, backup/restore role commands, and a role-based acceptance report.
- The earlier HIGH supervisor-media finding was fixed in the preceding
  increment. Project-boundary and wider project-scoped read findings plus
  trusted-proxy rate-limit handling were addressed in the 20 November
  remediation above. SMTP reachability remains deployment-specific and must be
  verified by an authorized operator; existing environment files and
  credentials were not changed.
- Residual reproducibility issue: the backend/frontend Docker build stages
  still use mutable base-image tags (`python:3.12-slim`, `node:22-alpine`,
  `nginx:1.27-alpine`); pin/approve their digests in a separate release-image
  review. The new isolated config does not reuse `.env.staging` or production
  secrets.
- **Not executed:** Docker service/image start, database creation/connection,
  migrations, SMTP delivery, backup/restore, authenticated staging browser/
  device workflow, or CMRG UAT. Base and Mailpit-overlay Compose syntax/
  interpolation have been revalidated locally; this is not staging verification
  or a production-readiness claim.

## Isolated PostgreSQL staging preparation — current status

- Added `docker-compose.staging.isolated.yml` and a placeholder-only environment
  template. It uses unique per-run container, network and volume names, an
  internal Docker network, a private PostgreSQL/API, and a loopback-only web
  port. Application services are opt-in behind a Compose profile, and the API
  command does not automatically run Alembic.
- The staging target is now pinned to the PostgreSQL 16.16/Alpine 3.24 OCI
  digest recorded in the handover review above. It remains a CMRG-approval
  candidate, and current schema/migrations do not require PostGIS.
- Updated the deployment and migration runbooks and acceptance checklist for
  migration head `0017_project_memberships`, synthetic workflow coverage,
  backup/restore, rollback, and the explicit authorization boundary.
- `docker compose ... config --quiet` passed using only the placeholder example;
  no service was started. Focused API workflow tests passed (**6 passed**, one
  upstream Starlette/AnyIO deprecation warning); Flutter offline sync tests
  passed (**6**) and the cached-offline interview recovery test passed (**1**).
- No PostgreSQL connection, database creation, migration, backup/restore, or
  production data access occurred. The inspected shared Docker host is not an
  approved staging target; CMRG must provide a dedicated authorized host/engine
  and firewall isolation before deployment. An optional private Mailpit overlay
  now covers synthetic verification/reset emails; a CMRG-approved private relay
  is an alternative only with explicit constrained routing.
- **Still unverified:** PostgreSQL migration/DDL compatibility, populated-data
  preservation, authenticated staging/browser workflow, backup restore,
  physical-device offline synchronization, and CMRG UAT. This is staging
  preparation, not staging verification or production readiness.

## Verified checkpoint — 19 November 2026

**Checkpoint rule:** completed questionnaire, security, identity-foundation, and source/build work is no longer a standing implementation queue. It is reopened only for a regression or an evidence-backed CMRG acceptance failure.

**This checkpoint is complete and should not be reopened unless a regression or a real CMRG acceptance failure is found.**

- **Questionnaire runtime:** Flutter repeat/nested repeat support, source-order preservation, supported expressions, dynamic repeat bounds, and fail-closed unsupported constructs are implemented and verified.
- **React runtime:** 53 tests pass and the Vite production build passes after the questionnaire-authoring increment.
- **Backend:** full suite **101 passed, 38 subtests**, including questionnaire schema, XLSForm import/export, lifecycle, version integrity, and assignment pinning regressions.
- **Flutter:** 86 tests pass with clean `flutter analyze`; Flutter Web release and Android debug APK builds both pass for the current increment.
- **Identity capture:** Human-review selfie foundation, encrypted native outbox, stable upload keys, SHA-256 receipts, assignment/tenant scoping, and supervisor review are implemented. This is not liveness, facial matching, or identity proof.
- **Readiness calculation:** Do not increase a production-readiness percentage from passing host tests or builds. The next milestone is evidence in CMRG infrastructure and on CMRG devices, not another source-only feature increment.

## Questionnaire studio gaps — latest verified implementation increment

- Flutter's existing project questionnaire studio now visually represents parent/child sections, nested groups and repeats, repeat counts, localized labels, and per-choice translations. Its regression verifies the serialized nested schema, repeat-count bounds, translated choice metadata, and the unchanged project assignment workflow. No competing questionnaire model or database migration was introduced.
- React now exposes translated-choice authoring using the canonical stored-value/language/label representation. The same form-schema fixture exercises nested groups/repeats, multilingual content, relevance, constraints, calculations, and shared-expression rejection across backend, React, and Flutter tests.
- Cross-runtime expression conformance now rejects `/` and `%` in Flutter, matching the React/FastAPI subset; `div` and `mod` remain the supported operators. This is bounded expression parity, not a single shared execution engine or full XPath/XLSForm support.
- Independent XLSForm check: an isolated temporary install of `pyxform==4.5.0` converted the exported complex synthetic fixture to XForm (4,887 bytes) with validation disabled. It emitted language-column/machine-readable-language warnings. Java was unavailable, so pyxform's ODK/Java XForm validation did not run. The temporary package install did not change application dependencies; no representative CMRG workbook was available.
- Latest complete test/build evidence: backend **101 passed, 38 subtests** (one upstream Starlette/AnyIO deprecation warning); React **53 passed** and Vite production build passed; Flutter **86 passed**, `flutter analyze` reported no issues, and Flutter Web release plus Android debug APK builds passed.
- Existing drafts, review/approval, immutable published versions, and assignment version pins remain on their existing paths. No PostgreSQL migration or production data was touched.
- Still required: independent Java/ODK validation, approved representative CMRG XLSForms, PostgreSQL staging, browser and physical-device workflows, and CMRG UAT. This increment is not a production-readiness declaration.

## Researcher questionnaire studio — implementation increment

- The separate `researcher` workspace role can be assigned only through an authorized staff invitation or administrator-reviewed access request. Researchers can see a minimal project picker and only their own questionnaire drafts; questionnaire approval/publication, project management, submission review, Situation Room monitoring, and administrator routes remain outside that role.
- `POST /api/questionnaires/ai-generate` accepts bounded research briefs and validates every returned schema with the same questionnaire validator used by the authoring lifecycle. With no key it uses a deterministic local template generator and makes no network request. Workspace presets support Google AI Studio (Gemini), Groq, OpenAI and custom OpenAI-compatible endpoints; custom endpoint changes are workspace-owner-only. Configured-provider failures are reported rather than silently replaced by local output.
- The React Survey Design Studio can load generated schemas into the visual editor, preview them, create/edit drafts, import the supported XLSForm/Excel/CSV subset, attach drafts to workspace projects, and submit authored drafts for independent approval. Import remains a supported-subset importer, not a universal questionnaire-format converter; generated content still requires researcher review.
- Optional `GEMINI_API_KEY`, `GROQ_API_KEY`, and `OPENAI_API_KEY` environment defaults are documented in `.env.example`. Workspace keys are Fernet-encrypted in the persistent `DATA_DIR/questionnaire-ai-vault` directory, stored with restrictive file permissions, masked in API responses, and never returned to the browser. The researcher can configure provider presets and test a saved connection; only workspace owners can set a custom endpoint. Research briefs are sent externally only when a provider key is set; never include respondent personal data in a generation brief.
- Verification for the initial studio increment: backend **193 tests passed**; React **71 tests passed**; Vite production build passed with the existing large-chunk advisory. Provider-plugin verification is recorded by the current task's test run. This is source-level verification only, not authenticated production deployment, provider billing/availability testing, or CMRG acceptance.

## Researcher AI provider plugin — follow-on increment

- The Researcher Studio now supports Google AI Studio (Gemini), Groq, OpenAI and custom OpenAI-compatible endpoints, with the original no-key local generator preserved. Workspace keys are encrypted in `DATA_DIR/questionnaire-ai-vault`; API responses contain only a fixed mask and configuration status. Environment defaults remain available for Gemini, Groq and OpenAI.
- Researchers can configure the built-in provider presets and test saved connections. Workspace owners alone can save custom endpoints; HTTP is limited to loopback/private-network services for local LLMs, while public endpoints require HTTPS. A custom endpoint URL is not returned to non-owner users.
- Verification: backend **203 tests passed**, including provider routing, encrypted-at-rest/org-scoped vault behavior, key masking, custom endpoint permissions, and researcher isolation; React **71 tests passed** and Vite production build passed with the existing large-chunk advisory. Live provider connectivity and billing were not tested.

## Project and fieldwork management — latest implementation increment

- React project screens now create, edit name/description/client details/objectives/dates, change project status, manage supervisor/enumerator membership, and display project activity and fieldwork progress. The assignment UI selects only published forms that are unlinked or already attached to the selected project; it can edit targets/deadlines and pause, activate, or complete assignments.
- Client name, client organization and contact are project metadata, not a normalized client record. Projects are relationally scoped to their owning organization. Supervisor assignment is project membership, not a separate per-assignment supervisor field. Enumerator profiles reuse the existing user record and its unique database ID, email, phone, role and active status; there is no separate human-readable enumerator code.
- New assignments pin the published `FormVersion`; reactivation preserves the existing pin. Submissions store nullable `assignment_id`; project attribution is derived from that assignment, falling back to the form's project for unassigned/legacy rows, and is returned by both submit and list APIs. Assignment ownership, organization, pinned form/version and active status are checked before accepting enumerator submissions.
- Project-scoped access now also applies to the submission-review mutation, closing the gap where a supervisor could review an out-of-project submission in the same organization. Enumerator project-list responses redact client contact details. Dashboard totals come from stored assignments/submissions and server-received location records; pending counts are target-based estimates, not actual interview records.
- A workflow-level FastAPI regression now creates a project, edits it, adds an enumerator and supervisor, creates a draft questionnaire, submits it for independent approval, publishes it, assigns the pinned version, submits as the enumerator, reviews as the supervisor, checks project progress, and marks the assignment complete. Test clients use in-process role overrides; this is not authenticated staging or real-device acceptance.
- Additive Alembic revision `0017_project_memberships` introduces project memberships and nullable submission-to-assignment attribution. Historical submissions remain unlinked; no speculative backfill or destructive operation was performed. Fresh SQLite upgrade through revision 0017 passed. PostgreSQL staging has not been run.
- Verification: backend **105 passed, 38 subtests passed** (one upstream Starlette/AnyIO deprecation warning); React **53 passed** and Vite production build passed; Flutter **87 passed** and `flutter analyze` passed with no issues; Android debug APK build passed.
- Remaining acceptance: relational client records/domain identifiers if CMRG requires them; PostgreSQL staging and migration/rollback rehearsal; real authenticated multi-role staging; browser and physical-device acceptance; offline restart/media/sync recovery; and CMRG UAT. This is not production approval.

## Current release posture

**Development build only — not approved for live respondent data or production handover.**

The existing React PWA remains the manager/supervisor browser application, and Flutter remains the primary enumerator mobile application. FastAPI and PostgreSQL remain the shared backend and source of truth. The iOS project is scaffolded but has not been built or device-tested.

## Open-source integration review — 19 November 2026

- **Decision:** Preserve React, FastAPI, PostgreSQL, Flutter, CMRG project/assignment authorization, and the Situation Room. ODK is the first compatibility reference to evaluate, not an approved second production platform. No ODK, KoboToolbox, Survey Solutions, monitoring, or S3 service was installed or deployed.
- **Evidence:** Official documentation and repository licences were reviewed for ODK Central/Collect, KoboToolbox/KoboCollect, World Bank Survey Solutions, PostgreSQL/pgAdmin, Grafana OSS, Uptime Kuma, SeaweedFS, and MinIO. Details, terms, source links, cost boundaries, and a safe PoC plan are in [OPEN_SOURCE_INTEGRATION_PROPOSAL.md](./OPEN_SOURCE_INTEGRATION_PROPOSAL.md) and [OPEN_SOURCE_CANDIDATES.md](./OPEN_SOURCE_CANDIDATES.md).
- **Existing integration boundary:** The `/api/integrations/odk/...` routes in `backend/app/main.py` are admin-only proxies to a configured external ODK Central instance. They are not a CMRG OpenRosa endpoint or assignment-aware bidirectional sync. Do not expose Central admin credentials to field devices.
- **Preserved implementation:** Native Flutter already stores assignments, pinned questionnaire versions, drafts, and finalized submissions in encrypted per-user Drift/SQLite3MultipleCiphers storage with a transactional outbox. This should not be rebuilt. Physical-device key lifecycle, restart/recovery, media, and real field acceptance remain unverified; Flutter Web interview persistence remains disabled.
- **Importer defect addressed:** `backend/app/xlsform.py` previously mapped unknown XLSForm question types to `text`. It now rejects unsupported question types in XLSForm `survey` sheets with the type, question name, and source row. This is fail-closed behavior, not support for those types. `backend/tests/test_xlsform.py`: **5 passed**; the import API regression in `test_geofence_verification.py`: **1 passed, 44 deselected**, confirming HTTP 422 and diagnostic detail.
- **Storage/monitoring:** Existing Compose uses PostgreSQL 16 and named volumes for uploaded media and encrypted backup artifacts; it does not include S3-compatible storage, Grafana, or Uptime Kuma. These remain deferred until PostgreSQL staging, real restore, storage/retention needs, alert ownership, and SLOs are established.
- **Not verified:** No representative CMRG XLS/XLSX fixture was present; no platform compatibility PoC, alternative platform deployment, authenticated API integration, actual PostgreSQL staging, backup restore, or physical-device field workflow was performed. No production data was used.
- **Next acceptance steps:** Safely inventory existing Docker workloads before starting isolated staging; execute migrations and connectivity against a disposable PostgreSQL database; execute and reconcile a backup restore; obtain approved representative instruments and synthetic test identities; test the existing CMRG Flutter field app on physical Android devices and compare form coverage with official ODK/XForms documentation. Do not install ODK Collect/Central unless a concrete unresolved gap and separate approval justify it. Verify assignment, media, GPS, submission, review, export, and Situation Room behavior. Keep SurveyCTO until a CMRG pilot and formal organizational acceptance pass.

## Open-source fieldwork integration follow-up — 19 November 2026

- **Offline map direction:** The current client remains on `maplibre_gl 0.28.0`, with bounded native viewport downloads. The newer [MapLibre Flutter v0.4.0](https://github.com/maplibre/flutter-maplibre/releases/tag/v0.4.0) is a promising PMTiles/MBTiles/offline-map evaluation candidate, not an adopted dependency; it is a substantial native/API migration with Android API 24, iOS 15, and macOS 14.3 minimums. No map data was downloaded or packaged.
- **Nigeria map data:** Geofabrik supplies regional OpenStreetMap PBF extracts, generally updated daily. The source data is ODbL; CMRG legal approval is required for derived/distributed packages, attribution, and applicable share-alike obligations. The current OpenFreeMap public download limits do not establish a Nigeria/state package solution. Nigeria/state/approved-survey-area bundles, their style assets, update cadence, hashes, storage and offline completeness remain unimplemented.
- **Saved-map safety:** New offline-map metadata records the download start date and a SHA-256 fingerprint of the style URL (not the URL or any token). The saved-area list flags unknown dates and changed styles; matching style fingerprints do not verify whether underlying map data has been updated. Focused policy tests pass; no native map package or airplane-mode test was run.
- **GPS and synchronization:** The existing opt-in Geolocator stream, Android foreground notification, iOS background declarations, pause action, encrypted Drift location queue, and assignment-linked FastAPI sync path are preserved. Queue/network tests and the backend idempotency test pass, but OS background behavior, GPS quality, battery use, and Situation Room delivery are not device/staging accepted. App-killed continuous tracking is not guaranteed.
- **Candidate decisions:** Keep the existing encrypted Drift/outbox rather than introduce PowerSync without licensing, hosting, authorization-filter, and PostgreSQL WAL/replication review. GraphHopper/Valhalla are routing-engine candidates only; no offline route graph or routing service exists. LiveKit remains optional online communications and is not installed. Transistorsoft background geolocation is commercially licensed and is not selected without paid-service approval.
- **Dependency evidence:** [DEPENDENCY_SBOM.cdx.json](./DEPENDENCY_SBOM.cdx.json) is a reproducible manifest-based CycloneDX inventory (303 components: 122 npm including the frontend root, 153 hosted Dart, 18 direct Python, 6 Docker references, and 4 app/SDK roots). It is not a release-binary SBOM: Python transitive dependencies are not locked, and Dart/native and container-layer license/vulnerability coverage is incomplete. Lock-provided checksums are recorded where available but package bytes were not independently rehashed. `npm audit` reported zero advisories for the current frontend lock graph; `pip-audit` is unavailable and no Dart/container scanner was run. Existing caches were measured but not copied or refreshed: frontend `node_modules` 69.7 MB, Flutter `.dart_tool` 371.3 MB, shared user Pub cache 830.6 MB, and shared pip cache 6.2 MB. No clean-machine offline install/build was verified.
- **No service or infrastructure changes:** No new runtime package was added, no map extract or routing graph was downloaded, no service/container was started, and no existing database was contacted.

## Flutter-first and cross-platform architecture decision — 19 November 2026

**Recommendation:** Preserve the hybrid architecture for now: Flutter is the primary enumerator application for Android and the intended shared iOS client; React remains the existing manager/supervisor/admin web console and Situation Room. Keep FastAPI authorization/business logic and PostgreSQL as the only data source. Do not replace React or migrate data/routes at this stage.

The recommendation from Fiverr developer Muhammad Zain that Flutter can share Android, iOS, and Web code is included in the assessment. Flutter Web currently offers potential code reuse, but no verified dashboard parity or maintenance-cost reduction. Its interview persistence is disabled, and a successful Web build does not prove browser, responsive, accessibility, performance, or feature compatibility. The existing React management and Situation Room surfaces should not be rebuilt or duplicated.

| Area | Classification | Evidence recorded | Remaining gate |
|---|---|---|---|
| Flutter Android enumerator app | Implemented; host/source and debug-build verified, not device-accepted | Flutter tests/analyze and Android debug APK build pass; encrypted native drafts/outbox and supported photo/audio queues have host tests. | Install/test on representative phones and tablets; authenticated PostgreSQL staging, permissions, offline restart, GPS/media recovery, and end-to-end supervisor review. |
| Flutter iOS enumerator app | Scaffolded; not build-verified | Shared Dart app and iOS Runner configuration exist. | macOS/Xcode build/signing, iPhone/iPad acceptance, Keychain/encrypted DB, permission, update, and offline recovery tests. |
| React management/Situation Room | Implemented; source/tests/build verified, browser/field acceptance incomplete | 37 React tests and Vite production build pass; CMRG management, exports, review, maps, and supervisor workflows remain in place. | Cross-browser responsive/accessibility tests and real enumerator-to-supervisor field feed/review on staging. |
| Flutter Web | Build-verified; online use only, not a React replacement | Flutter Web release build passes; some shared manager/assignment flows exist. | Compare existing routes with React role/task parity across browsers, responsive layouts, accessibility, performance, maps and exports. No durable Flutter Web interview/outbox storage. |
| Windows/macOS/Linux native Flutter desktop | Not evaluated or supported | No CMRG desktop builds or native workflow tests are recorded. | Do not claim desktop support; require a specific need, plugin/package review, builds, and full acceptance before adding it. |
| Cross-platform responsive/accessibility quality | Partially implemented; not accepted | Flutter interview widget widths were checked at 390 and 1280 logical pixels; React/Flutter builds and source tests pass. | Physical phone/tablet/iPhone/iPad and browser tests for touch, keyboard/mouse, screen readers, text scaling, overflow, and lower-end performance. |
| ODK/Kobo/Survey Solutions integration | Researched; not integrated or compatibility-tested | Open-source proposal compares APIs, licensing, data ownership, and client limits. ODK is the first external compatibility reference; no other platform was installed. | Approved instruments, synthetic staging, paired form/media/sync tests, and an architecture decision before any adapter or deployment. |
| Reported SurveyCTO subscription | Cost input, not independently verified | User reports $315/month ($3,780/year before operating costs). | Confirm current contract/invoice and model hosting, support, storage, connectivity, staffing, and transition costs before claiming savings. |

The detailed platform-by-feature evidence and outstanding acceptance criteria are in [CROSS_PLATFORM_COMPATIBILITY_MATRIX.md](./CROSS_PLATFORM_COMPATIBILITY_MATRIX.md). A platform is not declared supported merely because a build succeeds.

## Questionnaire authoring, AI and shared-engine status — 19 November 2026

The questionnaire workflow is **partially implemented**, not a universal studio. The verified source and test register is in [SURVEYCTO_FEATURE_REUSE_MATRIX.md](./SURVEYCTO_FEATURE_REUSE_MATRIX.md).

| Requirement | Status | Evidence recorded | Remaining work / blocker |
|---|---|---|---|
| Visual questionnaire builder | Partial; React and Flutter author nested group/repeat structure, ordering, translations, and bounded logic/validation metadata. | React serializes nested groups/repeats and translated labels/hints/choices; Flutter's visual project studio serializes nested groups/repeats, repeat counts, translated group labels and translated choices. The Flutter end-to-end creator regression verifies schema output and subsequent assignment creation. | No React component/browser acceptance, authenticated staging API test, or physical-device authoring acceptance. Drag ordering uses explicit controls rather than drag-and-drop in Flutter. |
| AI questionnaire generator | Not implemented | No generation UI, API route, model adapter/provider configuration or generation test was found in the inspected source. The existing status already records no approved provider or secret-management contract. | Decide on an approved model/hosting and privacy policy. Build a constrained draft-only flow, run output through the canonical schema validator, then require human editing/review/approval. No generated draft may publish automatically; do not send confidential forms or respondent data to an external provider without approval. |
| Universal/shared questionnaire engine | Not implemented; bounded separate runtimes exist, with shared expression/schema conformance tests | React executes JavaScript, Flutter Dart, and FastAPI Python validation against the canonical `fields`/`groups` structure. Shared vectors cover the supported expression subset, including consistent rejection of `/` and `%`; complex fixtures cover nested repeats, translations, logic, and calculations. Latest complete suites: React **53**, Flutter **86**, backend **101 passed plus 38 subtests**. | Extend shared fixtures to full rendering, validation errors, serialized submissions, and approved real forms; do not claim a single shared engine or universal XLSForm/XForm/SurveyCTO compatibility. |
| Advanced research constructs in visual authoring | Partial runtime/import support; nested visual group/repeat serialization, bounded repeat counts, translations, and basic logic/validation authoring | React helper and Flutter widget tests cover nested groups/repeats, translated labels and choices, repeat count constraints, expression handling, calculations, relevance, required state, constraints, and choices. The API rejects invalid expressions and malformed translation metadata before persistence. | Drag-and-drop is not available in Flutter; cross-runtime conformance remains bounded; no full React browser or physical-device interaction test. |
| XLSForm import and export | Import is partial; questionnaire XLSForm export is implemented for a fail-closed supported subset | `backend/app/xlsform_export.py` exports immutable form versions through a project-manager-only, tenant-scoped API and React download button. Workbook tests cover nested groups/repeats, mixed source order, choices, translations, logic text, formula-safe cells and round-trip parsing. `pyxform==4.5.0` converted the complex synthetic export to XForm when Java/ODK validation was disabled. | pyxform warned about translation columns and human-readable language names; Java-based ODK validation did not run. No real CMRG workbook is available. Unsupported properties/types are rejected; browser download and representative-instrument compatibility remain outstanding. |
| Draft preview, approval and publishing | Implemented in backend and both authoring surfaces; staging/device acceptance pending | Additive `questionnaire_drafts` migration `0016_questionnaire_draft_approval` adds draft, review, approval, publication actor/timestamp fields. React and Flutter create/import into non-assignable drafts; independent reviewer approval and explicit manager publication create immutable `FormVersion` records. Stale revision publication is rejected; focused backend suite passes (**48 tests, 8 subtests**). | Run authenticated PostgreSQL staging, browser/device workflow, audit inspection, and representative CMRG acceptance. AI generation remains unimplemented and must use this draft gate. |
| Form versioning and assignment stability | Implemented and backend-tested for current model | `FormVersion` snapshots are immutable records; assignments retain their pinned version when a new current version is published. | Test actual offline drafts and in-flight sync across version changes on devices/staging; define explicit reassignment and migration UX. |

The initial audit did not change application code. Subsequent implementation milestones now add schema validation and a review-gated draft lifecycle; they do not complete the universal studio, AI generation, or production acceptance.

### Universal Questionnaire Studio — implementation milestone 1

**Implemented:** a versioned (`schema_version: 1`) questionnaire structure/type validator and authenticated `POST /api/forms/validate` diagnostics endpoint. The React basic and advanced builders call it before create/publish and surface returned errors and warnings. New React and Flutter visual-builder forms emit schema version 1; FastAPI rejects structurally invalid version-1 forms on create and version publish. React now renders `note` questions as interviewer instructions rather than answer inputs.

**Preservation:** no database migration or destructive operation. Server-side create/publish enforcement is limited to schemas explicitly marked version 1. Existing unversioned forms and XLSForm imports retain their existing path; immutable `FormVersion` snapshots, submissions and assignment pins are unchanged.

**Validation scope:** malformed structures, unsupported current client question types, invalid names/choices, question/group ordering ambiguity, and photo/audio inside repeat groups are reported. The endpoint warns when logic or repeat expressions have no cross-runtime conformance evidence, or when translations, defaults, custom messages, or unknown properties may not be interpreted by both clients. It does not syntax-validate expressions, certify XLSForm compatibility, or establish that React and Flutter execute a form identically.

**Evidence:** focused backend schema/API and preservation regressions passed (10 tests); React tests (37) and Vite production build passed; Flutter questionnaire-creator widget test (1) passed and `flutter analyze` reported no issues. Exact commands and scope are recorded in [BUILD_VERIFICATION.md](./BUILD_VERIFICATION.md).

**Still open:** drag-and-drop, nested/advanced visual logic and translation authoring, shared execution semantics, real representative CMRG fixtures, AI provider and draft-only generation, authenticated PostgreSQL staging, and physical-device acceptance. Schema validation and the lifecycle gate are not a production-readiness claim.

### Universal Questionnaire Studio — implementation milestone 2

**Implemented:** the Flutter project questionnaire builder now supports explicit, accessible up/down controls for changing question order. The order is serialized in the `fields` array in the selected order. Drag-and-drop was removed from this builder because it was unreliable within the dialog's scrolling layout; no drag-and-drop support is claimed. No database or questionnaire-version behavior changed.

**Evidence:** a focused Flutter widget regression adds two questions, moves the second above the first, creates the form, and verifies the exact serialized field order. `flutter analyze` reports no issues and the full Flutter suite passes (**84 tests**).

**Still open:** drag-and-drop, nested/repeat groups, and advanced authoring controls remain unimplemented. This is widget-test evidence only; it does not establish physical-device, screen-reader, or cross-client acceptance.

### Universal Questionnaire Studio — implementation milestone 3

**Implemented:** the React questionnaire builder now has accessible up/down actions for each question. Stable editor-only IDs keep React list identity through edits and moves; these IDs are removed when producing the versioned schema. The serialized `fields` order follows the visible order, while existing unique-name generation and create validation are preserved.

**Evidence:** focused Node tests cover reorder behavior, bounds, order-preserving field serialization and exclusion of editor-only IDs. `npm.cmd test` passes (**40 tests**) and `npm.cmd run build` passes.

**Still open:** drag-and-drop, a React component-level interaction test, advanced visual authoring, and React/Flutter authoring parity remain unverified or unimplemented.

### Universal Questionnaire Studio — implementation milestone 4

**Implemented:** both existing visual builders can now create named, one-level ordinary sections and assign questions to them. React uses section selectors; Flutter uses touch-friendly choice chips. Each client serializes sections as supported `type: "group"` nodes, removes editor-only state, and records unique `source_order` values when root fields and groups are mixed. Removing a section in either builder returns its questions to the unsectioned list.

**Evidence:** the Flutter widget regression creates a section, assigns two questions, reorders them, submits the create request, and asserts the exact grouped schema. React helper tests assert group serialization and mixed-node order. React tests (**41**) and Vite production build pass; Flutter analysis is clean and all **84** tests pass; the backend questionnaire schema suite passes (**6 tests**).

**Still open:** this is one-level section grouping only—not nested groups, repeat authoring, group logic, drag-and-drop, full React component interaction, or cross-client/device acceptance.

### Universal Questionnaire Studio — bounded repeat-group authoring

**Implemented:** the Flutter section editor can serialize an authored section as either an ordinary `group` or a `repeat` group. The React Admin tab now exposes the existing visual-builder state and handlers, including question authoring, section assignment, and group/repeat selection. Questionnaire create actions run server validation first. This was an additive builder panel; no other missing Admin settings were reconstructed.

**Evidence:** the Flutter creator regression selects the repeat type through the widget's change callback and verifies the exact submitted schema with reordered GPS and text questions. `flutter test` passes (**85 tests**) and `flutter analyze` reports no issues. `npm.cmd test` passes (**45 tests**) and `npm.cmd run build` passes. Flutter Web release and Android debug builds pass.

**Still open:** only one-level repeat-group type authoring is covered; repeat-count configuration, nested repeats, group logic, browser interaction, actual Flutter dropdown-menu/device interaction, and repeat interview acceptance remain unverified or incomplete. The React builder has no component-level interaction test. This does not establish React/Flutter execution parity or production readiness. AI generation, approval before publishing, and other missing Admin settings remain unimplemented.

### Universal Questionnaire Studio — bounded fixed repeat counts

**Implemented:** both existing builders now offer an optional fixed repeat count on repeat groups. Blank keeps enumerator-controlled row counts; fixed values are whole numbers from 0 through 100 and are serialized as integers. FastAPI applies the same bounds to integer and signed-integer-string counts while continuing to allow text expressions for the existing dynamic-count path. No migration or runtime change was made.

**Evidence:** backend schema tests pass (**7 tests, 8 subtests**), including 0/100, out-of-range and very large integer strings, and expression preservation. React helper suite passes (**47 tests**) and the production build passes. Flutter's full suite passes (**85 tests**), including count serialization and validator bounds, and `flutter analyze` reports no issues. Current Flutter Web and Android build results are recorded in [BUILD_VERIFICATION.md](./BUILD_VERIFICATION.md).

**Still open:** these are source/helper and widget-test results, not authenticated browser or physical-device acceptance. Flutter dropdowns are invoked through their callbacks in the regression; React has no component-level interaction test. Nested repeats, dynamic-count authoring, repeat editing/recovery, cross-client execution parity, and end-to-end repeat interviews remain unverified or unimplemented.

### Universal Questionnaire Studio — review-gated draft lifecycle

**Implemented:** questionnaire creation and XLSForm import now create
non-assignable `QuestionnaireDraft` records instead of immediately creating
live forms. Authors can submit drafts for review; a supervisor/manager
reviewer can request changes or independently approve; a manager can publish
only an approved draft. Publication creates an immutable `FormVersion`, records
actors/timestamps and audit events, and pins revisions to their base version so
stale drafts cannot overwrite newer publications. React and Flutter authoring
surfaces expose the draft/review/publish states.

**Evidence:** migration `0016_questionnaire_draft_approval` reaches head on a
disposable SQLite database with 26 draft columns. Backend regression suite:
**48 passed, 8 subtests**. React: **47 tests passed** and Vite build passed.
Flutter: **85 tests passed** and `flutter analyze` reported no issues.

**Still open:** authenticated PostgreSQL staging, real browser and device
acceptance, representative CMRG instrument review, reviewer audit inspection,
AI generation, and advanced authoring remain outstanding. Existing deployed
data must be migrated through the normal Alembic process; the project
`fieldops.db` was not modified during this milestone.

### Universal Questionnaire Studio — logic authoring and ordering

**Implemented:** React and Flutter visual builders now author interviewer hints,
relevance expressions, constraints, and calculations using the existing canonical
schema. React adds native drag-to-reorder while preserving accessible up/down
controls. FastAPI now syntax-validates supported XLSForm expressions during
schema validation, including group relevance and required expressions, before a
draft can be saved or published.

**Evidence:** focused schema tests cover valid and invalid expressions. React
and Flutter source changes preserve the existing draft lifecycle and schema
serialization; full client/build verification is recorded in
[BUILD_VERIFICATION.md](./BUILD_VERIFICATION.md).

**Still open:** expression semantic parity is not certified, Flutter retains
accessible button ordering rather than drag-and-drop, and nested groups,
translations, choice filters, advanced question types, real browser/device
acceptance, and PostgreSQL staging remain outstanding. Use
[POSTGRESQL_STAGING_MIGRATION_0016.md](./POSTGRESQL_STAGING_MIGRATION_0016.md)
for the separate non-production migration verification.

### Universal Questionnaire Studio — nested groups, multilingual preview and parity

**Implemented:** the React builder can assign groups to parent sections and
serializes nested ordinary/repeat groups with deterministic source ordering and
cycle protection. It now authors a default language plus translated labels and
hints. React interview and preview rendering, and Flutter enumerator rendering,
select the requested language and fall back first to the questionnaire default
translation and then to the base text. Choice translations from XLSForm/JSON
are rendered by both clients. The React preview validates current answers
without creating, approving, or publishing a draft.

**Evidence:** React helper tests cover nested groups and translation parsing;
backend schema/import/export tests cover multilingual metadata and existing
English/French XLSForm round trips; the full backend suite is **98 passed, 34
subtests**, React is **49 passed with a successful Vite build**, and Flutter is
**85 passed with clean analysis**.

**Still open:** Flutter visual authoring remains intentionally bounded to its
existing section/repeat editor; nested group authoring is available through
React/JSON/XLSForm, not yet as Flutter authoring controls. Choice-translation
authoring is not yet a dedicated visual control. Preview is client-side rather
than a separate server execution service. ODK/pyxform certification, real
browser/device testing, PostgreSQL staging, and CMRG UAT remain required.

## Staging deployment readiness — 19 November 2026

This is the current deployment-preparation checkpoint; it does not reopen the
completed questionnaire/runtime or security source milestones.

- **Configuration prepared:** Added a placeholder-only `.env.staging.example`
  and a deployment/restore/rollback procedure in
  [STAGING_DEPLOYMENT_RUNBOOK.md](./STAGING_DEPLOYMENT_RUNBOOK.md). `.env.staging`
  is ignored by `.gitignore`. No credentials were generated or stored.
- **Compose source check:** `docker compose --env-file .env.example config
  --quiet` and validation with `.env.staging.example` passed. These validate
  interpolation only; they did not start services.
- **Migration graph:** Alembic reports one linear head,
  `0016_questionnaire_draft_approval`. A newly created disposable SQLite database
  upgraded through that head, and required application tables were present.
  This is not PostgreSQL migration evidence.
- **Regression evidence:** `python -m pytest -q tests/test_config.py
  tests/test_backup_restore.py` passed (9 tests, 12 subtests).
- **Deployment blocked:** Docker CLI is installed, but the Docker Desktop Linux
  daemon is unavailable. Docker Desktop 4.98.0 is installed; its
  `com.docker.service` is stopped with Manual startup and runs as LocalSystem.
  WSL 2 is installed, and both Ubuntu and `docker-desktop` are stopped. This
  session is not elevated, and starting Docker could auto-restart existing
  containers; it was not started without an operator confirming the engine is
  safe to use. PostgreSQL connectivity, migration, backup/restore, HTTPS proxy,
  and authenticated end-to-end workflows remain untested.
- **Local staging configuration:** Created ignored `.env.staging` with fresh
  random staging-only secrets; values were not printed. SMTP points to
  `127.0.0.1` with no credentials, so email delivery is disabled. File ACL is
  restricted to the current user, SYSTEM, and local Administrators. This is
  sufficient only for local database/health/backup tests, not CMRG email
  acceptance. Compose validation passed with this file.
- **Existing Docker data risk:** `docker_data.vhdx` exists (21.47 GB / 20.0
  GiB). The daemon is unavailable, so `docker ps -a` cannot identify existing
  containers or their restart policies. Docker Desktop was not launched; no
  container, volume, or database was changed.
- **Frontend opened:** Vite 6.4.6 is serving the React app at
  `http://127.0.0.1:5173/` (HTTP 200; CMRG login page visible). The API proxy
  returns HTTP 500 because no backend listens on port 8000. An existing
  `backend/fieldops.db` (208,896 bytes) was found and left untouched; no SQLite
  backend was started.
- **Documentation blocker found:** `README.md` and the existing
  `CMRG_ACCEPTANCE_CHECKLIST.md` are each entirely NUL bytes in this workspace.
  They were not overwritten. New staging-specific operator and acceptance
  documents are available in [STAGING_DEPLOYMENT_RUNBOOK.md](./STAGING_DEPLOYMENT_RUNBOOK.md)
  and [STAGING_ACCEPTANCE_CHECKLIST.md](./STAGING_ACCEPTANCE_CHECKLIST.md).
- **Readiness:** No production-readiness percentage increase. No production
  data, database, container, volume, or service was accessed or changed.

**Operator action to unblock:** If this Docker Desktop instance is safe to use,
open **Start → Docker Desktop**, approve the standard administrator prompt if
shown, and wait for **Engine running**. Do not choose factory reset, clean/purge
data, unregister WSL, or remove volumes. Then inspect `docker ps -a` before
starting the `cmrg-staging` project. If existing workloads are unexpected or
must remain stopped, use a separate staging host instead.

## Selfie identity capture milestone — 19 November 2026

- Flutter adds an assignment-linked, consent-gated frontal selfie flow. It displays a blink/head-turn/hold prompt, captures device time and GPS accuracy, and shows upload/retry and server review status. The native retry queue uses the existing per-account encrypted SQLCipher database; Flutter Web queue durability is session-only.
- FastAPI adds `IdentityVerification` and additive Alembic revision `0015_human_review_identity`. Enumerator create/list/submit/cancel routes and supervisor list/review routes use existing authentication, roles, organization scoping, and audit logs. Media remains in existing `MediaAsset` storage, uses stable upload keys and SHA-256 integrity receipts, and can be retrieved by supervisors only after submission.
- Status values are `pending_review`, `verified`, `failed`, `cancelled`, and `expired`. `verified` is only a human-review status. The app does not perform liveness detection, face matching, embedding extraction, or biometric scoring; the displayed prompt is not automatically checked.
- This is a review foundation, not identity proof or production acceptance. Real-user consent/privacy approval, server-side media protection/retention, authenticated staging, PostgreSQL, and physical-device camera/GPS acceptance remain open. See [IDENTITY_CAPTURE_POLICY.md](./IDENTITY_CAPTURE_POLICY.md).

## Current map integration milestone — 19 November 2026

This section supersedes earlier map/GPS statements below that said Flutter tracking, location persistence, or Situation Room geography were not implemented.

- **Flutter live GPS:** Enumerators explicitly opt in from the field map. Native position streaming uses the existing authenticated `POST /api/location` endpoint, with accuracy, capture timestamp, a stable per-sample idempotency ID, and the active assignment when available. Sharing can be paused. Android uses a foreground-location notification while the stream is active; iOS supports background location declarations and requires Always permission. Background continuation is OS-dependent and not physical-device certified; app-killed delivery is not guaranteed.
- **Offline GPS:** Native location samples are written before network send to the existing per-user encrypted Drift/SQLite3MultipleCiphers database. The queue survives database close/reopen in automated tests and retries on network restoration, app resume, or manual sync. `/api/location/sync` verifies and deduplicates batches; receipt acknowledgement removes queued points. Flutter Web has no durable GPS store and explicitly reports online-only behavior.
- **Project geography:** The existing project boundary APIs persist validated Polygon/MultiPolygon GeoJSON on the existing Project record. Project submissions can be server-enforced against these polygons. Assigned active project boundaries are rendered on the Flutter MapLibre map.
- **Situation Room:** The existing React Leaflet map is extended, not replaced. It consumes `/api/situation-room/map-data` and now displays project boundaries, interview GPS points, movement trails, and enumerator status/sync evidence. Project managers can import bounded GeoJSON files and configure enforcement; authorized supervisors can export existing boundaries. The interactive OSM tile URL and attribution follow the OSMF tile policy; no OSM bulk/offline downloads are used.
- **Offline map licensing:** Native downloads continue to use OpenFreeMap Liberty by default, within its published per-download limit of 3,000 tiles or 50 MB, no more than four parallel requests, and a unique User-Agent. Saved regions record a UTC download-start date and a one-way style fingerprint; unknown dates and changed styles are flagged, but freshness of data served by an unchanged style URL cannot be determined. Custom style downloads fail closed unless a build explicitly attests `CMRG_CUSTOM_MAP_OFFLINE_LICENSED=true`. See [MAP_PROVIDER_POLICY.md](./MAP_PROVIDER_POLICY.md). OpenFreeMap provides no SLA; production use still requires CMRG approval of provider reliability, terms, and data coverage.
- **Automated verification:** Latest backend suite: 80 passed plus 20 subtests (one upstream deprecation warning); Flutter analysis passed and the full suite reached 84 tests after identity capture/repeat/runtime changes; Flutter Web release and Android debug builds passed. Revision 0015 upgraded on an isolated SQLite schema. React 37 tests passed and the production build passed after repeat/source-order cleanup. Security regressions cover trusted CORS/Origin and client-location evidence labeling. See [BUILD_VERIFICATION.md](./BUILD_VERIFICATION.md).
- **Questionnaire runtime:** Flutter collects nested normal and repeat groups, serializing repeat answers as `repeat-name: [row-map, ...]` while preserving imported source order. Fixed counts seed a minimum number of rows; dynamic counts use the bounded supported expression subset and resize rows as answers change. The Dart evaluator supports `${name}`, current `.`, `position()`, boolean/arithmetic/comparison operators, selection/count/coalescing, numeric/string functions, and basic date functions. Relevance, required expressions, constraints, calculations, and choice filters update as answers change. Mixed layouts without order metadata and unsupported expressions remain read-only; photo/audio fields inside repeats are also read-only. Flutter and server validation enforce dynamic repeat row counts (maximum 100). Fixed/dynamic/nested repeat submission, expressions, and read-only fallbacks have focused tests; real CMRG form compatibility remains unverified.
- **Still unverified:** No Android or Apple device is attached; iOS requires macOS/Xcode. No authenticated staging server or real network map package was used. Physical airplane-mode recovery, GPS quality, platform key behavior, map completeness/cache eviction, and live Situation Room acceptance remain release gates. This increment is not production certification.

## Implemented and verified in this workspace

- Enumerators and other authenticated staff can submit a field incident with category, priority, optional active-assignment link, and optional GPS coordinates. The UI requires an online connection and clearly says reports are not queued while offline.
- The Situation Room can list and filter tenant-scoped incidents, display location-bearing reports on its OpenStreetMap view, receive live incident events, and record acknowledgement, follow-up, or resolution. Resolved incidents require a supervisor note and cannot be reopened.
- Incident reports and supervisor actions are stored in the database and recorded in the existing audit log. Supervisor endpoints verify organization scope; enumerators can see only their own report history.
- Additive Alembic revision `0012_field_incidents` creates indexed incident storage. Existing installations are not dropped or reset.
- Additive Alembic revision `0013_assignment_instructions` adds per-assignment instructions and acknowledgement timestamps. Managers can edit instructions; the assigned enumerator can acknowledge them, with audit events. Editing instructions clears any prior acknowledgement.
- Registration now promotes the first user to workspace owner, supports immediate enumerator enrollment with an administrator-issued workspace join code, and otherwise stores requests for administrator approval. Registration and approval do not require SMTP, email verification, or a bootstrap token. Legacy email-based password recovery remains optional.
- `research_manager` has project-management permissions through a separate role dependency and does not receive staff-administrator API permissions.
- The frontend production bundle and existing offline/questionnaire-engine tests pass.
- Android release builds now fail closed unless a valid private keystore is configured; no CMRG release key or production release package is present. This prevents accidental distribution of an APK signed with the development debug key.

## Flutter migration — Phase 1: foundation and integration

**Implemented:** The shared `flutter_app/` codebase targets Android, iOS, and Web and connects to existing FastAPI contracts for email/password sign-in, administrator-approved or workspace-code access, password-reset requests, session restoration/logout, assignment listing, manager assignment status/target/instruction updates, enumerator instruction acknowledgement, and manager assignment creation. The native auth screen lets an operator save the Railway HTTPS server origin in device secure storage; `API_BASE_URL` remains supported at build time. Managers can list projects with pagination, create projects, update project status, browse active workspace enumerators through a project-scoped manager-only endpoint, and assign project questionnaires with interview targets. Each project has a Flutter questionnaire studio for creating versioned basic flat questionnaires, listing project questionnaires, and importing XLSX/XLS/CSV files through the existing authenticated importer. Imports are attached to the selected project, capped at 20 MB, and use the uploaded filename when the instrument has no title. A simple online interview flow supports text, number, date/time, single/multiple choice, and note fields. Session tokens and the configurable API origin remain in `flutter_secure_storage`; native release builds require HTTPS. The React client, FastAPI source of truth, and existing records remain in place. The iOS Runner is scaffolded but still needs a macOS/Xcode build and real-device validation.

**Verified locally:** Flutter static analysis passes and all 48 Flutter tests pass, including encrypted offline storage, immutable submission outbox behavior, safe retry classification, synchronization race handling, basic GPS-question validation, adaptive phone/tablet questionnaire width, API/widget regressions, and denial of stale-cache fallback after HTTP 403. Backend tests verify project-scoped XLSForm import, project ownership isolation, enumerator-directory role/tenant restrictions, assignment creation/version pinning, Situation Room aggregates, and four parser cases. The latest React PWA test suite (37 tests) and production build pass. Flutter Web release and Android debug APK builds both pass. No physical device or live authenticated server acceptance has been performed.

**Phase 1 boundary:** Flutter managers can select active enumerators in their workspace using the project-scoped manager endpoint and submit assignment creation through the existing assignment API. Directory responses expose only enumerator ID, name, and email; organization and project checks remain server-enforced. Real account/role integration and large-workspace directory performance still need staging validation.

## Cross-platform baseline and inspected location integration

**Implemented in this milestone:** Added the standard Flutter iOS Runner target to the existing shared Dart app, aligned its bundle identifier with the Android application ID, configured iPhone/iPad portrait and landscape orientations, and added an explicit iOS foreground-location purpose string. Interview rendering is centered and capped at 900 logical pixels; a widget regression verifies a 390-pixel phone viewport and a 1280-pixel tablet viewport. This is a shared Flutter implementation, not separate Android/iOS business logic.

**Platform limits:** The workspace runs on Windows and has no Xcode, macOS build host, iPhone, or iPad. The iOS Runner therefore has not been compiled, signed, launched, or tested. `flutter_secure_storage` and `geolocator` resolve Apple platform plugins, but actual Keychain/SQLite3MultipleCiphers persistence, permissions, upgrade behavior, key loss/rotation, and GPS accuracy remain unverified on Apple hardware. Android automated host tests and APK compilation are not Android-device acceptance. Flutter Web deliberately uses a no-persistent-offline-store stub; its supported Flutter workflows remain online-only.

**GPS/Situation Room inspection:** The existing FastAPI `POST /api/location` requires an authenticated enumerator with tracking enabled, stores the incoming online ping, and broadcasts it through the existing organization WebSocket. The React Situation Room consumes this stream and marks reports live or stale after the configured 90-second threshold, displaying available accuracy and battery values. React's browser client sends location pings; Flutter currently captures GPS only when requested for an interview and does not send tracking heartbeats or queue location history offline. The server's current interview geofence is circular (target latitude/longitude plus radius), not a project-assigned polygon. GeoJSON boundaries, manager-drawn/assigned areas, assigned-boundary map packages, cached offline boundary checks, and supervisor overrides are not implemented. No age-based or region-specific geography is hardcoded.

**Prioritized cross-platform roadmap:**
1. Complete offline recovery on native clients: confirm database and key lifecycle on Android/iOS, define safe key rotation and key-loss recovery without plaintext fallback, test interrupted sync/app restart, and close the offline-auth policy. Keep Flutter Web online-only unless a separately reviewed browser encryption design is implemented.
2. Reach device/layout parity: build on macOS/Xcode, test iPhone/iPad and Android phones/tablets in portrait/landscape, test secure storage and location permissions separately per OS, and fix platform-specific failures before asserting support.
3. Implement dynamic field geography: compare licensed map providers and offline tile storage, define existing-backend-compatible GeoJSON boundary APIs, manager boundary assignment/import, and cached polygon validation before changing submissions.
4. Add consented Flutter field tracking through the existing `/api/location` and WebSocket contracts, with visible tracking state, battery-aware foreground intervals, encrypted offline location queue, freshness status, and a privacy/policy review. Treat background tracking as a later opt-in native capability; do not request always-on permission until operational need, platform declarations, and consent are approved.
5. Continue XLSForm/media, quality-control, communication, and reporting work after real CMRG instruments and API contracts are available; retain FastAPI/PostgreSQL and the React Situation Room as sources of truth.

This baseline did not establish tablet usability beyond the focused width test, native Apple compatibility, production-accepted offline maps, polygon geofencing, live Flutter tracking, or production readiness.

**MapLibre field-map increment (implemented; provider and device acceptance pending):** Added a shared Flutter field-map screen using MapLibre, with map-style attribution, an explicit on-demand GPS fix, accuracy/timestamp display, and mobile offline-area download/list/pause/resume/delete controls. Native clients default to OpenFreeMap Liberty and identify requests as `CMRG-Data-Collect/1.0`; downloads are capped at 3,000 tiles, 50,000,000 bytes, and four concurrent requests, and oversized downloads are removed. Maps use the visible viewport at zoom levels 10–14. Saved areas now include a start date and SHA-256 style fingerprint; the UI warns when metadata is missing or the configured style differs, while explicitly not claiming data freshness when a style URL is unchanged. Nigeria/state PMTiles/MBTiles packages are not built. iOS deployment target is 15.5, as required by the current plugin. Map styles are configurable with `CMRG_MAP_STYLE_URL`; Web requires this CMRG-hosted or contracted style because browser MapLibre cannot set the provider-required custom User-Agent and does not support offline-region APIs. OpenFreeMap's public service permits downloads within these limits but provides no SLA; custom style downloads require an explicit licensing build attestation. iOS map regions reside in a cache that the OS may evict; physical-device acceptance remains outstanding.

**Filtered export-centre increment (implemented; production scale and device acceptance pending):** Workspace-scoped CSV/XLSX/JSON/GeoJSON/XML exports accept project, questionnaire, review-status, and inclusive UTC date filters; the filter query is applied before submission rows are loaded. GeoJSON returns a FeatureCollection with WGS84 point coordinates where available and null geometry where coordinates are missing. XML represents each submission field with typed values and nested object/array elements. The Export Centre is available in Submission review to data-access roles, supports projects in pages of 100, and validates date/status/form/project scope on the server. Successful exports are audit-logged with format, selected non-sensitive filters, and record count; respondent answers are not copied into the audit details. Spreadsheet formula-like values remain escaped; JSON/XML exports preserve original response values. The current generator still materializes all matching rows in memory; background export jobs and large-dataset load testing are not implemented. SPSS/Stata, PDF/ZIP, codebooks, filtered state/LGA/enumerator selection, cleaned-data exports, and media bundles remain future work.

**Versioned questionnaire codebook increment (implemented; translation workflow and staging acceptance pending):** Authorized data-access roles can download a JSON codebook for a workspace questionnaire. It includes every stored form version, variable names and nested paths, labels (including structured translation labels), types, required/relevance/constraint/calculation/choice-filter metadata, and choice value/label pairs. The export contains questionnaire definitions only, not respondent answers, and creates a minimal audit event. It does not yet provide XLSX/PDF codebooks, validate translation completeness, or support per-project data-access policies beyond the existing workspace role checks.

**Question-level analysis increment (implemented; authenticated staging and scale validation pending):** Submission review now has an Analysis Centre for top-level single- and multiple-choice frequencies, two-variable single-choice cross-tabs, and basic numeric summaries (mean, median, mode, minimum, maximum). It computes actual response counts, missing/invalid counts, row percentages, and a basic bar distribution from workspace-scoped submissions; project, review-status, and inclusive UTC date filters are applied by the API. Responses are validated against each submission's questionnaire version, and versions without the selected question are excluded. Cross-tabs are limited to 100 categories per dimension and 10,000 cells; numeric summaries are limited to 100,000 valid responses. Requests that exceed limits fail rather than silently truncate. The increments exclude free-text analysis, nested/repeat questions, inferential statistics, disclosure controls, and report generation. Backend regressions cover aggregation, filters, invalid legacy answers, role denial, and cross-tenant isolation.

**Field intelligence/media acceptance audit:** The existing backend location records remain the source of truth. Flutter now sends foreground location updates through the existing API and stores failed/offline samples in its encrypted native queue for idempotent retry; React Situation Room remains the existing dashboard and now also consumes project-scoped map data for boundaries, interviews, trails, and synchronized/offline capture states. Server-side Polygon/MultiPolygon project geofencing is opt-in per project. These automated integrations do not establish device accuracy or offline field acceptance. React Situation Room has operational 14-day submission and review-status charts; the separate Analysis Centre covers choice-question frequencies, cross-tabs, and basic numeric summaries. Advanced statistics and report generation remain unimplemented. Backend media upload/download and a native encrypted Flutter media outbox with upload-first synchronization are implemented and host-tested. Assigned native enumerators can capture/select and preview photos and record, pause/resume, recover, and preview AAC audio through the encrypted queue. Field UI reports per-media queued, uploaded, and retry-needed states, but does not show byte-level upload progress. Consent remains an enumerator attestation; the API does not independently enforce it. The Situation Room submission feed now has a supervisor media panel that lists linked attachments, reports missing stored files, and loads photo/audio/video previews or other attachments on demand. The API restricts review to authorized roles and workspace-linked submissions, and audits listing and file access. Automated authorization, tenant-isolation, audit, and response-header tests are included; physical-device capture/recovery, authenticated staging, and browser acceptance remain outstanding.

**Phase 2 work in progress:** Flutter can create project-scoped version-1 forms with basic flat fields and import XLSX/XLS/CSV through the existing FastAPI parser; import does not claim complete XLSForm/XForm compatibility. The backend preserves parsed structure and reports source fallback titles correctly. Assignments retrieve their pinned immutable version through the existing authorization-checked route. Online collection supports flat text, number, basic `gps`, date/time, single/multiple choice, note, photo, and audio fields plus nested normal and repeat groups. Fixed and supported expression-driven dynamic repeat counts, bounded XLSForm expressions, relevance/required expressions, constraints, calculations, and dynamic choice filters run in Flutter and are checked by the existing submission validator. Answer serialization retains repeat-name lists of row maps; dynamic counts are capped at 100 and server-validated. Photo/audio inside repeat rows, other media types, unsupported expressions, and advanced GPS/geopoint constructs remain read-only. Photo/audio capture outside repeats requires the assigned native encrypted-media and sync path. Geofenced forms require explicit foreground GPS capture; the basic `gps` answer saves coordinates, device-reported accuracy, and capture time in the answer and draft. Submission GPS is sent through the existing contract, and server geofence/accuracy checks remain authoritative. Native enumerators cache assignments and each opened pinned form, save interview drafts, and place finalized immutable submissions into the encrypted per-user Drift outbox. Retries reuse stable instance IDs and exact payloads; connectivity restoration and app resume trigger foreground synchronization. Server 4xx conflicts are retained for attention and can only be retried unchanged by explicit user action. There is no offline login after restart, guaranteed background sync, or Web persistence. A real CMRG instrument and authenticated staging API are still required for compatibility and integration validation.

**Situation Room and research analytics:** The existing React dashboard shows an all-workspace 14-day submission trend and a review-status donut from additive aggregate fields in the existing supervisor-authorized dashboard response. These remain operational charts. The separate Analysis Centre adds filtered choice-question frequencies and top-level single-choice cross-tabs; numeric/open-text analysis, inferential statistics, exportable analysis reports, and statistical disclosure controls remain future work.

**Flutter encrypted offline submission increment (implemented; device acceptance pending):** Native assignments, pinned questionnaire versions, drafts, and finalized submissions use a shared per-user SQLite3MultipleCiphers-encrypted Drift database with a separately stored random 256-bit secure-storage key. Finalization transactionally records the immutable payload and stable instance ID while deleting the editable draft. Acknowledgement removes the outbox entry and any draft transactionally. Connectivity changes and app resume trigger foreground retries; API transport/5xx/408/429 failures remain pending, while other 4xx responses are visible in a needs-attention list and require an explicit retry of the unchanged payload. Focused store/service tests cover instance-id immutability, account isolation, error classification, schema migration, and acknowledgement cleanup. This is not offline authentication or guaranteed background delivery; app restart without connectivity cannot restore the session, and Web persistence remains disabled. Android backup is disabled to avoid restoring device-bound ciphertext without its key. Physical-device key lifecycle, force-stop/restart, interrupted request, assignment revocation, conflict recovery, and backup verification remain acceptance blockers; do not use sensitive live data.

**Flutter encrypted offline media and capture increment (implemented; device acceptance pending):** Additive Drift schema v5 stores media and resumable audio chunks inside the existing per-user SQLite3MultipleCiphers-encrypted database; migration tests cover an existing v3 queued submission and new audio chunks. Each queued media record is bound to an interview instance and questionnaire field, SHA-256 checked when read, scoped by account, and limited to the server's 50 MiB per-file maximum. Assigned native enumerators can take/select and preview a photo or record AAC audio after confirming consent under the approved study protocol. Photo file signatures and size are checked; picker copies are removed when possible and cleanup failures are surfaced. Audio is streamed as mono AAC (64 kbps target, 24 kHz), persisted in sequential encrypted chunks about once per second, paused/resumed, and recovered from saved chunks after process restart; no persistent plaintext recording file is created by the app. Final recordings are capped at 25 MiB, can be previewed from encrypted local bytes, and are attached to the interview draft before partial chunks are removed. Displayed audio duration is an estimate based on target bitrate. The persisted consent timestamp is an enumerator attestation, not a server-enforced consent workflow or legal consent record. Sync uses the existing authenticated `/api/media` endpoint, a stable idempotency key, server ID/size/SHA-256 verification, and upload-before-submission order. Uploaded media remains encrypted locally until acknowledgement; acknowledgement removes the submission, draft, media, and partial recording chunks transactionally. Field UI reports per-media queued/uploaded/retry-needed states. Failed transfers retry the entire media object; resumable byte-range upload and byte-level progress are not implemented. Authorized Situation Room media listing and on-demand download/preview are implemented for supervisor roles; workspace-linked media is enforced server-side and list/download access is audited. Automated host tests cover these backend controls, but Android/iOS capture, permission behavior, crash recovery, authenticated staging sync, and device acceptance remain unverified.

**React PWA encrypted offline-storage increment (implemented; limited local verification):** Account-scoped questionnaire caches, interview drafts/submissions/profile data in localStorage and queued media blobs/metadata in IndexedDB are now encrypted with WebCrypto AES-GCM-256. A separate 12+ character passphrase derives a key using PBKDF2-SHA-256 (310,000 iterations); the passphrase and key are not persisted by the app. Existing account-scoped plaintext is migrated during unlock before the account workspace opens. Legacy entries with no known owner are not assigned to an account or deleted; the app warns that unowned legacy data/media may remain plaintext and requires an administrator recovery/removal decision. Automated crypto/store tests pass, and a real-browser IndexedDB smoke check verified media ciphertext, round-trip decryption, wrong-key rejection, owner isolation, and owned-legacy migration. Account identifiers used for scoping and media owner/record IDs remain visible for lookup. This does not protect data from same-origin JavaScript/XSS while unlocked, browser extensions, compromised devices, storage eviction, or forgotten passphrases; no independent security review, real-account migration, browser restart/offline acceptance, or physical-device test has been completed.

**Not yet verified or implemented:** Physical Android device operation, live authenticated API acceptance, and role-specific production accounts. Universal XLSForm/XForm compatibility, advanced XPath and unsupported functions, offline login/session restore, guaranteed background sync, advanced ODK GPS/geopoint constructs, reliable app-killed background tracking, regional offline map packages/routing, and signature/file capture remain incomplete. The supported questionnaire subset is not certified against representative CMRG instruments. Visual questionnaire creation is currently basic and flat; a universal visual studio, pre-publication approval workflow, and shared cross-client execution engine are not complete. XLSForm export now exists for a supported subset but is not validated against real CMRG instruments or an ODK toolchain. AI prompt-to-questionnaire generation is not implemented; no generation UI/API/provider is configured. Do not send CMRG content to an external AI service without approval. Photo/audio capture code and supervisor media review are implemented but not device/staging-verified; capture fields inside repeats remain read-only. The current audio limit is 25 MiB per recording; displayed duration is approximate. Draft/cache/submission/media encryption, GPS accuracy, geofence behavior, and recovery still require device/staging verification. Flutter location tracking is consented and host-tested; OS background continuation and app-killed behavior are not device-verified or guaranteed. Complete field acceptance remains outstanding.

## Verification evidence

The Vite frontend is available in the integrated browser at `http://127.0.0.1:5173/`. The public landing page renders. The FastAPI backend is not running on port 8000 in this workspace, so authenticated API flows are not available in that browser session.

| Check | Result |
|---|---|
| Python compilation (`compileall` for app, tests, and migrations) | Passed |
| Backend unittest suite | 64 passed, 20 subtests; 1 upstream Starlette deprecation warning |
| Frontend tests | 37 passed, including WebCrypto encryption/migration and scoped offline storage/media |
| Frontend Vite production build | Passed |
| Flutter Android debug APK build | Passed: `flutter build apk --debug`; compile-only, no device connected |
| Flutter Web release build | Passed; runtime map requires a configured `CMRG_MAP_STYLE_URL` |
| Flutter static analysis | Passed: no issues found |
| Flutter test suite | Passed: 48 tests, including offline-map size-limit policy boundaries |
| Filtered CSV/XLSX export API regression | Passed: project/form/status/date filters, invalid status/date, missing questionnaire, and empty-result headers |
| Targeted backend answer-validation, assignment-version, and geofence/submission checks | Passed: 15 tests, 2 subtests |
| Fresh SQLite Alembic upgrade through `0013_assignment_instructions` | Passed |
| Upgrade from `0010_idempotent_media_uploads` with an existing user and password hash | Passed; existing account values preserved |
| Incident API checks | Passed: input validation, authentication, own-report scope, supervisor triage, resolution-note requirement, audit record, and cross-tenant denial |
| `research_manager` authorization check | Passed: project creation allowed; staff access-request and user administration denied |

These are local automated checks. They are not PostgreSQL production evidence, an independent penetration test, or mobile-device acceptance.

## Map and field-location acceptance evidence

| Requirement | Status | Evidence / remaining gate |
|---|---|---|
| Map renders correctly | Build-only | Android APK and Web release builds pass. No authenticated runtime/browser map render was demonstrated; Web needs a CMRG style URL. |
| GPS location is captured | Implemented, not device-verified | Foreground tracking is opt-in and uses the existing API; reported accuracy/time are retained. No Android device is connected; permission and accuracy behavior remain unverified. |
| Offline map region downloads | Implemented, not device-verified | Bounded download/list/pause/resume/delete code compiles. Provider response, progress, storage and offline completeness have not been tested on hardware. |
| Downloaded map opens in airplane mode | Not verified | Requires a physical Android device and a completed download. |
| Location history survives restart | Automated native-store test passed; device unverified | Encrypted Drift queue survives database close/reopen in host tests. Physical process/device restart remains unverified. |
| GPS records synchronize after reconnection | Implemented and API-tested; staging unverified | Queue retries to the existing `/api/location/sync` with idempotent IDs; server API regressions verify deduplication. No authenticated staging test was run. |
| Attribution and licensing | Documented; provider approval pending | Map attribution controls are enabled; provider limits and production SLA/licensing caveats are documented. CMRG must approve the production style and terms. |
| Existing Situation Room remains intact | Extended in place; build/tests pass | React Leaflet now overlays project GeoJSON boundaries, interview GPS, trails, and location sync status; authenticated browser/staging acceptance remains outstanding. |

`flutter devices` listed Windows, Chrome, and Edge only; no Android phone or tablet is attached. Xcode/macOS and Apple devices are also unavailable. Therefore the complete offline workflow has **not** been demonstrated, and the development build remains unsuitable for live respondent data.

The first full-suite run exposed rate-limiter state leaking between TestClient cases, causing two access-request tests to receive HTTP 429. Test setup now clears the in-memory limiter state between cases without changing production throttling; the full backend suite subsequently passed (64 tests, 20 subtests).

The root `README.md` currently contains NUL bytes rather than readable Markdown. No backup was found in the workspace; it was left untouched rather than overwritten with a partial reconstruction.

## Still release-blocking

- Configure production SMTP, sender identity, CMRG administrator notification address, and real public HTTPS origin; verify delivery and recovery with the actual provider.
- Run the new migration and account workflows against a protected PostgreSQL staging copy and rehearse rollback/recovery. The migration smoke test above used disposable SQLite databases only.
- Offline field incident queueing is not implemented. Reports are intentionally disabled while offline instead of pretending supervisors have been alerted.
- Supervisor-enumerator chat, call integration, and cautions/targeted alerts are not implemented end-to-end. Assignment changes now trigger centralized email notifications for verified accounts; full device delivery and real relay delivery remain unverified.
- The Flutter Web client does not persist respondent drafts. Native drafts now use the encrypted per-user Drift database, but platform key lifecycle, crash recovery, backup behavior, account switching, and physical-device security tests have not been completed. Do not collect sensitive respondent data until these acceptance tests pass.
- Native Flutter assignment snapshots, pinned questionnaire versions, drafts, and final submissions now use per-user Drift/SQLite3MultipleCiphers databases. Random 256-bit keys are persisted separately through `flutter_secure_storage`; host tests cover ciphertext, reopen, wrong/missing keys, schema upgrade, legacy migration, outbox immutability, retry classification, and acknowledgement cleanup. Device runtime/key lifecycle and encrypted media behavior on physical devices remain unverified.
- The React PWA now encrypts account-scoped offline respondent data and media at rest after passphrase unlock, but legacy no-owner records/media can remain plaintext and the browser remains vulnerable to same-origin script access while unlocked. Verify migration/restart/offline recovery and shared-device behavior on supported browsers, and complete independent security/privacy review before sensitive collection.
- The Flutter outbox supports offline finalization and foreground retry only during a live authenticated session. It does not provide offline login/session restoration, guaranteed background delivery, encrypted media queues, or production approval for sensitive live collection.
- Verify offline persistence, crash recovery, camera/photo/audio capture, pause/resume audio, upload interruption/recovery, geofencing, GPS accuracy, and live tracking on supported physical Android and iOS devices.
- The Flutter SDK is extracted at `C:\src\flutter`; Android SDK Platform 35/36, build-tools, NDK, command-line tools, and Android Studio JDK are configured. A debug APK builds, but no physical Android device is connected for installation or acceptance. Windows can build Android and Web; native iOS builds require macOS/Xcode.
- A PWA QR link requires a public HTTPS deployment. A debug APK is not a signed production distribution; release signing, hosting, and native iOS packaging are not configured.
- Confirm needed XLSForm types, translations, repeat/logic behavior, and questionnaire publishing/version workflows with approved instrument fixtures. Consider an ODK adapter/runtime comparison only after a concrete gap, a documented design, and separate approval; do not assume bidirectional synchronization is required.
- Test external media storage, antivirus/content scanning, quotas, retention, off-site encrypted backups, and isolated PostgreSQL restoration with respondent/media reconciliation.
- Run independent security/privacy review, shared multi-instance rate limiting, secret-management review, tenant-isolation tests on PostgreSQL, concurrency/load tests, and large-portfolio operational tests.
- The four-high npm advisory result recorded in the 18 November changelog is historical. The latest `npm audit --json` against the current lock graph reported zero advisories; Python, Dart/native, Docker-image, and release-artifact scanning remain incomplete. Vite dev/preview bind to loopback; do not expose those servers.
- No production deployment, independent certification, or replacement parity claim is made.

## Required production inputs

For the current single-service Railway path, see [RAILWAY_DEPLOYMENT.md](./RAILWAY_DEPLOYMENT.md). SMTP, owner-email allowlists, bootstrap tokens, and manually supplied JWT/session/backup keys are not startup or enrollment requirements. A PostgreSQL service and a persistent writable volume mounted at `/data` are still required; generated secrets persist on that volume. Keep a protected recovery copy of `.secrets.json`. Optional email-based password recovery and notification features need an email provider if used.

Railway packaging and initial migration support do not constitute production certification. Independent security/privacy review, authenticated PostgreSQL load tests, multi-replica rate limiting/WebSocket coordination, backup/restore drills, and physical Android/iOS offline acceptance remain release gates.

## Zoho SMTP and country access — 20 November 2026

- The backend now supports the requested Zoho implicit-SSL transport on port
  465, authenticated SMTP, configurable sender name/address, safe delivery
  logging, and backward-compatible STARTTLS for Mailpit.
- Verification, reset, administrator approval, and assignment-change email
  flows use the central sender. Assignments are retained if notification
  delivery fails; the API reports notification status without exposing the
  recipient or SMTP details.
- SMTP success/failure, auth-required, Mailpit STARTTLS, and log-sanitization
  tests passed. No Zoho credentials were supplied, and no real messages were
  sent.
- Country access now has an additive per-organization policy, Nigeria allow
  list default, allow/deny modes, administrator UI/API, trusted-proxy header
  validation, login/HTTP/WebSocket enforcement, audit events, administrator
  lockout guard, 30-day account exceptions for verified IP-location
  mismatches, and an operator emergency bypass. Interview GPS/geofencing was
  not changed.
- Country-policy defaults remain disabled until an authorized administrator
  enables them after configuring and verifying the trusted proxy. Migration
  `0019_country_access_policy` was not applied to any existing database.
- Targeted backend tests passed (**29 tests, 16 subtests**) and the existing
  authenticated fieldwork/geofence regression suite passed (**59 tests, 8
  subtests**); frontend tests
  passed (**59 tests**) and the production bundle built. The existing bundle
  size warning remains. See
  [SMTP_AND_COUNTRY_ACCESS_RUNBOOK.md](./SMTP_AND_COUNTRY_ACCESS_RUNBOOK.md).

## Database and hosting decision — 20 November 2026

- The inspected local backend resolves to SQLite; no managed PostgreSQL provider
  or production database is configured. The generic Compose file contains a
  separate local PostgreSQL 16 service, which was not started.
- Neon Scale PostgreSQL plus the existing app on a DigitalOcean Droplet is the
  recommended target architecture, not a deployment or production-readiness
  claim. The detailed comparison and cost assumptions are in
  [DATABASE_HOSTING_DECISION_2026-11-20.md](./DATABASE_HOSTING_DECISION_2026-11-20.md).
- Standard `postgresql://` database URLs now normalize to the installed psycopg
  driver, preserving TLS query parameters; this was verified without a network
  connection.
- Before connecting any managed database, separate migrations from application
  startup, add an external-PostgreSQL Compose path, separate migration and
  runtime roles, and implement/test off-site encrypted media backups.
- Verification performed without a DB connection: config/restore tests passed
  (**10 tests, 16 subtests**); the current Alembic head is
  `0020_staff_invitations` (verified against a disposable SQLite migration
  database only). PostgreSQL migrations, restore, real
  concurrent-load tests, provider provisioning, and authenticated deployment
  remain unverified.
