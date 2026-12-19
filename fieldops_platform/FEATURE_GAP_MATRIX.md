# CMRG Complete Field Research Platform — Evidence Gap Matrix

**Audit date:** 19 December 2026

This matrix distinguishes source implementation and automated verification from
production certification. It does not treat a visible screen or passing unit test
as evidence of device, network, security, or live-data acceptance.

| Area | Evidence | Status | Required evidence before release |
|---|---|---|---|
| No-code form builder | React builder, schema validation, draft/review/publish workflow and immutability tests exist | Partial | CMRG acceptance of representative nested/repeat/translation instruments |
| XLSForm/XForm import/export | CSV/XLSX import plus XLSForm export and bounded expression tests exist | Partial, not parity-certified | Shared XLSForm compatibility suite and comparison on ODK Collect/Enketo |
| Skip logic and calculations | Shared bounded expression subset exists in React and Flutter | Partial | Representative multilingual and repeat-row vectors, fail-closed unsupported-rule policy |
| Repeat groups, translations, required fields | Nested repeat/section serialization and translations exist in source | Partial | Physical device acceptance and XLSForm parity review |
| GPS, photo, audio, video, files | Capture paths and media queues exist | Implemented, not device-certified | Permission, crash, storage-pressure, restart and upload tests on supported devices |
| Draft/submitted/correction/approval states | Backend review statuses and Flutter archive/outbox exist | Implemented in code | Staging RBAC and two-person field/research acceptance |
| Enumerator creation and roles | Individual staff invitation and account management exist | Implemented in code | Authenticated SMTP/browser acceptance |
| Bulk staff import | Protected CSV/XLSX preview and confirmation import, normalization and duplicate validation are implemented | Parser and payout regressions pass; SMTP/browser acceptance remains | Duplicate/email race, large-file and SMTP failure acceptance |
| Staff attendance and activity | Assignment and location history exist; no separate attendance model is visible | Partial | CMRG attendance policy, roster rules and supervisor acceptance |
| Assignment and targets | Assignment, deadline, acknowledge and target APIs exist | Implemented in code | Real project acceptance and assignment revocation tests |
| Supervisors and teams | Project membership and supervisor/project scoping exist | Implemented in code | Cross-tenant and role matrix acceptance |
| Live submission monitoring | Situation Room dashboard, map, location freshness, trails, incidents and enumerator-detail APIs are present; enumerator cards open a real assignment/activity/evidence inspector and direct dispatch messenger | Implemented, not production-certified | Authenticated staging WebSocket/load acceptance and physical field pilots |
| Geofences and boundaries | Circular and GeoJSON boundary checks exist | Implemented in code | Authoritative, licensed administrative boundary dataset and field accuracy tests |
| Maps and offline tiles | React/Flutter map clients exist; no approved bundled tiles | Partial/blocked | CMRG-approved tiles, provenance, licence, Android map acceptance |
| Duplicate/impossible-travel flags | Instance and timing/GPS heuristics exist; no definitive fraud model | Heuristic only | Human review policy and false-positive acceptance |
| QA, anomalies and explainable scores | QC flags, IQR/outlier analysis and supervisor review exist | Partial | CMRG rule catalogue and reviewer sign-off |
| Audit history | General and admin audit logs exist | Implemented in code | Immutable log storage, retention and independent audit |
| Excel/CSV exports | Raw and aggregate CSV/Excel/GeoJSON export paths exist | Implemented in code | PostgreSQL-scale/export privacy and repeat-group preservation checks |
| SPSS/Stata exports | Native SAV and DTA downloads now use existing project/date/review filters, access scoping and export audits; single-choice values are labeled and multi-choice options become labeled indicators | Implemented baseline; repeat groups and structured/media values remain JSON text | Import files in CMRG's target applications; approve repeated-group reshape, missing-value, multilingual label and scale semantics |
| API access | FastAPI APIs and role scoping exist | Implemented, not release-certified | OpenAPI review, external API client, rotation and staging penetration test |
| Payout setup and approval | Study/wave/project linking, bank details, batch, second administrator approval, paid immutability and a project/status-filtered paid-versus-unpaid register exist | Implemented in code | CMRG finance policy, bank account verification and real reconciliation acceptance |
| Offline mobile sync | Encrypted Drift/SQLite queue and accepted-submission archive exist | Implemented, not device-certified | Physical Android/iOS, reboot, storage-pressure and reconnection acceptance |
| Offline first-time enrollment | No backend approval-free offline enrollment | Missing/blocked | Explicitly approved scoped enrollment and reconciliation design |
| Background media sync | Foreground retry plus queue exists; background delivery is OS-dependent | Partial | Physical devices and OS-specific tests |
| Transcription/media AI | Faster-whisper integration and review status exist | Optional, local-first | Model licence/cache, language accuracy and confidential consent |
| Questions over collected data | The built-in assistant explains app workflows; it does not answer questions from project submissions | Missing | Privacy-approved local/provider design, role-scoped source data, small-cohort protection, traceable answers and accuracy acceptance |
| External AI providers | Configuration exists in source | Optional; no mandatory API | CMRG approval and key/egress policy |
| Authentication and sessions | Password, MFA hooks, country policy and staff invitations exist | Implemented in code | Production SMTP, MFA, session and browser acceptance |
| Encryption and secrets | Offline keys, backup encryption and runtime secret checks exist | Partial | Independent key lifecycle and production secrets review |
| Backup and restoration | Encrypted SQLite/PostgreSQL restore scripts exist | Implemented, not production-certified | Real off-site backup, restore drill and RPO/RTO acceptance |
| Scale/performance | Indexes and load script exist | Not verified | PostgreSQL concurrency, 10,000-project and media/load tests |
| Commercial ownership | No compulsory subscription, user-seat or submission gates found; CMRG ownership and actual infrastructure costs are described on the landing page | Implemented in policy/source and UI | Signed handover/licence/SBOM/provider-account ownership |

