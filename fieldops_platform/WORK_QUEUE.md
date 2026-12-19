# CMRG Data Collect Work Queue

## Current task: cement audit import and demo

- [x] Retained the user's clarification that this is a sample of real SurveyCTO-style work, and opened the local frontend in the browser.
- [x] Reconciled the supplied scope: 18 rows and 11 represented states (including Oyo); R-IM066/R-IM033 were not supplied, so they will not be fabricated.
- [x] Implemented the authorized, bounded CSV/XLSX importer with column mapping, SurveyCTO URL scrubbing, audit logging, idempotency, and row-level QC; focused API/parser tests pass.
- [x] Extended executive summaries and Situation Room/map payloads with source labels, regional/state/outlet aggregates, GPS/audio/interviewer QC findings, and safe dispatch gating; focused API tests pass.
- [x] Added the CSV/XLSX uploader to the submission review/export workspace; frontend tests and production build pass, and the complete backend suite passes (166 tests, 49 subtests).
- [x] Created the Desktop sample CSV, backed up and seeded the local development database, and verified the API/map/summary: 18 pins, 11 states, 5 regions, 3 GPS-accuracy alerts, 15 retailer/3 distributor records, and a healthy API. The source has no audio2 values, does not include R-IM066/R-IM033, and leaves interviewer names absent in 17 rows; no missing data or duplicate-coordinate records were invented.
- [ ] Complete an authenticated browser upload walkthrough. The local frontend is open at sign-in; workspace access requires an authorized account, which was not available in the browser session.

## Situation Room and local demo

- [x] Inspect existing React shell and Situation Room API/data.
- [x] Build the reference-guided dashboard layout without embedding the reference image.
- [x] Add the operational header, KPIs, satellite map, activity feed, analytics and map-to-submission focus.
- [x] Add real geofence pass-rate, active-project, daily-submission and pending-review aggregates to the API.
- [x] Verify dashboard API and authenticated WebSocket behavior with focused backend tests.
- [x] Keep marketing and login styles outside the authenticated `.app` theme scope.
- [x] Migrate and back up the local SQLite database; seed synthetic CMRG demo data only.
- [x] Run frontend tests/build and Flutter tests/analyzer.
- [x] Build and verify `C:\Users\acer\Desktop\CMRG_Self_Test.apk`.
- [x] Verify authenticated cookie-WebSocket integration; local API and frontend remain available on ports 8000 and 5173.

## Offline key and field app

- [x] Implement and test the auto-generated, account-scoped offline encryption key flow.
- [x] Add View / Copy My Offline Key actions in the web and Flutter workspace.
- [x] Add GPS lock, accuracy, encrypted vault and sync telemetry to Flutter; focused widget test passes.
- [x] Verify the saved-key store and full Flutter suite (101 tests pass).

## Verification and delivery

- [x] Trust local Vite origins for the authenticated WebSocket in development.
- [x] Run frontend tests (61 passing) and production build.
- [x] Run focused backend Situation Room and WebSocket tests.
- [x] Run Flutter analyzer and test suite (101 passing; targeted messenger analysis is clean).
- [x] Verify the debug APK on the Desktop (rebuilt at 234 MiB).
- [x] Verify the Situation Room in the browser with synthetic project/submission/GPS data.
- [x] Reconfirm authenticated cookie-WebSocket coverage; API health and frontend return HTTP 200.

## Next phase: Built-in Field & Office Dispatch Messenger

> Execute after the current Situation Room UI and test work above is complete. Lightweight text/photo/GPS messaging only; no voice or video calling.

- [x] Design project broadcast channels and supervisor-enumerator 1-on-1 support threads using existing RBAC/project assignments.
- [x] Add Alembic migration `0021_field_messenger` and persistent message/thread/read-receipt models; verify fresh and baseline-precreated schema upgrades.
- [x] Add authorized REST APIs for thread listing, messages, sending, read receipts, and optional photo/GPS attachments.
- [x] Broadcast new messages and read receipts over the existing authenticated WebSocket channel.
- [x] Add a Situation Room dispatch drawer and a one-click “Message Enumerator” action on live map details.
- [x] Add an offline-first Flutter Messages/Dispatch view with a local encrypted/Drift outbox and connectivity retry.
- [x] Support optional current-location and field-photo message attachments without blocking text-only delivery.
- [x] Add focused backend, frontend, and Flutter coverage for authorization, broadcasts, offline retries, and receipts.
- [x] Run all affected test suites (73 backend, 61 frontend, 101 Flutter tests), build the frontend, and rebuild the Desktop debug APK (234 MiB).

