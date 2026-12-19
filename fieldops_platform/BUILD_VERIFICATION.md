# Build verification — CMRG Data Collect v1.4.0 development build

## Continuous integration

The root `.github/workflows/ci.yml` runs the backend test suite, frontend tests
and production build, and Flutter analysis and tests on pushes, pull requests,
and manual dispatch. It has read-only repository permissions and does not
deploy. A green run is necessary but does not replace the isolated PostgreSQL,
privacy/security, backup/restore, or physical-device acceptance gates below.

## Research analytics and reporting increment — 20 November 2026

- Backend: `python -m pytest -q` — **119 passed, 44 subtests passed**.
  Includes a synthetic submission-API workflow that reconciles frequency,
  cross-tab and numeric analysis results against persisted SQLite rows.
- React: `npm.cmd test` — **59 passed**, including aggregate CSV safety and PDF
  rendering checks.
- React production build: `npm.cmd run build` — passed. Vite reports a
  main JavaScript chunk over 500 kB; bundle splitting/performance acceptance
  remains outstanding.
- Added real-data Recharts visualizations for choice frequency (bar, pie,
  doughnut), cross-tabs (grouped/stacked bars and pivot table), numeric
  histograms, privacy-binned numeric scatter, and project fieldwork trends,
  review states, enumerator targets/submissions and quality flags.
- Aggregate frequency, cross-tab, numeric and relationship reports can be
  downloaded as PDF or CSV. CSV formula-like values are neutralized. Existing
  submission CSV/XLSX/JSON and GeoJSON endpoints remain available; aggregate
  XLSX, custom report building and choropleth/geospatial analysis are not
  implemented in this increment.
- Analytics select a questionnaire version and use backend project, review and
  date filters. Regression coverage confirms API-accepted synthetic records
  match database-derived aggregates. This run used the existing SQLite test
  database fixture; PostgreSQL execution, actual-user browser workflows,
  concurrent-load testing and privacy review remain outstanding.
- No deployment, production migration, Docker service or production data was
  used. Recharts 3.11.0, jsPDF 4.2.1 and jsPDF-AutoTable 5.0.9 were previously
  reviewed as MIT-licensed, React-compatible components; they are now used by
  the analysis UI.

## Comprehensive safe verification — 20 November 2026

- Backend: `python -m pytest -q` — **116 passed, 44 subtests passed**.
- React: `npm.cmd test -- --run` — **53 passed**; Vite production build passed.
- npm audit: **0 vulnerabilities** across 121 dependencies.
- Python: `python -m pip check` — no broken requirements; compile and test
  imports passed.
- Flutter: `flutter analyze` — no issues; `flutter test` — **97 passed**;
  `flutter build apk --debug` — debug APK built successfully.
- Project member/assignment directory scoping and platform-only ODK integration
  access are covered in backend tests.
- Isolated staging base and Mailpit Compose overlays passed static
  `docker compose config --quiet` validation. No services or databases were
  started.
- Dependency SBOM regenerated successfully with **303 manifest components**.
  It remains a source-manifest inventory, not a complete release binary,
  Dart/native or container-layer SBOM.
- Physical Android/iOS browser/device, authenticated staging workflow,
  PostgreSQL migration/restore, SMTP delivery and CMRG UAT remain outstanding.
- Media-write and ODK integration hardening: submission-linked uploads now
  allow only the owning enumerator or a project-member supervisor; data analysts
  and unrelated staff are denied. ODK Central routes are platform/super-admin
  only. Production startup rejects HTTP, credential-bearing or query-bearing
  `ODK_CENTRAL_URL` values.

## Interview timing evidence — 20 November 2026

- Flutter timing tests cover elapsed versus active time, pause/resume
  idempotence, recovered drafts starting paused, and device-clock rollback.
  Draft-store, encrypted outbox, API serialization, sync, and widget tests
  cover persistence and interview controls. Full Flutter suite:
  **97 passed**; `flutter analyze`: **no issues**.
- Backend: full suite **116 passed, 44 subtests passed**. Regressions cover
  bounded/timezone-aware timing payload validation, persistence, authorized
  Situation Room fields, non-blocking inconsistency flags, and CSV/XLSX/JSON
  export inclusion.
- A fresh disposable SQLite database upgraded through
  `0018_submission_timing_evidence`. The migration is additive; no existing
  database or production credentials were accessed. This is not PostgreSQL
  migration, data-volume, rollback, backup, or restore acceptance.
- React: **53 tests passed** and Vite production build passed; timing-summary
  visibility and event interpretation are covered at source/test level only.
  No authenticated browser/device workflow was run.
- Client-reported timestamps and events are evidence, not proof: they are
  stored with the submission and are not streamed as active server events or
  protected by a separate tamper-evident event ledger. The physical-device
  lifecycle, force-stop checkpoint loss window, and offline submission behavior
  remain unverified.

## Offline map and queued GPS verification — 20 November 2026

- Added project/assignment/enumerator association fields to saved offline-map
  metadata. The existing 50 MB/3,000-tile limits, style fingerprint and
  freshness warning remain unchanged.
- Targeted Flutter offline map/GPS tests: **13 passed**. They cover metadata
  limits and privacy, style/freshness warnings, project/assignment/enumerator
  association metadata, encrypted queue close/reopen, duplicate client IDs,
  failed live capture retry, batched sync, duplicate receipt acknowledgement
  and failed-sync queue retention.
- Full Flutter suite: **92 passed**.
- `flutter analyze`: **No issues found**.
- `flutter devices`: Windows desktop, Chrome and Edge detected. No Android
  phone/tablet or iOS device was detected. Therefore no actual map download,
  airplane-mode reopen, physical GPS capture, app force-stop/restart, or
  internet restoration/device sync was performed.
- No map dataset was downloaded, no Docker/database service was started, and
  no external field-service or paid service was contacted.

## Project authorization and trusted-proxy rate-limit remediation — 20 November 2026

- Full backend suite: **114 passed, 41 subtests passed**, with one upstream
  Starlette/AnyIO deprecation warning.
- `python -m pytest -q tests\test_rate_limit.py` — **6 passed**. Covers direct
  requests with spoofed headers, untrusted proxies, trusted proxy chains,
  malformed headers, invalid addresses and rejection of unrestricted proxy
  CIDRs.
- Project authorization selection in
  `tests\test_geofence_verification.py` — **4 passed** (including 3 subtests).
  It exercises allowed and denied project boundaries, questionnaire/draft
  reads, pinned enumerator versions, submissions and exports, all three
  analysis endpoints, project progress/Situation Room data, incidents,
  identity review, and live-location delivery. A Starlette/AnyIO deprecation
  warning remains upstream.
- No migration or database schema change was made. SMTP settings were inspected
  without reading or changing credential values; SMTP delivery was not run.
- Full backend suite and static Compose validation are pending. No Docker
  service, database, staging host, or production setting was started or
  modified. In-memory rate-limit state remains process-local; use an approved
  shared gateway/store for multi-worker deployments.

## Open-source and offline map/GPS follow-up — 19 November 2026

