# CMRG Data Collect — Handover and Readiness Report

**Prepared:** 19 November 2026  
**Release:** FieldOps v1.4.0 development build  
**Decision:** Suitable for continued development and a controlled, synthetic-data staging pilot after deployment controls are in place. **Not approved for live respondent data, production handover, or replacement of SurveyCTO.**

## 1. Executive summary

CMRG Data Collect is a real data-collection application foundation, not only a marketing website. It has a React installable Progressive Web App (PWA), a FastAPI backend, a relational database layer, questionnaire and project management, enumerator assignments, interview submission/review, media handling, exports, GPS supervision, and offline draft/queue foundations.

The project now has a connected workflow:

1. A team creates a research project.
2. A questionnaire is attached to the project and versioned.
3. An administrator assigns a questionnaire version and target to an enumerator.
4. An enumerator collects interviews in the mobile browser/PWA.
5. The backend checks the assignment, questionnaire version, answers, media ownership, and applicable GPS/geofence rules before accepting a submission.
6. Supervisors review submissions and export data.
7. The Situation Room receives enumerator GPS heartbeats and displays fieldwork activity.

The existing React Situation Room has been extended in place: Flutter opt-in foreground tracking uses the existing authenticated location APIs, queues offline native GPS history in its encrypted local store, and synchronizes acknowledged batches. The React map adds project boundaries, interview GPS, movement trails, and explicit location/sync status. This remains host-verified implementation, not authenticated deployment or field-device acceptance.

Local automated checks pass. These are **development-environment results**, not proof of PostgreSQL deployment, security certification, recovery capability, device reliability, capacity, or production readiness. There is no hosted CMRG URL or production database configured by this work.

## Staging preparation update — 19 November 2026

- The Compose file and environment inputs were inspected. A placeholder-only
  staging template and an operator deployment, migration, isolated-restore, and
  rollback procedure are now in
  [STAGING_DEPLOYMENT_RUNBOOK.md](./STAGING_DEPLOYMENT_RUNBOOK.md).
- The migration graph has one linear Alembic head (`0015_human_review_identity`).
  A fresh disposable SQLite database migrated through that head; PostgreSQL
  compatibility has not been tested.
- Compose configuration validation passed with both the generic and staging
  placeholder templates; targeted configuration/restore tests passed (9 tests,
  12 subtests). The Docker CLI cannot reach the local Docker
  Desktop Linux daemon, so no PostgreSQL staging deployment or restore was run.
- Docker Desktop 4.98.0 is installed; its service is stopped/manual, WSL 2 is
  available, and this session is not elevated. Launch was deferred because
  a 21.47 GB Docker data disk exists; existing containers may auto-restart and
  could not be inspected with the daemon down. A local ignored
  staging environment now has fresh random test secrets and loopback-only,
  non-delivering SMTP; its ACL is limited to the current user, SYSTEM, and
  Administrators. No values are exposed in this report.
- The React login page is open locally at `http://127.0.0.1:5173/` and returns
  HTTP 200. Its API proxy returns HTTP 500 because FastAPI is not running. An
  existing SQLite database file was left untouched; no SQLite backend was
  started.
- The workspace's `README.md` and existing `CMRG_ACCEPTANCE_CHECKLIST.md` contain
  only NUL bytes. They were not overwritten; use the new
  [staging acceptance checklist](./STAGING_ACCEPTANCE_CHECKLIST.md) for staging
  and device evidence.
- Staging credentials, hosting access, HTTPS/DNS, SMTP, PostgreSQL, physical
  devices, and CMRG approvals remain external prerequisites. No readiness
  percentage or production status has been advanced.

## 2. What is implemented

### Research and questionnaire workflow

- Tenant-scoped workspaces, users, roles, authentication, user administration, and invitation-code onboarding.
- Research projects with lifecycle states, project-owned questionnaires, and paginated project retrieval.
- A visual questionnaire builder for common question types, advanced schema editing, and XLSForm/Excel/CSV import.
- Immutable questionnaire-version snapshots and version history/publishing APIs.
- Assignments that link a project, questionnaire, enumerator, target count, status, and pinned questionnaire version.
- Server-side checks that prevent enumerators from submitting questionnaires exclusively assigned to other enumerators.
- A survey runtime and server validation for a bounded subset of common XLSForm logic, including relevance, required rules, constraints, calculations, choice filters, and repeat data. Unsupported logic fails closed.