## QC-linked redo workflow request

- [x] Implement the user's QC-linked redo workflow request: "Adding the built-in Field & Office Dispatch Messenger gives CMRG an operational advantage: direct Situation Room-to-field messaging across states, encrypted offline queue and auto-sync, map-to-enumerator messaging, project broadcasts, quick field status, and an auditable in-platform message history. In the Situation Room, supervisors should be able to inspect incoming interview media and, when an audio, GPS, or evidence quality issue is found, flag the exact interview and send an instruction so the enumerator can redo it while still in the field. Add one-click QC preset messages for unclear audio, GPS outside the target zone, and missing required photo/evidence. Each sent preset must mark the submission for correction and automatically attach its Submission ID/interview reference so the enumerator can identify the exact interview."
  - [x] Persist and authorize a message-to-submission reference across REST, WebSocket, and Flutter offline sync.
  - [x] Add Situation Room submission-level QC actions and one-click presets that flag the submission and message its assigned enumerator.
  - [x] Test tenant/project and non-supervisor reference rejection, delivery, offline cache display, and migration.
  - [x] Run affected suites (73 backend, 61 frontend, 101 Flutter tests), rebuild frontend and Desktop debug APK, and verify local API/frontend services.

## Newly received instruction

- [x] Create/update `.github/copilot-instructions.md` with the user's requested persistent workflow instructions, including secret redaction and safe scoped commits:
  > "Create/update `.github/copilot-instructions.md` with a strict automatic rule for **every message I send (including queued messages)**:
  >
  > 1. **Immediate Disk Backup on Receipt:** The very first action you must take whenever a new or queued message arrives is to **append the full text of my message into `WORK_QUEUE.md` on disk** as `[ ]` checklist items—before running any code edits or terminal commands—so nothing in my queue is ever lost if power goes out or VS Code restarts.
  > 2. **Seamless Resume:** Immediately after saving the newly arrived message to `WORK_QUEUE.md`, check for any earlier unfinished `[ ]` items in `WORK_QUEUE.md` and **resume building them in order** until all items are marked `[x]` and committed."
  >
  > `---<attachment mimeType="text/x-vscode-simple-attachment" name="Browser Pages">No browser pages are currently shared with you. 3 pages are open but not shared. Use the 'open_browser_page' tool to open a new page or to help the user share an existing page.`

## Newly received platform updates