- Added saved offline-map metadata with a UTC download-start date and SHA-256 style-URL fingerprint. Unknown legacy metadata and changed styles are flagged; matching style URLs do not prove current tile data. `flutter test test\offline_map_policy_test.dart test\location_sync_service_test.dart test\drift_location_history_store_test.dart` — **10 passed**; `flutter analyze` — no issues.
- Backend location synchronization regressions `location_history_sync_is_idempotent_and_keeps_capture_order` and `enumerator_location_heartbeat_reaches_authorized_supervisor_socket` — **2 passed, 52 deselected**, with one upstream Starlette/AnyIO warning. `python -m pip check` — no broken requirements.
- Current `npm.cmd audit --json` — **0 advisories** across 121 lock-graph dependencies (68 prod, 1 dev, 53 optional). This supersedes the older four-high result recorded below; it does not scan Python, Dart/native, Docker layers, or release binaries. `pip-audit` was unavailable; no scanner was installed.
- `node scripts/generate-dependency-sbom.mjs` generated `DEPENDENCY_SBOM.cdx.json` with **303 components**: 122 npm including the frontend root, 153 hosted Dart, 18 direct Python, 6 Docker image references, and 4 app/SDK roots. Lock hashes are included where available but package bytes were not independently rehashed. This is a source-manifest inventory, not a complete release SBOM; Python transitives, native plugin artifacts, full license data, and container layers remain incomplete.
- Existing caches (not newly downloaded) measured: `frontend\node_modules` 69,678,681 bytes; `flutter_app\.dart_tool` 371,279,917 bytes; shared Pub cache 830,625,393 bytes; shared pip cache 6,172,424 bytes. No offline mirror was prepared and no clean-machine offline restore/build was tested.
- No dependency was added, no Nigeria/state map package or routing graph was downloaded, and no Docker service, database, or external CMRG infrastructure was accessed. PMTiles/MBTiles, regional OSM packages, offline routing, and device GPS/background acceptance remain unverified.

## Staging handover configuration revision — 2026-11-19

- PostgreSQL image pin prepared:
  `postgres:16.16-alpine3.24@sha256:1d5b02d3a9941fbd52437db4107f8c52d6297dac553ca1e5c299ebb3756b4857`
  (candidate only; CMRG approval before first pull remains required).
- Mailpit test overlay pin prepared:
  `axllent/mailpit:v1.34.0@sha256:23a2ef85bc50853ab3093645d1d64679afd8887e89da5e48a88940c172591a4e`
  (candidate only; CMRG approval before first pull remains required).
- Added a bootstrap/app-role initializer, with the API/backup account
  configured as a non-superuser database owner. The SQL initializer has not
  been executed against PostgreSQL.
- Added the mail-testing Compose overlay and instructions for generated
  STARTTLS certificates, private SMTP networking, loopback-only Mailpit UI,
  and synthetic account testing. SMTP delivery and certificate trust have not
  been runtime-tested.
- Updated the administrator runbook, migration procedure and acceptance report
  template. Existing database revision remains unknown because no database was
  queried. Startup compatibility DDL and mutable Python/Node/nginx build base
  tags remain visible limitations.
- No services were started, no database was created or contacted, and no
  migration, backup/restore or user workflow was executed in this revision.
  Final local Compose syntax/interpolation check is recorded below after it is
  run; it does not establish staging readiness.

## Isolated PostgreSQL staging preparation — current verification

- Base Compose configuration with the `application` profile — passed
  `config --quiet`.
- Base Compose plus optional Mailpit overlay with `application` and
  `mail-testing` profiles — passed `config --quiet`.
- Static normalized-Compose assertions passed: pinned PostgreSQL and Mailpit
  image references; no host ports for PostgreSQL/API/SMTP; internal network;
  app DB role in the API without bootstrap password; Mailpit UI loopback-only;
  STARTTLS required.
- `python -m alembic history --verbose` — passed; source graph is linear through
  head `0017_project_memberships`, with `0017` parented by `0016`, parented by
  `0015`. This is source-history verification only; the actual current revision
  of an existing database remains unknown.
- Security regression selection:
  `python -m pytest -q tests/test_geofence_verification.py -k
  "supervisor_can_review_submission_media_and_access_is_audited or
  supervisor_media_requires_membership_in_submission_project or
  identity_media_requires_supervisor_project_membership or
  media_review_denies_data_analysts_and_is_tenant_scoped"` — **4 passed,
  50 deselected**, with one upstream Starlette/AnyIO deprecation warning.
  This verifies project-scoped supervisor media authorization in local SQLite
  fixtures, not authenticated PostgreSQL staging.
- `psql` and `openssl` were not available in the local command environment.
  PostgreSQL init SQL and the Mailpit TLS certificate procedure have therefore
  not been executed or runtime-validated.
- Backend focused workflow/access checks — **6 passed, 46 deselected**, with one upstream Starlette/AnyIO deprecation warning. The selected cases cover project creation/team scope, project progress/deadlines, immutable assignment pinning, submission ownership, role restrictions, and the researcher-to-supervisor workflow.
- Flutter `test/submission_sync_service_test.dart` — **6 passed**. Offline cached-questionnaire recovery widget test — **1 passed**. These use local test fixtures/test doubles, not PostgreSQL or a physical device.
- Read-only local preflight found no listener on example port `18080` and no Docker name collision for the placeholder run ID. This is not a staging-host reservation; an authorized operator must recheck the selected port and names on the dedicated host.
- No PostgreSQL service was started or contacted; no database, migration, backup, or restore was executed. No Docker container, volume, network, or credential was modified.
- The focused backend test run used only temporary SQLite fixtures; no
  staging or production data was involved.
- No image build was run. Base image digests for Python, Node and nginx remain
  unpinned. New Docker ignore rules were reviewed, but image-context behavior
  was not tested by building because no Docker build was authorized.
- No full application build was required or run for this documentation/staging-configuration increment. Prior full React/FastAPI/Flutter evidence is recorded below and is not PostgreSQL staging evidence.

## Project and fieldwork management increment — latest verification

- Backend: `python -m pytest -q` — **105 passed, 38 subtests passed**, with one upstream Starlette/AnyIO deprecation warning. The workflow regression exercises draft approval/publication through assignment, enumerator submission, supervisor review and updated progress; a separate regression confirms out-of-project review is denied.
- React: `npm.cmd test` — **53 passed**; `npm.cmd run build` — passed after project edit, project-filtered published-form selection, target/deadline controls and assignment completion UI.
- Flutter: `flutter test` — **87 passed**; `flutter analyze` — passed with no issues. A widget regression verifies a manager can mark an assignment completed.
- Flutter Web: `flutter build web --release` passed after project/deadline model changes (397.5 seconds; wasm dry-run and icon tree-shaking notices only). It was not rebuilt after the Flutter assignment-completion control change.
- Android: `flutter build apk --debug` — passed after the Flutter assignment-completion control; no physical-device installation was performed.
- Fresh disposable SQLite Alembic upgrade through `0017_project_memberships` passed. Inspection confirmed `project_memberships`, nullable `submissions.assignment_id`, and `ix_submissions_assignment_id`. No PostgreSQL or production database was used.
- Backend regressions also cover project metadata/membership/audit permissions, deadlines and progress, assignment ownership/idempotency and unique-match legacy inference, pinned-version preservation, contact redaction, and supervisor-scoped submission visibility.
- The full workflow uses FastAPI's in-process test client with role dependency overrides. PostgreSQL staging, real authenticated workflow, browser/device acceptance and CMRG UAT remain outstanding.

## Verified checkpoint — 19 November 2026

### Latest questionnaire-studio verification

- Backend: `python -m pytest -q` — **101 passed, 38 subtests passed**, one upstream Starlette/AnyIO deprecation warning.
- React: `npm.cmd test` — **53 passed**; `npm.cmd run build` — passed.
- Flutter: `flutter test` — **86 passed**; `flutter analyze` — no issues.
- `flutter build web --release` — passed; `flutter build apk --debug` — passed. No device installation or physical-device test was performed.
- The Flutter questionnaire-studio widget regression covers a nested ordinary group and child repeat group, parent selection, repeat count 2, French section/choice translations, exact schema serialization, and questionnaire assignment creation/preservation.
- The representative complex synthetic export was converted to XForm using isolated `pyxform==4.5.0` with `validate=False`. Conversion passed and emitted an XForm of 4,887 bytes, with warnings that the French language omitted some survey columns and English/French declarations were not machine-readable language codes.
- `validate=True` could not run because Java 8+ is unavailable. Thus independent ODK/Java XForm validation remains unverified; this is not full XLSForm/XForms compatibility evidence.
- The temporary pyxform installation was outside the application dependency environment. No project dependency, database, migration, production record, or credential was changed.
- No approved CMRG XLSForm fixture was available; the fixture is synthetic. PostgreSQL staging, authenticated full workflow, browser acceptance, physical-device behavior, and CMRG UAT remain outstanding.