### Field collection and submission

- An installable browser PWA for Android/iOS browsers; this is **not a native Android or iOS store application**.
- Interview draft autosave, account-scoped local form/draft/submission data, offline submission queues, and IndexedDB media queues.
- Transient media-upload retries, persisted upload receipts, server-side media idempotency, and duplicate-submission protection.
- Server-side answer validation against the immutable form version used for the interview.
- Submission review actions: approve, reject, and request correction.
- CSV/Excel exports with project, questionnaire version, enumerator, GPS, review, and timestamp metadata.

### Location, supervision, and Situation Room

- Enumerator GPS is requested only for a signed-in enumerator whose tracking preference is enabled.
- The PWA sends location heartbeats about every 15 seconds while it is open and can report browser/device battery where supported.
- Enumerators can pause location sharing. Paused pings are neither stored nor broadcast.
- The Situation Room endpoint is supervisor-protected and workspace-scoped.
- The Situation Room includes a live map/roster, location freshness with a 90-second stale threshold, total submissions, GPS-captured submissions, linked audio uploads, flagged submissions, and a searchable/filterable metadata-only feed. The feed does not include respondent answers.
- Location and submission updates are delivered to authorized supervisors over WebSockets; the dashboard also refreshes periodically.
- Form-level circular geofences reject missing, inaccurate, invalid/future-dated, or out-of-area location evidence. Stale but in-area GPS can be retained with a review flag for delayed offline submissions.
- Virtual Watch includes tracking state, ping age, available battery/accuracy, submission counts, and basic quality flags.

### Security and operational foundations in code

- Workspace-scoped API access for core questionnaire, project, submission, and media paths.
- Account deactivation/password changes revoke sessions; WebSocket authorization is revalidated.
- Production configuration requires PostgreSQL and a sufficiently strong signing key; Docker Compose configuration keeps the API behind the web reverse proxy.
- Encrypted database-and-media backup tooling, backup scheduling, local retention/health checks, and an isolated restore command exist.
- Spreadsheet export cells are protected against common formula injection prefixes.

## 3. Verification actually completed

### Verified checkpoint

The questionnaire runtime, repeat/source-order cleanup, identity human-review foundation, location/evidence labeling, CORS, and WebSocket Origin remediation are preserved as completed source milestones. They must not be reopened unless a regression or CMRG acceptance test demonstrates an incompatibility.

Latest local results as of 19 November 2026:

| Check | Result |
|---|---|
| XLSForm parser tests | **4 passed**, including nested import structure and source-row order metadata |
| Frontend `npm test` | **37 passed**, including active-time, GPS capture, submission/media recovery, and encrypted offline-storage regressions |
| Frontend `npm run build` | Passed |
| Flutter `flutter analyze` and `flutter test` | Passed; **84 tests** in the latest identity/runtime suite, including repeat runtime, nested-group submission, offline GPS queue, retry/acknowledgement, and identity capture |
| Flutter Web release / Android debug APK builds | Passed; Android is a debug build and no physical Android device was used |
| Fresh and upgrade disposable SQLite migrations | Fresh database reached Alembic `0015_human_review_identity`; earlier upgrade/backfill checks reached `0014_location_history_project_boundaries`. No PostgreSQL migration has run. |
| Situation Room API/WebSocket regressions | Passed: heartbeat delivery, supervisor access, workspace isolation, 90-second status, dashboard metrics, answer omission, and paused tracking |
| Local browser smoke test | Landing/sign-in pages rendered; frontend and `/api/health` returned HTTP 200; anonymous dashboard request returned HTTP 401 as intended |

These are not authenticated, real-device field tests. The dashboard has not been exercised in a browser using real CMRG supervisor and enumerator accounts.

## 4. Readiness by area

