# CMRG Data Collect Work Queue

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