- [x] Update and implement the user's complete platform request:
  > "Please update `WORK_QUEUE.md` and implement these production-ready updates across our platform:
  > 1. Welcome Page: CMRG Operational Departments (No Individual Names)
  >
  > - **Do not list any individual staff names** on the Welcome/Landing page. Instead, showcase **CMRG Ltd.'s 4 Core Operational Departments & Divisions** in a sleek crimson (`#C8102E`) and dark charcoal grid:
  > 1. **Executive Leadership & Strategy** — Guiding market and social research excellence across Nigeria and West Africa (`RC378525`).
  > 2. **Quantitative & Qualitative Research Division** — End-to-end survey design, consumer insights, health, NGO, and youth marketing studies.
  > 3. **Field Operations & National Enumerator Network** — Nationwide field execution across all **36 States + FCT** with real-time GPS verification and geofencing.
  > 4. **Data Processing, Quality Control & Analytics** — Real-time validation, audio/evidence auditing, statistical modeling, and executive reporting.
  > 2. Built-In Open-Source Research & Data Processing Toolkit (Zero External Subscriptions)
  >
  > - Leverage our already-installed open-source Python (`pandas`, `numpy`, `scipy`, `openpyxl`) and frontend (`Recharts`, `jsPDF`, `Leaflet`) libraries to give CMRG's Research, Field, and Data Processing teams an all-in-one built-in workspace requiring zero external paid tools:
  > - **Zero-Cost Local AI Data Analyst:** Automatically analyzes any project's live submissions to generate written **Executive Research Summaries**, key statistical findings, cross-tab breakdowns, and data-quality alerts (rushed interviews, geofence misses, flagged audio).
  > - **Interactive Chart Studio (`Recharts`):** Dynamic **Bar Charts**, **Line Graphs**, and **Coverage Donut Charts** grouped by question, region/state, date, or enumerator.
  > - **Data Cleaning & SPSS/Excel-Ready Exporter:** Built-in variable labeling, coded value mapping, duplicate/outlier flagging, and 1-click export to formatted **Excel (`.xlsx`)**, **CSV**, and branded **CMRG Executive PDF Reports**.
  > - **Built-In Audio Evidence Player & QC Redo Trigger:** Play back field interview audio directly in the browser during data review and send 1-click **Quality Control Redo** alerts via our Field Dispatch Messenger.
  > 3. Verify, Build & Update APK
  >
  > - Run all backend and frontend tests plus production build (`npm run build`), verify everything works cleanly with our live database, mark completed items `[x]` in `WORK_QUEUE.md`, and ensure **`CMRG_Self_Test.apk`** on my Desktop (`C:\Users\acer\Desktop\CMRG_Self_Test.apk`) is up to date."
  > `<attachment mimeType="text/x-vscode-simple-attachment" name="Browser Pages">No browser pages are currently shared with you. 3 pages are open but not shared. Use the 'open_browser_page' tool to open a new page or to help the user share an existing page.</attachment>`
  - [x] Replace Welcome/Landing staff names with the four CMRG operational departments in crimson and charcoal; the page now presents all four divisions and the company registration without individual staff names.
  - [x] Inspect existing analytics, exports, audio review, and QC features; added a project-scoped deterministic executive summary with review-by-day cross-tab and QC counts, IQR outlier flags, CMRG-branded PDF/CSV reports, and formatted Excel headers. Existing question/crosstab/geographic/enumerator charts, codebooks, audio player and QC redo were retained. No paid/external AI is used; SciPy was not installed in the current environment and was not added.
  - [x] Run backend/frontend tests and production build; verify local database/API and Desktop APK. Backend: 161 passed and 49 subtests; frontend: 62 passed; production build succeeded; local API/database and frontend returned HTTP 200; existing APK verified at `C:\Users\acer\Desktop\CMRG_Self_Test.apk` (no Flutter source changed).

## Newly received demo data and import request

- [x] Removed the copied field dataset and original request details from this tracked file because they contained respondent/interviewer identifiers, contact numbers, addresses, precise coordinates, and timestamps.
- [x] Retain only synthetic demo fixtures in source control. The original source material is not reproduced here.
- [x] Reviewed the current worktree and committed version: the current queue no longer matches the email/phone/precise-coordinate checks, but the committed version containing phone-like and coordinate-like records is present on the private GitHub repository. Values were not copied or reproduced.
- [ ] CMRG data owner: confirm whether the sample records were real and follow the privacy incident/retention process. Coordinate any history cleanup with collaborators; do not rewrite or force-push shared history without approval.
- [ ] when done upload everything to github so i can ctoninut bulding on my laptop in vscode from github when i get home today

## New user requests

- [x] Preserve and implement the user's chatbot request:
  > we need a chatbot assistant like surveycto