| Area | Status | What the status means |
|---|---|---|
| Core connected data-collection workflow | **Implemented in development** | APIs and UI pieces connect projects, forms, assignments, field submissions, review, and export. End-to-end acceptance in a deployed CMRG environment remains open. |
| Questionnaire compatibility | **Partial** | Common types and logic exist; Flutter now collects supported basic fields in nested, non-repeat groups. This is not a full ODK/XForms runtime; representative CMRG XLSForms have not been compared against ODK Collect/Enketo. |
| Questionnaire versioning | **Backend implemented** | Immutable versions and assignment/submission version pins exist. Version rollout UX and deployment-stage workflows remain basic. |
| Offline interview recovery | **Partial; not device-certified** | React PWA data is encrypted after passphrase unlock, with ownerless legacy-data and same-origin script risks. Flutter assignments, forms, drafts, and final submissions now use encrypted Drift/SQLite with an immutable transactional outbox and foreground retry. Offline login/session restoration, Web persistence, guaranteed background delivery, and Android key/crash/restart/storage-pressure acceptance remain open. |
| Media reliability | **Foundation implemented; not device-certified** | Local queue, retries, receipts, and idempotency exist. Interrupted large uploads, media recovery, storage controls, and mobile behavior are unverified. |
| Situation Room | **Implemented in code; field use unverified** | The existing React map now displays project boundaries, interview GPS, movement trails, and location/sync status. Flutter sends consented foreground GPS and queues encrypted native offline history through the existing APIs. Authenticated device-to-dashboard acceptance, GPS accuracy, and real-device operation are not certified. |
| PostgreSQL production operation | **Not verified** | Configuration and Compose files exist, but no PostgreSQL server or running Docker engine was available for migration/deployment tests. |
| Backup/recovery | **Partial** | Encrypted SQLite database/media restore is tested. PostgreSQL restore, off-site storage, key escrow, alerting, and production RPO/RTO are unverified. |
| Security/privacy | **Not signed off** | Regression tests cover important access boundaries; no penetration test, privacy/legal review, or deployment security assessment has been completed. React PWA encryption has browser limitations; Flutter encrypted cache/outbox has not been validated on an Android device and does not include media. |
| Load/capacity | **Not verified** | The 10,000-project SQLite smoke test is not a PostgreSQL fieldwork/concurrency test. The staging load harness has not been run. |
| Android/iOS | **Flutter Android/Web builds; not device-certified** | Flutter Web release and Android debug APK build successfully. No physical-device acceptance, signed Android release, or native iOS build has been completed. |
| ODK Central and SMS | **Integration bridge only** | ODK API proxy and SMS configuration points exist; full bidirectional sync, attachment transfer, conflict handling, and actual provider/network testing remain open. |
| Production hosting | **Not deployed** | No CMRG public URL, production secrets, PostgreSQL service, or deployment evidence was established. |

## 5. Must-close items before CMRG uses live respondent data

### A. Provision and verify a protected staging/production environment

1. Select and provision CMRG-owned hosting, DNS, HTTPS, PostgreSQL, storage, monitoring, and an operator/on-call owner.
2. Configure unique production secrets using a secrets manager; replace every example value. Set the correct owner email and exact public HTTPS origin.
3. Keep PostgreSQL and the API private behind the trusted HTTPS reverse proxy. Verify certificate renewal, proxy/WebSocket behavior, and allowed origins.
4. Apply Alembic migrations to a **disposable PostgreSQL staging database** and test clean deployment, restart, migration, and rollback procedures.
5. Bootstrap the platform owner using the one-time token, remove that token after setup, and test every CMRG role and tenant boundary.

### B. Protect respondent data and prove recovery

1. Obtain CMRG privacy/legal approval for consent text, GPS collection, media, access, retention, deletion, and incident response.
2. Review the PWA's browser encryption and key-recovery design, ownerless legacy-data handling, same-origin script/XSS exposure while unlocked, and shared-device controls. Do **not** store sensitive respondent data on shared/unmanaged devices until these checks are approved and tested.
3. Establish private media storage, access controls, quotas, antivirus/content handling, retention, and deletion procedures.
4. Configure encrypted **off-site** backups, separate backup-key escrow, alerting, and monitored staging capacity.
5. Run scheduled backups and a PostgreSQL-plus-media restore drill in staging. Reconcile database rows and media files and record recovery time and recovery-point results.
6. Inventory old/plaintext backups before launch; the app does not automatically remove old plaintext files.

