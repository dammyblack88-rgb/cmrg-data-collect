# CMRG Data Collect — Technical Audit Report

**Audit snapshot:** 24–25 November 2026
**Scope:** `fieldops_platform` source, configuration, migrations, tests, and existing product documentation.  
**Purpose:** Baseline the current application against SurveyCTO feature families and identify evidence-based production gates.  
**Important:** This is a source-level audit, not a penetration test, privacy/legal review, independent SurveyCTO certification, production deployment review, or evidence that every workflow has been accepted by field users. SurveyCTO features vary by plan and configuration; confirm requirements against the specific product tier CMRG intends to replace.

## Executive assessment

CMRG is a substantial fieldwork application, not a blank starter: it has project/form/assignment workflows, review and analysis screens, XLSForm import/export, a FastAPI API, and a native Flutter collection app with encrypted local queues. The server and mobile code include meaningful authorization, validation, audit, and recovery safeguards.

**It is not yet a complete SurveyCTO replacement or cleared for production use with sensitive live data.** The main parity gaps are the breadth and proven equivalence of the form/XForms engine, case/longitudinal workflows, quality-control and analysis depth, statistical-package export, and demonstrated multi-device/offline operations. Production release is additionally blocked by uncompleted PostgreSQL/load/restore/device/security acceptance and by a privacy issue in tracked repository content described below.

Capabilities below distinguish server recognition, client rendering, and tested behavior; retaining an XLSForm property is not evidence that the clients execute it equivalently.

## 1. Directory tree (maximum four levels)

The overview below is followed by a complete inventory of tracked files through depth four, grouped by directory. Exclusions: `.git`, `node_modules`, `.venv`, `build`, and `.dart_tool`. The tree describes names only; no local database, secret, media, or signing-key contents were inspected.