- [x] Preserve the user's offline-readiness request verbatim in this queue:
  > "We have **unlimited high-speed Starlink internet** here in the office right now. Once you finish your current `WORK_QUEUE.md` items, please pre-install and cache **all local dependencies, models, and offline map assets** so our entire platform runs 100% locally and offline with zero missing tools or runtime downloads later:
  >
  > 1. **Pre-Install All Python, Node & Flutter Dependencies:**
  >
  > - Install `faster-whisper` (and download/cache the open-source **`base` or `tiny` CPU speech-to-text model weights** locally right now so offline audio transcription works immediately without waiting during a demo).
  > - Install `scipy` (if needed for any extra statistical checks) and verify all `requirements.txt`, `package.json`, and Flutter `pubspec.yaml` dependencies are completely downloaded and cached locally.
  >
  > 2. **Pre-Cache Offline Nigeria Map Tiles (MapLibre):**
  > - Configure and pre-download/bundle offline vector/raster map tiles covering **Nigeria (Lagos & key state capitals)** for our **Flutter MapLibre offline map** so enumerators can view detailed street/state maps in the mobile app even when mobile data is completely turned off.
  >
  > 3. **Import Our 20-Row Cement Audit Sample + Frontend CSV Uploader:**
  > - Ensure the **20-row cement audit dataset** across 10 Nigerian states (with GPS inaccuracy, duplicate Imo coordinates, and missing Bauchi audio flags) is loaded into our demo project AND save `C:\Users\acer\Desktop\CMRG_Cement_Audit_Sample.csv` so I can also test uploading it via the frontend CSV/Excel uploader.
  >
  > 4. **Final Build, All Tests & Updated APK:**
  > - Run all backend, frontend, and Flutter tests plus `npm run build`, restart our local server (`http://127.0.0.1:5173` / API `http://192.168.1.216:8000`), rebuild **`C:\Users\acer\Desktop\CMRG_Self_Test.apk`** with the offline map and messenger updates included, and mark all items `[x]` in `WORK_QUEUE.md`."
- [x] Inspected the existing frontend, Flutter MapLibre/Field Messenger, dependency caches, map-provider policy, running app, demo database, CSV uploader and Android toolchain.
- [x] Added the CMRG Assistant floating chat panel, suggested questions and local help topics. It does not send prompts externally or claim to be generative AI.
- [x] Installed every pinned `backend/requirements.txt` dependency into ignored `backend/.venv`; `pip check`, app imports, and cached tiny-model loading succeeded offline. SciPy is not used by current code and was not added.
- [x] Confirmed frontend npm dependencies are installed; Flutter `pub get --offline` succeeded; faster-whisper tiny weights load from the local cache without network.
- [x] Confirmed the selected project already has 18 submissions and the Desktop CSV already has 18 data rows; the existing Projects/Submission CSV/XLSX importer is present.
- [ ] Blocked: a 20-row/10-state sample cannot be produced from the supplied data. The provided file has 18 rows across 11 states, contains only one of the three cited Imo cluster records, and has placeholder audio references. Do not invent missing submissions or audio.
- [ ] Blocked: do not bulk-download or bundle Nigeria-wide tiles from public services. `MAP_PROVIDER_POLICY.md` requires an approved licensed provider/package and notes OpenFreeMap's 3,000-tile/50 MB per-download limits; no Android device is attached to create and airplane-mode test device-local regions.
- [x] Frontend tests passed (65); production build succeeded (existing >500 kB chunk advisory). Flutter tests passed with `flutter test --no-pub`; debug APK built and copied to `C:\Users\acer\Desktop\CMRG_Self_Test.apk` (SHA-256 matches build output). No physical Android-device test was possible.
- [x] Started the local FastAPI server and verified HTTP 200 at `http://192.168.1.216:8000/api/health`; the frontend at `http://127.0.0.1:5173` and its `/api/health` proxy also return HTTP 200. Cement project still has 18 submissions after startup.

## Production Flutter field workflow

