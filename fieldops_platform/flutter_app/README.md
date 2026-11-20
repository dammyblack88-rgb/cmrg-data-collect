# CMRG Data Collect Flutter client

This is the shared Flutter Android/iOS/Web client for the existing CMRG FastAPI backend. The iOS Runner is now scaffolded with iPhone/iPad orientations and foreground-location disclosure, but requires macOS/Xcode compilation and Apple-device acceptance. This client does not replace the React PWA or change backend routes, models, migrations, or data.

## Current milestone

Implemented: existing email/password authentication, session restoration and logout, email-verified access requests, password-reset requests, assignment listing, manager assignment creation/status/target/instruction updates, enumerator instruction acknowledgement, manager project listing/creation/status updates, and access to active assignments' pinned questionnaire versions through existing APIs. Managers can open the project questionnaire studio to create basic versioned flat forms, import XLSX/XLS/CSV files using the existing CMRG importer, and assign forms to active workspace enumerators with interview targets. Imports are project-scoped and limited to 20 MB. Flutter online collection supports supported question types in mixed nested normal/repeat groups, fixed and expression-driven dynamic repeat counts, and a bounded XLSForm expression subset. Repeat answers serialize as repeat-name lists of row maps. Android APK/Web builds and automated host tests pass; no physical-device or iOS runtime acceptance has been completed.

The visual builder is intentionally limited; importing a file does not establish support for every XLSForm/XForm construct. No AI prompt-to-form provider is configured, so the client does not claim AI generation. Dependencies added for this increment: Flutter team's `file_selector` 1.1.0 (BSD-3-Clause), `connectivity_plus` 7.3.2 (BSD-3-Clause), and `geolocator` 14.0.1 (MIT).

Nested normal and repeat groups render recursively, preserving answer scope and imported source-row order; mixed field/group layouts without order metadata fail closed rather than being silently reordered. Fixed repeat counts seed minimum rows; dynamic counts use the supported expression subset, resize on answer changes, and are validated server-side (maximum 100). The evaluator supports `${name}`, `.`, `position()`, boolean and arithmetic/comparison operators, `selected()`, `selected-at()`, `count()`, `if()`, `not()`, `coalesce()`, `concat()`, numeric/string helpers, and basic date functions. Relevance, required expressions, constraints, calculations, and choice filters update as answers change. Unsupported expression syntax stays read-only; photo/audio inside repeat rows, other media types, and advanced XLSForm/XForm constructs are not supported. Importing a workbook does not establish XLSForm compatibility. The basic CMRG `gps` question is supported: it captures coordinates, device-reported accuracy, and capture time into the answer and autosaves with the draft. Flat geofenced questionnaires also require an explicit foreground GPS capture; this submission location is included with the existing CMRG submission contract and encrypted offline outbox. The server remains authoritative for geofence and accuracy decisions. GPS estimates are not proof of identity or spoofing resistance, and ODK `geopoint` parity is not claimed. Native enumerator sessions cache assignments, each opened assignment's exact pinned questionnaire version, drafts, and final submissions in a per-user Drift database encrypted with SQLite3MultipleCiphers. The random database key is persisted separately through platform secure storage; a missing key for an existing database fails closed. Older secure-store cache entries are migrated only after encrypted persistence succeeds. While the authenticated session remains active, cached assignments/forms can be used after transport failure. A final submission is stored immutably with its stable instance ID before network delivery; retries reuse the exact payload, transient failures remain queued, and authorization/validation failures require attention. Connectivity restoration and app resume trigger foreground retries; the app does not promise background delivery while suspended or closed. Manager previews and Web interviews remain online-only. No CMRG XLS/XLSX fixture has been validated.

Native assigned interviews autosave drafts in the encrypted Drift database, scoped to signed-in user, assignment, form, and pinned version. On finalization, the exact answer snapshot, optional GPS metadata, version, assignment, instance ID, and duration are committed to the outbox and the draft is removed transactionally. Acknowledged submissions are removed together with any remaining draft; transient transport/server errors retry with the same instance ID and immutable payload. HTTP 4xx responses other than 408/429 move to a visible needs-attention list; a user can explicitly retry the unchanged item after resolving the cause. The sync service is serialized per user in-process. Assignment snapshots, opened forms, drafts, and queued submissions share the same per-user encrypted database. HTTP authorization failures never unlock a stale local form. Offline collection requires a session restored while online; app restart with no network does not restore an offline session. Web deliberately does not persist interview drafts, assignments, forms, or the outbox. Android backup is disabled; iOS backup exclusion and restore behavior are not configured or verified. The iOS target is present, but Keychain access, SQLite encryption, app-update survival, key rotation/recovery, and device lifecycle still require macOS/Xcode and physical-device tests. Offline authentication remains unsupported.

