# CMRG Data Collect — Handover and Production Readiness

**Status:** implementation substantially advanced; production release remains blocked
until the named operational evidence in this document exists.

## 1. CMRG ownership

CMRG must own and control:

- the source repository and GitHub organisation;
- domain, DNS and HTTPS certificates;
- the production server or cloud account;
- PostgreSQL database and encrypted backups;
- respondent media storage;
- runtime secrets and signing keys;
- SMTP sender domain/provider;
- staff and customer accounts;
- third-party AI, mapping and SMS providers.

No developer account, domain, database or provider credential should be
personally owned outside CMRG's named administration accounts.

## 2. January operating target

The app can be reviewed and piloted without a monthly software licence, per-user
seat charge or per-submission charge. CMRG still pays approved infrastructure:

- hosting/compute;
- PostgreSQL;
- media/storage and backup growth;
- domain and email;
- optional approved third-party services.

The code does not enforce monthly software fees or submission limits. Planned
hosted deployments must publish this distinction to CMRG administrators.

## 3. Minimum production architecture

The supported production layout is:

- one Caddy reverse proxy with managed HTTPS;
- one FastAPI API replica;
- PostgreSQL 16;
- persistent encrypted/media volume;
- an external or object-backed backup copy;
- separate staging and production environments;
- monitoring and alerting.

Current Docker Compose runs PostgreSQL and Caddy locally on the VPS. This is
compatible with a low-maintenance $80-$100/month planning target if CMRG
chooses an appropriately sized VPS and conservative backup/media growth. It is
not a guarantee because real provider prices and media usage must be measured.

The API does not yet support horizontally scaled media storage. Keep one API
replica until media is moved to object storage or CMRG chooses a supported
shared-storage architecture.

## 4. Data and encryption

CMRG controls:

- PostgreSQL encryption at rest through the hosting provider;
- HTTPS/TLS in transit;
- application database credentials;
- JWT/session secrets;
- the backup encryption key;
- respondent media encryption-at-rest settings;
- offline Drift/SQLite account keys.

The runtime secret file must be backed up separately and securely. Losing the
backup key or runtime secret file can make encrypted backups unrecoverable.
Production secrets must not be committed, copied into tickets or written into
screenshots.

## 5. Before CMRG goes live

The following external evidence is mandatory:

1. CMRG-owned domain/DNS and hosting accounts.
2. PostgreSQL staging migration and restore rehearsal.
3. Full backup, second-operator restore and RPO/RTO acceptance.
4. Independent security/privacy review.
5. MFA and browser/session acceptance for privileged staff.
6. SMTP sender-domain SPF, DKIM, DMARC and synthetic delivery testing.
7. Android/iOS and physical GPS/media/restart/airplane-mode acceptance.
8. 10,000-project capacity test plus approved concurrent-user load test.
9. 50 GB or measured media-volume budget and growth/retention policy.
10. Monitoring, alert, incident and account-offboarding runbooks.
11. CMRG approval of ODK/XLSForm compatibility scope.
12. CMRG-approved map tile/boundary licence and data provenance.

## 6. Developer handover

For each delivery, the developer provides:

- source and pinned dependency lock files;
- migrations and migration report;
- test and build report;
- SBOM and dependency scan;
- environment variable inventory;
- production/restore runbooks;
- monitoring and alert definitions;
- current OpenAPI schema;
- architecture and access-control matrix;
- open-defect and release-blocker list;
- support/escrow and account-transfer instructions.

## 7. January demonstration

The January demonstration should use synthetic or explicitly approved data.
Recommended close:

- questionnaire studio and versioning;
- assigned enumerator interview;
- offline queue/recovery;
- GPS/media evidence;
- Situation Room and evidence review;
- frequency/cross-tab analysis;
- export to Excel/CSV/SPSS/Stata;
- paid/unpaid tracking and second-administrator approval;
- recovery and audit evidence.

No live payment or real respondent record should be used unless CMRG has
completed its data, privacy and finance sign-off.
