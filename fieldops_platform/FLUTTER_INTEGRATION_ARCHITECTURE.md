# CMRG Data Collect - Flutter/Open-Source Integration Architecture

**Status:** Preservation-first architecture assessment; no frontend migration is approved.  
**Preservation rule:** Existing React, FastAPI, SQLAlchemy/Alembic migrations, PostgreSQL records, API contracts, and React Situation Room remain in place.

## Recommendation

Keep the existing FastAPI API and PostgreSQL database as the sole source of truth. Preserve Flutter as the primary CMRG enumerator application for Android and the intended shared iOS client. Retain the existing React management console and Situation Room. Both clients must use the existing authenticated APIs; neither may connect directly to PostgreSQL or create a competing identity/project/submission store.

## Flutter-first field strategy and Web decision

The recommendation from Fiverr developer Muhammad Zain—that Flutter can share Android, iOS, and Web code—is a valid architecture hypothesis, not proof that every client has equivalent workflows or lower total cost. The present code already preserves one Flutter codebase for field clients and a separate React web console.

| Option | Current evidence and benefits | Gaps and risks | Decision |
|---|---|---|---|
| **Current hybrid: React Web + Flutter field app** | React management/Situation Room tests and production build pass. Flutter preserves the existing field authentication, assignments, bounded questionnaire runtime, native encrypted offline store, and supported media outbox. Both use FastAPI and the same CMRG source of truth. | Android is debug-build/host-test verified but not device-accepted; iOS is scaffolded but has not been built. React browser/device acceptance and full offline field acceptance remain open. | **Safest current architecture.** Flutter stays central for enumerators; React remains the established supervisor/manager surface. |
| **Flutter-first Web: Flutter Android/iOS plus Flutter Web replacing React** | Flutter Web release build passes, and some management/assignment flows share Flutter code. A single UI implementation could reduce duplicated presentation logic if real parity and maintainability savings are demonstrated. | Flutter Web has no persistent interview store/outbox; it is online-only. The React Situation Room and management/reporting flows are not proven at feature, accessibility, responsive, browser, or performance parity. A Web build does not prove a usable dashboard. Rewriting working React screens would create migration and regression risk. | **Do not replace React now.** Evaluate existing Flutter Web surfaces against role/task parity only; do not build a parallel replacement dashboard. |
| **Flutter desktop apps for Windows/macOS/Linux** | Flutter has desktop targets in its ecosystem. | This CMRG app has not been built or accepted on desktop targets; plugin, storage, media, packaging, and update behavior are unknown. Browser delivery already serves the management use case. | Not a current target. Consider only after a specific offline/native desktop need and a separate support case are documented. |

Flutter Web has no demonstrated advantage over React for the current Situation Room beyond potential shared UI code. It does not inherit React's PWA storage behavior, and Flutter interview persistence is deliberately disabled. The current evidence therefore favors the hybrid architecture; no React route, database, API, or feature should be migrated now.

If CMRG later approves consolidation, use a gated route-by-route plan: define a role/task inventory from the React console; test the existing Flutter Web client against it without duplicating features; require visual/responsive/accessibility, browser, runtime performance, and data/API parity; approve a written cost/operational and rollback plan; then replace one low-risk surface at a time behind reversible routing while keeping FastAPI/PostgreSQL and React rollback available. Do not dual-write or migrate records. If parity or net maintenance savings are not proven, retain React.

Cross-platform build/source evidence, limitations, and acceptance gates are tracked in [CROSS_PLATFORM_COMPATIBILITY_MATRIX.md](./CROSS_PLATFORM_COMPATIBILITY_MATRIX.md). It distinguishes build verification from actual platform support.

Use an evidence-first compatibility review before changing the current renderer:

- Convert real XLSForms with pinned `pyxform` and store a generated XForm plus CMRG's normalized schema as an immutable version artifact.
- Test the current CMRG Flutter renderer against approved instruments and expected-answer fixtures; compare coverage with official ODK/XForms documentation without installing a second mobile app.
- ODK Collect is a separate Android application, not a Flutter component; JavaRosa provides form semantics, not a Flutter UI or Web engine. Consider a runtime comparison only if a concrete compatibility gap requires it and CMRG separately approves an isolated device test.
- Enketo Core is archived and is not a PoC or production candidate unless CMRG explicitly accepts an owned fork, patch plan, and independent security review.
- Preserve the current CMRG collection flow. Its encrypted native offline storage and media outbox already exist in source and host tests; physical-device and staging acceptance remain open.