- [x] Preserve the user's request to remove SMTP/email OTP/CAPTCHA/bootstrap blockers, add offline enrollment, five field folders, offline capture/sync/export, runtime permissions, and production Android packaging.
- [x] Prevent assignment requests and submission sync from running at startup; initialize the enumerator view from its local encrypted assignment snapshot and require an explicit assignment refresh.
- [x] Keep sync failures visible and queued; retry only after an observed offline-to-online transition, app resume after backgrounding, or explicit user action.
- [x] Add the five enumerator folders: Fill Blank Form, Edit Saved Form, Send Finalized Form, View Sent Form, and Get Blank Form / Updates.
- [x] Add an encrypted, account-scoped Drift archive for server-accepted submissions, stored before the pending queue item is removed.
- [x] Add consent-gated CSV and ZIP export (ZIP contains the CSV) for queued, needs-attention, and server-accepted forms; preserve formula-injection escaping and warn about sensitive data.
- [x] Declare Android camera permission; retain existing location/microphone prompts and audio pause/resume with the existing 25 MB per-recording limit and encrypted recording chunks. Photo selection already enforces a 50 MB limit.
- [x] Fix remaining Flutter analyzer lints. `flutter analyze` reports no issues; all 108 Flutter tests pass.
- [x] Build Android debug APK and Flutter Web release; update `C:\Users\acer\Desktop\CMRG_Self_Test.apk` (247,285,183 bytes, SHA-256 `B39E136F790F78381ACEA097E44B9217AF7F8067A371C8F03F37A0A6622F34F0`).
- [ ] Blocked: do not remove verified account approval or treat a shareable project code as authentication. Offline first-time enrollment needs an approved, scoped server enrollment/reconciliation design; this backend does not provide it.
- [ ] Blocked: Android camera/location/microphone prompts, airplane-mode restart/reconnect, exported-file transfer, and recorder behavior require physical-device acceptance. iOS requires macOS/Xcode and device testing; production certification is not established.
- [ ] Existing capability gap: blank forms are obtained through the explicit server assignment refresh and form open; no separate server-side blank-form/update catalog is implemented.
- [ ] Existing media format gap: recorder captures AAC-LC stream chunks and stores `.aac`/`audio/aac`; this is not a packaged `.m4a` container and must not be relabeled as one.
- [x] No changes were made to backend/frontend tests in this Flutter-only task. The latest full Flutter test suite and analyzer passed; Android/Web builds succeeded.

## Release ZIP media and APK packaging

- [x] Update offline ZIP export to include the CSV and referenced queued/needs-attention/sent media under `media/<instance>/`; preserve accepted attachments in the encrypted account-scoped archive before deleting temporary outbox rows.
- [x] Test attachment-reference filtering/deduplication, explicit missing-reference errors, ZIP contents and bytes, path sanitization, corrupted-media rejection, sync archiving, and retention after outbox cleanup.
- [x] Flutter tests pass (112 total), `flutter analyze` is clean, the Flutter Web release build succeeds, and `git diff --check` passes.
- [x] Generated a local Android signing key, built split-per-ABI release APKs, and copied the arm64 APK to `C:\Users\acer\Desktop\CMRG_Data_Collect_Release.apk`. This local self-signed key has not been independently approved for production distribution; confirm key ownership and secure backup before deployment.

## Local Android release signing

- [x] Generate a local RSA-2048, 10,000-day CMRG Android signing keystore and ignored signing properties; confirm `.gitignore` protects both.
- [x] Build split-per-ABI release APKs, copy arm64 to `C:\Users\acer\Desktop\CMRG_Data_Collect_Release.apk`, and record final size/SHA-256 without exposing signing secrets.
- [x] Verify Desktop APK: 34,731,952 bytes (33.12 MiB), SHA-256 `269DFB8152D702BF54BDC701AC2C51452FB4026BF758BD37FCDD2E0A6413243B`.

## Railway single-service deployment preparation

- [x] Add a root Dockerfile and Railway configuration for a same-origin React/FastAPI service, API health check, direct `/install` page, and range-capable APK download.
- [x] Add persistent generated JWT/session/backup secrets, Railway PostgreSQL startup migrations, and the scalability/index migration.
- [x] Remove SMTP/bootstrap-token requirements from first-owner signup and enumerator join/approval; scope forms and submissions to active assignments.
- [x] Add bounded project/submission pagination, project attribution, media storage under `/data`, and HTTP byte-range audio playback.
- [x] Add secure on-device Flutter API URL configuration while retaining the `API_BASE_URL` build-time option.
- [x] Update Railway deployment and development-status documentation; preserve PostgreSQL, volume, load-test, backup/restore, and device-validation prerequisites.
- [x] Verify backend suite (177 tests), frontend suite (65 tests)/production build, Flutter suite (114 tests)/analyzer, and `git diff --check`.
- [ ] Blocked: Docker image build could not run because Docker Desktop's Linux engine is not available in this environment.
- [ ] Pending operator deployment: link Railway PostgreSQL, mount a persistent `/data` volume, generate the public domain, and protect the service until the intended first owner registers.
- [ ] Release gates remain: real PostgreSQL migration/startup, authenticated 10,000-project/concurrent load testing, shared multi-replica rate limiting/WebSocket coordination, backup/restore drill, Android/iOS device and offline acceptance, and independent production/security review.