```text
fieldops_platform/
├── .github/ copilot-instructions.md
├── .railway/ package.json, package-lock.json, railway.ts
├── backend/
│   ├── alembic.ini, Dockerfile, requirements.txt, fieldops.db
│   ├── alembic/ env.py; versions/ 0001_baseline_metadata.py, 0002_tracking_enabled.py, 0003_submission_review.py, 0004_workspace_invitation_security.py, 0005_projects_registry.py, 0006_project_assignments.py, 0007_submission_gps_timestamp.py, 0008_user_token_version.py, 0009_immutable_form_versions.py, 0010_idempotent_media_uploads.py, 0011_registration_approval.py, 0012_field_incidents.py, 0013_assignment_instructions.py, 0014_location_history_project_boundaries.py, 0015_human_review_identity.py, 0016_questionnaire_draft_approval.py, 0017_project_memberships.py, 0018_submission_timing_evidence.py, 0019_country_access_policy.py, 0020_staff_invitations.py, 0021_field_messenger.py, 0022_messenger_submission_reference.py, 0023_media_transcripts.py, 0024_scalability_indexes.py, 0025_security_controls.py, 0026_audio_review_status.py
│   ├── app/ __init__.py, answer_validation.py, auth_protection.py, backup_crypto.py, backup_restore.py, backup_scheduler.py, backup_service.py, config.py, country_access.py, db.py, email_service.py, import_service.py, main.py, models.py, questionnaire_ai_settings.py, questionnaire_generation.py, questionnaire_schema.py, rate_limit.py, runtime_secrets.py, schemas.py, security.py, security_controls.py, transcription_service.py, verification.py, xlsform.py, xlsform_export.py, xlsform_expression.py
│   ├── scripts/ load_test_projects.py
│   ├── tests/ test_answer_validation.py, test_backup_restore.py, test_backup_scheduler.py, test_config.py, test_country_access.py, test_country_access_api.py, test_email_service.py, test_geofence_verification.py, test_geojson_boundary.py, test_migration_environment.py, test_production_startup.py, test_questionnaire_ai_settings.py, test_questionnaire_generation.py, test_questionnaire_schema.py, test_railway_auth.py, test_railway_routes.py, test_rate_limit.py, test_runtime_secrets.py, test_schemas.py, test_security_controls.py, test_shared_expression_vectors.py, test_submission_import.py, test_transcription_service.py, test_xlsform.py, test_xlsform_export.py
│   ├── data/ .secrets.json, .secrets.json.lock; media/; questionnaire-ai-vault/ workspace-providers.json.lock
│   └── uploads/
├── data/ .secrets.json, .secrets.json.lock; questionnaire-ai-vault/ workspace-providers.json.lock
├── deploy/ Caddyfile, install_ubuntu.sh, mailpit.Dockerfile, mailpit-entrypoint.sh, migrate_cmrg.sh, README.md, RAILWAY_DEPLOYMENT.md, restore_cmrg.sh
├── frontend/
│   ├── Dockerfile, Dockerfile.staging, index.html, nginx.conf, nginx.staging.conf, package.json, package-lock.json, vite.config.js
│   ├── public/ icon.svg, manifest.json, market-interview.jpg, robots.txt, sw.js
│   ├── dist/ index.html, icon.svg, manifest.json, market-interview.jpg, robots.txt, sw.js; assets/ html2canvas.esm-QH1iLAAe.js, index.es-UHE8C559.js, index-1QU7QD1F.js, index-BQMvRcPk.css, jspdf.es.min-CO4cvJAS.js, jspdf.plugin.autotable-C84yQAbb.js, purify.es-BhqXAQOW.js
│   ├── src/ AccessRequestManager.jsx, AnalysisCenter.jsx, AssignmentInstructions.jsx, AuthPage.jsx, AuthenticationPage.jsx, BackgroundVideo.jsx, CmrgBrandLogo.jsx, CommandCenter.css, ExportCenter.jsx, FieldGuide.jsx, FieldIncidentReport.jsx, FieldIncidents.css, FieldMessenger.css, FieldMessenger.jsx, HelpAssistant.css, HelpAssistant.jsx, InstallPage.jsx, IntroSplash.jsx, MarketingLandingPage.css, MarketingLandingPage.jsx, OfflineKeySettings.jsx, ProjectOperationsPanel.jsx, ResearchCharts.css, ResearchCharts.jsx, SituationRoom.css, SituationRoom.jsx, SituationRoomCharts.css, SituationRoomLocation.css, SituationRoomMap.css, StaffDirectoryManager.jsx, StaffInvitationAccept.jsx, SubmissionMediaReview.css, SubmissionMediaReview.jsx, analysisData.js, cmrg-theme.css, gpsCapture.js, helpAssistant.js, interviewClock.js, main.jsx, mediaSync.js, offlineCrypto.js, offlineKeyVault.js, offlineMedia.js, offlineStore.js, questionnaireBuilder.js, submissionRecovery.js, style.css, xlsformEngine.js
│   └── tests/ analysisData.test.mjs, gpsCapture.test.mjs, helpAssistant.test.mjs, installPlatform.test.mjs, interviewClock.test.mjs, mediaSync.test.mjs, offlineCrypto.test.mjs, offlineMedia.test.mjs, offlineStore.test.mjs, questionnaireBuilder.test.mjs, serviceWorker.test.mjs, submissionRecovery.test.mjs, xlsformEngine.test.mjs
├── flutter_app/
│   ├── .flutter-plugins-dependencies, .metadata, analysis_options.yaml, cmrg_data_collect.iml, pubspec.yaml, pubspec.lock, README.md
│   ├── .idea/ libraries/Dart_SDK.xml, KotlinJavaRuntime.xml; modules.xml; runConfigurations/main_dart.xml; workspace.xml
│   ├── android/ app/build.gradle.kts, app/cmrg-release-key.jks, app/src/; build.gradle.kts, cmrg_data_collect_android.iml, gradle.properties, gradlew, gradlew.bat, key.properties, key.properties.example, local.properties, settings.gradle.kts, gradle/wrapper/
│   ├── ios/ Flutter/AppFrameworkInfo.plist, Flutter/Debug.xcconfig, Flutter/Release.xcconfig, Runner/AppDelegate.swift, Runner/GeneratedPluginRegistrant.h, Runner/GeneratedPluginRegistrant.m, Runner/Info.plist, Runner/Runner-Bridging-Header.h, Runner/SceneDelegate.swift, Runner/Assets.xcassets/, Runner/Base.lproj/, Runner.xcodeproj/project.pbxproj, Runner.xcodeproj/project.xcworkspace/, Runner.xcworkspace/contents.xcworkspacedata, RunnerTests/RunnerTests.swift
│   ├── lib/ app.dart, main.dart, field_messenger_screen.dart, identity_verification_screen.dart; core/theme/app_theme_mode_store.dart, core/theme/cmrg_theme.dart, core/widgets/cmrg_brand_logo.dart, core/widgets/field_guide_dialog.dart; data/audio_capture.dart, cached_offline_database_provider.dart, cmrg_api.dart, drift_field_messenger_store.dart, drift_identity_capture_outbox_store.dart, drift_interview_draft_store.dart, drift_location_history_store.dart, drift_offline_collection_store.dart, drift_offline_media_outbox_store.dart, drift_offline_session_store.dart, drift_submission_outbox_store.dart, drift_submitted_interview_archive_store.dart, field_messenger_store.dart, identity_capture_outbox.dart, identity_capture_sync_service.dart, interview_draft_store.dart, interview_timing.dart, location_sync_service.dart, location_tracking.dart, messenger_socket_io.dart, messenger_socket_stub.dart, messenger_sync_service.dart, models.dart, native_offline_collection_store_io.dart, native_offline_collection_store_stub.dart, offline_collection_store.dart, offline_database.dart, offline_database.g.dart, offline_database_key_store.dart, offline_field_export.dart, offline_media_outbox.dart, offline_session_store.dart, picked_media_cleanup.dart, picked_media_cleanup_io.dart, picked_media_cleanup_stub.dart, project_access_code.dart, submission_outbox.dart, submission_sync_service.dart, submitted_interview_archive.dart, xlsform_expression.dart; features/splash/splash_screen.dart; map/field_map_screen.dart, map/offline_map_policy.dart
│   ├── test/ audio_capture_test.dart, cmrg_api_test.dart, cmrg_brand_logo_test.dart, drift_interview_draft_store_test.dart, drift_location_history_store_test.dart, drift_offline_collection_store_test.dart, drift_offline_media_outbox_store_test.dart, drift_offline_session_store_test.dart, drift_submission_outbox_store_test.dart, field_guide_dialog_test.dart, field_telemetry_header_test.dart, identity_capture_outbox_store_test.dart, identity_capture_sync_service_test.dart, identity_capture_widget_test.dart, interview_timing_test.dart, location_sync_service_test.dart, messenger_sync_service_test.dart, offline_collection_store_test.dart, offline_database_key_store_test.dart, offline_field_export_test.dart, offline_map_policy_test.dart, project_access_code_test.dart, splash_screen_test.dart, submission_sync_service_test.dart, widget_test.dart, xlsform_expression_test.dart
│   ├── web/ favicon.png, index.html, manifest.json; icons/Icon-192.png, Icon-512.png, Icon-maskable-192.png, Icon-maskable-512.png
│   └── windows/ CMakeLists.txt, flutter/CMakeLists.txt, flutter/generated_plugin_registrant.cc, flutter/generated_plugin_registrant.h, flutter/generated_plugins.cmake, runner/CMakeLists.txt, runner/flutter_window.cpp, runner/flutter_window.h, runner/main.cpp, runner/resource.h, runner/Runner.rc, runner/utils.cpp, runner/utils.h, runner/win32_window.cpp, runner/win32_window.h, runner/runner.exe.manifest
├── scripts/ generate-dependency-sbom.mjs, start_cmrg_linux.sh, start_cmrg_windows.ps1, validate_env.py
├── shared_fixtures/ complex_questionnaire_schema.json, questionnaire_expression_vectors.json
├── staging-init/ 01-create-app-role.sql
├── staging-secrets/mailpit/ ca.crt, server.crt, server.key
├── uploads/
├── .env.example, .env.external-postgres.example, .env.staging, .env.staging.example, .env.staging.isolated.example, .gitignore
├── docker-compose.yml, docker-compose.external-postgres.yml, docker-compose.staging.isolated.yml, docker-compose.staging.mailpit.yml
└── BUILD_VERIFICATION.md, CHANGELOG.md, CLAUDE_HANDOFF.md, CMRG_ACCEPTANCE_CHECKLIST.md, CMRG_HANDOVER_READINESS_REPORT.md, COMPANY_PLATFORM_HANDOVER_POLICY.md, CROSS_PLATFORM_COMPATIBILITY_MATRIX.md, DATABASE_HOSTING_DECISION_2026-11-20.md, DEPENDENCY_SBOM.cdx.json, DEVELOPMENT_STATUS.md, FABLE_HANDOFF.md, FLUTTER_INTEGRATION_ARCHITECTURE.md, IDENTITY_CAPTURE_POLICY.md, LICENCE_AND_SECURITY_AUDIT.md, MAP_PROVIDER_POLICY.md, OPEN_SOURCE_CANDIDATES.md, OPEN_SOURCE_INTEGRATION_PROPOSAL.md, OPEN_SOURCE_PROOF_OF_CONCEPT_PLAN.md, PLATFORM_ADOPTION_DECISION_2026-11-20.md, POSTGRESQL_STAGING_MIGRATION_0016.md, PROJECT_SCOPE.md, RAILWAY_DEPLOYMENT.md, README.md, SAMUEL_VIRTUALSHARE_HANDOVER.md, SMTP_AND_COUNTRY_ACCESS_RUNBOOK.md, STAGING_ACCEPTANCE_CHECKLIST.md, STAGING_DEPLOYMENT_RUNBOOK.md, SURVEYCTO_COMPARISON.md, SURVEYCTO_FEATURE_REUSE_MATRIX.md, WORK_QUEUE.md, TECHNICAL_AUDIT_REPORT.md
```

