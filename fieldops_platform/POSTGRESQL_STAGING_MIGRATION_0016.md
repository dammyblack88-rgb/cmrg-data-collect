# PostgreSQL staging verification plan: migrations 0016–0017

This runbook is for an isolated, non-production PostgreSQL staging database.
Never point it at production, a shared development database, or a database
containing live respondent data. Migration 0017 follows migration 0016; this
runbook retains the existing filename so prior references remain valid.

## What the migrations change

- `0016_questionnaire_draft_approval` adds questionnaire draft/approval
  lifecycle storage.
- `0017_project_memberships` adds project membership records and a nullable
  `submissions.assignment_id` foreign key/index. It does not backfill old
  submissions. Its downgrade intentionally does nothing to avoid deleting
  operational data.

## Preconditions and isolation

1. Provision disposable PostgreSQL at the approved version, with the same
   application configuration and migration role planned for deployment. The
   isolated Compose candidate is
   `postgres:16.16-alpine3.24@sha256:1d5b02d3a9941fbd52437db4107f8c52d6297dac553ca1e5c299ebb3756b4857`
   (PostgreSQL 16.16, Alpine 3.24); CMRG approval is still required before
   first pull. Current migrations do not require PostGIS or any additional
   PostgreSQL extension. Use a unique staging database and staging-only
   credentials.
2. Record the application revision, PostgreSQL version, Alembic revision, and
   row counts for organizations, users, projects, forms, form versions,
   assignments, submissions, and audit events.
3. Use only a dedicated authorized staging host/engine with no route or
   permission to existing CMRG/Supabase databases. The prepared
   `docker-compose.staging.isolated.yml` provides a per-run internal network,
   unique volumes/containers, a private database, and loopback-only web ingress;
   Compose isolation does not replace host firewall/routing controls.
4. Take a logical backup of a disposable synthetic snapshot, restore it into a
   second disposable staging database, and confirm isolation. Do not copy
   production or live respondent records.
5. Use the isolated Compose configuration and protected
   `.env.staging.isolated` described in `STAGING_DEPLOYMENT_RUNBOOK.md`.
   Do not set or print a free-form `DATABASE_URL` that could point at an
   existing database. Confirm the configured database host is
   `cmrgdc-staging-postgres` on the isolated network.
6. The code migration graph is a single chain:
   `0014_location_history_project_boundaries` →
   `0015_human_review_identity` → `0016_questionnaire_draft_approval` →
   `0017_project_memberships`. The actual current revision of any existing
   CMRG database was not inspected; do not infer it from repository files.
   Record `alembic current` on the isolated synthetic snapshot and stop if it
   is not the documented source revision for the rehearsal.
7. Revisions 0015 and 0016 skip table creation when a table of the same name
   already exists; they do not repair partial schemas. Before upgrading a
   restored synthetic snapshot, compare existing columns and indexes with the
   migration/model definitions. Stop on differences instead of treating the
   existence guard as schema validation.

## Migration execution

For an empty isolated staging database, run only after an authorized operator
has started the dedicated PostgreSQL service. The exact Compose command
sequence is maintained in `STAGING_DEPLOYMENT_RUNBOOK.md`; the migration is
explicitly run before starting the application profile:

```powershell
$env:CMRG_STAGING_RUN_ID = "replacewithconfiguredrunid"
$project = "cmrgdc-staging-$($env:CMRG_STAGING_RUN_ID)"
$compose = "docker-compose.staging.isolated.yml"
$envFile = ".env.staging.isolated"
docker compose -f $compose --project-name $project --env-file $envFile --profile application run --rm --no-deps cmrgdc-staging-api alembic upgrade head
docker compose -f $compose --project-name $project --env-file $envFile --profile application run --rm --no-deps cmrgdc-staging-api alembic current
```

For a separate disposable synthetic-data rehearsal starting from revision
`0015_human_review_identity`, first create a uniquely named rehearsal database
in the same isolated staging PostgreSQL service and restore only a synthetic
snapshot into it. Override `DATABASE_NAME` on each migration command so the
active staging database is untouched. Follow the isolated backup/restore
procedure in `STAGING_DEPLOYMENT_RUNBOOK.md` to put the approved synthetic
snapshot into this rehearsal database before applying migrations:

