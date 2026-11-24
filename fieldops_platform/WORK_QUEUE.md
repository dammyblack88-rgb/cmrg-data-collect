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

- [x] Preserve the full request and execute the seed/import tasks to the extent supported by the supplied file; discrepancies and unavailable media are recorded above.
  > "Please use this **20-row sanitized cement outlet audit dataset** as the synthetic seed dataset for our local demo (`http://127.0.0.1:5173`) so our **CMRG Situation Room**, **Quality Control Flags**, **Local AI Data Analyst**, and **CSV/Excel Exports** showcase realistic nationwide Nigerian fieldwork across 10 states (Osun, Edo, Ogun, Gombe, Bauchi, Lagos, Rivers, Imo, Akwa Ibom, Abia):
  > 1. Seed This Dataset Into Our Local Demo Project
  >
  > - Create/update a project titled **"National Cement Retail & Distributor Audit (Nov 2026)"** and import these 20 records with their exact coordinates (`GP-Latitude`, `GP-Longitude`), timestamps, durations, interviewer names, retailer/distributor codes (`R-` vs `D-`), and audio references (scrubbing any `surveycto.com` URLs to local demo audio paths).
  > - Ensure our **automated Quality Control engine** detects and flags the exact real-world anomalies present in this sample:
  > - **High GPS Inaccuracy (`>100m`):** `R-0S006` (`500m`), `R-OY082` (`700m`), and `R-IM019` (`217.9m`)
  > - **Duplicate / Clustered Coordinates (Curbstoning Check):** The three `ra26fe` submissions in Imo (`R-IM060`, `R-IM066`, `R-IM033`) sharing identical coordinates (`5.4278898, 7.0954000`) across different street addresses
  > - **Missing Audio Audit Files:** `R-BAU084` (missing `audio2`) and `R-BAU079` (missing both `audio1` and `audio2`)
  > - **Device / Input Anomalies:** `R-0S013` (`not yet authenticated`) and `R-LG148` (malformed interviewer entry)
  > 2. Verify Situation Room, Local AI Analyst & QC Redo Flow
  >
  > - Confirm all 20 pins plot cleanly across Nigeria on the **Situation Room Map** with color-coded status markers (Active/Passed vs. Flagged/Incident).
  > - Confirm the **Local AI Data Analyst** generates a natural-language summary highlighting regional distribution (South West, East Central, North East, South East, Lagos), Retailer vs. Distributor split, and the specific QC anomalies above, along with Bar & Line charts.
  > - Confirm clicking any flagged pin (like `R-OY082` or `R-IM060`) lets the supervisor click **'Flag & Request Redo'** in our Field Dispatch Messenger.
  > Why This Will Blow Management Away in Your Demo
  >
  > When **John Adebayo (Field Operations)** and **Peter Sumana (Data Processing)** look at your Situation Room and see the system **automatically catching** a 700m GPS error in Ogbomosho (`R-OY082`), missing audio in Bauchi (`R-BAU079`), and 3 identical GPS coordinates in Imo (`R-IM060`, `R-IM066`, `R-IM033`)—with a 1-click button to tell the enumerator to redo it—they will immediately recognize that this solves their daily operational headaches far better than SurveyCTO.
  >
  > Once Copilot seeds those 20 records and updates your local Situation Room, let me know:
  >
  > - Did all **10 states and quality flags** show up on your map and AI Analyst dashboard?
  > "In addition to seeding our 20-row cement audit dataset directly into the local database, please also add a **'Upload / Import CSV or Excel (.xlsx) Data'** button right in the **Projects / Submissions** frontend screen (`http://127.0.0.1:5173`):
  >
  > 1. **1-Click CSV/Excel File Uploader:** Allow an Admin or Data Processing user to upload any SurveyCTO-style `.csv` or `.xlsx` file directly in the browser, map/import its columns (`GP-Latitude`, `GP-Longitude`, `GP-Accuracy`, `State`, `Region`, `Retailer's Code`, `INTERVIEWER’S NAME`, `Duration`, `audio1`/`audio2`, `KEY`, etc.) into the selected project, and automatically run our **Quality Control checks** on the uploaded rows.
  > 2. **Verify With Our 20-Row Cement CSV:** Save our 20-row sanitized cement dataset as a ready-to-upload file on my Desktop (`C:\Users\acer\Desktop\CMRG_Cement_Audit_Sample.csv`), ensure it is already loaded so the Situation Room and Local AI Analyst look great immediately, and verify I can also upload any `.csv` file myself right from the frontend UI."
  >
  > ---Why Management Will Love This Feature Too
  >
  > **Easy Migration From SurveyCTO:**
  >
  > It proves to CMRG's Data Processing team that they can import their existing historical SurveyCTO CSV/Excel exports straight into the new CMRG Situation Room and Local AI Analyst on day one without losing past records.
  >
  > Once Copilot finishes adding the **CSV/Excel Upload button** and seeding the 20-row dataset, let me know:
  >
  > - Did you test uploading **`CMRG_Cement_Audit_Sample.csv`** or viewing the 10 states on the Situation Room map?
  > ```
  > Submission Date,Start Time,End Time,Username,Duration,audio1,audio2,INTERVIEWER’S NAME,Interviewer's Phone Number,State,Region,Select the state for the outlet,Retailer's Code,Name of Business,Address,GP-Latitude,GP-Longitude,GP-Altitude,GP-Accuracy,Respondent's Name,Respondent's Phone Number,KEY
  > 18-NOV-2026 12:31:55,18-NOV-2026 12:12:04,18-NOV-2026 12:15:23,ra11oc26,199,https://surveycto.com olayode,09022762737,Osun - South West,South West,OSUN,R-0S075,Osu 1 Cement Supplier,"Opa-ilesa road, Ile funfun Bus stop, No 2, Ile funfun, ilesa road, ile-ife",7.5397638,4.5749789,313.5,4.7,Mrs oladipupo,09052298147,uuid:b7bf645f-497e-4cc1-b237-f8cb93206251
  > 18-NOV-2026 12:45:22,18-NOV-2026 12:38:58,18-NOV-2026 12:45:19,ra11oc26,381,https://surveycto.com olayode,09022762737,Osun - South West,South West,OSUN,D-0S074,Morak Builders & Construction Ltd,"Opa-ilesa road, Agric, 25, ifesowapo, Agric opa, ilesa road, ile-ife",7.5324141,4.5741283,303.9,19.9,Deji,09162056430,uuid:b2fa35ec-3ce1-45ad-bb5e-db61afa0819d
  > 18-NOV-2026 13:25:58,18-NOV-2026 13:23:15,18-NOV-2026 13:25:54,ra11oc26,159,https://surveycto.com olayode,09022762737,Osun - South West,South West,OSUN,R-0S006,Ola Oluwa Cement (Mobil),"Adjacent olokada bus stop, Olokada, Adjacent olokada bus stop, opa-ilesa road,  ile-ife.",7.5281804,4.575823,291.8,500,Ola oluwa,08065666356,uuid:07faff7f-3e3c-4ac3-be48-8b80ec1a3b55
  > 18-NOV-2026 18:10:58,18-NOV-2026 17:41:17,18-NOV-2026 17:46:15,ra11oc26,298,https://surveycto.com charity,08069012814,Edo - East Central,East Central,EDO,R-ED057,"Oga Osas Cement,","8, Oyoyo Street Benin Auchi Road Benin City",6.3424476,5.6779419,85.2,4.7,Mr osas,09111981166,uuid:cc0e4c25-43bf-432b-994e-d5047653414e
  > 18-NOV-2026 19:08:37,18-NOV-2026 14:15:52,18-NOV-2026 18:49:18,ra11oc26,526,https://surveycto.com Alaka,08148029220,Ogun - South West,South West,OGUN,D-OG104,De-bayus NIG ltd - Cele Junction,"Cele junction, Iyana cele, Iyana cele bus stop lagos Abeokuta express way ifo",6.7601822,3.2153888,57.1,4.8,Mr Kunle akinloye,08055415870,uuid:671c5e61-839d-483c-b53e-4173905b3ee1
  > 18-NOV-2026 21:02:52,18-NOV-2026 12:40:29,18-NOV-2026 12:46:25,ra11oc26,357,https://surveycto.com Ibrahim,08137531829,Gombe - North East,North East,GOMBE,R-GB065,Alhaji Bashir,Railway before Railway timber shed,10.2850271,11.0920795,660.4,5.5,Umar Ishaq,07060581854,uuid:b94a1b2c-4ff9-419f-b56c-188f820998f1
  > 18-NOV-2026 21:42:36,18-NOV-2026 14:55:14,18-NOV-2026 20:09:10,ra11oc26,337,https://surveycto.com Israel,09032739474,Bauchi - North East,North East,BAUCHI,R-BAU084,Sauki entergrated Se,"Yelwa Opposite Bauchi radio station,  Bauchi Bauchi State",10.2665182,9.7861286,650.5,4.3,Oje Karobert,07036934468,uuid:3ba131eb-2df6-4a20-8fad-aa9d10e29c2d
  > 18-NOV-2026 21:42:45,18-NOV-2026 17:29:37,18-NOV-2026 20:47:59,ra11oc26,259,,,Rosemary Israel,09032739474,Bauchi - North East,North East,BAUCHI,R-BAU079,Abdullahi Cement 2,"Opposite Sabon kaura plaza, Sabon kaura market, Sabon kaura Bauchi, opposite market",10.293521,9.780914,635.9,3.8,Nelson Matthew,09114380695,uuid:4e578f6b-6245-48cf-b8fc-1f50f14aa345
  > 19-NOV-2026 12:29:59,19-NOV-2026 10:06:10,19-NOV-2026 10:14:21,ra11oc26,490,https://surveycto.com Osunjimi,07025465587,Lagos - Lagos,Lagos,LAGOS,D-LG140,Entoyem Cement Enterprise,"Uturn, U turn bustop, Abeokuta express way opposite UBA",6.6551259,3.2953055,79.4,3.1,Mrs Kemi,09048886981,uuid:8d5abf7f-e4f7-4bc2-afa3-1642971c80e6
  > 19-NOV-2026 13:13:57,19-NOV-2026 12:59:22,19-NOV-2026 13:13:55,ra11oc26,690,https://surveycto.com - East Central,East Central,EDO,R-ED001,Marc Venture,"117A, near church of God mission church",6.2458690228693907,5.69779884070158,0,1,Mark,08029237691,uuid:142d4d96-3017-4367-801e-dabcaf42ccaa
  > 19-NOV-2026 17:58:23,19-NOV-2026 14:16:24,19-NOV-2026 17:23:12,ra11oc26,539,https://surveycto.com Mary Inioluwa,09036984971,Oyo - South West,South West,OYO,R-OY082,Calvary Golden Ventures,"Adjacent Onile Ayo filling station, Safejo area, Ogbomosho.",8.17072,4.2257089,344,700,Mr Agboola,08038299219,uuid:7a2276d8-b1dc-45dc-9728-e2d08172a711
  > 19-NOV-2026 18:25:16,19-NOV-2026 07:09:49,19-NOV-2026 12:54:33,RA110C26 (not yet authenticated),375,https://surveycto.com JULIANA,09161538819,Osun - South West,South West,OSUN,R-0S013,Ar Rahman Cement Store,"Along Ring road way beside islahedeen  oba road okeoniti, Opposite car wash, Oke oniti along Ring road",7.8005309,4.5558699,358.3,36.1,MRS ABDULRAHMAN,08059649260,uuid:ef22e986-6576-4b2b-9491-5967c824446d
  > 19-NOV-2026 20:28:29,19-NOV-2026 11:18:52,19-NOV-2026 11:39:34,ra11oc26,519,https://surveycto.com Barisere,08186645059,Rivers - South East,South East,RIVERS,R-RI068,Dezirichi Integrated Services Limited,Homelight Estate rumuokparali,4.8616332,6.9109612,28.1,4.4,Anthony Arinze,09161569158,uuid:b5aee170-4771-44d4-b8ba-d6c0c9712e18
  > 19-NOV-2026 20:57:15,19-NOV-2026 12:49:03,19-NOV-2026 13:45:27,ra11oc26,973,https://surveycto.com Clara chidimma,08100653917,Imo - East Central,East Central,IMO,R-IM019,Dimma Ldt,"Amawire, Amawire, Owerri North amawire",5.5134413,7.0465779,146.1,217.9,Mrs chidimma,08158687567,uuid:caff509c-3a6f-4b47-9ed2-d717a2d94c8f
  > 19-NOV-2026 23:14:51,19-NOV-2026 13:08:36,19-NOV-2026 23:12:42,ra11oc26,498,https://surveycto.com Friday,08130484811,Akwa Ibom - South East,South East,AKWA IBOM,R-AKW072,Joetex Company,"Beside SG  Filling Station, By SG filling Station, 221 Aba Road,Ikot Ekpene",5.1823645,7.7091754,99.5,5,Joseph John,08038761956,uuid:b7bf645f-4975-4e8d-3986-4a0520665de0
  > 20-NOV-2026 04:34:39,19-NOV-2026 11:35:43,20-NOV-2026 04:32:26,ra11oc26,191,https://surveycto.com Peter,08034325405,Abia - East Central,East Central,ABIA,R-AB098,Chigozie Ogbonna,"Opposite Mgbarakuma community school UBAKALA,, UBAKALA JUNCTION, UMUAHIA, ABIA STATE",5.4737402,7.4327604,182.2,44.9,Mr OGBONNA CHIGOZIE,07013977165,uuid:9bc158f4-a84b-4d83-bb2e-b1f3c47cfb28
  > 20-NOV-2026 09:59:12,19-NOV-2026 16:15:13,20-NOV-2026 09:56:00,ra11oc26,357,https://surveycto.com - Lagos,Lagos,LAGOS,R-LG148,Hamfareed Resources,"Magboro road, off Lagos Ibadan Exp. Way, Sawmill B/stop, Magboro, Ogun State",6.7190623,3.4023109,43.1,4.8,Tayo Sikiru,08136438287,uuid:57ec36b2-fe73-4122-800e-3be60890b83f
  > 20-NOV-2026 10:34:08,19-NOV-2026 11:46:27,19-NOV-2026 12:00:56,ra26fe,848,https://surveycto.com chinyere,08060752190,Imo - East Central,East Central,IMO,R-IM060,Fabian And Son,"Junction, Awo, Awo mmama",5.4278898237729925,7.0954000577330589,107,1.7,Fabian and sons,08034488708,uuid:c5b4ff94-be66-4d36-9387-f000ded2a7ab
  > <attachment mimeType="text/x-vscode-simple-attachment" name="Browser Pages">No browser pages are currently shared with you. 3 pages are open but not shared. Use the 'open_browser_page' tool to open a new page or to help the user share an existing page.</attachment>

  ## Built-in local audio transcription

  - [x] Resume instruction received: "proceed from when you stopped"
  - [x] Preserve and implement the user's request:
    > "Let's also add **Built-In Open-Source Audio-to-Text Transcription (Zero Paid APIs)** to `WORK_QUEUE.md` and implement it cleanly in our Python backend and React dashboard:
    >
    > 1. **Zero-Cost Local Transcription Engine (`faster-whisper`):**
    > - Integrate lightweight open-source **`faster-whisper`** (`tiny` or `base` CPU-optimized model, with graceful fallback if the model weights aren't downloaded yet) in our FastAPI backend so uploaded interview audio files can be transcribed **100% locally for $0** without paid external API keys.
    > - Store the generated transcript text (and confidence/quality score) in our database linked to the submission's media record.
    > 2. **Situation Room & Submission Audio Review UI:**
    > - Right alongside our built-in **Audio Evidence Player**, display the **Auto-Generated Text Transcript** with a **"Transcribe Audio"** / **"Re-Transcribe"** button and a **"Copy Transcript"** button.
    > - If the transcript detects silent/unintelligible audio, highlight a subtle QC warning next to our 1-click **'Flag & Request Redo'** messenger button.
    > 3. **Include Transcripts in Exports & Local AI Analyst:**
    > - Include interview transcripts in CSV/Excel exports and allow our **Local AI Data Analyst** to summarize recurring themes/keywords from transcribed open-ended audio responses.
    > 4. **Verify & Update `WORK_QUEUE.md`:**
    > - Test transcription on a sample audio file, run backend/frontend tests and `npm run build`, and mark the item `[x]` in `WORK_QUEUE.md`."
    - [x] Inspected the existing MediaAsset/API, supervisor-only media review, CSV/XLSX export rows, Situation Room attachment review and deterministic executive summary flows.
    - [x] Added local CPU transcription with explicit model-unavailable handling and persisted transcript/confidence/quality to the related media record.
    - [x] Added transcript and transcription controls to review UI, silent/unintelligible QC warnings, CSV/XLSX transcript columns, and local theme/keyword summaries.
    - [x] Verified a generated spoken WAV with the cached local tiny model; the supplied cement demo audio references are placeholders, not playable samples.
    - [x] Focused transcription/migration tests passed (10 passed); complete backend suite passed (170 passed, 49 subtests); frontend tests passed (62 passed); production build succeeded. The build retains the existing >500 kB chunk advisory."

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