### Questionnaire/security checkpoint closure

- The repeat/XLSForm runtime milestone is complete at source level unless a CMRG regression or real-instrument incompatibility is found.
- The security remediation milestone is complete at source/test level; independent deployment penetration review remains open.
- The latest questionnaire-studio test/build results are listed above; this historical checkpoint is retained for its original scope.

### Universal studio nested/multilingual increment — verified

- React builder now serializes nested ordinary/repeat groups with cycle
  protection, translated labels/hints, and a default language.
- React interview/preview and Flutter enumerator rendering use the selected
  language, then questionnaire default translation, then the base label/hint.
  Existing XLSForm choice translations are also rendered.
- React preview validates live answers and exercises relevance, calculations,
  constraints, repeats, and translations without creating or publishing a
  draft.
- `python -m pytest -q backend\tests\test_questionnaire_schema.py
  backend\tests\test_xlsform.py backend\tests\test_xlsform_export.py` —
  **18 passed, 8 subtests passed**.
- `python -m pytest -q backend\tests` — **98 passed, 34 subtests passed**, one
  upstream Starlette/AnyIO deprecation warning.
- `npm.cmd test -- --run` — **49 passed**; `npm.cmd run build` — passed.
- `flutter analyze` — no issues; `flutter test` — **85 passed**.

### Universal studio logic increment — development evidence

- Added FastAPI syntax validation for supported XLSForm expressions used by
  relevance, required expressions, constraints, calculations, and choice
  filters. Invalid expressions now fail schema validation with a path-specific
  `invalid_expression` diagnostic.
- Added React visual-builder controls for interviewer hints, relevance,
  constraints, calculations, and native drag ordering. Keyboard up/down
  ordering remains available. Flutter exposes the same question metadata and
  retains accessible button ordering.
- `python -m pytest -q backend\tests\test_questionnaire_schema.py` — **8 passed,
  8 subtests passed**; includes valid/invalid expression coverage.
- `python -m pytest -q backend\tests` — **97 passed, 34 subtests passed**, one
  upstream Starlette/AnyIO deprecation warning.
- `npm.cmd test -- --run` — **47 passed**; `npm.cmd run build` — passed.
- `flutter analyze` — no issues; `flutter test` — **85 passed**.
- PostgreSQL migration 0016 remains unexecuted against production. The isolated
  staging procedure is documented in
  [POSTGRESQL_STAGING_MIGRATION_0016.md](./POSTGRESQL_STAGING_MIGRATION_0016.md).

### Open-source integration review — 19 November 2026

- Updated the XLSForm importer to reject unsupported question types in an XLSForm `survey` sheet rather than silently mapping them to text. The error identifies the unsupported type, question name, and survey row. This does not add support for the rejected construct.
- `python -m pytest -q backend/tests/test_xlsform.py` — **5 passed**.
- `python -m pytest -q backend/tests/test_geofence_verification.py -k project_manager_can_import_questionnaire_into_owned_project` — **1 passed, 44 deselected**. This API integration case confirms unsupported XLSForm types return HTTP 422 with the unsupported type, question name, and survey row.
- The full backend suite, PostgreSQL, ODK/Kobo/Survey Solutions interoperability, and device field workflow were not rerun or verified by this change. The API test emitted one upstream Starlette/AnyIO deprecation warning.

### Questionnaire-authoring audit — 19 November 2026

- Flutter focused UI check: `flutter test test\widget_test.dart --plain-name "project questionnaire studio creates a versioned basic form"` — **1 passed**. It verifies only basic project-scoped flat-form creation, not advanced visual authoring.
- Backend version checks: `python -m pytest -q backend\tests\test_geofence_verification.py -k "published_versions_preserve_submission_schema_and_audit_linkage or assignment_remains_pinned_to_published_questionnaire_version"` — **2 passed, 43 deselected**. An upstream Starlette/AnyIO deprecation warning was emitted.
- XLSForm parser check: `python -m pytest -q backend\tests\test_xlsform.py` — **5 passed**.
- The React baseline remains 37 tests and a Vite production build from the prior recorded checkpoint; no focused React builder test was found in the inspected test set and neither was rerun here.
- Source review found no AI-generation UI/route/provider in the inspected React, Flutter, or FastAPI source. No AI behavior was claimed or tested. No XLSForm questionnaire-export route was found; response-data exports are separate.
- The audit phase is complete. Cross-runtime execution parity, representative CMRG forms, AI generation, authenticated staging, and physical-device behavior remain unverified or unimplemented.

### Universal Questionnaire Studio — implementation milestone 1 — 19 November 2026

- Added the FastAPI `POST /api/forms/validate` diagnostics endpoint and a version-1 structural/type validator. Version-1 create and publish operations reject invalid schemas; unversioned legacy forms and importer-created forms retain their existing behavior without a data migration.
- React basic/advanced create and version-publish actions call the diagnostics endpoint first; errors block the action and warnings are shown to the user. The React basic builder emits `schema_version: 1`; Flutter's project builder now emits the same version marker. React renders `note` as instruction text rather than a response input.
- Backend: `python -m pytest -q tests\test_questionnaire_schema.py tests\test_geofence_verification.py::GeofenceSubmissionTests::test_versioned_schema_diagnostics_and_create_guard tests\test_geofence_verification.py::GeofenceSubmissionTests::test_project_manager_can_import_questionnaire_into_owned_project tests\test_geofence_verification.py::GeofenceSubmissionTests::test_published_versions_preserve_submission_schema_and_audit_linkage tests\test_geofence_verification.py::GeofenceSubmissionTests::test_assignment_remains_pinned_to_published_questionnaire_version` — **10 passed**, 1 upstream Starlette/AnyIO deprecation warning. Covers diagnostics, role denial, no persistence on rejected create/publish, unversioned import compatibility, immutable history, and assignment pinning.
- React: `npm.cmd test` — **37 passed**; `npm.cmd run build` — passed.
- Flutter: `flutter test test\widget_test.dart --plain-name "project questionnaire studio creates a versioned basic form"` — **1 passed**; `flutter analyze` — no issues.
- These checks do not prove expression syntax/parity, full XLSForm/XForms support, approved CMRG instrument compatibility, draft approval, AI generation, authenticated PostgreSQL operation, offline field workflow, or physical-device behavior. The full backend or Flutter suites were not rerun for this milestone.

### Universal Questionnaire Studio — Flutter question ordering

- Flutter's project questionnaire builder now uses explicit accessible up/down controls for changing question order. Drag-and-drop was removed from this dialog after widget hit-testing and scroll-layout issues; it is not supported or claimed. The resulting order is checked in the exact questionnaire `fields` array sent on create.
- Focused regression: `flutter test test\widget_test.dart --plain-name "project questionnaire studio preserves manually reordered questions"` — **1 passed**. The test adds a second question, changes its label, moves it ahead of the first, creates the form, and verifies the serialized order.
- `flutter analyze` — **no issues**.
- `flutter test` — **84 passed**.
- This verifies Flutter widget behavior only. React visual ordering is covered by helper tests rather than component interaction; drag-and-drop, advanced visual authoring, physical-device behavior, and React/Flutter authoring parity remain unverified or unimplemented.