```powershell
$rehearsalDb = "cmrgdc_rehearsal_$($env:CMRG_STAGING_RUN_ID)"
docker compose -f $compose --project-name $project --env-file $envFile exec -T cmrgdc-staging-postgres createdb -U cmrgdc_staging_bootstrap -O cmrgdc_stage_app $rehearsalDb
docker compose -f $compose --project-name $project --env-file $envFile --profile application run --rm --no-deps --env "DATABASE_NAME=$rehearsalDb" cmrgdc-staging-api alembic current
docker compose -f $compose --project-name $project --env-file $envFile --profile application run --rm --no-deps --env "DATABASE_NAME=$rehearsalDb" cmrgdc-staging-api alembic upgrade 0016_questionnaire_draft_approval
docker compose -f $compose --project-name $project --env-file $envFile --profile application run --rm --no-deps --env "DATABASE_NAME=$rehearsalDb" cmrgdc-staging-api alembic current
```

If already at `0016_questionnaire_draft_approval`, skip that step. Then apply
the new revision:

```powershell
docker compose -f $compose --project-name $project --env-file $envFile --profile application run --rm --no-deps --env "DATABASE_NAME=$rehearsalDb" cmrgdc-staging-api alembic upgrade 0017_project_memberships
docker compose -f $compose --project-name $project --env-file $envFile --profile application run --rm --no-deps --env "DATABASE_NAME=$rehearsalDb" cmrgdc-staging-api alembic current
```

Confirm the final revision is `0017_project_memberships`. Inspect the schema:

- `questionnaire_drafts` exists with the columns and indexes declared by
  migration 0016.
- `project_memberships` exists with organization/project/user/added-by foreign
  keys, a unique `(project_id, user_id)` constraint, and the declared indexes.
- `submissions.assignment_id` is nullable, references `assignments.id`, and
  has `ix_submissions_assignment_id`.
- The row counts recorded before migration are unchanged for all pre-existing
  operational tables. Existing submissions retain their original values and
  have `assignment_id IS NULL`; no historical attribution is inferred.

## Application and preservation checks

Using disposable accounts in one staging organization, exercise and retain
request IDs/results for these cases:

1. Create/edit a project and add/remove its supervisor/enumerator membership.
   Verify organization boundaries and role restrictions, and confirm client
   contact details are not exposed in enumerator project listings.
2. Assign a published questionnaire to a project member with a target and
   deadline. Confirm the assignment stores the selected `form_version_id`.
3. Publish a newer questionnaire version and reactivate/update the existing
   assignment. Confirm its pinned version is unchanged.
4. Submit against the active assignment. Confirm the submission stores the
   correct assignment ID. Attempt a different user's assignment, another
   organization, mismatched form/version, paused/completed assignment, and
   ambiguous legacy submission; each must be rejected.
5. Verify the supervisor sees only their project submissions. Reconcile
   completed/submitted/rejected counts and received sync timestamps with actual
   stored records. Confirm target-derived pending counts are labeled estimates.
6. Exercise offline queue/retry on staging clients and ensure retries preserve
   assignment ID and stable submission identity.
7. Compare pre/post migration row counts and selected synthetic sentinel
   records for forms, published versions, assignments, submissions and audit
   events. Confirm existing assignments remain pinned and historical
   submissions are not modified.

Run automated tests in the normal isolated test environment as a separate
verification; do not assume pytest uses the staging PostgreSQL URL:

```powershell
python -m pytest -q
```

## Rollback and failure handling

Do not use a destructive downgrade as a rollback. Migration 0017's downgrade
is intentionally a no-op; both revisions are additive, and retaining the
added schema is safer than deleting memberships or operational links. If a
staging check fails, stop rollout, preserve the failed staging database and
logs for diagnosis, and restore the pre-migration backup into a *new* disposable
database to verify restore integrity. Roll back application deployment only
after compatibility with the additive schema is checked. Prefer a reviewed
forward migration for schema defects. Any production rollback requires an
approved change record, tested recovery procedure, and fresh verified backup.

## Evidence to retain and acceptance boundary

Record PostgreSQL version, application and Alembic revisions, pre/post row
counts, schema/index inspection, backup and restore results, API/test output,
and any discrepancies. Passing this procedure is staging evidence only. It
does not constitute production approval or CMRG user acceptance. Physical
Android/iOS devices, supported browsers, realistic field users, authenticated
operational workflows, and CMRG management sign-off remain required.
