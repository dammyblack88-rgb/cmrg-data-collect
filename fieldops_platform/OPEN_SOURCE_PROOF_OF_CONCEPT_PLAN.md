# CMRG Data Collect - Open-Source Proof-of-Concept Plan

**Status:** Proposed test plan only. No alternative platform was installed or deployed, and no integration PoC was run during the 2026-11-19 review.  
**Purpose:** Select a supportable form/offline architecture and prove the user's real field workflow before feature migration or SurveyCTO replacement.

**Architecture guardrail:** Keep Flutter as the primary CMRG field-enumerator application; retain React for management and the Situation Room. Keep FastAPI/PostgreSQL as the only policy and data source. Do not create a second enumerator app, duplicate the React dashboard, deploy an alternative platform for experimentation, or migrate routes/data before an approved evidence-based decision. Flutter Web is an existing online-capable client, not an accepted React replacement or offline-interview client.

## Nigeria regional offline-map and routing design gate

This is a design/approval gate, not an implemented service or downloaded
dataset.

1. Preserve `maplibre_gl 0.28.0` and the existing bounded viewport download
   path until a separate MapLibre migration/device PoC passes. Do not replace
   the native map or add a routing plugin by default.
2. Obtain CMRG legal/product approval for ODbL attribution, redistribution,
   package update and state/national data scope. Use approved regional PBF
   extracts or another licensed data source; never scrape OSM tile endpoints.
3. Build a versioned package manifest containing source name/version/hash,
   geography, style/assets hashes, attribution text, build date, package
   maximum size, and supported Android/iOS minimums. Do not expose signed
   provider URLs or credentials in local metadata.
4. Separate display packages from routing graphs. Evaluate GraphHopper or
   Valhalla only in a disposable PoC after target device/resources, graph
   size, route quality, update and fallback behavior are defined. Existing
   geolocation remains the source of interview position; routing is advisory
   and must not alter submission/geofence acceptance.
5. Package only synthetic or CMRG-approved regions first. Add state/LGA
   coverage assertions, map attribution rendering, zoom/label coverage,
   offline search if required, storage eviction, app reinstall/update,
   rollback and checksum verification.
6. Device gates: approved Android/iOS models, airplane mode, app/process
   restart, low storage, low battery, 30-day-old package and changed-style
   warnings. A style change or download timestamp does not prove tile-data
   freshness; warn and require refresh.
7. Routing gates: on/off-network route parity, wrong-way/edge cases, route
   graph/date, no paid service dependency, battery/CPU, and explicit fallback
   to a visible map/list. No implementation is approved until CMRG accepts
   licence, support, privacy and operational owners.

## Current blockers and inputs

- No `.xls` or `.xlsx` questionnaire fixtures were found in the repository workspace. The form-engine comparison cannot begin until CMRG supplies representative, approved questionnaires.
- No actual Android device acceptance was performed in this audit. The current Flutter source has a bounded interview renderer and encrypted native Drift/SQLite3MultipleCiphers storage for assignments, pinned forms, drafts, and finalized submission outbox. Host tests and Android APK/Web builds are not physical-device, GPS/media, key-lifecycle, or live authenticated API acceptance.
- CMRG's own acceptance checklist states that ODK synchronization, attachment transfer, offline restart, PostgreSQL, real-device and load tests remain incomplete.
- Cross-browser responsive/accessibility acceptance is not recorded. Flutter Web compiles but has no persistent interview store/outbox; iOS and desktop-native Flutter builds are unverified. Consult [CROSS_PLATFORM_COMPATIBILITY_MATRIX.md](./CROSS_PLATFORM_COMPATIBILITY_MATRIX.md) before making any platform support claim.
- Use synthetic respondent records unless CMRG privacy owners explicitly approve a controlled, de-identified sample. Never copy production respondent data into a PoC environment.
- PostgreSQL staging and actual backup restoration have not been verified. Do not start a new Compose project until the Docker daemon is safely available and existing containers/volumes have been inventoried.

## Competing approaches to test