### Complete tracked file inventory (depth ≤4)

Files in each directory are listed explicitly; directory names are paths relative to `fieldops_platform/`.

```text
./: .env.example, .env.external-postgres.example, .env.staging.example, .env.staging.isolated.example, .gitignore, BUILD_VERIFICATION.md, CHANGELOG.md, CLAUDE_HANDOFF.md, CMRG_ACCEPTANCE_CHECKLIST.md, CMRG_HANDOVER_READINESS_REPORT.md, COMPANY_PLATFORM_HANDOVER_POLICY.md, CROSS_PLATFORM_COMPATIBILITY_MATRIX.md, DATABASE_HOSTING_DECISION_2026-11-20.md, DEPENDENCY_SBOM.cdx.json, DEVELOPMENT_STATUS.md, FABLE_HANDOFF.md, FLUTTER_INTEGRATION_ARCHITECTURE.md, IDENTITY_CAPTURE_POLICY.md, LICENCE_AND_SECURITY_AUDIT.md, MAP_PROVIDER_POLICY.md, OPEN_SOURCE_CANDIDATES.md, OPEN_SOURCE_INTEGRATION_PROPOSAL.md, OPEN_SOURCE_PROOF_OF_CONCEPT_PLAN.md, PLATFORM_ADOPTION_DECISION_2026-11-20.md, POSTGRESQL_STAGING_MIGRATION_0016.md, PROJECT_SCOPE.md, RAILWAY_DEPLOYMENT.md, README.md, SAMUEL_VIRTUALSHARE_HANDOVER.md, SMTP_AND_COUNTRY_ACCESS_RUNBOOK.md, STAGING_ACCEPTANCE_CHECKLIST.md, STAGING_DEPLOYMENT_RUNBOOK.md, SURVEYCTO_COMPARISON.md, SURVEYCTO_FEATURE_REUSE_MATRIX.md, TECHNICAL_AUDIT_REPORT.md, WORK_QUEUE.md, docker-compose.external-postgres.yml, docker-compose.staging.isolated.yml, docker-compose.staging.mailpit.yml, docker-compose.yml
.github/: copilot-instructions.md
.railway/: package-lock.json, package.json, railway.ts
backend/: .dockerignore, .env.example, Dockerfile, alembic.ini, requirements.txt
backend/alembic/: env.py
backend/alembic/versions/: 0001_baseline_metadata.py, 0002_tracking_enabled.py, 0003_submission_review.py, 0004_workspace_invitation_security.py, 0005_projects_registry.py, 0006_project_assignments.py, 0007_submission_gps_timestamp.py, 0008_user_token_version.py, 0009_immutable_form_versions.py, 0010_idempotent_media_uploads.py, 0011_registration_approval.py, 0012_field_incidents.py, 0013_assignment_instructions.py, 0014_location_history_project_boundaries.py, 0015_human_review_identity.py, 0016_questionnaire_draft_approval.py, 0017_project_memberships.py, 0018_submission_timing_evidence.py, 0019_country_access_policy.py, 0020_staff_invitations.py, 0021_field_messenger.py, 0022_messenger_submission_reference.py, 0023_media_transcripts.py, 0024_scalability_indexes.py, 0025_security_controls.py, 0026_audio_review_status.py
backend/app/: __init__.py, answer_validation.py, auth_protection.py, backup_crypto.py, backup_restore.py, backup_scheduler.py, backup_service.py, config.py, country_access.py, db.py, email_service.py, import_service.py, main.py, models.py, questionnaire_ai_settings.py, questionnaire_generation.py, questionnaire_schema.py, rate_limit.py, runtime_secrets.py, schemas.py, security.py, security_controls.py, transcription_service.py, verification.py, xlsform.py, xlsform_export.py, xlsform_expression.py
backend/scripts/: load_test_projects.py
backend/tests/: test_answer_validation.py, test_backup_restore.py, test_backup_scheduler.py, test_config.py, test_country_access.py, test_country_access_api.py, test_email_service.py, test_geofence_verification.py, test_geojson_boundary.py, test_migration_environment.py, test_production_startup.py, test_questionnaire_ai_settings.py, test_questionnaire_generation.py, test_questionnaire_schema.py, test_railway_auth.py, test_railway_routes.py, test_rate_limit.py, test_runtime_secrets.py, test_schemas.py, test_security_controls.py, test_shared_expression_vectors.py, test_submission_import.py, test_transcription_service.py, test_xlsform.py, test_xlsform_export.py
deploy/: Caddyfile, RAILWAY_DEPLOYMENT.md, README.md, install_ubuntu.sh, mailpit-entrypoint.sh, mailpit.Dockerfile, migrate_cmrg.sh, restore_cmrg.sh
flutter_app/: .gitignore, .metadata, README.md, analysis_options.yaml, pubspec.lock, pubspec.yaml
flutter_app/android/: .gitignore, build.gradle.kts, gradle.properties, key.properties.example, settings.gradle.kts
flutter_app/android/app/: build.gradle.kts
flutter_app/ios/: .gitignore
flutter_app/ios/Flutter/: AppFrameworkInfo.plist, Debug.xcconfig, Release.xcconfig
flutter_app/ios/Runner/: AppDelegate.swift, Info.plist, Runner-Bridging-Header.h, SceneDelegate.swift
flutter_app/ios/Runner.xcodeproj/: project.pbxproj
flutter_app/ios/Runner.xcworkspace/: contents.xcworkspacedata
flutter_app/ios/RunnerTests/: RunnerTests.swift
flutter_app/lib/: app.dart, field_messenger_screen.dart, identity_verification_screen.dart, main.dart
flutter_app/lib/data/: audio_capture.dart, cached_offline_database_provider.dart, cmrg_api.dart, drift_field_messenger_store.dart, drift_identity_capture_outbox_store.dart, drift_interview_draft_store.dart, drift_location_history_store.dart, drift_offline_collection_store.dart, drift_offline_media_outbox_store.dart, drift_offline_session_store.dart, drift_submission_outbox_store.dart, drift_submitted_interview_archive_store.dart, field_messenger_store.dart, identity_capture_outbox.dart, identity_capture_sync_service.dart, interview_draft_store.dart, interview_timing.dart, location_sync_service.dart, location_tracking.dart, messenger_socket_io.dart, messenger_socket_stub.dart, messenger_sync_service.dart, models.dart, native_offline_collection_store_io.dart, native_offline_collection_store_stub.dart, offline_collection_store.dart, offline_database.dart, offline_database.g.dart, offline_database_key_store.dart, offline_field_export.dart, offline_media_outbox.dart, offline_session_store.dart, picked_media_cleanup.dart, picked_media_cleanup_io.dart, picked_media_cleanup_stub.dart, project_access_code.dart, submission_outbox.dart, submission_sync_service.dart, submitted_interview_archive.dart, xlsform_expression.dart
flutter_app/lib/map/: field_map_screen.dart, offline_map_policy.dart
flutter_app/test/: audio_capture_test.dart, cmrg_api_test.dart, cmrg_brand_logo_test.dart, drift_interview_draft_store_test.dart, drift_location_history_store_test.dart, drift_offline_collection_store_test.dart, drift_offline_media_outbox_store_test.dart, drift_offline_session_store_test.dart, drift_submission_outbox_store_test.dart, field_guide_dialog_test.dart, field_telemetry_header_test.dart, identity_capture_outbox_store_test.dart, identity_capture_sync_service_test.dart, identity_capture_widget_test.dart, interview_timing_test.dart, location_sync_service_test.dart, messenger_sync_service_test.dart, offline_collection_store_test.dart, offline_database_key_store_test.dart, offline_field_export_test.dart, offline_map_policy_test.dart, project_access_code_test.dart, splash_screen_test.dart, submission_sync_service_test.dart, widget_test.dart, xlsform_expression_test.dart
flutter_app/web/: favicon.png, index.html, manifest.json
flutter_app/web/icons/: Icon-192.png, Icon-512.png, Icon-maskable-192.png, Icon-maskable-512.png
flutter_app/windows/: .gitignore, CMakeLists.txt
flutter_app/windows/flutter/: CMakeLists.txt, generated_plugin_registrant.cc, generated_plugin_registrant.h, generated_plugins.cmake
flutter_app/windows/runner/: CMakeLists.txt, Runner.rc, flutter_window.cpp, flutter_window.h, main.cpp, resource.h, runner.exe.manifest, utils.cpp, utils.h, win32_window.cpp, win32_window.h
frontend/: .dockerignore, Dockerfile, Dockerfile.staging, index.html, nginx.conf, nginx.staging.conf, package-lock.json, package.json, vite.config.js
frontend/public/: icon.svg, manifest.json, market-interview.jpg, robots.txt, sw.js
frontend/src/: AccessRequestManager.jsx, AnalysisCenter.jsx, App.jsx, AssignmentInstructions.jsx, AuthPage.jsx, AuthenticationPage.jsx, BackgroundVideo.jsx, CmrgBrandLogo.jsx, CommandCenter.css, ExportCenter.jsx, FieldGuide.jsx, FieldIncidentReport.jsx, FieldIncidents.css, FieldMessenger.css, FieldMessenger.jsx, HelpAssistant.css, HelpAssistant.jsx, InstallPage.jsx, IntroSplash.jsx, MarketingLandingPage.css, MarketingLandingPage.jsx, OfflineKeySettings.jsx, ProjectOperationsPanel.jsx, ResearchCharts.css, ResearchCharts.jsx, SituationRoom.css, SituationRoom.jsx, SituationRoomCharts.css, SituationRoomLocation.css, SituationRoomMap.css, StaffDirectoryManager.jsx, StaffInvitationAccept.jsx, SubmissionMediaReview.css, SubmissionMediaReview.jsx, analysisData.js, cmrg-theme.css, gpsCapture.js, helpAssistant.js, installPlatform.mjs, interviewClock.js, main.jsx, mediaSync.js, offlineCrypto.js, offlineKeyVault.js, offlineMedia.js, offlineStore.js, questionnaireBuilder.js, submissionRecovery.js, style.css, xlsformEngine.js
frontend/tests/: analysisData.test.mjs, gpsCapture.test.mjs, helpAssistant.test.mjs, installPlatform.test.mjs, interviewClock.test.mjs, mediaSync.test.mjs, offlineCrypto.test.mjs, offlineMedia.test.mjs, offlineStore.test.mjs, questionnaireBuilder.test.mjs, serviceWorker.test.mjs, submissionRecovery.test.mjs, xlsformEngine.test.mjs
scripts/: generate-dependency-sbom.mjs, start_cmrg_linux.sh, start_cmrg_windows.ps1, validate_env.py
shared_fixtures/: complex_questionnaire_schema.json, questionnaire_expression_vectors.json
staging-init/: 01-create-app-role.sql
```

