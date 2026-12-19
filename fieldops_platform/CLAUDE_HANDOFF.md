# CMRG client handoff — 24 November 2026

## Objective

Prepare a controlled client demonstration for 25 November using synthetic data.
Do not describe the current build as production-ready or collect live respondent
data. First confirm with CMRG whether tomorrow's handoff is a demonstration,
closed pilot, or production release; these have different acceptance gates.

## Current repository and verification

- Flutter enumerator app: `flutter_app/`; React supervisor/Situation Room and
  FastAPI service are in this same `fieldops_platform/` project.
- Current branch: `copilot/railway-staging-prep`.
- Worktree already contains modified landing-page, backend, tests, Compose and
  environment-template files, plus untracked data and startup/validation files.
  Review `git status --short --branch` first. Preserve every existing change;
  do not reset, clean, overwrite, or commit unrelated files.
- Current local verification (24 Nov): backend `203 passed, 55 subtests passed`
  with one upstream Starlette/AnyIO deprecation warning; React `71 passed`;
  Vite production build succeeded but its main JavaScript chunk is 1,142.33 kB;
  Flutter analysis reports no issues and all `116` Flutter tests passed.
- These are host-side tests only. They do not prove authenticated client
  acceptance, PostgreSQL deployment, signed production release, privacy
  approval, or physical-device behavior.

## Highest-priority actions

1. Reconcile the current uncommitted changes and verify the backend/frontend
   start together using synthetic records. Do not start a database or deploy
   until the operator confirms the intended isolated environment.
2. Complete one authenticated browser walkthrough for project setup, upload,
   Situation Room, QC redo, and export. The existing queue marks this blocked
   pending an authorized test account; request a synthetic test account rather
   than using client credentials or real respondent data.
3. If the agreed deliverable is a demo, produce and label a reproducible demo
   package with its API origin, setup steps, synthetic-data status, and known
   limitations. Verify the APK against the current source before distributing.
   The existing desktop APK was signed with a local self-signed certificate;
   it is not evidence of an approved production signing key.
4. Report external blockers separately: CMRG-owned HTTPS/database/hosting,
   authorized accounts, production signing credentials, physical Android
   device, and—if in scope—macOS/Xcode and iOS device access.
5. Do not remove enrollment/approval checks, weaken authorization, invent
   missing sample records/media, or claim offline background delivery,
   full XLSForm compatibility, device certification, or production readiness.

## Verification commands

Run commands from the indicated directories and repeat only suites relevant to
the files changed:

```powershell
# fieldops_platform\backend
python -m pytest -q

# fieldops_platform\frontend
npm.cmd test -- --run
npm.cmd run build

# fieldops_platform\flutter_app
flutter analyze
flutter test
```

`flutter build apk --release` requires the CMRG-approved private signing
keystore configured through `android/key.properties`; never create or commit
placeholder signing credentials. No tests or builds may use a production
database, production account, or live respondent record.

## Stop conditions

Stop and report blockers rather than attempting an unsafe workaround if
authenticated access, an approved staging environment, signing material,
physical devices, or CMRG privacy/security approval is missing. Keep all
existing unstaged work intact and make no release or production claims without
the corresponding evidence and CMRG sign-off.