This is the most credible way found to reuse mature XForms semantics without introducing ODK Central or Kobo as a competing backend. If the engine PoC fails lifecycle/security gates, pause engine adoption and report the gap rather than claim parity.

## Target shape

```text
Flutter Android / iOS enumerator clients
  - existing CMRG bearer auth and role-aware UI
  - existing Flutter renderer with explicitly bounded supported constructs
  - encrypted local DB + media store + transactional outbox
  - camera / audio / GPS plugins
            |
            | HTTPS, existing contracts plus scoped additive adapters
            v
Existing FastAPI backend (authorization and business rules)
  - existing projects, assignments, form versions, submissions, media, GPS, audit
  - additive XLSForm/XForm and OpenRosa compatibility adapter
  - short-lived LiveKit room-token endpoint only if approved
            |
            v
Existing PostgreSQL database and existing media/backup storage

React Web remains the manager/supervisor console and Situation Room
  - existing authorized WebSocket location feed and map
  - CMRG-specific review, assignment, incident, and audit workflows

Flutter Web remains an existing online-capable client, not a React replacement
  - no persistent interview drafts, assignments, forms, or outbox
  - evaluate role/task parity before any future migration decision

Optional external services (not a source of truth):
  - approved MapLibre tile/style host
  - self-hosted LiveKit SFU/TURN for explicitly invited calls
```

PostGIS, if later justified by measured spatial queries, is an extension to the existing PostgreSQL database. It is not a new database or an authentication layer.

## Integration boundary by component

### 1. Forms and versioning

1. Import an XLSForm through the existing authenticated CMRG project-manager workflow.
2. Convert using a pinned `pyxform` version in a temporary, resource-limited worker/process. Keep the original file, conversion result, diagnostics, and content hash tied to one immutable `FormVersion`.
3. Reject or clearly mark constructs that the selected runtime does not support. Never silently replace an unknown question or expression with a text field.
4. Store assignment-to-version references in the existing CMRG database. Offline clients download an immutable version and never silently switch a draft to a new version.
5. Expose both the existing CMRG form payload and, if PoC proves necessary, an OpenRosa/XForm representation from additive FastAPI routes.
6. Validate answers with the same versioned schema on the server. An engine's client-side constraint evaluation is a UX aid, not an authorization or data-integrity boundary.

The current CMRG importer/engine supports a bounded subset. JavaRosa can evaluate XForms on Android but supplies no Flutter renderer. Enketo is archived and is not part of the current comparison plan. Maintain a cross-engine fixture suite and publish the supported subset before assigning forms.

### 1A. Visual authoring, AI generation, and one validated execution contract

The current React and Flutter editors create basic questions, support accessible up/down ordering, and author one-level ordinary sections; React also provides a raw schema JSON editor. Neither editor provides nested/repeat authoring, translation workflows, or full logic/calculation/constraint authoring. The two editor type lists differ. A versioned server validator and bounded version-specific XLSForm exporter now exist, but execution/validation remains split across JavaScript, Dart, and Python. Therefore the requirement for one universal validated engine is **not met**.

No AI questionnaire-generation UI, API route, model adapter, provider configuration, or generation test was found in the inspected source. Do not present starter fields or templates as AI output. No external model should receive CMRG instruments or respondent data without a CMRG-approved privacy, security, retention, and provider decision.

Target workflow, after a schema/engine decision:

1. Visual authoring, XLSForm import, and any approved AI provider produce the same versioned canonical questionnaire draft.
2. A server-side schema validator rejects malformed or unsupported constructs and returns actionable field-level diagnostics. Client-side execution is also tested against the same conformance vectors; server validation remains authoritative.
3. AI may create/edit a draft only. It cannot call the publish endpoint. A named human must preview, edit, approve, and explicitly publish.
4. Publishing creates an immutable version; assignments remain pinned. Updating a questionnaire must not rewrite open drafts or already submitted response schemas.
5. XLSForm export is now a separate, version-specific questionnaire capability; current submission exports remain data exports. The writer supports only a bounded schema subset and rejects unknown properties or ambiguous ordering. Synthetic round trips pass, but approved CMRG instrument comparison and independent XLSForm/ODK validation remain required; do not infer full compatibility from workbook generation.

Continue expanding the versioned schema and build cross-runtime golden tests; then add nested/repeat and advanced visual authoring, the human review/approval lifecycle, and broader import/export diagnostics. Validate the existing export with approved real instruments and an independent XLSForm toolchain. Decide whether “same engine” requires one shared runtime binary or a proven equivalent implementation before migrating React or replacing Flutter's current bounded runtime.