Additional ignored/untracked runtime or generated items were present at audit time, including local `.env.staging` and runtime data/database files, Flutter signing material, and frontend build output. They are intentionally omitted from the tracked file inventory; contents were not inspected.

## 2. Technology stack and dependencies

### Backend

- Python 3.12 image; FastAPI 0.115.12 / Starlette, Uvicorn, Pydantic v2 and `pydantic-settings`.
- SQLAlchemy 2.0, Alembic 1.15, PostgreSQL through psycopg 3; SQLite is the development/default fallback.
- pandas, openpyxl, xlrd, python-multipart for CSV/XLS/XLSX and uploads.
- Authentication/crypto: `python-jose`, `cryptography`, `passlib`/bcrypt, email-validator.
- Audio: faster-whisper 1.2.1, PyAV, NumPy (transcription model weights are a separate runtime asset/configuration).
- Geospatial helper: geopy. HTTP integrations: httpx.
- Backend manifest pins direct Python package versions. The SBOM is a source-manifest inventory, not a complete container/native/release SBOM.

### Web frontend

- React 18.3, JavaScript/JSX (TypeScript is a dependency but the application source is primarily JS/JSX), Vite 6, PWA service worker.
- Leaflet/react-leaflet, Recharts, jsPDF/jsPDF-AutoTable, qrcode.react.
- Node test runner with fake-indexeddb for browser storage tests. `package.json` pins listed direct dependencies; the lockfile resolves transitive packages.
- The production build completed during this audit but emitted a large-chunk warning (one minified JavaScript chunk is about 1.14 MB).

