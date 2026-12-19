# Selfie identity capture: human-review foundation

## What this feature does

The Flutter enumerator app can capture a consented, front-camera selfie for an
existing assignment, record the displayed prompt, capture time, GPS coordinates
and accuracy, then send the capture to the authenticated FastAPI service for
supervisor review. Enumerators can view and cancel their own captures.
Authorized supervisors can list submitted captures, retrieve their media, and
record a review status.

This is **not** automated identity verification. The prompt (blink, head turn,
or hold still) is only shown and recorded for a person; the app does not detect
whether it was completed. There is no face matching, liveness detection,
embedding extraction, or biometric score. A `verified` status means only that
an authorized supervisor selected that status; it is not evidence of a face
match or proof of identity.

## Data and access

- Captures must be linked to an assignment owned by the authenticated
  enumerator in their organization. Review queries and media retrieval are
  scoped to the supervisor's organization.
- The enumerator must affirm consent before the app requests GPS or opens the
  camera. The API stores that consent and its timestamp with the capture.
- Images use the existing `/api/media` and `MediaAsset` storage, including the
  existing per-uploader upload key, idempotent retry behavior, and SHA-256
  integrity receipt. `IdentityVerification` references that media row; image
  bytes and embeddings are not copied into the verification record.
- Native Flutter retries keep the photo and metadata in the existing
  account-specific encrypted SQLCipher offline database. The queue is removed
  only after the server confirms submission. Flutter Web currently keeps the
  retry queue in memory for the open session only; it is not durable offline
  storage.
- Creation, submission, review, and supervisor media reads are recorded in the
  existing audit log. Media responses use `Cache-Control: no-store` and
  `X-Content-Type-Options: nosniff`.

The server-side media files inherit the existing `MediaAsset` storage
configuration and retention behavior. Operators must set and verify protected
storage, backups, retention, and deletion policy before using real identity
data. This milestone does not define a retention schedule or provide
cryptographic server-side file encryption.

## Status and API

Allowed record statuses are `pending_review`, `verified`, `failed`,
`cancelled`, and `expired`. A record can exist as `pending_review` before the
enumerator submits it; supervisor listings include only submitted records.
Enumerators can cancel their own pending records. Supervisors can review a
submitted pending record as `verified`, `failed`, or `expired`. There is no
automatic expiry job; `expired` is currently an explicit supervisor decision.

- `POST /api/media` — upload an image using a stable `upload_key`; the existing
  API verifies content, size, and SHA-256 on retries.
- `POST /api/identity-verifications` — create an unsubmitted capture record
  referencing the enumerator's own image asset and assignment.
- `GET /api/identity-verifications` — list the enumerator's own records or
  submitted, organization-scoped records for an authorized supervisor.
- `POST /api/identity-verifications/{id}/submit` — submit for human review.
- `POST /api/identity-verifications/{id}/cancel` — cancel an owner's pending
  record.
- `GET /api/media/{media_id}` — authenticated media download; supervisors can
  access identity media only after submission and only within their
  organization.
- `POST /api/identity-verifications/{id}/review` — existing supervisor roles
  only; records a human review status and note within the organization.

## Acceptance boundary

Host-side API, retry, hash/idempotency, and tenant/role tests do not establish
real-device camera/GPS behavior, field consent adequacy, secure server storage,
or a valid human identity-review policy. Those require operational and
privacy review, authenticated staging, and physical-device acceptance. Do not
present this feature as proof of liveness or facial identity.