## CMRG Ltd branding, field guides, and release preflight — 20 November 2026

- [x] Apply the CMRG Ltd (`RC37852`) logo, coral/black/white themes, light/dark controls, and lightweight data-matrix animation across Flutter and React.
- [x] Add mobile and responsive web field guides; document iOS as a PWA install and confirm no separate native desktop build or video player is included.
- [x] Replace the Situation Room decorative coverage globe with server-derived project, GPS-location, and GPS-tagged submission counts.
- [x] Re-run React tests (65 passed) and production build. Vite still reports the existing 1,111 kB main-chunk advisory.
- [x] Verify browser theme persistence after reload and review `/install`; the local Vite preview has no backend, so release discovery returns HTTP 500 and authenticated dashboard flows remain unverified.
- [x] Confirm Flutter analysis is clean and its full suite passes (116 tests); the backend full suite passed 177 tests in the preceding verification.
- [x] Build and copy a signed universal APK to `C:\Users\acer\Desktop\CMRG_Data_Collect.apk` (98,952,038 bytes; SHA-256 `6F961F49116F5D9EC6E322BA270AB7FF2B9727C9DA78574571FAE4725B7DDC38`; includes `armeabi-v7a`, `arm64-v8a`, and `x86_64`; v1/v2/v3 signatures verified).
- [x] Confirm APK manifest minSdk 24 / targetSdk 34; signing certificate is local/self-signed and is not yet approved as the production distribution key.
- [x] Verify the existing local Wi-Fi installer page and APK endpoint return HTTP 200 and serve the same release hash.
- [ ] Complete authenticated end-to-end acceptance across registration/approval, assignment, offline GPS/audio capture and recovery, online sync, media export, and Situation Room analysis.
- [ ] Validate signed APK installation and offline/restart/GPS/audio behavior on physical Android devices; build and validate iOS with macOS/Xcode.
- [ ] Deploy and test against Railway PostgreSQL, run representative 10,000-project and concurrent-fieldwork load tests, and complete operational backup/restore and independent privacy/security reviews.
- [x] "now open a seperate agent or open my cmrg data collection flutter and all that stack need claude by tommorrow to work on what remaining so i can give my clien their app" — Opened the requested repository, ran local test baselines, and prepared `CLAUDE_HANDOFF.md`; Claude has not been launched.
- [x] "CMRG_DATA_COLLECT_v1.4.0_connected_workflow C:\\Users\\acer\\Downloads" — Selected the specified folder directly, preserving the existing worktree.
- [x] "Only this chat now uses the workspace at c:\\Users\\acer\\Downloads\\CMRG_DATA_COLLECT_v1.4.0_connected_workflow. Other chats and their folders are unchanged. Continue the user's original task here. Do not change this workspace again unless the user explicitly asks." — Kept this chat in the selected CMRG workspace, reviewed the existing release blockers, and opened a separate read-only Copilot handoff review without switching workspace.
- [ ] "i want you to finish my webapp platform keydirect  linking owners directly to clients no inspection fees no agent fees just get your direct access to owners landlord to buy land rent or buy or rent apartment party and shortlet also we need to automate it also virtual tour to see the property from anywhere u are use the best repository close"

## Production readiness request — 14 December 2026

- [ ] "so let proceed so we make this data collection app production ready"
- [ ] proceed with our data collection app make it production ready for cmrg to start using it
  - [x] Added read-only CI checks for backend, web, and Flutter; local suites and the web production build passed. External production acceptance remains open.
- [ ] so proceed

## Complete CMRG platform request — 19 December 2026