### 2. OpenRosa and ODK interoperability

The existing `/api/integrations/odk/...` endpoints require an administrator and proxy to an external Central server. They currently provide Central health/projects/forms/XML/CSV access and submission proxying; this is not a CMRG-facing OpenRosa adapter or two-way synchronization.

If compatibility is approved, add an additive FastAPI adapter over the existing database:

- Advertise only forms assigned and authorized for the current CMRG account.
- Serve the exact assigned immutable form version and attachments.
- Accept OpenRosa XML only after mapping the CMRG identity, project, assignment, and version; validate and normalize into the same `Submission` rows.
- Reuse server-side idempotency and media ownership; reject conflicting instance IDs.
- Persist adapter errors/audit events and return protocol-correct errors. Do not bypass assignment review or create a parallel Central data store.
- Use a scoped, short-lived credential exchange where the client/engine cannot safely use the normal CMRG bearer flow. Never embed ODK Central administrator credentials in the Flutter app.

ODK Central API documentation remains an interoperability reference. No Central service is planned for routine experimentation; any runtime test requires a concrete unresolved requirement and separate approval. Do not synchronize silently into two authoritative stores.

### 3. Offline, local persistence, and synchronization

The target structured store remains Drift with encrypted SQLite on Android and a separately evaluated browser storage path on Web; plain SQLite/Drift and IndexedDB are not encrypted by default. Native Flutter assignments, pinned questionnaire snapshots, interview drafts, finalized submissions, and supported photo/audio media outbox items now use Drift with SQLite3MultipleCiphers. The Web client deliberately has no persistent Flutter offline store or outbox.

**Android encrypted database:** Drift's [encryption guide](https://drift.simonbinder.eu/platforms/encryption/) documents SQLite3MultipleCiphers through the `sqlite3` 3.x build hook (`source: sqlite3mc`) and `PRAGMA key` before database use. The legacy `sqlcipher_flutter_libs` package is marked end-of-life on pub.dev; do not add it. The Flutter package pins `sqlite3` 3.9.1 and selects the SQLite3MultipleCiphers build. Assignment snapshots, opened immutable questionnaire versions, interview drafts, finalized submissions, and supported media outbox items are stored in per-user Drift database files under app support storage. A random 256-bit key is persisted separately through `flutter_secure_storage`; a missing key for an existing database fails closed. The store verifies cipher support before key setup, validates the database on open, and migrates older secure-key-value cache entries only after the encrypted write succeeds. Host-native tests verify ciphertext bytes, correct-key reopen, wrong-key rejection, media persistence, and migration. Android APK compilation passed, but no Android device/emulator is available to verify native runtime behavior, Keystore protection, backup/restore, or key rotation. Do not treat the current build as device-certified or use it for live respondent data. Never derive the database key from or store it alongside the bearer token.

**Flutter Web strategy and limitation:** Flutter Web draft/cache persistence remains disabled. The existing React PWA separately encrypts account-scoped respondent records, questionnaire caches, profile data, and queued media with WebCrypto AES-GCM before browser storage, using a separate passphrase-derived key held in memory while unlocked. Account-scoped legacy data is migrated; unowned legacy content is not attributed to an account and may remain plaintext. This protects copied ciphertext at rest, but same-origin JavaScript running during an unlocked session can still access/decrypt data; XSS, browser extensions, shared unlocked devices, private-mode behavior, and storage eviction remain risks. Web storage has no dependable hardware-backed key store or guaranteed durability. Do not approve sensitive-data collection in Web until CMRG accepts these limits and browser/device acceptance passes. Treat a browser CryptoKey persisted in IndexedDB as insufficient against same-origin script compromise.

For both platforms, encryption does not replace account/tenant isolation, authorization, retention, or secure deletion. Fail closed if encryption setup or key retrieval fails. Test process/device restart, wrong-key rejection, key loss/rotation, account switching, logout/lock, disk-full behavior, database integrity, and media encryption before storing respondent data.

