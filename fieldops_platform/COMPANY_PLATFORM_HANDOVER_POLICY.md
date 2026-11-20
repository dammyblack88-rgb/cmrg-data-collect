# CMRG Data Collect — internal platform and handover policy

**Policy date:** 20 November 2026

## Purpose and access

CMRG Data Collect is an internal research and fieldwork platform for
Communication and Marketing Research Group Ltd. It is not a public SaaS
marketplace.

- There are no payment gateways, checkout flows, subscriptions, paid activation,
  subscription expiry checks, invoice-related suspensions, or enumerator
  payment requirements.
- Access is determined by authentication, account approval, assigned role,
  workspace/project permissions, and applicable security policies—not by
  payment, plan, or project count.
- Existing `Organization.plan` values are retained in the database for schema
  compatibility only. They are not used to limit questionnaire publishing or
  submissions, and are no longer returned in the user profile or shown in the
  application.
- Login/session expiration, administrator approval, and security-country
  controls are operational safeguards; none is a billing or subscription gate.

## Company infrastructure and control

CMRG should create and control the cloud, database, domain, DNS, email, storage,
backup, and monitoring accounts. Providers should bill CMRG directly. The
developer should not be expected to finance permanent company operations.
Credentials and recovery keys must be held in CMRG-approved secrets storage
with named company custodians.

SimeonJrStudios is the developer recognition name for the application. This
recognition does not by itself determine source-code ownership or transfer
rights; those should be recorded in the separate company delivery agreement.
The source and infrastructure handover should include the deployment
configuration, architecture, backup/restore procedure, operational guides,
known limitations, and acceptance evidence.

## Cost planning

The following is a planning estimate, not a quotation, purchase authorization,
or measured production cost. The database/server figures follow the
[database and hosting evaluation](./DATABASE_HOSTING_DECISION_2026-11-20.md).
Provider prices, taxes, storage, egress, and workload can change.

| Cost area | Planning amount | Status and caveat |
|---|---:|---|
| Application cloud server | ~$48/month | 8-GiB/4-vCPU DigitalOcean Droplet estimate; one host is not highly available. |
| Managed PostgreSQL | ~$44/month | Neon Scale low-load example; actual compute/storage depend on measured use. |
| Media storage | $0 incremental at first | Current local media uses the host disk; separate object storage is not integrated or sized. This is not a reliable scale-out or recovery plan. |
| Encrypted off-site backup storage | ~$5/month | Planning allowance for starter object storage. Replication is not implemented or tested. |
| Domain | ~$12–$20/year (~$1–$2/month) | Indicative `.com` allowance only; registrar and domain price are unselected and require confirmation. |
| HTTPS | $0 certificate fee | Let's Encrypt is a no-fee option; host operation and renewal monitoring still require an owner. |
| Email delivery | $0 incremental if covered | Applies only if CMRG's existing Zoho plan permits SMTP for the selected mailbox; otherwise obtain a current Zoho quote before approval. |
| Monitoring | $0 initial allowance | No independent monitoring vendor is selected. Provider health dashboards do not yet constitute tested application alerting. |
| Optional maintenance/support | $80–$150/month anticipated | Separate company/developer agreement only; not a software entitlement, payment gate, or prerequisite to user access. |

The indicative starting infrastructure total is about **$98–$99/month** before
tax, variable usage, domain-specific pricing, and unselected services. With the
anticipated optional maintenance amount, the planning range is about
**$178–$249/month**, excluding those same variables. These amounts are
unapproved estimates. No paid account, service, or deployment was activated.

## Capacity objective and acceptance

The target is at least **10,000 projects and scale beyond that**, while
supporting realistic concurrent field operations. The project-count target is
not a capacity certification: it does not establish simultaneous enumerator
sessions, submission throughput, GPS heartbeat volume, media upload throughput,
report/export load, retention, or recovery behavior.

Before live-data use, CMRG must agree measurable workload targets and run
PostgreSQL staging tests using synthetic data. Record peak concurrent users,
submission rate, attachment sizes, GPS rate, query latency, connection usage,
error rate, backup completion, and restore time. Scale the database, application
instances, and storage from measured results; do not infer capacity from a
10,000-row or 10,000-project smoke test.

## Delivery sequence

1. CMRG approves the provider, data region, budget, account owners, and staging
   environment. No provider account or payment is created by this source work.
2. Separate schema migrations from application startup and add a tested
   external-PostgreSQL deployment path while preserving the existing local and
   staging configurations.
3. Implement protected media storage and encrypted off-site backup replication;
   verify a PostgreSQL-plus-media restore using synthetic records.
4. Run authenticated role/project acceptance, offline and media recovery tests,
   device field tests, and realistic PostgreSQL concurrency/load tests.
5. Complete monitoring/alerting, security/privacy review, incident ownership,
   retention, recovery targets, and company handover before any production
   approval.

See the
[handover readiness report](./CMRG_HANDOVER_READINESS_REPORT.md),
[staging deployment runbook](./STAGING_DEPLOYMENT_RUNBOOK.md), and
[database/hosting decision](./DATABASE_HOSTING_DECISION_2026-11-20.md) for
implementation status and operational procedures.