### Flutter mobile app

- Flutter/Dart, SDK constraint `^3.14.0`; Drift ORM and generated code over SQLite/SQLite3MultipleCiphers.
- `flutter_secure_storage`, `path_provider`, `sqlite3` (sqlite3mc hook), connectivity_plus, geolocator, maplibre_gl, image_picker, record, audioplayers, archive, crypto, HTTP, file selection, share.
- Android, iOS, Windows, Web project scaffolding is present. The source and release evidence do not mean every platform has equivalent or production-accepted offline behavior.
- `pubspec.lock` is present. Native plugin, app-store, signing, iOS, and physical-device acceptance remain separate from Dart test results.

### Deployment/configuration

- Docker Compose supports local PostgreSQL, API, React/Nginx, Caddy, migrations, and encrypted-backup service; external-PostgreSQL and staging/Mailpit overlays are also present.
- Backend production startup validates PostgreSQL credentials, optional TLS requirement, secrets, CORS origins, backup key, and configured integration URLs; it applies Alembic migrations under a PostgreSQL advisory lock.
- Docker base images use major/minor tags in several files rather than a fully digest-pinned release set. Review dependency and image provenance before a production release.

## 3. Database schema and persistence

There are **30 SQLAlchemy server models/tables** in `backend/app/models.py`. The relational model is tenant/workspace-scoped where applicable. These are key columns and foreign-key relationships, not every nullable/default column. The application uses foreign keys and service/API authorization; it does not declare ORM `relationship()` navigation properties in the model file.

| Table | Key columns and relationships |
|---|---|
| `organizations` | `id`, `slug` (unique), name, branding, `join_code_hash`; tenant parent. |
| `country_access_policies` | Composite PK/FK `organization_id`; allow/block mode, country list; `updated_by` → users. |
| `country_access_exceptions` | Composite PK (`organization_id`, `user_id`); temporary exception, reason/expiry; approver → users. |
| `users` | `id`, `organization_id` → organizations, unique email, role, password hash, active/tracking flags, token version, MFA fields. |
| `login_attempt_lockouts` | Unique (`scope`, `key_hash`); failed count/window/lock expiry. Key is a hash, not the raw identifier. |
| `admin_mfa_challenges` | `user_id` → users, unique challenge hash and expiry/consumption. |
| `admin_web_sessions` | `user_id` → users, unique session hash, activity/expiry/revocation. |
| `admin_audit_logs` | Optional organization/actor FKs; action/resource, hashed source IP, JSON details, timestamp. |
| `forms` | `organization_id` → organizations; optional `project_id` → projects; title, current version, **JSON schema**, active/geofence configuration. |
| `form_versions` | `form_id` → forms, unique (`form_id`, `version_number`); immutable title/schema JSON snapshot; optional creator → users. |
| `questionnaire_drafts` | Organization, optional form/project/base-version FKs; schema JSON, lifecycle status/review note, author/reviewer/approver/publisher user FKs, published-version FK. |
| `projects` | Organization FK; unique (`organization_id`, `project_code`); lifecycle/status, JSON metadata and optional boundary GeoJSON; creator → users. |
| `project_memberships` | Organization/project/user FKs; unique (`project_id`, `user_id`); added-by user. |
| `assignments` | Organization/project/form/enumerator/assigner FKs; optional pinned form-version FK; unique organization/project/form/enumerator scope; status, target count, due time, instructions. |
| `submissions` | Organization/form/enumerator FKs; optional project/form-version/assignment/reviewer FKs; unique (`organization_id`, `instance_id`); **answers JSON**, review status, quality flags JSON, GPS and timing/paradata. |
| `location_pings` | Organization/user and optional assignment FKs; lat/lon, accuracy, battery, recorded/captured/received times, online/source, optional client ID; user/client ID unique where populated. |
| `field_incidents` | Organization/reporter and optional assignment/reviewer FKs; category, priority, description, optional location, status and supervisor note. This is an incident report workflow, **not SurveyCTO-style respondent case management**. |
| `audit_logs` | Organization and optional actor FKs; action/resource/details JSON and timestamp. |
| `media_assets` | Organization/uploader and optional submission FKs; upload key, original/stored names, MIME, byte size, SHA-256, audio-review fields. Metadata is in SQL; media bytes are stored on the server filesystem. |
| `media_transcripts` | Media asset FK (cascade delete), generator user FK; transcript, model/language, confidence/no-speech metrics and quality status. |
| `identity_verifications` | Organization/assignment/enumerator/media FKs; unique upload key per organization/enumerator and unique media asset; consent/challenge, capture/GPS evidence, status/review. |
| `otp_challenges` | Phone-indexed hashed code, expiry, attempt count, consumed state. |
| `access_requests` | Organization FK; applicant data, requested role, status/email-verification and admin review fields. |
| `staff_invitations` | Organization/inviter and optional accepted-user FKs; role, unique token hash, expiry and lifecycle state. |
| `registration_request_events` | Organization/access-request and optional actor FKs; action/details/timestamp. |
| `password_reset_tokens` | User FK; unique token hash, expiry/consumed state. |
| `messenger_threads` | Organization/project/creator FKs; broadcast or direct-thread type and keys; partial unique indexes constrain project channels/direct threads. |
| `messenger_thread_members` | Thread/user FKs; unique (`thread_id`, `user_id`); read timestamp. |
| `messenger_messages` | Organization/thread/sender FKs; client ID unique within thread/sender, body/photo/location, optional submission reference. |
| `messenger_message_reads` | Message/user FKs; unique (`message_id`, `user_id`), read time. |