### Universal Questionnaire Studio — React question ordering

- React's visual builder now has explicit Move up/Move down controls with disabled boundary states. Stable editor-only IDs preserve item identity across moves and are excluded from the generated questionnaire schema.
- Focused Node tests cover reorder bounds, immutable ordering, serialized field order, unique question names, and removal of internal editor IDs.
- `npm.cmd test` — **40 passed**; `npm.cmd run build` — **passed**.
- The test suite does not mount the React builder component; direct browser interaction and React/Flutter authoring parity remain outstanding. Drag-and-drop and advanced visual authoring are not implemented.

### Universal Questionnaire Studio — basic section authoring

- React and Flutter builders can add named, one-level sections and assign questions to them. Both serialize sections as ordinary `type: "group"` nodes and add unique root `source_order` values when root fields and groups are mixed.
- Flutter's focused creator regression creates a section, assigns two questions, reorders them, and checks the exact request schema. The same test also retains project attachment and assignment-creation checks.
- React: `npm.cmd test` — **42 passed**; `npm.cmd run build` — **passed**. Helper coverage checks grouping, mixed-node ordering, and explicit rejection of stale question-to-section references; the test suite does not mount the builder component.
- Flutter: `flutter analyze` — **no issues**; `flutter test` — **84 passed**.
- Backend schema: `python -m pytest -q tests\test_questionnaire_schema.py` — **6 passed**.
- React's production builder action now surfaces section serialization errors instead of failing before its error handler. React tests/build were rerun after this guard and both pass.
- Nested/repeat authoring, group logic, component/browser interaction, cross-runtime parity, and physical-device acceptance remain outstanding.

### Universal Questionnaire Studio — supported XLSForm export

- Added version-specific XLSForm workbook generation for supported CMRG questionnaire schemas, with export restricted to research project managers and the owning workspace. Successful exports are audit logged and retain the immutable questionnaire version in the URL, filename and audit details.
- The React questionnaire list now offers `Export XLSForm` for managers. Failed exports show the API's actionable validation detail rather than a generic error.
- Export writes `survey`, `choices` and `settings` sheets; it preserves supported question types, translated labels/hints, choice metadata, required/logic text, constraints, calculations, groups/repeats and mixed source ordering. Unrecognized properties and ambiguous ordering are rejected; formula-like content is forced to text cells.
- `python -m pytest -q tests/test_xlsform.py tests/test_xlsform_export.py` — **8 passed**, including generation and re-import of a synthetic nested/repeat questionnaire with translations, logic and choices.
- `python -m pytest -q tests/test_geofence_verification.py -k versioned_xlsform_export_is_authorized_and_audited` — **1 passed, 46 deselected**; verifies denied enumerator access, manager download, version metadata and audit row.
- `python -m pytest -q` — **92 passed, 20 subtests passed**, with one upstream Starlette/AnyIO deprecation warning.
- `npm.cmd test` — **42 passed**; `npm.cmd run build` — **passed** with the manager download action.
- This is a bounded XLSForm writer, not full XForms/ODK support. No approved real CMRG workbook or independent `pyxform`/ODK validation was available; expression syntax, browser download behavior, and field-client parity remain unverified.

### Universal Questionnaire Studio — shared expression conformance baseline

- Added `shared_fixtures/questionnaire_expression_vectors.json`; the same six supported-subset expressions are consumed by the JavaScript, Dart and Python evaluator tests. Cases cover answer references/boolean relevance, arithmetic, multiple-choice membership, current-value constraints, repeat position and conditional calculation.
- Focused evidence: shared XLSForm/export/vector backend tests — **10 passed, 6 subtests passed**; `node --test tests/xlsformEngine.test.mjs` — **17 passed**; `flutter test test\xlsform_expression_test.dart` — **4 passed**.
- Final full regression runs: backend `python -m pytest -q` — **94 passed, 26 subtests passed**, one upstream Starlette/AnyIO deprecation warning; React `npm.cmd test` — **43 passed**, Vite production build — passed; Flutter `flutter analyze` — no issues, `flutter test` — **85 passed**.
- This is only an expression-evaluator smoke/conformance baseline. The runtimes remain separate implementations; six vectors do not establish parity for full forms, question visibility, validation errors, groups/repeats, translations, offline execution, media, or serialized submissions.

### Flutter visual authoring — GPS questions

- Added GPS location to the existing Flutter project questionnaire type selector; the interview renderer, GPS capture policy, and server schema already supported this type.
- The project questionnaire studio widget regression now selects GPS, reorders the question, and asserts the resulting grouped request schema includes `type: "gps"`.
- Focused test: `flutter test test\widget_test.dart --plain-name "project questionnaire studio preserves manually reordered questions"` — **1 passed**.
- `flutter analyze` — no issues; full `flutter test` — **85 passed**.
- This closes the missing GPS authoring path in Flutter only. React and Flutter visual type lists still differ, and physical-device GPS operation remains unverified.

### Flutter visual authoring — repeat-group type

- Flutter section authoring now lets a researcher choose an ordinary section (`group`) or a repeat group (`repeat`). The schema reuses the existing questionnaire group representation; no migration or runtime changes were made.
- The focused creator regression verifies that the repeat type and reordered GPS/text questions appear in the exact versioned schema sent to the API. It invokes the dropdown field's change callback directly; it does not verify physical dropdown interaction.
- React helper regressions verify explicit repeat-type retention and answer-choice parsing. `npm.cmd test` — **45 passed**; `npm.cmd run build` — **passed**.
- Flutter: `flutter analyze` — **no issues**; `flutter test` — **85 passed**; `flutter build web --release` — **passed**; `flutter build apk --debug` — **passed**.
- Added an additive questionnaire-studio panel to the existing React Admin tab using the existing builder state, handlers and validation route. It supports the bounded question types, required flags, choices, ordering, section assignment, and ordinary/repeat group selection; create requests are validated by FastAPI before persistence. No other Admin settings were reconstructed.
- React: `npm.cmd test` — **45 passed**; `npm.cmd run build` — **passed**. The suite does not mount or interact with the editor in a browser. Real authenticated browser interaction and role-based API acceptance remain outstanding.
- Local Chromium/Playwright smoke test passed against the Vite app with a mocked research-manager profile and mocked API responses. It created a project-attached version-1 questionnaire, selected a repeat group, parsed answer choices, and confirmed the validation call preceded create. No real account, backend, or database was used.
- Repeat-count configuration, nested repeats, actual Flutter dropdown-menu/device interaction, repeat execution across clients, and real-device operation remain unverified. These compile and automated-test results are not platform acceptance or production approval.

### Universal Questionnaire Studio — bounded fixed repeat counts

- Both visual builders now expose an optional fixed row count for repeat groups. Blank leaves row count enumerator-controlled; fixed counts must be whole numbers from 0 to 100 and serialize as integers. FastAPI rejects fixed values outside this range while preserving existing text-expression counts.
- Backend: from `backend`, `python -m pytest tests\test_questionnaire_schema.py -q` — **7 passed, 8 subtests passed**. Coverage includes 0 and 100, negative, >100 and very large integer-string inputs, and a dynamic expression string.
- React: from `frontend`, `npm.cmd test` — **47 passed**; `npm.cmd run build` — **passed**. Helper coverage checks count serialization, both boundaries, blank omission and invalid values.
- Flutter: `flutter test` — **85 passed**; `flutter analyze` — **no issues**. The creator regression verifies count serialization plus valid 0/100 and invalid negative, >100 and fractional values.
- Flutter Web release build — passed; Android debug APK build — passed. These automated checks do not establish browser/device interaction, authenticated API behavior, repeat execution parity, or production readiness.

## Staging readiness checks — 19 November 2026

