# CMRG Platform — Evidence-Based Implementation Phases

## Phase 0 — Stop and protect (immediate)

1. Confirm CMRG ownership of all source, hosting, database, domain, email,
   signing-key and provider accounts.
2. Quarantine development databases, secrets, media, release keystores and
   signing properties. Never copy real respondent or enumerator records into
   logs, screenshots or synthetic tests.
3. Keep live payment activation disabled and require explicit CMRG approval.
4. Keep live external AI provider use disabled until CMRG approves provider,
   data, retention and cost policy.
5. Decide whether the existing messenger/live-transport scope remains required;
   quarantine it until CMRG authorizes the operational and privacy policy.

**Exit evidence:** secret/database/key inventory, privacy owner, approved
synthetic data policy and written external-integration decision.

## Phase 1 — Staff and operation controls

- Complete and test CSV/XLSX bulk staff import preview and confirmation.
- Preserve individual invitation verification, duplicate checks and RBAC.
- Add separate attendance/activity evidence only after CMRG defines the policy.
- Complete assignment, target, deadline and supervisor review acceptance.
- Preserve bank-detail masking and two-person payout approval.

**Exit evidence:** role matrix, bulk-import race tests, invitation SMTP test,
project/assignment acceptance and payout separation-of-duties test.

## Phase 2 — Questionnaire compatibility

- Define the supported XLSForm subset in machine-readable fixtures.
- Run React and Flutter expression fixtures in both engines.
- Test nested groups, fixed/dynamic repeats, translations, choice filters,
  constraints and calculations.
- Compare representative CMRG instruments against ODK Collect or Enketo.
- Publish a compatibility report that names unsupported features.

**Exit evidence:** shared passing fixture suite plus a representative instrument
matrix reviewed by CMRG research leadership.

## Phase 3 — Mobile offline fieldwork

- Test app update, account switching, restart, storage pressure and login expiry.
- Test foreground GPS/media capture and queue recovery on supported Android/iOS
  devices.
- Test interrupted upload and server acknowledgement loss.
- Implement only an approved enrollment/reconciliation flow for approved offline
  first-use accounts.
- Add device-loss, key rotation and shared-device procedures.

**Exit evidence:** signed test protocol, two-operator field pilot, crash/restart
traces, exported CSV/ZIP archive, and no respondent evidence in test logs.

## Phase 4 — GIS and mapping

- Select a CMRG-controlled or licensed tile provider and distribute an approved
  Nigeria package.
- Document tile/boundary provenance, licence, update date and accuracy.
- Use current project geofences for collection checks and human review flags.
- Implement spatial clustering and administrative coverage only on validated
  boundaries.
- Keep impossible-travel and duplicate GPS findings advisory.

**Exit evidence:** licence review, tile checksum/package inventory, boundary
fixtures and physical GPS accuracy comparison.

## Phase 5 — Scale and operations

- Migrate and test a disposable PostgreSQL staging database.
- Complete backup, restore, media reconciliation and key-escrow drill.
- Run project, submission, export and WebSocket concurrency load tests.
- Measure and publish the actual supported limits; do not promise unlimited
  infrastructure capacity.
- Configure monitoring, alerts, log redaction, retention and incident runbooks.

**Exit evidence:** RPO/RTO record, 10,000-project capacity evidence, concurrent
enumerator test report and signed operational handover.

## Phase 6 — Export and analytics

- Verify the new native SPSS `.sav` and Stata `.dta` exports in CMRG's target
  applications; value labels and multi-select indicators are included.
- Decide and implement analyst-accepted repeated-group, media-reference,
  missing-value and wide/long data semantics.
- Complete cross-tab and outlier rules through reviewer-accepted fixtures.
- Apply export permissions and audit every download.

**Exit evidence:** files opened by CMRG analysts in target applications and
compared to source records, with no sensitive test leakage.

## Phase 7 — Controlled field pilot

1. Deploy a staging URL and PostgreSQL database owned by CMRG.
2. Issue synthetic accounts and a pilot form.
3. Conduct supervised enumerator/supervisor/finance operations.
4. Exercise corrections, redo requests, audio review, payout approval, exports
   and account deactivation.
5. Record defects, false quality flags and unresolved device behavior.

**Exit evidence:** signed role and workflow acceptance, clean recovery, all P0
gates closed and a named CMRG production approver.

## Final status rules

- **NOT READY:** any release blocker remains.
- **READY FOR CONTROLLED FIELD PILOT:** CMRG approves synthetic staging and
  physical-device testing, but no live respondents or real production payments.
- **READY FOR PRODUCTION ACCEPTANCE REVIEW:** pilot evidence is complete and
  external security/privacy/operations reviews are scheduled or passed.
- **PRODUCTION READY:** CMRG owners have approved hosting, secrets, backups,
  restore, monitoring, accounts, device acceptance and the final handover.