### Form definitions, answers, repeats, cases, and media

- Form structure is versioned JSON in `forms.schema` and immutable copies in `form_versions.schema`; draft JSON is stored in `questionnaire_drafts.schema`. Assignments pin a version; submissions retain `form_version_id` to preserve the instrument context.
- Submission answers are a single JSON object in `submissions.answers`, not normalized answer-per-question rows. Nested repeat-group responses are represented as nested JSON/arrays under the repeat name. This is flexible but means analytical querying, per-question indexing, and schema evolution depend on JSON-aware export/analysis code.
- There is no `cases` table/model, respondent registry, case ID/prefill history, or dedicated longitudinal case lifecycle. `field_incidents` and assignments are not substitutes for cases.
- Photo/audio/video/signature/file response values ultimately reference uploaded media IDs. SQL stores metadata, hash, and association; file bytes live under configured `UPLOAD_DIR` (default under runtime data). Uploads have upload keys and integrity hashes; ZIP export validates stored paths/media.
- Media stored on a local/shared filesystem is a durability and horizontal-scaling dependency. A mounted shared volume helps a single deployment but is not an object-storage lifecycle, replication, retention, or multi-region strategy.
- Alembic contains 26 ordered migrations through `0026_audio_review_status`. Development retains SQLite compatibility/bootstrap logic; production is designed for PostgreSQL and Alembic. A real PostgreSQL upgrade/rollback/restore acceptance has not been demonstrated by this audit.

## 4. Form engine and XLSForm support

### Question types

The server answer validator recognizes these **17 schema types**:

`text`, `number`, `select`, `select_multiple`, `date`, `time`, `datetime`, `note`, `calculated`, `gps`, `photo`, `audio`, `video`, `signature`, `file`, `barcode`, and `geopoint`.

The schema validator identifies a smaller cross-client subset of **12** as supported by both current React and Flutter interview clients:

`text`, `number`, `select`, `select_multiple`, `date`, `time`, `datetime`, `note`, `calculated`, `gps`, `photo`, `audio`.

The other five server-recognized values (`video`, `signature`, `file`, `barcode`, `geopoint`) must not be treated as equivalent, publish-ready collection types without client-specific validation. The React authoring UI exposes video/signature/file but not all server types. `photo` and `audio` inside repeat groups are explicitly rejected for the current Flutter flow. `read_only` and XLSForm `appearance` are also explicitly unsupported/inconsistent.

### Logic, validation, calculations, and repeats

- **Relevance/skip logic:** field and group `relevant` expressions, bounded to a custom parser/evaluator. Nested groups and repeat-row context exist; the validator reports that cross-client parity is not certified.
- **Requiredness:** static required flags plus `required_expression`; custom required/constraint messages can be preserved but may not render consistently.
- **Constraints:** `constraint` expressions and optional messages are validated client-side and server-side. Unsupported expressions fail validation instead of being silently accepted. Server checks answer value types, choice membership, GPS coordinate bounds, required answers, unknown fields, and calculated-answer consistency.
- **Calculations:** `calculation` is supported for calculated fields; server recomputes and compares submitted values. Calculated fields without expressions fail schema validation. Client and server evaluators are distinct, so the shared fixture set is not proof of full parity.
- **Cascading selects:** `choice_filter` can filter choices using a bounded expression and is checked server-side against the allowed values. Unknown/filtered-out choices fail validation.
- **Expression subset:** boolean operators, comparisons and arithmetic (`+`, `-`, `*`, `div`, `mod`), with bounded functions including `if`, `not`, `true`, `false`, `position`, `selected`, `count`, `string`, `boolean`, `empty`, `string-length`, `contains`, `starts-with`, `ends-with`, `concat`, `number`, `int`, `round`, `floor`, `ceiling`, `min`, `max`, `abs`, `normalize-space`, `lower-case`, `upper-case`, `coalesce`, `date`, `once`, `selected-at`, `substring`, `substring-before`, and `substring-after`. This is not a full XPath/XForms engine; functions/semantics differ across the three implementations.
- **Groups/repeats:** nested `group`/`repeat` structures are represented in JSON, importer/exporter preserve group order, and repeat data is serialized with answers. Schema nesting is bounded (16); fixed repeat counts are constrained to 0–100. Group conditions/repeat-count parity is explicitly unverified.
- **Other form capabilities:** default values and some translations/labels/hints/choice labels are preserved; default-answer initialization, custom message rendering, appearance, read-only behavior, and broad in-form language switching are not consistently supported. SurveyCTO/ODK advanced features such as external instances, preloads, arbitrary XPath, GPS traces/shapes, and plug-ins are not established as supported.
- **Authoring workflow:** React supports a basic visual builder, imported schemas, and questionnaire draft/review/publish workflow. This is not a full XLSForm designer or form testing/staging simulator. AI questionnaire generation is present in the backend/frontend code and supports local/external provider configuration, but its output still needs validation and human approval; external-provider data handling requires explicit privacy approval.

### XLSForm import/export

- Import accepts XLS/XLSX/CSV-style inputs; `.xlsx` workbooks can include `survey`, `choices`, and `settings`, group/repeat markers, labels/hints/translations, expressions, and order. The parser is structural, not a complete XForms interpreter. Unsupported survey row question types and malformed group nesting raise explicit errors.
- Export writes a supported subset to XLSX (survey/choices/settings); it preserves supported expressions, translations, and nested order, and rejects unsupported/lossy properties rather than claiming fidelity.
- Import/export support is not identical: workbook parsing or serialization is not proof the imported form executes on both clients or that an external ODK/SurveyCTO runtime will accept it. Required next step is a representative set of approved CMRG instruments validated with an independent XLSForm converter and platform/client parity tests.

## 5. Offline and synchronization architecture

### Flutter native collection

