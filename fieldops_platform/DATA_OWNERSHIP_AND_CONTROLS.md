# CMRG Data Ownership and Control

CMRG remains the data controller and operational owner. GitHub source
availability does not grant GitHub, a hosting provider or a developer ownership
of CMRG respondent, employee or client data.

## CMRG-controlled assets

CMRG should own or control:

- the source repository and account;
- the domain, DNS and HTTPS account;
- the server/cloud account;
- PostgreSQL database credentials and provider account;
- respondent media and export storage;
- encrypted backup storage and restore access;
- JWT/session secrets and backup encryption key;
- SMTP sender domain and account;
- API/provider keys;
- release signing certificates and mobile store accounts;
- named CMRG administrators and finance approvers.

The repository must not contain live or synthetic respondent data, `DATABASE_URL`,
SMTP passwords, API keys, bank details, signing keys or runtime secret files.

## Encryption and access

- HTTPS/TLS protects browser and API traffic.
- PostgreSQL should use provider-managed encryption at rest and TLS connections.
- Uploaded files and backups require CMRG-approved storage encryption.
- CMRG controls backup encryption keys and key escrow.
- Offline app data is account-scoped and encrypted with an offline passphrase.
- The application does not expose complete bank numbers in normal read APIs.
- Live bank payments remain outside the app until CMRG verifies a compliant
  provider and a two-person finance process.

## Public-source boundary

This source may be public while CMRG retains all proprietary data and
operational access. Third-party licences and CMRG's data/privacy obligations
must be reviewed before code reuse. CMRG may keep a private fork or transfer
the repository to a CMRG-owned organisation.