**Current Flutter increment (November 2026):** Native enumerators cache assignments, opened immutable questionnaire versions, drafts, and finalized immutable submissions in per-user encrypted Drift databases. Supported photo/audio attachment bytes and metadata use the encrypted offline media outbox. Transport failures may use cached assignments/forms during an authenticated app session; HTTP authorization/server errors fail closed. Existing secure-key-value assignments, forms, and drafts migrate after an encrypted write. The transactional outbox preserves stable instance IDs and exact payloads, deletes the editable draft when the final snapshot is stored, retries on connectivity restoration/app resume, and clears queue/draft/media data after server acknowledgement. Non-retryable 4xx responses remain visible for supervisor resolution and can be manually retried unchanged. Android application backup is disabled. Web cache/draft/outbox persistence remains disabled. Offline session restoration after app restart and guaranteed background delivery are not implemented. Flutter tests cover owner/version scoping, encrypted bytes, key loss/wrong-key failure, schema/legacy-cache migration, outbox immutability, retry classification, acknowledgement cleanup, media persistence, and HTTP 403 denial. Physical-device encryption, lifecycle, backup, revocation, and recovery acceptance remain blocked.

Minimum local model:

- account/workspace identifier and active-user binding;
- immutable questionnaire/version/hash;
- assignment identity and last confirmed state;
- draft answer snapshot and monotonic local revision;
- queued submission UUID/idempotency key and payload hash;
- media records with local path/blob, SHA-256, type, size, upload receipt, and parent interview;
- explicit states: `draft`, `queued`, `uploading`, `retryable`, `needs_attention`, `submitted`, `rejected`.

Sync ordering:

1. Re-authenticate or refresh using the existing CMRG session rules.
2. Recheck assignment and form-version authorization before final submission.
3. Upload each media item using a stable account-scoped idempotency key and verify the returned hash/receipt.
4. Submit the interview once using a stable instance UUID and exact form-version ID.
5. Persist the server receipt and clear local media only after a verified submission receipt.
6. Preserve permanent 4xx/conflict failures for human review; retry only safe transient failures with bounded backoff.

Use foreground/network-resume sync as the guaranteed path. Android WorkManager/iOS background tasks may accelerate retries but OS scheduling is best effort. Workmanager's Web support is experimental and browser-dependent. Never claim background sync will occur while a browser is closed.

### 4. GPS, geofence, and map

Use `geolocator` as a device API only after Android permissions and foreground/background behavior are tested. Submit latitude, longitude, accuracy, capture time, and permission/provider status to the existing server-side geofence decision. A GPS fix is not proof of respondent presence and can be spoofed; treat it as a quality signal.

Use MapLibre for Flutter map rendering only if its offline/style/tile behavior passes the tile-source and device PoC. Tile licensing, attribution, privacy, and availability are separate from the SDK. Keep the current React Situation Room map and existing `/api/location` + `/api/live/{org_id}` interface; do not migrate that UI in this milestone.

Location tracking should be assignment-scoped, visible, consented, pauseable, and retention-limited. Do not infer continuous live tracking from browser capabilities or a foreground GPS plugin.

### 5. Camera, audio, and verification

`camera` and `record` are capture primitives, not identity/fraud products. For an optional selfie check-in, disclose purpose and retention; do not describe a photo as liveness or identity proof. Avoid face recognition unless separately approved and independently assessed.

For audio, test native/browser codecs, pause/resume, file finalization after interruption, microphone revocation, storage-full behavior, and resumable upload. An amplitude API may support a simple noisy-environment warning on some platforms, but it is not a validated noise classifier. Keep recording user-controlled and show clear active recording state.

### 6. Situation Room calls and chat

Keep all assignment, review, chat authorization, and audit policy in CMRG. If LiveKit is approved:

- FastAPI authenticates and issues short-lived tokens limited to one authorized project/room and call purpose.
- The client never receives server API secrets.
- Record only the minimum call metadata/audit event required by policy. Default to no recording or transcription unless explicitly approved with consent and retention rules.
- Use LiveKit for real-time audio/video transport only. Implement persistent CMRG chat, supervisor role checks, unread/history policy, moderation, and audit in the existing application/database.
- Plan a public TLS endpoint, TURN reachability, network/bandwidth, capacity monitoring, and incident response. Free/open-source software does not eliminate infrastructure cost.

## API and database safeguards