- Questionnaire lifecycle regression: `python -m pytest tests\test_geofence_verification.py -q` —
  **48 passed, 8 subtests passed**, with one upstream Starlette/AnyIO deprecation
  warning. Coverage includes non-assignable drafts, independent approval,
  explicit publication, immutable version history, assignment pinning, stale
  revision rejection, and XLSForm import into draft state.
- Complete backend regression: `python -m pytest -q` — **96 passed, 34
  subtests passed**, with one upstream Starlette/AnyIO deprecation warning.
- Fresh disposable SQLite migration: `alembic upgrade head` reached
  `0016_questionnaire_draft_approval`; `questionnaire_drafts` was present with
  26 columns. The disposable database and sidecars were removed after the
  check. The project `fieldops.db` was not opened or modified.
- React lifecycle integration: `npm.cmd test` — **47 passed**;
  `npm.cmd run build` — **passed**.
- Flutter lifecycle integration: `flutter test` — **85 passed**;
  `flutter analyze` — **no issues**.
- `docker compose --env-file .env.example config --quiet` and the same check
  using `.env.staging.example` — passed from `fieldops_platform`. These check
  Compose interpolation only; no container was started.
- `alembic heads` — exactly one head, `0016_questionnaire_draft_approval`.
- A fresh, uniquely named temporary SQLite database upgraded with
  `alembic upgrade head`; `alembic current` reported
  `0016_questionnaire_draft_approval (head)`, and the required organization, user,
  form, project, assignment, submission, location, and identity tables were
  present. The temporary database and SQLite sidecar files were removed after
  the check.
- `python -m pytest -q tests/test_config.py tests/test_backup_restore.py` —
  **9 passed, 12 subtests passed**.
- `docker info` could not connect to the Docker Desktop Linux engine
  (`dockerDesktopLinuxEngine` named pipe unavailable). No PostgreSQL service
  or deployment was started. PostgreSQL migration/connectivity, backup,
  PostgreSQL restoration, HTTPS proxy/WebSocket, and staging load tests remain
  unverified.
- Docker Desktop 4.98.0 is installed, but the application is stopped and
  `com.docker.service` is `STOPPED` with Manual startup/LocalSystem. WSL 2 is
  enabled; Ubuntu and `docker-desktop` are stopped. This shell is not elevated.
  No service failure was recorded; the engine simply has not been started.
- Created ignored `.env.staging` with fresh local-only secrets, which were not
  displayed. Its ACL permits only the current user, SYSTEM, and local
  Administrators. SMTP is loopback-only with blank credentials, so it cannot
  deliver email. Both placeholder and local staging Compose configurations
  validate without starting containers.
- Docker Desktop was not launched because this host may have pre-existing
  containers that could auto-restart, and no operator confirmed they are safe
  to start. No containers or volumes were modified.
- A persistent Docker data disk is present (`docker_data.vhdx`, 21.47 GB /
  20.0 GiB); `docker ps -a` cannot run until the daemon starts, so container and
  volume inventory remains unknown.
- React frontend: `npm.cmd run dev -- --host 127.0.0.1` started Vite 6.4.6 at
  `http://127.0.0.1:5173/`; integrated browser shows the CMRG login page and
  direct HTTP request returns 200. The Vite `/api/health` proxy returns 500
  because port 8000 has no listener. Existing `backend/fieldops.db` is present
  and was not opened or modified.
- `README.md` and `CMRG_ACCEPTANCE_CHECKLIST.md` were inspected and contain only
  NUL bytes. They were left untouched; readable staging-specific procedures
  were added in `STAGING_DEPLOYMENT_RUNBOOK.md` and
  `STAGING_ACCEPTANCE_CHECKLIST.md`.
- The placeholder environment template was not used as a deployment secret
  file. No real credentials, production data, or existing database/volume was
  accessed.

- Backend: `python -m pytest -q` — 80 passed, 20 subtests, 1 upstream Starlette/AnyIO deprecation warning.
- React PWA: `npm test` — 37 passed; `npm run build` — passed.
- Flutter: `flutter analyze` — passed; `flutter test` — 84 passed; Flutter Web release build — passed; Android debug APK build — passed.
- React repeat/source-order cleanup and Flutter repeat runtime are verified; no production/physical-device conclusion is inferred.

> The dated sections below are historical verification snapshots. The latest GPS/geography results and remaining device/staging limitations are recorded at the end of this file.

## Verified locally on 18 November 2026

- Current Android release guard: `flutter analyze` passed; `flutter test` passed (48 tests); debug APK build passed. A release APK build without a private `android/key.properties` keystore failed with the intended explicit signing-configuration error and emitted no release APK. No CMRG release key, HTTPS API origin, or attached ADB device is configured.
- Backend: `python -m pytest -q` — 55 passed, 1 upstream Starlette deprecation warning, 17 subtests passed.
- Backend: `python -m compileall -q app alembic tests scripts` — passed.
- Frontend: `npm test` — 37 passed, including active-time accumulation, fresh GPS capture, rejected-interview recovery, and idempotent partial media cleanup.
- Frontend: `npm run build` — passed.
- Fresh disposable SQLite migration: Alembic upgrade through `0010_idempotent_media_uploads` — passed.
- Backup restore regression: a generated encrypted SQLite database/media backup was restored to new isolated paths; the database integrity, media row and restored media bytes were checked.
- Backup scheduler tests: successful-backup age health check and generated-archive retention behavior — passed.
- Production PostgreSQL configuration tests: reserved password characters remain intact; SQLite and missing credentials are rejected.
- Security regressions: tenant-scoped questionnaire/project/media reads, cross-workspace submission denial, authentication/session revocation and media idempotency were exercised by backend API tests.
- Docker Compose file: `docker compose --env-file .env.example config --quiet` — passed.
- Local Vite development server: `/` and proxied `/api/health` returned HTTP 200; the CMRG landing page rendered in the browser.
- Situation Room regressions verify authorized live WebSocket heartbeat delivery, supervisor-only access, tenant isolation, 90-second stale status and submission/GPS/audio/flag summaries; no authenticated browser or real-device field test was performed.
- Interview duration records foreground active time and persists through draft checkpoints; device background/sleep acceptance remains open. GPS questionnaire capture records a fresh device fix with coordinates, accuracy and capture time. The Upload queue preserves permanently rejected interviews, avoids automatic retries, and can open a correction copy with GPS answers and previous location evidence cleared. Partial media cleanup resumes without resubmitting an already accepted interview. These browser/device workflows still require real-device acceptance.
- Latest analysis/export increment: `python -m unittest test_geofence_verification` — 36 passed, including filtered exports, export audit logging, versioned codebooks, choice frequencies, cross-tabs, numeric summaries and tenant/role checks. `npm test` — 37 passed; `npm run build` — passed. Android debug APK rebuild passed with `JAVA_TOOL_OPTIONS=-Djava.net.preferIPv4Stack=true` after Gradle's file-lock service initially failed to bind. ADB reports no attached phone, so no installation or device acceptance was performed.

## Encrypted React PWA offline-storage increment — 18 November 2026

- Frontend tests: `npm test` — 37 passed, including AES-GCM/PBKDF2 encryption, wrong-key rejection, account-scoped storage, legacy localStorage migration, and IndexedDB media encryption/migration.
- Frontend production build: `npm run build` — passed.
- Reproducible dependency install: `npm ci --no-audit --no-fund` using `package-lock.json` — passed; the subsequent 37 frontend tests and Vite production build passed.
- Real-browser IndexedDB/WebCrypto smoke check — passed: media is stored as ciphertext, decrypts for the owning account, rejects a wrong key, isolates another owner, and migrates an owned legacy Blob.
- Unknown-owner legacy data is intentionally not imported or deleted; ownerless IndexedDB media is detected and retained for an administrator decision. Account identifiers and media lookup IDs remain visible; same-origin scripts can access decrypted data while unlocked.
- Historical note: the 18 November audit reported four high-severity findings through Vite's `tinyglobby`/`fdir`/`picomatch` chain. The later audit recorded above returned zero advisories for the current lock graph. This does not replace release-artifact or cross-ecosystem scanning. Vite dev and preview scripts bind only to `127.0.0.1`.
- Not verified: real-account migration, restart/airplane-mode recovery, browser storage pressure, physical devices, penetration/XSS review, or production suitability. Do not treat this as approval for sensitive live collection.

