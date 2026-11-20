# CMRG Data Collect — staging and field acceptance checklist

Use only a CMRG-controlled, isolated staging environment and synthetic/test
records. A checked box requires linked evidence, date, tester, and environment;
source code or a local build alone is not acceptance evidence.

## Environment and deployment

- [ ] Staging host, DNS, HTTPS, PostgreSQL, storage, and monitoring are CMRG-owned
      and isolated from production.
- [ ] Staging uses a dedicated authorized Docker host/engine; host firewall and
      routing prevent access to existing CMRG and Supabase database endpoints.
      The shared Docker host inspected by development is not an approved target.
- [ ] The isolated Compose file uses the pinned PostgreSQL candidate
      `postgres:16.16-alpine3.24@sha256:1d5b02d3a9941fbd52437db4107f8c52d6297dac553ca1e5c299ebb3756b4857`
      (CMRG approval recorded before pull), a per-run internal Docker network,
      unique per-run containers/volumes, no published database/API ports, and
      an unused loopback-only web port. PostGIS is not required.
- [ ] Staging secrets are unique, externally managed, and absent from source
      control; PostgreSQL bootstrap and app passwords are distinct, the app
      role is verified non-superuser, and the bootstrap token is removed after
      owner setup.
- [ ] Compose services are healthy; PostgreSQL is private; HTTPS, CORS, API
      proxying, and WebSocket upgrade are verified.
- [ ] Alembic migration from an empty staging PostgreSQL database reaches
      `0017_project_memberships`; deployed schema and application health are
      recorded.
- [ ] SMTP email verification and password recovery are tested with synthetic
      accounts through the isolated STARTTLS Mailpit sink
      (`axllent/mailpit:v1.34.0@sha256:23a2ef85bc50853ab3093645d1d64679afd8887e89da5e48a88940c172591a4e`)
      or another CMRG-approved private relay. CMRG image approval is recorded.
- [ ] Migration and schema-preservation evidence includes PostgreSQL version,
      `alembic current`, table/column inventory, pre/post synthetic row counts,
      logs, tester, and timestamp. No production data was copied.

## Authenticated workflow

- [ ] Test accounts verify login, logout/session revocation, project/assignment
      role boundaries, and workspace isolation.
- [ ] Use only synthetic accounts: independent questionnaire author/reviewer,
      project supervisor, enumerator, and an unrelated account for denial tests.
      Use reserved `example.invalid` emails and no real phone numbers/respondent
      data.
- [ ] A representative, non-sensitive CMRG questionnaire is imported/published;
      expected runtime behavior is compared with the approved ODK/Enketo
      reference.
- [ ] Create a synthetic project; add its supervisor and enumerator; select a
      published immutable questionnaire version; create a dated assignment
      with a target of one; confirm the assignment retains that exact version.
- [ ] An enumerator completes and submits an assigned interview; the server
      accepts valid assignments and rejects unauthorized submissions.
- [ ] Complete an interview offline on an approved device, restart the device,
      reconnect, synchronize once, and verify an acknowledged submission is
      attributed to the project and assignment without a duplicate.
- [ ] A supervisor reviews/returns the synthetic submission; audit events and
      permitted exports are checked.
- [ ] Verify project totals before and after submission/review against actual
      rows: pending, submitted, reviewed/accepted, rejected, and enumerator
      progress. Record the source records and the dashboard values.

## Prepared local automated checks (not PostgreSQL staging evidence)

Run these only from the development workspace with local test configuration;
the Python API test uses disposable SQLite fixtures, and Flutter sync tests use
test doubles. They do not connect to staging or substitute for authenticated
browser/device acceptance.

From `fieldops_platform\backend`:

```text
python -m pytest -q tests/test_geofence_verification.py -k "project_fieldwork_workflow_from_creation_through_supervisor_review or project_details_dates_and_team_members_are_scoped_and_audited or assignment_deadlines_and_project_progress_use_real_records or assignment_remains_pinned_to_published_questionnaire_version or submission_assignment_ownership_and_legacy_inference or research_manager_can_manage_projects_but_not_staff_administration"
```

From `fieldops_platform\flutter_app`:

```text
flutter test test/submission_sync_service_test.dart
flutter test test/widget_test.dart --plain-name "enumerator can open a cached pinned form offline and retains failed submission as a draft"
```

Record these as local automated results only. The staging checklist remains
unchecked until the same workflow is performed against the isolated PostgreSQL
environment with real authenticated roles and physical-device offline sync.

## Browser acceptance checklist

Use the isolated staging HTTPS origin, not a development server or a direct
database/API address. Prepare separate synthetic accounts for each role.

- [ ] Record browser name/version, viewport, OS, app build, HTTPS certificate,
      tester and run ID.
- [ ] Login, password recovery, session expiry, logout and session revocation
      work in Chrome/Edge; repeat role-critical flows in the approved target
      browser matrix.
- [ ] Researcher: create/edit project and client details, add team/project
      membership, create draft and publish immutable questionnaire version.
- [ ] Independent reviewer: deny self-approval, approve/reject, and publish
      only an independently approved version.
- [ ] Supervisor: only member-project submissions, media, boundaries, exports,
      incidents and Situation Room data are visible; denial/404 behavior is
      verified for an unrelated project.
- [ ] Enumerator: pinned assigned form is visible, cross-project/other
      enumerator versions are denied, submission/assignment attribution is
      correct, and offline reconnect retry is visible.
- [ ] Responsive layouts, keyboard operation, focus visibility, labels,
      touch targets, export/download actions and error banners work on
      approved desktop and mobile browsers.
- [ ] Browser refresh/reopen, tab duplication/concurrency, private browsing,
      storage/quota eviction and offline app-shell behavior are recorded.
