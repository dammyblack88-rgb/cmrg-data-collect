# Review of `cmrg-field-platform`

## Scope

This is a separate application under `C:\Users\simeo\Downloads\cmrg-field-platform`.
It was inspected for features that may inform CMRG rather than for direct
deployment. It uses ODK Central/Collect/Enketo, a Node/Express operations
service, SQLite, Caddy, Docker Compose and Paystack.

## Useful ideas adopted or already matched

1. **Paged ODK submissions.** Its OData reader requests submissions in pages
   and normalizes GPS, submitter, review state and submission date.
2. **Polygon geofencing.** Its standalone GeoJSON helper loads polygons and
   holes and reports points inside or outside the configured boundary.
3. **A simple Situation Room.** Its standalone map and enumerator KPI view
   demonstrates submission, geofence and enrollee summaries.
4. **Payout batching by approved submissions.** Its owed-submission and
   paid-submission tables preserve a simple no-double-payment rule.
5. **Deployment documentation.** Its Ubuntu/Caddy/ODK deployment script
   may be useful for a separately approved ODK deployment.

The main CMRG platform already contains related bounded features:
PostgreSQL/SQLite submissions, project geofences and GeoJSON boundaries,
Situation Room aggregation, immutable submission IDs, payout batches,
second-administrator approval and paid-item immutability.

## Decisions not to merge

1. **Single shared administrator token.** This app's bearer token authorizes
   every `/api` operation, including bank, payout and geofence actions. It is
   weaker than the main application's staff roles and audit separation.
2. **Live Paystack transfer endpoint.** This app can initiate Paystack transfers
   and stores recipient codes and account details. The main application's
   manual bank CSV plus second-approval ledger is safer and matches CMRG's
   requirement not to activate live banking without explicit approval.
3. **ODK service-account credential flow.** The separate app uses one ODK web
   credential for all reads. It should not replace CMRG enumerator-scoped
   authorization or receive credentials without a dedicated service account,
   project role and secret-management review.
4. **Public frontend dependencies.** The standalone page loads Leaflet from a
   public CDN and uses an external Paystack API. That conflicts with a strict
   local-first/offline and CMRG-controlled provider decision until reviewed.
5. **SQLite operations service.** It is adequate for a small standalone demo,
   but the main CMRG platform has PostgreSQL migration, tenancy and stronger
   audit surfaces. It should not become a second source of truth.
6. **On-device geofence and background GPS claims.** These remain unimplemented
   in both apps; ODK submission GPS is not proof of enumerator identity or
   continuous presence.

## Evidence from local inspection

The separate app contains a small Node test that passed:

- `geofence tests passed`

It has no separate Python/FastAPI or Flutter suite in this directory. The
Docker configuration starts Caddy, the ops service and ODK Central through an
external clone script. No Docker stack, DNS, VPS, ODK server, Paystack account,
bank recipient or live submission was started or changed.

## Safe recommendation

Keep the main CMRG FastAPI/React/Flutter platform as the source of truth.
Use this separate app only as a deployment reference or to evaluate ODK Central
compatibility in an isolated CMRG-staging project. Do not merge its payment
code or shared admin token into the main platform.

Before an ODK integration is enabled, CMRG must approve:

- ODK Central licensing and hosting ownership,
- a dedicated least-privilege viewer account,
- HTTPS and secret storage,
- project/form and enumerator mapping,
- submission review and reconciliation,
- media retention,
- XLSForm parity tests,
- and a rollback/disable plan.