## Flutter encrypted offline submission increment — 18 November 2026

- Flutter analysis: `flutter analyze` — no issues.
- Flutter tests: `flutter test` — 48 passed, covering encrypted Drift storage, ciphertext/key failures, schema upgrades, legacy-cache migration, immutable outbox payloads, account isolation, transient/permanent failure handling, unchanged retry, GPS metadata preservation, required GPS question validation, adaptive phone/tablet interview width, offline-map byte-limit boundary behavior, acknowledgement cleanup, synchronization race handling, and existing widget/API regressions.
- Flutter Web release build and Android debug APK build passed. Web uses a stub factory and deliberately has no persistent offline database or outbox.
- Native enumerator assignments, pinned questionnaire versions, drafts, and queued submissions share per-user Drift databases encrypted with SQLite3MultipleCiphers. Random 256-bit keys are stored separately through `flutter_secure_storage`; loss of a key for an existing database fails closed.
- A final submission transactionally snapshots the payload and removes the editable draft. Connectivity restoration and app resume trigger foreground sync through the existing authenticated CMRG API; retryable failures preserve the exact payload and stable instance ID. Other 4xx responses are visible in a needs-attention queue and can only be explicitly retried unchanged.
- Android now requests foreground coarse/fine location for explicit GPS capture. Coordinates, reported accuracy, and UTC capture time are included in geofenced and optionally located submissions and remain encrypted in the outbox. This is not continuous tracking or spoofing protection; device accuracy/geofence acceptance remains untested.
- The Flutter renderer supports CMRG's basic `gps` question using a fresh foreground position and includes coordinates, reported accuracy, and capture time in the answer. Full ODK/XLSForm `geopoint` compatibility and actual device permission/accuracy behavior remain unverified.
- Automated host-native storage/service tests pass. Not verified: Android/iOS device runtime and platform key lifecycle, force-stop/restart recovery, assignment revocation during offline fieldwork, authenticated staging API behavior, iOS build/device, encrypted media, and background delivery.

## Flutter encrypted offline media queue increment — 18 November 2026

- Flutter analysis: `flutter analyze` — passed with no issues.
- Flutter tests: `flutter test` — 58 passed. Coverage checks encrypted media persistence after store/database reopen, account isolation, stable-key collision rejection, invalid/unsupported/empty/oversized media rejection, upgrade from encrypted schema v3 with queued submission preservation, server media receipt size/SHA-256 verification, upload-before-submission ordering, placeholder-to-server-ID replacement, retry after a transient upload failure, photo-question read-only gating without secure native storage, and atomic media cleanup after final submission acknowledgement.
- Flutter Web release build: `flutter build web --release` — passed. Web continues to use the offline-store stub and has no durable media outbox.
- Android debug APK: `flutter build apk --debug` — passed. No APK installation or physical-device operation was performed.
- Native offline media bytes and metadata share the existing per-user SQLCipher/SQLite3MultipleCiphers database and its separately stored secure-storage key. The server-compatible per-file limit is 50 MiB.
- Synchronization uses authenticated multipart upload and a persistent idempotency key. A local queue item records the server media ID only after the returned ID, content length and SHA-256 match. Submission answers are transformed only for the outbound request; the encrypted queued snapshot remains unchanged until acknowledgement.
- The final acknowledgement removes the media rows in the same local transaction as the submission and draft. A failed transfer preserves local media. Retry sends the complete media file again with its original idempotency key; chunked/byte-range resume and upload percentage are not implemented.
- Native camera/gallery photo selection and encrypted audio recording/pause/resume/preview are available for assigned enumerators; see the capture increments below. Situation Room supervisor media listing and on-demand preview/download are implemented in React and audited by the backend.
- Not verified: real Android/iOS encrypted-media lifecycle, authenticated staging upload, network interruption on device, server storage recovery, or physical-device Situation Room playback/photo inspection.

## Flutter assigned photo capture increment — 18 November 2026

- Added native camera and gallery choice for assigned photo questions using `image_picker`; iOS camera and photo-library usage descriptions are present.
- The field UI requires an enumerator consent attestation before opening camera/gallery, records the confirmation time with the response, validates JPEG/PNG/WebP file signatures and the 50 MiB limit, writes bytes into the encrypted offline queue, persists the updated draft before replacing/removing a prior media reference, and attempts to remove the picker's temporary copy.
- Camera/gallery questions remain read-only when encrypted native storage, an assigned user/draft, or the submission sync path is unavailable. Web and managers do not receive a path that would submit a local-only media reference directly.
- Flutter analysis: `flutter analyze` — passed; full `flutter test` — 58 passed; `flutter build web --release` — passed; `flutter build apk --debug` — passed.
- This consent value is an enumerator attestation only; it is not independently enforced by the API or a substitute for an approved consent procedure. Picker process-death/lost-data recovery, real Android/iOS capture, actual encrypted storage behavior on device, and media sync through an authenticated staging service remain unverified.
- At the photo increment stage, audio recording and supervisor media inspection were still outstanding; the following sections document their later implementation. Byte-level upload progress and resumable transfer remain outstanding.

## Flutter assigned audio capture increment — 19 November 2026

- Added the `record` and `audioplayers` plugins. Assigned native audio questions require an enumerator consent attestation and microphone permission; Android `RECORD_AUDIO` and iOS microphone purpose strings are configured. Captured photos render an encrypted local preview.
- Capture streams mono AAC at a 64 kbps target and 24 kHz to memory, then persists sequential chunks to the account-scoped encrypted Drift database about once per second and on pause/background. The app does not create a persistent plaintext recording file. A recovered draft can resume from saved chunks after process restart; the latest unflushed in-memory buffer can still be lost on abrupt process termination.
- Stopping creates a bounded (25 MiB) `audio/aac` attachment in the existing encrypted outbox. The assigned interview supports local audio playback, pause/resume, removal, consent metadata, and the existing upload-before-submission/idempotency/receipt-verification path. It displays per-media queued/uploaded/retry-needed status without byte-level upload percentage. Displayed duration is estimated from the target bitrate. This is not a byte-range resumable server upload.
- Drift schema v5 adds partial-audio chunks; host tests cover sequential writes, identical retry, changed-chunk and gap rejection, account isolation, persistence after database reopen, v3-to-current migration, and cleanup during server acknowledgement.
- Backend `python -m pytest -q tests/test_answer_validation.py` — 11 passed; this confirms the existing API accepts audio media answers but does not exercise a live authenticated microphone upload.
- Flutter analysis: `flutter analyze` — passed; full Flutter suite: `flutter test` — 63 passed; Android debug APK and Flutter Web release builds passed.
- `flutter devices` found Windows, Chrome, and Edge only; no Android/iOS device is connected. Actual microphone permissions, AAC interoperability/playback, encrypted storage on device, force-stop recovery, offline reconnect, and authenticated server acceptance remain unverified. iOS build/signing still requires macOS/Xcode.
- Enumerator consent is an attestation saved with the answer, not API-enforced consent or a substitute for the study's approved consent procedure. Supervisor media listing, role and tenant authorization, audit logging, and on-demand browser previews are implemented; byte-level upload progress and device/staging acceptance remain outstanding.