| Option | Test question | Expected strengths | Stop condition |
|---|---|---|---|
| A. Current CMRG Flutter baseline | Do the real approved CMRG forms work correctly in the existing renderer and offline stores, with no silent unsupported behavior? | Preserves current branding, auth, assignments, encrypted native offline design, and the CMRG source of truth. | Fail/hold assignment for any unsupported construct, value mismatch, data loss, or unresolved device/key/media recovery defect. Do not rebuild existing storage to run the test. |
| B. Existing Flutter Web versus React Web task coverage | Which manager/supervisor tasks exist in Flutter Web today, and which React tasks have no current Flutter Web counterpart? Do overlapping tasks meet the same role, browser, responsive, accessibility, and performance requirements? | Tests the shared-codebase hypothesis without changing the backend or building a duplicate dashboard. | Do not assume missing Flutter Web routes exist; record them as gaps rather than implementing them during this assessment. Flutter Web has no durable offline interview store. Stop migration consideration if feature parity or measurable total-cost benefit is not demonstrated. |
| C. ODK documented compatibility reference | Which required CMRG constructs and workflows correspond to documented ODK/XForms behavior, and which gaps require investigation? | Uses the existing public specifications and documentation without adding another client, service, or database. | Documentation is not an executed runtime test. Do not install ODK Collect or Central for routine experimentation; a runtime comparison requires a concrete unresolved gap and separate approval. |
| D. ODK Collect/Central runtime comparison (not currently approved) | If a concrete gap remains, would an isolated ODK runtime test resolve a specific CMRG decision? | Could answer a bounded compatibility question with synthetic data if approved. | Not part of the current PoC. Do not install/deploy unless CMRG separately approves a written purpose, isolation plan, operator safety check, and cleanup/rollback. Never create a second production source of truth. |
| E. Additive CMRG OpenRosa adapter (only after the comparison) | Can Collect operate directly against CMRG's assignment-scoped API and write one normalized record to CMRG? | Avoids a production Central/Kobo database and retains CMRG authorization/review. | Do not implement until the current Flutter baseline and candidate behavior are measured. Stop if tenant/assignment/version/media/idempotency guarantees cannot be met or if a distinct app is unacceptable. |
| F. Survey Solutions or Kobo comparison (only if a specific requirement warrants it) | Does a documented feature unavailable in CMRG/ODK materially justify a separate stack and license/operations model? | Useful mature systems and workflow references. | Not a first PoC path. Stop without legal/licence approval, a defined requirement, and a plan preventing competing source-of-truth data. |

Use approved fixtures and expected-answer cases for A. Compare required features against C's documentation, not assumed runtime behavior. D is not approved by this plan and cannot replace a direct CMRG adapter test. Enketo is archived and is not a primary candidate. JavaRosa may be considered only for a separately approved semantic investigation; it is not a Flutter UI or Web engine.

## Test fixtures

After CMRG supplies actual instruments, select a representative set that includes:

1. Basic text, integer/decimal, date/time, single-select and multi-select.
2. Required, custom constraint messages, relevance/skip rules, calculations, and references to prior answers.
3. Cascading choices and translated labels/hints/choices in every required language.
4. Nested groups/repeats, repeat add/remove, fixed and dynamic counts, and repeat-position expressions.
5. GPS/geopoint, photo, audio, signature/file, and any actual CMRG media appearance/quality rules.
6. A large/complex questionnaire and any instrument with known unsupported expressions or special characters.

For each form, record original file hash, source version, pyxform diagnostics, XForm version/hash, required feature list, expected-answer fixtures, and known unsupported behavior. Do not invent a questionnaire to stand in for CMRG instruments.

## XLSForm/ODK compatibility remaining gaps

- Synthetic pyxform conversion and React/Flutter questionnaire vectors pass,
  but Java/ODK runtime validation has not passed and no approved CMRG XLSForm
  fixture has been supplied. `pyxform validate=True` and an actual XForms
  runtime remain blocked until Java and representative real instruments are
  available.
- Supported features are currently limited to the documented workbook subset:
  flat/nested groups and repeats, basic fields, choice lists, translations,
  relevant/constraint/calculation expressions, choice filters and fail-closed
  unsupported diagnostics. Review the importer/exporter source tests before
  claiming support for external appearances, special widgets, external choice
  files, begin/end fields, metadata, attachments, body/sheet features or
  vendor-specific extensions.
- Bidirectional ODK Central synchronization and attachment transfer are not
  implemented or runtime-tested. The existing ODK integration routes are
  administrative reference/push endpoints, now restricted to platform/super
  administrators and requiring HTTPS `ODK_CENTRAL_URL` in production.
- A real compatibility gate must compare source XLSForm hash, imported schema,
  exported workbook hash, generated XForm hash, expected Android/React answers,
  multilingual labels/choices, repeat row behavior and submitted XML/JSON
  reconciliation. Conversion success alone is not compatibility evidence.

## Questionnaire Studio and AI acceptance gates

