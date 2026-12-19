# GitHub and CMRG Handover

## Repository policy

CMRG approved public-source visibility for
https://github.com/dammyblack88-rgb/cmrg-data-collect. Public visibility does
not transfer or waive ownership, security obligations or third-party licences.
Before production use, CMRG should transfer the repository to a CMRG-owned
GitHub organisation/account and require MFA for every administrator and
maintainer.

Public source does not make secrets public. `.env`, database files, respondent
media, backups, release keystores, signing properties and runtime secret files
must remain excluded and untracked.

Recommended repository name:

```text
cmrg-data-collect
```

Do not publish `.env`, database files, respondent media, backups, release
keystones, signing properties or runtime secret files.

## Branch policy

- `main` receives only reviewed, passing code.
- require pull request review;
- require CI success;
- block direct pushes;
- require linear history;
- remove stale review branches;
- restrict force-push to administrators only.

## Required GitHub environments

- `staging`: synthetic data and synthetic users only;
- `production`: CMRG approval required before deployment.

Production environment secrets must be stored as environment/organization
secrets, never in source or workflow YAML.

## Developer access

Access should be time-bounded and based on least privilege. CMRG should:

1. create or assign an organization owner;
2. add the real developer to a team by GitHub account or verified email;
3. require MFA;
4. enable SSO if the organization uses identity federation;
5. transfer repository ownership to CMRG;
6. revoke the previous developer's access after handover acceptance.

## CI requirements

The repository should run, for every pull request:

- backend tests;
- frontend tests;
- frontend production build;
- migrations in disposable PostgreSQL;
- secret/dependency/basic static scans;
- Docker build validation.

Local pass results are not evidence that CI or production is valid.