- [x] Inspected the existing repository source and available Git state, read the technical audit and deployment documentation, inspected migrations and React/FastAPI/Flutter feature surfaces, produced [FEATURE_GAP_MATRIX.md](./FEATURE_GAP_MATRIX.md), identified release blockers, and created [IMPLEMENTATION_PHASES.md](./IMPLEMENTATION_PHASES.md). External Git executable/device/PostgreSQL/SMTP evidence remains unavailable in this environment.
- [ ] Implement the remaining missing features in small reviewable stages, preserve working functionality and pre-existing user changes, use synthetic data only, and do not deploy production infrastructure or alter live data.
  - [x] Added protected CSV/XLSX bulk staff preview and confirmation invitations, with role/department normalization, duplicate and existing-account checks, and explicit invalid-row blocking. Added pure parser tests; full backend suite passed 228 tests and 60 subtests, frontend suite 77 tests passed, and frontend production build passed.
  - [x] Restarted and verified the local backend health endpoint and frontend server; both returned HTTP 200. No live infrastructure or live respondent data was changed.
  - [ ] PostgreSQL migration/startup, backup/restore, physical Android/iOS acceptance, approved Nigeria map assets, SMTP delivery, and independent security/privacy review remain human/host-provider gates.
- [x] Added protected bulk staff CSV/XLSX preview and confirmation for administrators. The parser normalizes roles/departments, detects missing/duplicate/invalid rows and existing accounts/invitations, and uses the existing seven-day individual invitation and audit flow. Backend parser tests and payout regressions pass; SMTP/browser confirmation remain external acceptance gates.

## Separate CMRG field platform review — 19 December 2026

- [x] "[cmrg-field-platform](file:///c%3A/Users/simeo/Downloads/cmrg-field-platform) you might need this app i built this one seperate check if useful use it too"
  - [x] Inspected the separate app and ran its geofence test; it passed.
  - [x] Documented reusable ideas and integration decisions in [SEPARATE_APP_REVIEW.md](./SEPARATE_APP_REVIEW.md).
  - [x] Classified its ODK paging/geofence/Situation Room/payment-adapter code as reference only or already represented more safely in the main platform.
  - [ ] Do not merge its shared single-admin token or live Paystack transfer code into CMRG production; no live provider, DNS, VPS, ODK, bank, Docker or database operation was started.

## CMRG feature-completeness request — 19 December 2026

- [ ] "[User requests a CMRG-owned data-collection product that covers the useful functional categories described in their pasted comparison: research collection, field operations, verification/reporting, analysis/media/AI and agent administration/payment workflows. Do not name competitor products or reproduce their copy/design in CMRG app UI. No software subscription or per-use charges to CMRG; retain transparent real infrastructure costs and human approval for live payments.]"
  - [x] Reviewed existing application copy and feature controls. No CMRG subscription tiers or usage gates were present; removed competitor-specific wording from the submission import screen without changing its supported import behavior.
  - [x] Expanded the CMRG landing-page capability overview and clarified that CMRG pays actual infrastructure/provider costs directly, with no software subscription, seat fee, per-submission charge or compulsory renewal. No competitor names, copied descriptions, or competitor plan pricing were added to app UI.
  - [x] Added a frontend regression guard for app-facing competitor branding and CMRG ownership copy; frontend suite passes (78 tests), production build passes. No changes were made to live services or accounts.
  - [x] Added native SPSS `.sav` and Stata `.dta` submission exports. They use the existing access-scoped filters, emit export audit events, preserve metadata/questionnaire field-name collisions, label single-select codes, and encode each multi-select option as a labeled indicator. Repeat groups and structured/media values are explicitly retained as JSON text rather than claimed as analysis-ready long data. Focused native-file readback and endpoint tests passed.
  - [x] Added a click-through Situation Room enumerator inspector backed by `/api/situation-room/enumerators/{id}`. It returns authorized assignments, last known location and freshness, tracking status, submission/pending/flagged activity and evidence references, and opens direct field messenger contact. The scoped API and frontend evidence-inspector guard pass source tests.
  - [x] Added a Payout Payment Register for paid, unpaid and held participant totals, project/status filters, masked bank-account last 4 digits and payment references. It uses the existing study/wave, second-administrator approval and immutable paid-item workflow; no live money transfer was enabled. Payout workflow tests and frontend build pass.
  - [ ] Remaining feature gaps and release blockers are recorded in [FEATURE_GAP_MATRIX.md](./FEATURE_GAP_MATRIX.md); physical-device, PostgreSQL, security/privacy, backup/restore and XLSForm acceptance remain outstanding.