- Drift schema version 12 has 14 account-keyed tables for cached assignment lists, per-project assignments, cached sessions, pinned questionnaires, interview drafts, submission outbox, accepted-submission archive, archived media, queued media, audio chunks, location history, identity captures, messenger threads, and messenger messages.
- Native stores use a separate database file per user in app-support storage. A random 256-bit key is held via `flutter_secure_storage`; SQLite3MultipleCiphers is configured with the key. Key loss with an existing encrypted DB is surfaced as an error rather than silently replacing the database.
- Drafts, media, timing evidence, GPS history, identity capture and messenger entries can be retained offline. The queue is durable on native Flutter. Flutter Web/native parity is not established; durable Flutter interview persistence is disabled on web in the current integration policy.
- Sync uploads offline media before its submission and checks the server receipt's hash and byte size. The client then replaces local offline-media references with server media IDs before submitting answers. On server acceptance, it writes the encrypted local accepted-interview/media archive before removing the pending outbox entry.
- Submission `instance_id` and media upload keys provide idempotency. A different payload under a previously accepted instance ID or conflicting media metadata is not merged; it becomes a visible failure/needs-attention case. Most permanent 4xx responses become needs-attention; connectivity, 408, and 429 remain retryable. Users can inspect and retry rather than receiving a success-shaped fallback.
- Sync is intentionally event/foreground-driven (explicit user action, observed connectivity restoration, or app resume), not guaranteed background delivery. Device process death, OS scheduling, and long offline intervals still require physical-device acceptance.

### React PWA collection

- Account-scoped drafts/forms use browser storage; media is in IndexedDB. New encrypted records use WebCrypto AES-GCM; an offline passphrase is PBKDF2/SHA-256 derived (310,000 iterations by default). Encryption is local at-rest protection while locked; same-origin application code can access plaintext/key material while unlocked.
- The PWA has media retry/receipt handling, a submission recovery path, and service-worker app-shell support. Its service worker intentionally does not cache API GETs.
- Browser storage can be evicted, quota-limited, or unavailable in private modes. Offline behavior is distinct from the native Flutter SQLCipher-compatible database and must not be marketed as identical.

### Server-side sync contracts and remaining risk

- FastAPI validates assignment/form-version scope, answer schema, GPS/timing evidence, and uploaded-media ownership before acceptance. Unique keys support retries, and structured HTTP errors are returned for conflicts and invalid data.
- There is no automatic conflict-resolution/merge protocol: users must correct/retry permanent conflicts. Client times/GPS are self-reported evidence, not device-attested facts.
- Network loss during a request, duplicate retry, changed retry payload, app restart, media receipt loss, key loss, account switching, storage pressure, and outbox recovery must be exercised end-to-end on supported devices before field rollout.

## 6. Data quality, security, and exports

### Data quality / paradata

- Submission fields include GPS latitude/longitude/accuracy/capture time; form geofence verification and distance; device start/finish/submission timestamps; elapsed and active duration; pause count/timing event JSON; review state/note; quality flag JSON.
- Location pings include accuracy, battery, online/offline capture source and captured/received time; a client ID supports deduplication. Location permission and tracking controls exist. GPS is not hardware-attested and there is no verified spoof/mock-location or impossible-travel detection.
- Basic server quality flags cover patterns such as timing anomalies, rapid consecutive interviews, repeated answer patterns, and GPS/geofence issues. These are review signals, not a calibrated fraud score or proof of misconduct.
- Audio submissions can be transcribed using configured local faster-whisper models (`tiny`/`base`), with transcript, language/confidence/no-speech metrics and a review flag. Audio assets also have human-review status/note fields. This is not the complete SurveyCTO audio-audit workflow, and local model weights/resources and real reviewer throughput need operational testing.
- Identity capture records consent, a challenge, selfie/media, assignment, and GPS/time evidence for human review; it is not facial recognition or automated identity matching.
- Field incidents and the supervisor/enumerator messenger (including message-to-submission references) support operations and correction requests; they are not sampling/case-management or a complete respondent back-check workflow.

### Security and access controls

- Multi-organization/workspace scoping, role checks and project/assignment access checks are applied in API dependencies and query helpers. Roles are stored as strings; author/reviewer/publisher, analyst/import, supervisor/manager, and enumerator capabilities are selectively gated. Assignment and form-version checks prevent arbitrary submissions.
- Authentication includes password hashes, JWT/session mechanisms, token-version revocation, access/invitation flows, reset tokens, login lockout, optional administrator TOTP/MFA, CSRF defenses for cookie-authenticated mutations, request-rate limiting, and optional Cloudflare/private-network access boundaries.
- Submission and admin audit tables, export audits, and multiple workflows record events. These database logs are not cryptographically tamper-evident and do not establish non-repudiation.
- Production configuration validates high-entropy secrets, trusted CORS origins, database configuration, backup encryption key, and selected provider URLs. Production uses PostgreSQL; TLS is required when configured (`DATABASE_REQUIRE_TLS`), and the external-Postgres compose profile sets it.
- Media is on local filesystem storage and access is checked in application routes; at-rest encryption for server media is not established by the filesystem implementation. Retention/deletion, content scanning, key rotation, disaster recovery, and least-privilege storage policies need explicit operational controls.
- Audit of tracked configuration filenames found example environment templates, not a tracked production env file. The current worktree also contains ignored/untracked runtime secret and Android signing-key files; their values were not inspected. Keep these out of commits, support bundles, and shared reports; rotate credentials if any were ever exposed.
- **Privacy finding (release blocker):** the tracked work queue contains what appear to be real field respondent/enumerator personal data. This report deliberately reproduces none of it. Before distributing the repository or using it for production, replace those records with synthetic fixtures, review the repository history/remotes for exposure, and follow CMRG's incident/retention process. Add automated PII/secrets checks to prevent recurrence.

**Repository privacy follow-up — 14 December 2026:** The current worktree's
work queue no longer matches the email, phone, or precise-coordinate checks
used for this review. The committed version still contains phone-like and
coordinate-like records, and that commit is present on the private GitHub
repository. Values were not inspected or reproduced. Treat this as a potential
privacy incident until CMRG's data owner confirms whether the sample was real.
Do not rewrite or force-push shared history without incident-owner approval and
coordination with repository collaborators. A regression test now rejects
these common patterns in the current work queue; it is not a comprehensive PII
scanner.

### Export/import formats

- Submission exports: **CSV, Excel/XLSX, JSON, GeoJSON, XML, and ZIP** (filtered CSV plus verified associated media).
- Form codebook: JSON. Form definition export: XLSX/XLSForm. Import: CSV/Excel and XLSForm workbooks; a separate authorized CSV/XLSX submission importer performs mapping/QC and removes external SurveyCTO references.
- Analysis screens include aggregate/report downloads such as CSV/PDF; exact features depend on the selected analysis view.
- **No Stata `.dta` or SPSS `.sav` export implementation was found.** No guarantee of analysis-package metadata, value-label parity, multi-select expansion, or survey-weight handling. This is a direct parity gap for research teams requiring those formats.