## Supervisor Situation Room media review increment

- Added the authorized Situation Room submission-feed media panel. Supervisors can list media linked to an in-workspace submission and load photo, audio, video, or downloadable attachment previews on demand. Missing stored files are visibly reported.
- The listing and file routes enforce supervisor roles and organization scope; supervisor downloads require a linked submission and pass stored-size/SHA-256 verification. Successful listing and retrieval create audit-log entries; integrity failures are also audited. Media responses set `Cache-Control: no-store` and `X-Content-Type-Options: nosniff`.
- Backend `python -m pytest -q tests/test_geofence_verification.py` — 38 passed (8 subtests); includes role denial, cross-tenant denial, successful retrieval, tamper detection/audit, and response-header checks. `python -m py_compile app/main.py tests/test_geofence_verification.py` — passed.
- Frontend `npm.cmd run build` — passed; `npm.cmd test` — 37 passed. These checks do not replace authenticated browser acceptance, staging storage validation, or physical-device testing.

## Cross-platform baseline — 18 November 2026

- Added the shared-codebase iOS Runner scaffold. Its provisional bundle ID matches the Android application ID; iPhone/iPad portrait and landscape orientations are enabled, and foreground GPS use has an explicit purpose string. The target is scaffolded, **not iOS-build verified**.
- MapLibre 0.28.0 field-map integration: static analysis and automated policy tests are recorded in the current verification run below. The iOS deployment target is 15.5. Native iOS compilation remains blocked because this host has no Xcode/macOS toolchain.
- Mobile map downloads use the OpenFreeMap public style by default, a CMRG User-Agent, and limits of 3,000 tiles, 50,000,000 bytes, and four concurrent requests. The current visible viewport is downloaded at zoom levels 10–14. The public provider is not a production SLA; provider licensing, storage, field coverage, and online/offline behavior still require acceptance.
- Flutter Web map rendering requires `--dart-define=CMRG_MAP_STYLE_URL=<CMRG-hosted-or-contracted-style-url>` because browser MapLibre does not permit the custom User-Agent needed for direct OpenFreeMap requests. Web offline map-region downloads are unsupported. No CMRG hosted style is configured in this workspace.
- The field-map screen captures GPS only after an enumerator taps the location control, shows reported accuracy and timestamp, and does not upload positions or gate interviews. Polygon assignment, offline geofence validation, continuous/background location, and Situation Room integration remain unimplemented.
- Automated analysis/tests and Android/Web builds do not verify map-provider terms, offline area completeness, cache eviction, storage pressure, attribution on physical screens, or GPS permissions/accuracy. No Android/iOS device map test was performed.
- Added filtered CSV/XLSX exports with project, questionnaire, review-status, and inclusive UTC date criteria. The focused backend test passes for CSV/XLSX results and rejects invalid status/date, unknown questionnaire, and validates headers for an empty result.
- Added filtered JSON and GeoJSON downloads using the same workspace authorization and filters. JSON preserves original answer values; GeoJSON emits a standards-shaped FeatureCollection with `[longitude, latitude]` points and null geometry for records without a complete coordinate pair. The focused export regression verifies role denial, filters, raw JSON answer values, GeoJSON coordinates, and existing CSV/XLSX formula escaping.
- Added filtered XML downloads with typed scalar/object/array field representation and the same workspace authorization and query filters. Export regression parses the XML and confirms response values and filtered record counts.
- All successful CSV, XLSX, JSON, GeoJSON, and XML exports now write `submission.exported` audit events with format, non-sensitive filters, and record count; respondent answers are not included. The export regression verifies all five formats are audited without response values.
- Added a React Export Centre in Submission review for data-access roles. The existing React Situation Room component was not changed; frontend tests and the production build pass.
- Added a role-gated Analysis Centre with `/api/analysis/frequency`, `/api/analysis/crosstab`, and `/api/analysis/numeric-summary` for top-level choice and numeric questions. The endpoints filter by questionnaire/project/review status/UTC date and validate responses against each submission's form version. They report counts and missing/invalid data; frequencies include percentages, cross-tabs include row percentages and bounded category/cell sizes, and numeric summaries provide mean/median/mode/min/max with a valid-response cap. Focused API coverage includes authorization, tenant isolation, date/status filters, choice labels, invalid stored answers, and questionnaire-version filtering. Free text, nested/repeat analysis, inferential statistics, and production-scale PostgreSQL testing remain outstanding.
- Added `/api/forms/{form_id}/codebook.json` and a filtered Export Centre download for authorized data-access roles. It includes versioned field paths, labels/translations as represented in schema, type/validation/logic metadata and choices, but no respondent data. Tests verify role denial, tenant isolation, historical/current versions, nested/repeat paths, translated labels, and audit metadata.
- The export implementation filters in SQL but materializes all matching submissions and the XLSX workbook in memory. It is not evidence for 10,000+ interview export performance; background jobs and seeded PostgreSQL load tests are still required.
- Added a responsive interview width cap of 900 logical pixels. A widget regression passed at a 390-pixel phone width and a 1280-pixel tablet width. This is not a substitute for Android phone/tablet and iPhone/iPad visual/device testing.
- At the time of this earlier MapLibre verification, the backend already persisted authorized online enumerator pings and the React Situation Room displayed live/stale status; Flutter had not yet sent or queued location history. The later GPS and geography integration section above records the completed additive Flutter and React work.
- No Xcode/macOS toolchain or Apple devices are available in this Windows workspace. iOS compilation/signing, Keychain behavior, SQLite3MultipleCiphers on iOS, GPS permission flow, app updates, and real-device recovery are blocked pending a macOS/Xcode host and iPhone/iPad.
- Verification after MapLibre integration: `flutter analyze` passed with no issues; `flutter test` passed (48 tests); `flutter build apk --debug` passed; `flutter build web --release` passed. Flutter Web built without a style URL, so its map screen correctly requires `CMRG_MAP_STYLE_URL` at runtime. No iOS build or Android/iOS device map acceptance was possible.
- `flutter devices` found Windows, Chrome, and Edge only. No Android phone/tablet was connected. The complete device-only map/GPS/airplane-mode test sequence was not demonstrated.
- The field-map code does not persist/synchronize location history. No offline location records survive restart or synchronize to the Situation Room yet.
- Android APK compilation and host tests do not verify Android phone/tablet permissions, Keystore protection, GPS accuracy, app lifecycle, or recovery. Separate real Android device evidence is still required.
- Dynamic polygon/GeoJSON assignment, assigned-boundary map packages, offline boundary validation, location queueing, background tracking, and supervisor override are not implemented. Mobile viewport map downloads are implemented but not device-verified. Current backend interview geofencing is circular; no particular city or region is hardcoded.

## Not run / not certified

- No PostgreSQL server was available; Docker was installed but its daemon was unavailable, and no service was listening on localhost:5432. PostgreSQL migrations, authenticated integration, backup, restore and deployment are therefore unverified.
- PostgreSQL offline SQL generation was attempted but the existing schema-aware migration chain inspects a live connection. That failure is not migration validation.
- The Compose backup scheduler has not been run against PostgreSQL. It writes encrypted archives to the local backup volume only; off-site replication, alert delivery, key escrow and production retention remain unverified.
- The SQLite restore drill does not certify PostgreSQL recovery or production RPO/RTO.
- The bounded API load harness at `backend/scripts/load_test_projects.py` has not been run against a seeded staging PostgreSQL deployment. No concurrency/capacity claim is made.
- No penetration test, dependency/container vulnerability scan, privacy review, or clean-machine production deployment has been completed.
- No real Android/iOS device test has been completed for offline persistence, crash recovery, media retry, shared-device isolation, or browser storage pressure.
- ODK Central and live SMS provider integration remain untested.