| Requirement | Current finding | Gate before claiming completion |
|---|---|---|
| Visual builder | React and Flutter create basic flat questionnaires with different field lists. New builder schemas are versioned, and React uses server-side structural/type diagnostics; neither visual editor authors the complete research construct set. React's raw JSON editor is not a visual substitute for sections, logic, repeats or translations. | Test add/edit/remove/reorder, sections/repeats, choices, required/constraints, logic, calculations, translations, capture fields, preview and validation on the canonical schema. Unsupported features must be blocked and explained; warnings do not prove execution parity. |
| AI generator | No generation UI/API/provider or AI behavior is implemented or tested. | Obtain approved provider/hosting and privacy/security/retention terms first. Generate schema-constrained drafts only; validate output; never auto-publish; require a human editor/reviewer and explicit publish action. Reject hallucinated/unsupported schema constructs and test prompt injection and refusal/error behavior. |
| Shared schema/engine | Version-1 structural/type diagnostics now exist, but React JavaScript, Flutter Dart and Python validation remain separate bounded implementations. Six shared expression vectors run on all three evaluators; this is not questionnaire-level parity, and server preflight still does not syntax-check expressions. | Expand shared golden form/answer/error fixtures and run them on every target runtime and the server. If literal single-engine reuse is required, complete a technical feasibility/maintenance decision before implementation. |
| XLSForm export | A version-specific manager-only export route and React download action now produce a fail-closed supported subset; synthetic round-trip tests pass. No approved real CMRG questionnaire is available. | Export/import approved real instruments with source version/hash; validate with an approved independent XLSForm toolchain; compare translated labels, choices, logic, repeat structure and unsupported-feature diagnostics. Do not equate workbook generation with ODK/XForms execution compatibility. |
| Review and version lifecycle | Immutable form versions and assignment pinning are implemented/tested; current create/publish operations persist versions immediately. | Add a non-assignable draft, preview/validation report, reviewer approval/audit and publish gate. Prove a new version cannot mutate an existing assignment, offline draft, or submission. |

## Phases and exit gates

### Phase 0 - Baseline, licence, and privacy gate

- Obtain approved CMRG form fixtures and define the in-scope SurveyCTO behaviors.
- Lock the exact upstream/package versions and generate a dependency/native SBOM.
- Resolve the currently pinned `record` package/native dependency licence provenance before production distribution; its presence in the app is not a license approval or a reason to add another recorder.
- Do not add a renderer or dependency until the current runtime's measured gaps justify it; Enketo's archived status makes it unsuitable as an assumed production dependency.
- Define location/selfie/audio/call consent, retention, and access policy.
- Establish isolated PostgreSQL staging only after safe Docker inventory; do not point at or migrate the production database.

**Exit:** named owners and approved test inputs exist; no unresolved licence/security blocker for components entering the next phase.

### Phase 1 - Form semantics and renderer parity

- Convert each supplied XLSForm with pinned `pyxform`.
- Render/execute the fixtures in the existing CMRG Flutter/React paths and compare required constructs with the official ODK/XForms specifications and documentation. Do not install ODK Collect; a runtime comparison requires a concrete unresolved gap and separate approval.
- Compare question order, language, relevance, required state, constraints, calculated values, repeat rows, choice values, and final serialized answers.
- Preserve engine diagnostics; unsupported question types are now rejected by the importer, and unsupported expressions/types must remain visibly blocked rather than silently downgraded.
- Test large form performance on the target low-memory Android device.

**Exit:** every form feature declared in-scope has matching expected values across the selected Android/Web path, or a written explicit exclusion is approved before field assignment.

### Phase 2 - CMRG API and authorization adapter

- Implement only additive adapter changes in a protected branch after the architecture is approved.
- Ensure the client gets only the current account's assigned questionnaire and exact version.
- Map CMRG auth, roles, project, enumerator assignment, submission validation, duplicate keys, media ownership, review, and audit.
- Prove that Central admin credentials never reach the client and no duplicate database is created.
- Test concurrent same-instance submission and changed-payload conflict handling.

**Exit:** role/tenant/assignment matrix passes against disposable PostgreSQL; existing React API contract tests continue to pass.

### Phase 3 - Android offline storage and recovery

- Preserve the existing encrypted Drift/SQLite3MultipleCiphers store and transactional submission outbox; do not rebuild them. Confirm encryption/key and media handling before any sensitive test data is used.
- Exercise draft save at question boundaries, app force-stop, OS process reclaim, phone reboot, account logout/switch, storage full, and session expiry.
- Verify media capture and encrypted local media/outbox behavior separately; use stable IDs/hashes and durable server receipts.
- Interrupt network at every upload/submit boundary, retry, and compare client/server hashes and accepted row counts.
- Treat current foreground/network-resume retry as the required path; treat Workmanager/background delivery as optional and best-effort only.

**Exit:** zero silent data loss; duplicate submissions/media are rejected or return the original receipt; every unsent item remains visible and recoverable after process/device restart; encryption/key-loss behavior is documented and tested on target devices. Flutter Web remains online-only unless a separate browser-storage design is reviewed and accepted.

### Phase 4 - Physical Android field workflow

Use at least two representative Android devices (one target low/mid-range device and one current device), actual SIM/Wi-Fi conditions, and CMRG-approved test sites:

