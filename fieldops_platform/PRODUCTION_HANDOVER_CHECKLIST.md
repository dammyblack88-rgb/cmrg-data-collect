# CMRG Production Handover Checklist

## CMRG owner control

- [ ] CMRG creates or owns the GitHub organization.
- [ ] CMRG owns the domain and DNS account.
- [ ] CMRG owns hosting, database and backup accounts.
- [ ] CMRG owns SMTP sender domain and provider account.
- [ ] CMRG controls runtime secrets and signing/release keys.
- [ ] CMRG assigns named security, privacy, operations and finance approvers.
- [ ] Developer access is time-bounded and least-privileged.
- [ ] Developer access is revoked after handover acceptance.

## Data ownership and encryption

- [ ] PostgreSQL provider encryption at rest is confirmed.
- [ ] HTTPS certificates and TLS redirects are active.
- [ ] Database credentials, JWT/session secrets and backup key are CMRG-controlled.
- [ ] Backup key and runtime secret file are stored outside source control.
- [ ] Retention, deletion and export policies are approved.
- [ ] Respondent consent, media and geolocation policies are approved.

## Low-maintenance infrastructure

Use one managed PostgreSQL service, one API replica, one web service and one
reverse-proxy/domain endpoint. Keep media on persistent storage and migrate to
object storage before high media volume or horizontal API scaling.

Target a planning budget of USD 80-$100/month for a conservative first release,
subject to CMRG approval and measured provider pricing. The exact cost is not
fixed by the application. Reserve 50 GB for media initially and measure growth.

Do not use live third-party bank transfers as the initial production feature.
Export bank instructions only after finance approval and reconcile against the
bank's actual payment record.

## January readiness

The first January demonstration should use approved synthetic data:

- ad hoc studies;
- advertising research;
- brand health tracking;
- customer intercept surveys;
- customer satisfaction;
- usage, habits and attitude;
- distribution checks;
- product and concept tests;
- opinion polls.

Production launch also requires:

- passed staging and browser/device tests;
- PostgreSQL migration and restore rehearsal;
- 10,000-project synthetic load evidence;
- concurrent enumerator/supervisor test;
- physical Android/iOS acceptance;
- off-site backup restore;
- independent security/privacy review;
- CMRG operations sign-off.