Do not use live respondent data or describe this build as production ready or certified until the open gates have evidence and the CMRG owner signs off.

## Flutter studio and Situation Room increment — 18 November 2026

- Flutter: `flutter analyze` passed; all 21 Flutter tests passed, including assigned draft restore and cleanup after server receipt.
- Flutter Web: `flutter build web --release` passed with `file_selector` 1.1.0, including a final rebuild after the assignment UI/API changes.
- Android: `flutter build apk --debug` passed with the native file selector plugin, including a final rebuild after the assignment UI/API changes; no physical-device installation was performed.
- Backend: project-scoped questionnaire import, organization-bound project association, and Situation Room analytics regression tests passed (2 targeted API tests); XLSForm parser tests passed (4 tests).
- Backend: project-scoped enumerator directory and existing assignment endpoint passed role, tenant, form-version pinning, and target-count checks.
- Flutter: manager assignment lookup and creation request tests passed; the end-to-end project studio widget test creates a form, assigns an enumerator, and refreshes the assignment summary.
- Frontend: `npm test` passed (32 tests); `npm run build` passed with the Situation Room trend and review-status charts.
- Import parsing remains structural XLSForm support, not universal XForm compatibility. No real CMRG instrument or authenticated live backend/device workflow was used in this increment.
- Native assigned-interview draft persistence uses the existing `flutter_secure_storage` dependency; Android backup is disabled. Widget tests verify scoped restore, stable instance ID, and cleanup after a successful server receipt. Platform encryption and lifecycle behavior have not been verified on physical devices; Web draft persistence is disabled.
- Android debug build's merged manifest was inspected and confirms `android:allowBackup="false"`.

The first final full-suite run exposed test leakage from the process-wide in-memory rate limiter: two access-request tests received HTTP 429 after earlier tests used the same TestClient address. The test setup now resets only that shared test state before each case; the limiter and its production behavior are unchanged. The rerun passed: 64 tests and 20 subtests, with one upstream Starlette deprecation warning.

## GPS and geography integration — 19 November 2026

- Flutter analysis: `flutter analyze` — passed with no issues.
- Flutter tests: `flutter test` — 74 passed at the location/group milestone. Later full suites reached 84 after identity and repeat-runtime increments.
- React: `npm test` — 37 passed; `npm run build` — passed with the extended existing Situation Room, including the final boundary-fit change.
- Backend: `python -m pytest -q` — 74 passed, 20 subtests, one upstream Starlette deprecation warning. The map-data regression verifies workspace project options, boundary response, interview/trail records, offline capture source, and synchronized status; the XLSForm parser regression verifies original source-row order across nested groups.
- Alembic: fresh isolated SQLite migration reached `0014_location_history_project_boundaries`. A separate pre-0014 SQLite database upgraded from `0013_assignment_instructions`; the new capture/receipt timestamps were verified to backfill from legacy `recorded_at`. Both databases were created under the system temp directory; no existing workspace database was opened or modified.
- Flutter Web release build and Android debug APK build — passed after the final location-sync/map changes. iOS compilation still requires macOS/Xcode.
- Not verified: authenticated staging, PostgreSQL, actual OpenFreeMap tile download, physical Android/iOS GPS and airplane-mode recovery, iOS cache retention, or authenticated Situation Room browser behavior. These are not inferred from host tests/builds.

## Flutter grouped questionnaire collection — 19 November 2026

- Flutter analysis: `flutter analyze` — passed with no issues.
- Flutter tests: `flutter test` — 74 passed at the grouped-questionnaire milestone. A widget workflow submits basic questions inside nested, non-repeat groups using the backend's flat answer-name structure; regressions confirm repeats and ambiguous mixed ordering remain read-only.
- Flutter Web release build and Android debug APK build — passed.
- This adds no claim of repeat, relevance/required-expression, constraint, calculation, choice-filter, or full XLSForm/XForm support. Representative CMRG instrument comparison and physical-device acceptance remain outstanding.

## Flutter repeat groups and XLSForm expressions — 19 November 2026

- Flutter analysis: `flutter analyze` — passed with no issues.
- Focused tests: `flutter test test\widget_test.dart test\xlsform_expression_test.dart` — passed. Coverage includes fixed repeat add/remove and row-map serialization, dynamic and nested repeat counts, row position, live calculations/relevance/required expressions, constraints, cascading choice filters, and supported/unsupported evaluator expressions.
- Full Flutter suite: `flutter test` — 79 passed at the repeat/XLSForm milestone.
- Backend submission validation: `python -m pytest -q` — 75 passed, 20 subtests; one upstream Starlette/AnyIO deprecation warning. The existing validator now evaluates supported dynamic repeat counts, limits them to 100 rows, and requires the submitted row count to match.
- Unsupported questionnaire features remain fail-closed/read-only. Photo/audio fields inside repeat rows and full XLSForm/XForm compatibility are not supported. No Flutter APK/Web build, real CMRG instrument comparison, physical-device, or authenticated staging acceptance was run for this increment.

## Human-review selfie identity capture — 19 November 2026

- Backend: `python -m pytest -q` — 80 passed, 20 subtests, one upstream Starlette/AnyIO deprecation warning. Focused API cases cover consent, assignment/tenant scoping, media SHA-256, upload/create idempotency, enumerator submission, supervisor-only review, and restricted media access.
- Backend: `python -m compileall -q app alembic tests scripts` — passed.
- Alembic: an isolated SQLite database stamped at `0014_location_history_project_boundaries` upgraded to `0015_human_review_identity`; the new table (20 columns) and indexes were inspected. The disposable database file was removed. This is a DDL check only, not PostgreSQL or populated-production migration acceptance.
- Flutter: `flutter analyze` — passed with no issues; `flutter test` — 84 passed after the identity-capture increment. Focused identity outbox/sync/widget tests cover queue record handling, the assignment action, SHA-256-checked media receipt, idempotent retry after an interrupted record request, and cleanup after server submission. The native store uses the existing encrypted database; the focused in-memory store test does not independently verify SQLCipher encryption.
- Final repeat/runtime source state: `flutter test` — 84 passed in the latest full suite. Flutter Web release and Android debug APK builds passed for the native source state. The latest suite also verifies grouped sections, repeat fail-closed behavior, and mixed-node source-order handling.
- Security remediation verification: backend suite — 80 passed, 20 subtests after CORS/WebSocket Origin and client-location evidence-label fixes. React repeat cleanup — 37 tests passed and Vite production build passed. Flutter — 84 tests passed in the latest identity/runtime full-suite run.
- Final XLSForm repeat/runtime verification: backend suite — 80 passed, 20 subtests; React suite — 37 passed and Vite build passed after RepeatGroup/source-order cleanup; Flutter — 84 tests passed in the identity/runtime suite. The latest independent source check added 74/74 repeat-expression tests and 4/4 parser source-order tests in milestone runs; the final full-suite count remains 84 and must be kept with the exact source revision when reported.
- Flutter Web release build and Android debug APK build — passed after the identity capture changes. React source was unchanged; its 37-test suite/build result is documented above as the prior baseline, not rerun for this increment.
- Android manifest location declarations — fine/coarse/background location and foreground-location service permissions are declared. iOS manifest location declarations — Always/When-In-Use purpose text and `location` UIBackgroundModes are declared.
- Platform declaration evidence does not establish physical-device permission, background execution, app-killed recovery, OEM behavior, or iOS acceptance.
- Not verified: camera/GPS operation on physical devices, iOS compilation (requires macOS/Xcode), authenticated staging, PostgreSQL, production media retention/encryption, or consent/privacy policy acceptance. No liveness or facial-match capability is implemented or claimed.