## 7. Production readiness gaps and recommended gates

### Critical / before sensitive pilot

1. **Resolve the tracked PII exposure.** Sanitize the tracked work-queue artifact and assess commit/remote history for exposure; use synthetic data in tests and demo fixtures. Restrict access and follow internal response policy if the records are real.
2. **Finish a production privacy/security review.** Reassess collected data, consent, role/project boundaries, export permissions, location tracking, data retention/deletion, server media at rest, backup key custody/rotation, audit integrity, and third-party AI/transcription data flow. The source review is not a penetration test.
3. **Prove the full offline lifecycle on physical supported devices.** Test airplane-mode collection, media interruption/retry, app force-stop/restart, account switching, low disk/storage eviction, key loss, app upgrade/migration, submission conflict, and server receipt recovery on Android and iOS. Test browser/PWA separately.
4. **PostgreSQL migration and recovery acceptance.** Upgrade a representative sanitized copy using Alembic; verify constraints/indexes, rollback/forward plan, encrypted database+media backup, restore to a clean environment, retention, RPO/RTO, and documented operator procedure. Existing SQLite tests do not establish PostgreSQL behavior.
5. **Replace filesystem assumptions before horizontal scaling.** Move media/backup storage to an approved durable object store or prove a shared persistent volume, backup, lifecycle, integrity, and concurrent access design. Database metadata and media bytes must restore consistently.

### High priority / before production launch

6. **Load/concurrency test the actual deployment shape.** Existing project load helper and pagination/indexes are not a completed authenticated 10,000-project or concurrent-interview test. Test database pool capacity, exports, XLSForm/AI workloads, media bandwidth, lock contention, and query plans.
7. **Make distributed state shared.** HTTP rate limiting currently keeps counters in process memory; live WebSocket registries are also in-process. Multiple API workers/replicas need a shared rate-limit backend and a WebSocket pub/sub/presence strategy (or explicit single-worker constraints with measured capacity).
8. **Certify supported form behavior.** Build a versioned acceptance corpus from real approved forms and run the same answers/errors on React, Flutter and backend. Cover choice filters, nested/dynamic repeats, time zones, missing/zero values, multilingual labels, defaults, calculations, relevant/required/constraints, media, and expression rejection. Provide import diagnostics for recognized-but-unsupported XLSForm constructs.
9. **Deliver case and longitudinal workflows if required for replacement.** Define respondent/case identity, case-list import/update, assignment/locking, prefill/history, status/correction/back-check, and duplicate-case policy. Project assignments and field incidents do not implement these capabilities.
10. **Add required statistical exports and documentation.** If the client workflow depends on Stata/SPSS, implement and test value labels, missing values, select-multiple representation, variable names/labels, encoding and large datasets with analyst-approved fixtures.
11. **Strengthen operations/observability.** No centralized exception-monitoring, metrics/tracing, or alerting integration was identified in the inspected runtime manifests/source. Define safe structured logs (without answer PII), request correlation, readiness/liveness, queue/backup age, upload/disk capacity and actionable alerts.
12. **Review dependency and release artifact pinning.** Pin production image digests, produce a release SBOM that includes Python transitive/native and Flutter/mobile/container artifacts, scan dependencies/images, verify licenses, and protect/sign Android/iOS artifacts.

### Medium priority / parity and maintainability

13. Expand the visual questionnaire editor to author the subset actually supported by clients; show validation warnings/errors before publish and clearly identify untested constructs.
14. Add server-driven schemas and normalize/export answer data in a versioned, reproducible way; document repeat flattening and media references.
15. Improve client bundle splitting. The audit build succeeded, but Vite reported a 1.14 MB minified entry chunk (>500 kB warning); measure low-end mobile startup and split analysis/map/editor code.
16. The backend API implementation is concentrated in `backend/app/main.py` (about 8,800 lines at audit time). Consider incremental route/service extraction with focused contracts and tests, without changing authorization boundaries.
17. Add configurable retention, respondent deletion/anonymization, export expiry/watermarks, and self-service data-subject workflows where required by CMRG policy and applicable law.

### Verified during this audit

Commands ran against the existing worktree (which already had unrelated tracked and untracked changes; results are not a clean-commit baseline):

- Backend: `python -m pytest -q` — **203 passed, 55 subtests passed**, one upstream Starlette/AnyIO deprecation warning.
- React: `npm.cmd test` — **71 passed**.
- React production build: `npm.cmd run build` — **passed**, with the large-chunk warning above.
- Flutter: `flutter analyze` — **no issues**; `flutter test` — **116 passed**.

Not verified by these commands: deployment against production PostgreSQL, real authenticated multi-role workflows, physical-device behavior, iOS/Xcode build, external SurveyCTO/ODK compatibility, sustained load, multi-replica operation, production backup/restore, provider delivery, incident response, or independent security review. Repository handover/release checklists already identify several of these as open gates.

### Railway staging status check — 25 November 2026

Read-only Railway CLI status and public HTTP probes found that a staging project and domains exist, but **the app is not ready to share for CMRG testing**:

- The staging PostgreSQL service reports `SUCCESS` and its volume is ready.
- The latest API, web, and Mailpit deployments report `FAILED`; their app replicas are stopped.
- The generated web domain `https://web-staging-0a3cc857.up.railway.app/` and API health route `https://api-staging-03ea1b95.up.railway.app/api/health` both returned HTTP 404 in the probe. An active domain/DNS record is not proof of a running app.
- The deployment failure cause has not been established. No Railway project linking, environment/configuration mutation, log inspection, or redeploy was performed during this check.

Do not send either URL to testers yet. First inspect the failed deployment in Railway, correct the root cause, redeploy staging, and verify web returns the expected app and `/api/health` returns success. Then run the synthetic-account acceptance checklist before inviting CMRG.

## Bottom line

The source provides a credible CMRG-owned field collection foundation with notable security and offline engineering. It should be positioned as **feature-rich but partial and not production-certified**, rather than a drop-in SurveyCTO equivalent. Clear the repository privacy blocker first, then complete device/PostgreSQL/restore/load/security acceptance and obtain an explicit SurveyCTO replacement scope based on the CMRG team's actual instruments, case workflows, analysis tools, and required exports.