## CMRG-owned commercial model

The application does not reproduce another vendor's plan names, prices, feature
matrix or sales copy. It has no monthly or annual software tiers, per-seat
licence charge, per-submission charge, compulsory renewal or usage-based feature
gate. The landing page explains that CMRG directly controls and pays actual
infrastructure/provider costs; those costs are not represented as zero.

The capability summary describes existing workflows, not a claim that every
capability is fully certified. Refer to the matrix above for partial, missing
and production-unverified capabilities.

## Release blockers

1. **Live PostgreSQL and hosting:** no real migration/startup/monitoring evidence.
2. **Device fieldwork:** no physical Android/iOS crash, permission, GPS, audio,
   restart or airplane-mode acceptance.
3. **Privacy/security:** no independent penetration test or privacy/legal
   approval; tracked database, key and signing artifacts must remain quarantined.
4. **XLSForm parity:** compatibility is bounded and not SurveyCTO-certified.
5. **Data maps:** no approved/licensed Nigeria tile and boundary package.
6. **Recovery:** no completed off-site backup/restore drill with second operator.
7. **Commercial handover:** no signed key ownership, source/licence, deployment,
   support and third-party account transfer package.
8. **External services:** no production SMTP, bank or external AI service activation.

## Verification baseline

Latest source checks on 19 December 2026:

- Backend full suite: 232 passed, 11 skipped, 62 subtests passed.
- Situation Room/field verification suite: 71 passed, 9 skipped, 8 subtests passed.
- Latest focused statistical-export and payout/API tests: 26 passed, 1 skipped,
  2 subtests passed.
- Payout workflow and tracker tests: 24 passed, 1 skipped.
- Frontend: 78 tests passed.
- Frontend production build: passed.
- Flutter SDK: not installed or not available on the current PATH, so no fresh
  Flutter verification was possible in this session.

These numbers are source-host checks, not production readiness.