- Grant/revoke GPS, camera, microphone, and notification permissions; test approximate/low accuracy and no GPS.
- Record actual location accuracy distributions and timestamps. CMRG must set the acceptance threshold before tests; report p50/p95 and geofence false accepts/rejects rather than promise street-level precision.
- Exercise geofence inside/outside/boundary, offline capture and reconnection.
- Capture photos and audio offline; pause/resume, force-stop, incoming call, noisy and quiet environment, permission loss, and upload interruption.
- Compare live enumerator status in the unchanged React Situation Room; test stale status, WebSocket reconnect, tracking pause, and tenant isolation.
- Test self-check-in only if approved; validate user consent and describe it as a captured image, not proof of identity/liveness.

**Exit:** all supported-device cases pass; no background-tracking capability is claimed unless explicitly proven on the supported OS versions and disclosed to enumerators.

### Phase 5 - Web and browser persistence

- Test agreed current Chrome, Edge, Firefox, and Safari versions on desktop; Android Chrome and iOS Safari on physical devices.
- Inventory existing Flutter Web manager/online routes against the React manager/supervisor task list; explicitly mark absent routes as gaps. Test overlapping routes for responsive behavior, keyboard and screen-reader access, touch targets, exports, maps, real-time feeds, error handling, startup/performance, and lower-spec hardware. Do not implement missing or duplicate dashboard features for the comparison.
- Test installability, TLS permissions, tab duplication/concurrency, private browsing, storage quota/eviction, refresh, browser close/reopen, current React PWA encrypted offline behavior, online Flutter Web flows, and reconnection.
- Do not implement Drift Web as part of this PoC. Flutter Web deliberately does not persist interview drafts, assignments, forms, or the outbox.
- Test maps/camera/microphone behavior separately; unsupported browser features must fail clearly.

**Exit:** web storage durability limits and client parity are documented; Flutter Web remains online-only for interviews. Do not replace React unless all required workflows pass and CMRG approves a written net-cost, accessibility, security, migration, and rollback plan. If not, keep the current hybrid architecture.

### Phase 6 - React Situation Room and live communication

- Keep existing React maps and review screens.
- For locations, verify a live event reaches the correct organization's supervisor view and no other tenant.
- Only if approved, run a LiveKit self-hosted call PoC with short-lived room tokens, TLS, TURN, reconnect, call teardown, and capacity metrics.
- Keep persistent chat and call audit/consent policy in CMRG, not in the SFU.

**Exit:** auth, tenant isolation, consent, retention, and network operations pass; otherwise do not enable calls in the pilot.

### Phase 7 - Independent field pilot, load, and release gate

- Use a controlled pilot with agreed synthetic or consented/de-identified cases, trained enumerators and supervisors, incident response, and rollback to React/SurveyCTO.
- Publish the cross-platform matrix with build, host-test, browser, and physical-device evidence kept distinct. Do not label Android/iOS, desktop OSes, browsers, tablet layouts, or accessibility as supported until the corresponding workflow is tested.
- Verify the Android field app on phones and tablets and the shared iOS client on iPhone/iPad. Native Windows/macOS/Linux Flutter apps are out of scope unless an approved requirement justifies desktop builds and their own acceptance cycle.
- Independently verify questionnaire output, offline recovery, duplicate prevention, failed media uploads, GPS/geofence behavior, permissions, audit, backup/restore, and exports.
- Load-test the PostgreSQL staging deployment using a CMRG workload model: concurrent enumerators, number/size of forms, GPS frequency, attachment mix, synchronization bursts, and supervisor traffic. Measure p50/p95/p99 API latency, error rates, DB pool saturation, CPU/memory, upload throughput, queue drain time, and storage growth.
- Seeded `10,000`-project database smoke tests do not establish concurrent fieldwork capacity. Publish both workload and measured results.
- Run external security review and a full encrypted backup restore with media/database reconciliation.

**Exit:** independent report signed by CMRG pilot owner; all high/critical issues closed; rollback rehearsed; production operations, privacy, backups, support and on-call owners accepted.

## Required evidence package

The pilot record should contain:

- exact device/OS/browser/app/build and network matrix;
- exact form fixture hashes, conversion/engine versions, and compatibility findings;
- per-case steps, expected/actual results, logs, screenshots where safe, and defect links;
- offline recovery and idempotency evidence with database/media reconciliation;
- GPS accuracy and geofence statistics, with pre-agreed thresholds;
- upload duration, failure/retry, storage and battery measurements;
- security, privacy, SBOM/licence, backup/restore, and load-test reports;
- acceptance signatures and rollback instructions.

## SurveyCTO exit decision

Do not cancel SurveyCTO based on a reuse percentage, local build, single successful interview, or database smoke test. Keep it until the independently tested CMRG pilot passes, all release blockers are closed, and CMRG leadership formally accepts the operational risks and rollback plan.