- Keep current API contracts stable; add versioned/additive routes and tests rather than changing existing payloads in place.
- The Flutter project manager flow uses an additive `GET /api/projects/{project_id}/enumerators` directory restricted to project managers; it returns active enumerator IDs, names, and emails from the caller's organization. The existing assignment-creation route remains responsible for validating ownership, status, form-version pinning, and audit history.
- Treat FastAPI as the only authorization boundary. Flutter role checks are UX only.
- Do not add a competing identity table or Central/Kobo database.
- Use existing FormVersion, Assignment, Submission, MediaAsset, LocationPing, and AuditLog records where they already represent the operation.
- Add migrations only for fields/tables that cannot be represented safely in existing models; migrations must be additive, reversible where practical, and tested on disposable SQLite and PostgreSQL before staging rollout.
- Existing Docker Compose defines PostgreSQL 16, but the local application can default to SQLite. A live/prod PostgreSQL connection or successful PostgreSQL integration test was not established by this audit.
- Keep large uploads bounded; current `/api/media` limit is 50 MB and reads the file into memory. A resumable/chunked upload design requires separate implementation and load testing.

## Options compared

| Approach | Advantages | Main risks | Recommendation |
|---|---|---|---|
| React Web management + Flutter Android/iOS field clients | Preserves proven React dashboard and Situation Room while keeping Flutter as the field application; one FastAPI/PostgreSQL source of truth. | Separate presentation stacks; iOS/device acceptance remains incomplete. | **Retain now.** Lowest migration risk and best-supported option by current evidence. |
| Replace React Web with existing Flutter Web client | Potentially share more UI and Dart code with mobile. | No dashboard parity/browser/accessibility/performance acceptance; offline Web collection is disabled; replacement would rewrite working React workflows. | Do not migrate now. Reassess only after a documented parity and cost gate; do not create a duplicate dashboard. |
| Flutter native desktop for Windows/macOS/Linux | Could support a fully installed desktop client if a real requirement exists. | No CMRG desktop build or plugin/runtime acceptance; duplicate packaging/support burden with no demonstrated benefit over Web. | Not in scope without a separately approved need. |
| Enketo Core embedded in Flutter Web/WebView, adapted to CMRG APIs | Same browser engine for Android WebView and Flutter Web; mature ODK form semantics; Apache-2.0. | Upstream archived since 2023; WebView storage/bridge and offline upload need custom work; dependency security ownership transfers to CMRG. | Not a PoC candidate unless CMRG explicitly accepts an owned fork and maintenance plan. |
| JavaRosa native Kotlin bridge plus Flutter controls | Active ODK XForms engine on Android; precise access to engine semantics. | Java/native bridge, custom UI and media lifecycle; no Web engine; dual-runtime divergence; JavaRosa is not a Flutter widget library. | Optional Android semantic oracle for investigating differences, not default architecture. |
| ODK Collect as external Android app | Mature full Android collection and offline workflows; useful documented compatibility baseline. | Separate app/brand/account UX; not Flutter, iOS, or Web; requires CMRG OpenRosa adapter and user handoff. | Documentation/reference only now; do not install as a duplicate app. Consider a separate runtime comparison only after a concrete gap and explicit approval. |
| Current CMRG schema + custom Flutter renderer | Preserves current contracts and branding; least new infrastructure. | Current parser/evaluator is incomplete; more CMRG implementation; no automatic XForms parity. | Safe fallback for already-supported instruments only, with explicit support limits. |
| Full ODK Central or Kobo platform | Reuses complete platform workflows. | Duplicates user/project/form/submission stores and authorization; conflicts with existing-backend requirement; KPI AGPL obligations; KoboCAT archived. | Reject as CMRG production architecture. |

## Migration and rollback

1. Keep React and current APIs in production/staging; retain Flutter as the field client and do not duplicate or migrate completed modules.
2. Complete authenticated staging and Android device acceptance for the existing Flutter app before field collection; build and test iOS on macOS/Xcode before claiming iOS support.
3. Run the form-engine PoC on representative real CMRG XLSForms. Do not migrate all questionnaires or cut over based on a compatibility percentage.
4. Pilot with synthetic or explicitly approved non-sensitive data; compare identical interviews across engines and preserve CMRG receipts.
5. Keep old React collection available until offline recovery, assignment enforcement, media integrity, review/export parity, device, and independent security acceptance are signed off.
6. Consider Flutter Web consolidation only after the parity/cost gate above; preserve rollback by keeping additive APIs and reversible routing. Do not drop tables, rewrite production records, or dual-write silently.

## Explicit non-goals for this architecture

- No Flutter-to-database connections.
- No second production PostgreSQL/Central/Kobo source of truth.
- No migration of the React Situation Room during the pilot.
- No claim that geolocation, selfie capture, or video calls prove honest interviewing.
- No claim that background synchronization is guaranteed.
- No cancellation of SurveyCTO until a working, independently tested pilot and all release gates are complete.