### C. Complete representative field acceptance

1. Test the actual CMRG questionnaires, including translations, complex XLSForm logic, groups/repeats, GPS, photo/audio/video, constraints, and calculations; compare results with ODK Collect or Enketo.
2. On supported Android devices and iPhones, test permission prompts, airplane mode, draft autosave, app/browser closure and restart, queued submissions, interrupted media upload, storage pressure, account switching, and restoration of connectivity.
3. Run paired enumerator/supervisor tests for live map updates, permission denial, paused tracking, stale state, battery reporting, weak network, and WebSocket reconnection.
4. Confirm assignment enforcement, submission approval/rejection/correction, exports, and audit records through the deployed UI and APIs.
5. Decide and document whether browser PWA distribution is acceptable. Native store apps are not included.

### D. Complete security and capacity evidence

1. Run dependency/container vulnerability scans and a scoped independent security/penetration review.
2. Verify authentication, role boundaries, tenant isolation, rate limiting, secret rotation, audit access, HTTPS, logs, and incident response in the deployed environment.
3. Run realistic PostgreSQL load tests for expected enumerators, GPS heartbeat volume, simultaneous submissions, media sizes, exports, and recovery. Do not treat 10,000 SQLite projects as a concurrency result.
4. Define measurable capacity targets, monitoring/alerts, retention, support ownership, and rollback criteria.

### E. Integrations and product decisions

- If ODK interoperability is required, implement and test scheduled bidirectional sync, XML/XLSForm conversion as applicable, media/attachment transfer, duplicate handling, and conflict recovery against a non-production Central project.
- Configure and test the actual approved SMS provider and Nigerian delivery routes; test expiry, resend/abuse limits, and phone-number reuse.
- Decide whether CMRG requires project-specific geofence policies, multiple sites/polygons, supervisor override workflows, selfie check-in, GPS spoof detection, impossible-travel detection, risk scoring, or case-management/recontact. These are not delivered capabilities.
- Assignment target counts are stored, but a full progress/target accounting dashboard is not complete.
- A supervisor can request correction, but a complete enumerator correction/resume loop for rejected or queued submissions is not yet verified.

## 6. What CMRG can safely do now

- Review this source and run the app locally for demonstrations using synthetic/test data.
- Continue implementation and user acceptance in a protected staging environment after CMRG provisions it.
- Test workflow and questionnaire compatibility with dummy records and test accounts.

**Do not use the current local development server as a CMRG deployment or enter live respondent data.** It is reachable only from this development environment; there is no hosted URL or verified production database. Live-data use should start only after the CMRG owner signs the deployment, privacy/security, mobile, PostgreSQL restore, and acceptance evidence.

## 7. Recommended controlled rollout

1. **Staging setup:** provision a protected CMRG test environment, PostgreSQL, TLS, role accounts, backups, and monitoring.
2. **Synthetic-data acceptance:** run the complete workflow and representative questionnaire/device tests with dummy respondents.
3. **Closed pilot approval:** document limitations, choose a low-risk pilot scope, define support/escalation and rollback, and obtain CMRG privacy/security sign-off.
4. **Limited pilot:** only after approval, collect the minimum necessary real data on managed devices with trained staff and tested recovery.
5. **Production decision:** review measured reliability, sync loss, data quality, load, restore, incidents, and user feedback. Decide separately whether CMRG can discontinue SurveyCTO; this report does not establish feature or operational parity.

## 8. Handover references

- [Staging deployment runbook](./STAGING_DEPLOYMENT_RUNBOOK.md) — secret-safe staging setup, migration, rollback, backup, and restore procedure.
- [Staging acceptance checklist](./STAGING_ACCEPTANCE_CHECKLIST.md) — required PostgreSQL, device-to-Situation-Room, recovery, load, and approval evidence.
- [Build verification](./BUILD_VERIFICATION.md) — exact local test results and unverified environments.
- [Fable handoff](./FABLE_HANDOFF.md) — technical continuity, known limitations, and execution order.
- [SurveyCTO comparison](./SURVEYCTO_COMPARISON.md) — capability-family comparison; not a certification.
- `README.md` is present but currently contains only NUL bytes in this workspace; the staging runbook is the readable deployment procedure.