- [ ] CSRF/state-changing requests, WebSocket live updates, CORS, CSP and
      cookie security headers are verified against staging HTTPS.
- [ ] No respondent or credential data is copied into screenshots, logs or
      test reports.

## Device-to-Situation-Room workflow

For each supported physical Android device and iPhone/iPad (iOS requires a
macOS/Xcode build):

- [ ] Record model, OS version, app/browser build, account role, network, and
      consent/permission outcome.
- [ ] Sign in online and download the assigned questionnaire and required
      licensed map package.
- [ ] Verify actual GPS permission, accuracy, timestamp, opt-in tracking, and
      the visible pause/stop control. Do not substitute mock coordinates.
- [ ] Enable airplane mode; complete a synthetic interview with GPS and the
      approved photo/audio scenario; verify encrypted local persistence.
- [ ] Force-close/restart the app and confirm the draft/outbox and queued media
      remain recoverable without exposing plaintext.
- [ ] Reconnect; confirm server acknowledgement, idempotent retry behavior,
      attachment integrity, and no duplicate interview.
- [ ] Confirm the supervisor's existing React Situation Room shows live/stale
      status, synchronized movement/interview data, and the expected media.
- [ ] Complete supervisor review and audit inspection; verify tenant/role
      restrictions and no respondent answers in metadata-only views.
- [ ] Record failures, data reconciliation, battery/network behavior, and
      recovery time. Repeat on each supported platform/device class.

Offline map/GPS-specific device evidence:

- [ ] Download an approved bounded regional/visible-area map while online.
- [ ] Close and reopen the app, then force airplane mode and reopen the saved
      map. Record the region status, progress, timestamp and completeness.
- [ ] Change/reconfigure the map style and verify the saved-region warning
      identifies the style change. Record that the timestamp does not prove
      tile-data freshness.
- [ ] Capture GPS once in airplane mode and once with a real restored network;
      close/restart the app and confirm queued locations survive.
- [ ] Restore connectivity and verify accepted/duplicate receipts, failed
      retries and no duplicate location rows. Record assignment/project data
      and enumerator identity from server records.
- [ ] Report actual device model, OS, app build, network, accuracy, timestamps,
      storage, battery and OS background/permission behavior. Automated tests
      are not substitutes for this evidence.

## Backup, restore, and load

- [ ] Encrypted PostgreSQL-and-media backup completes; age/health alarm is
      verified.
- [ ] Off-site backup copy and independent encryption-key recovery are verified.
- [ ] Restore completes to a new empty PostgreSQL database and upload directory;
      record row/media reconciliation, RPO, and RTO.
- [ ] CMRG records expected enumerator/concurrency/media/export loads and
      measurable latency/error thresholds before testing.
- [ ] Synthetic concurrent interviews, GPS sync, media retries, Situation Room
      events, exports, backup, and recovery meet those thresholds.
- [ ] Confirm no test was sent to production and no production data was copied.

## CMRG approval gates

- [ ] Privacy/legal approval: consent, GPS, media, retention, access, and
      deletion.
- [ ] Security/operations approval: threat review, secrets, monitoring, incident
      response, backups, support/on-call, and rollback.
- [ ] Field supervisor and enumerator acceptance signed.
- [ ] Release artifacts are signed/distributed through an approved channel;
      iOS build and device acceptance are recorded where iOS is in scope.
- [ ] CMRG decision explicitly authorizes any limited pilot and names its scope,
      owner, and rollback trigger.

**Current state:** none of the staging or physical-device checks above are
claimed complete by the local workspace verification.

## Staging acceptance report — copy and complete for each authorized run

**Run ID:** ____________________  **Environment URL:** ____________________  
**Docker host/engine owner:** ____________________  **PostgreSQL version/digest:** ____________________  
**Application revision:** ____________________  **Alembic revision before/after:** ____________________  
**Date/time (UTC):** ____________________  **CMRG change approval:** ____________________  
**Synthetic-data confirmation:** ____________________  **Incident/rollback contact:** ____________________

| Workflow role | Tester/account ID (no passwords) | Scenario and expected result | Result (PASS/FAIL/BLOCKED) | Evidence reference / request IDs | Defect or follow-up |
|---|---|---|---|---|---|
| Administrator |  | Bootstrap owner, role setup, account recovery, audit/backup access |  |  |  |
| Researcher |  | Project/questionnaire creation, draft validation, submit for review |  |  |  |
| Independent reviewer |  | Review/approve independently; publish immutable version |  |  |  |
| Supervisor |  | Assign pinned version/target/deadline; review submission and progress |  |  |  |
| Enumerator |  | Download assignment; online/offline interview, sync and retry |  |  |  |
| Unrelated account |  | Confirm denied access to another project, submission and media |  |  |  |

| Acceptance area | Result (PASS/FAIL/BLOCKED) | Evidence reference and reconciliation | Owner |
|---|---|---|---|
| PostgreSQL migration and schema inventory |  |  |  |
| Existing synthetic row/data preservation |  |  |  |
| Backup, key recovery, isolated restore, RPO/RTO |  |  |  |
| SMTP STARTTLS and verification/reset delivery |  |  |  |
| Browser/device and offline recovery |  |  |  |
| Security/privacy and permission review |  |  |  |
| Load/concurrency thresholds |  |  |  |

**Known issues / explicit exclusions:**  
________________________________________________________________________  
**Rollback decision and trigger:**  
________________________________________________________________________  
**Technical approver/date:** ____________________  **Operations approver/date:** ____________________  
**Privacy/CMRG UAT approver/date:** ____________________

This report is evidence for one isolated staging run only. A successful local
Compose configuration check does not fill any acceptance result above.