Not implemented: full XLSForm/XForm compatibility, advanced XPath/functions and unsupported questionnaire logic, media capture inside repeats, AI prompt-based generation, guaranteed background synchronization, offline Web collection, offline authentication, tracking while backgrounded, access-code-only authentication, chat/video, or advanced question-level analysis. Flutter foreground GPS and encrypted native offline location history use the existing location APIs; the existing React Situation Room now displays project boundaries, interview GPS, trails, and location/sync status. Native map downloads and GPS behavior have not been accepted on physical devices, and cached map regions may be evicted by iOS. Do not treat this client as field-pilot or production ready.

## Local development

Flutter SDK used for this workspace: `C:\src\flutter`.
The Android SDK and Android Studio JDK are configured locally. A debug APK builds successfully; physical-device installation and acceptance have not been tested.

From PowerShell:

```powershell
cd C:\path\to\fieldops_platform\flutter_app
flutter pub get
flutter analyze
flutter test
flutter run -d chrome --dart-define=API_BASE_URL=http://localhost:8000
```

`API_BASE_URL` is the backend origin; the client adds `/api/`. For Web, same-origin `/api/` is used when the define is omitted. A cross-origin Web client requires the backend's CORS allowlist to include its origin or a same-origin reverse proxy. Do not enable wildcard credentialed CORS.

The Android/iOS field map defaults to the OpenFreeMap Liberty style and sets a CMRG User-Agent. Its offline downloads are restricted to 3,000 tiles, 50 MB, four concurrent requests, and zoom levels 10–14. OpenFreeMap's public service is not a production SLA; production deployments must approve a provider/style, review licensing and coverage, and configure a CMRG-hosted or contracted style as `CMRG_MAP_STYLE_URL`. Flutter Web requires that define for online map rendering because browser MapLibre cannot set the custom User-Agent; Web offline map downloads are unsupported. The map's explicit GPS button displays a fix but does not enable continuous tracking or geofence enforcement.

For Android debug on a physical device, use a reachable backend host address, not `localhost`:

```powershell
flutter run --dart-define=API_BASE_URL=http://192.168.1.10:8000
```

Replace the example address with the trusted development server's LAN address. The debug manifest allows cleartext HTTP for local development only. Release-mode Android clients reject non-HTTPS API origins.

## Builds

```powershell
flutter build web --release
flutter build apk --debug --dart-define=API_BASE_URL=https://your-cmrg-api.example
```

The Web bundle is written to `build/web`; Android debug output is `build/app/outputs/flutter-apk/app-debug.apk`. The local debug APK was successfully compiled, but has not been installed on a physical device. Replace the example API host with CMRG's configured HTTPS service. Release Android builds now require a private, valid signing keystore configured through `android/key.properties`; start from `android/key.properties.example`, keep the keystore at the configured path (the example uses `android/keystores/cmrg-release.jks`), store the keystore and passwords only in CMRG-controlled secure storage, and never commit the real properties file or keystore. Release builds signed with the debug key are intentionally blocked. Production hosting, CORS/proxy configuration, server integration testing, and physical-device acceptance are still required before distribution. No hosting or paid developer services are configured by this project.

iOS builds require macOS and Xcode. On a Mac, run `flutter build ios --no-codesign` for an initial compile check, then configure the approved Apple signing team and test on both an iPhone and iPad. These steps have not been run from the current Windows workspace.

## API and session behavior

- Uses the existing `/api/auth/login`, `/api/me`, `/api/auth/logout`, `/api/auth/access-requests`, `/api/auth/password/forgot`, and `/api/assignments` endpoints.
- Access requests remain pending until email verification and administrator approval. Selecting a requested role does not grant that role.
- Bearer tokens are kept in the platform secure-storage plugin; no token is written to application preferences or browser local storage by app code.
- Native assignment/form/draft caches use encrypted per-user Drift databases with random keys stored through the platform secure-storage plugin; the prior secure-store entries are migrated after encrypted writes. Web draft persistence is disabled. Browser storage limitations and same-origin script risks remain.
- Native final submissions use the same encrypted database as a durable outbox. The connectivity plugin only reports network-interface changes; successful delivery is confirmed by the existing authenticated CMRG submission API, not by connectivity status.
- Foreground GPS capture uses `geolocator`; Android requests only while-in-use coarse/fine location. Device-reported accuracy is passed to the backend for policy/geofence validation. Background location permission and continuous tracking are intentionally not enabled.
- A `401` or `403` while restoring a stored session clears that token. A connection failure does not erase it.
- The six-digit `access_code` in current user data is not treated as an authentication credential; the existing backend has no access-code login endpoint.
