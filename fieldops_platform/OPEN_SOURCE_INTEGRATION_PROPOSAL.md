# CMRG Data Collect - Open-Source Integration Proposal

**Reviewed:** 2026-11-19  
**Decision:** Preserve CMRG as the product and source of truth. Keep Flutter as the primary field-enumerator application and retain React Web for management and the Situation Room. Evaluate ODK first as a compatibility reference; do not install or deploy a second platform or migrate the React dashboard yet.  
**Evidence boundary:** Source review and official documentation/licence review only. No alternative platform was installed, no live or production data was accessed, and no integration compatibility has been demonstrated.

## Executive recommendation

Keep the existing React management console and Situation Room, FastAPI authorization/business rules, PostgreSQL schema, and Flutter client. Flutter is the primary enumerator app for Android and the intended shared iOS client; iOS remains unbuilt and unaccepted. Keep Flutter Web as an existing online-capable client, not a proven replacement for React management or a durable offline collection client. Do not migrate CMRG projects, enumerators, assignments, forms, submissions, or media into ODK Central, KoboToolbox, or Survey Solutions.

ODK is the best first compatibility candidate because its Apache-2.0 code, ODK XForms/XLSForm ecosystem, Android Collect application, OpenRosa protocol, and public REST/OData APIs offer the clearest path to testing mature field collection without adopting a new data platform. That is a **PoC recommendation, not a compatibility result**. ODK Collect is a separate Android app, not an embeddable Flutter component. CMRG would need an assignment-scoped OpenRosa adapter or a carefully controlled import/sync path before it could use CMRG accounts, project assignments, review, and Situation Room workflows.

Kobo is a capable second reference, especially for hosted humanitarian workflows, but its self-hosted stack is larger and the KPI server is AGPL-3.0. Survey Solutions is a capable separate survey system, but its World Bank Community License Agreement needs legal review and its ODK migration guidance documents mappings rather than lossless XLSForm compatibility. Neither is currently a better fit for CMRG's preservation-first architecture.

The current CMRG Flutter app already implements an online bounded questionnaire runtime, encrypted native offline assignment/form/draft/submission storage, and encrypted outbox handling for supported photo/audio attachments. Preserve that implementation. The missing proof is actual form coverage, device behavior, authenticated staging, media recovery, and a complete enumerator-to-supervisor acceptance test—not another offline database implementation.

The reported **$315/month** SurveyCTO subscription is user-provided and was not independently verified. Avoiding that fee would represent **$3,780/year before hosting, storage, backup, monitoring, connectivity, device, support, and staff costs**. No net saving or CMRG production operating cost is established. Open-source licensing does not make self-hosting or maintenance cost-free.

## What exists in CMRG and what an adapter would touch

| Existing CMRG module | Source-level boundary observed | Recommended action |
|---|---|---|
| React frontend and Situation Room | Existing management, review, export, map, and supervisor views use CMRG APIs. Current status documents live location, project boundaries, interview GPS, trails, and sync indicators. | Keep branding, dashboards, review, analytics, and Situation Room. Do not replace these screens with a platform UI. |
| FastAPI projects, questionnaire versions, assignments, submissions, and reviews | `backend/app/main.py` includes project/questionnaire retrieval, assignment create/update/acknowledgement, submission checks, media, review, location, and exports. Assignment/version authorization and audit remain CMRG responsibilities. | Continue to use the existing server as the only policy and business-rule boundary. Any adapter must call the same authorization and validation paths. |
| Existing ODK integration | `/api/integrations/odk/...` is an admin-only proxy that authenticates to a configured external ODK Central instance and exposes health, project/form/XML/CSV retrieval, and XML submission forwarding. | Treat it as an operator proxy, not a mobile integration. It is not a CMRG OpenRosa server, assignment-aware Collect feed, automatic two-way sync, or proven attachment transfer. |
| XLSForm importer | `backend/app/xlsform.py` structurally imports supported spreadsheet columns and nested groups/repeats. It is not a full XForms engine. Unsupported question types in an XLSForm `survey` sheet are now rejected with a row/type error instead of being silently converted to text. | Preserve the importer. Evaluate `pyxform` as an additive validator/converter only after approved CMRG instruments are available. Do not claim full XLSForm support from import success. |
| Flutter client | The app uses existing CMRG authentication and APIs; native assigned interviews use per-user encrypted Drift/SQLite3MultipleCiphers storage for assignments, pinned versions, drafts, submissions, and supported photo/audio media outbox items. Retries are foreground/network-resume; Flutter Web interview persistence is disabled. | Preserve the native offline implementation. Continue actual device, key lifecycle, crash/restart, media, and synchronization acceptance. Do not assume it supports all XForms or media constructs. |
| Media, GPS, export, and monitoring | FastAPI has media, location, review, and export APIs. Flutter source includes supported native photo/audio capture, encrypted media queueing, and supervisor media review through existing APIs; device/staging recovery is unverified. Existing Compose has PostgreSQL 16, API, encrypted scheduled backup service, and web; uploads/backups use named volumes. No S3-compatible service, Grafana, or Uptime Kuma is in the current Compose file. | Keep current services while testing. Add storage/monitoring only to solve a demonstrated requirement and after ownership, retention, alerting, and restore policies are agreed. |

These are source-level findings, not proof of production behavior. The current backend is not yet verified against actual PostgreSQL staging in this review, and no physical Android/iOS acceptance was performed.

## Flutter-first and hybrid architecture comparison

The Fiverr developer, Muhammad Zain, recommended Flutter for a shared Android/iOS/Web codebase. This is included as a plausible direction, not treated as evidence that Flutter Web can replace React without feature or usability loss.

| Architecture | Compatibility with current CMRG | Benefits | Unproven cost/risk | Recommendation |
|---|---|---|---|---|
| **Current hybrid: Flutter field app + React Web console** | Flutter and React use the existing FastAPI authorization/API layer; PostgreSQL and CMRG project/assignment/submission rules remain authoritative. Flutter native offline/media work is already present; React owns the working management and Situation Room surfaces. | Preserves current enumerator app and supervisor workflows; avoids reimplementing or moving data. | Flutter is not device-accepted; iOS is not compiled; React browser responsiveness and end-to-end live Situation Room acceptance remain incomplete. Two presentation technologies have maintenance cost. | **Recommended now.** Flutter stays central for enumerators; retain React for manager/supervisor/admin web workflows. |
| **Flutter-first Web replacing React** | Flutter Web can call APIs, but its current browser persistence is disabled and it has not been shown to cover React routes, reports, analytics, review, accessibility, or live monitoring at parity. | Could reduce duplicate UI implementation if shared code genuinely lowers ongoing maintenance. | A Web build does not prove parity, browser support, responsive quality, performance, or accessibility. Rewriting working React is a migration with regression risk; no measured total-cost savings. | Do not migrate now. Compare existing Flutter Web flows to a role/task checklist; do not create a second dashboard. Only consider route-by-route replacement after explicit approval and rollback planning. |
| **Flutter desktop apps** | No CMRG Windows/macOS/Linux desktop builds or plugin/runtime acceptance are recorded. Web is already the intended desktop surface. | Potential installed/offline desktop use only if a concrete need emerges. | New packaging, storage, update, accessibility, and support surface without a demonstrated requirement. | Not a current target. |

Flutter Web currently offers no verified supervisor-dashboard advantage over React beyond potential code sharing. Its online-only interview path is not a substitute for native encrypted offline collection or React's existing PWA mechanisms. For workflow evidence by platform—including build status, limits, and required acceptance—see [CROSS_PLATFORM_COMPATIBILITY_MATRIX.md](./CROSS_PLATFORM_COMPATIBILITY_MATRIX.md).

## Integration compatibility without replacing CMRG

| Component | Available integration surface | Fit with existing Flutter/React/FastAPI/PostgreSQL | Compatibility limitation and safe role |
|---|---|---|---|
| **ODK Central** | REST, OpenRosa, OData, form definitions, submissions, and attachment APIs. | A CMRG adapter could translate assigned/versioned CMRG forms and normalize incoming records through existing FastAPI validation, with CMRG remaining the only source of truth. | Current routes proxy to an external Central instance for administrators; they are not a CMRG assignment-aware endpoint. Operating Central adds identities, form/submission storage, and reconciliation. Use only as a documented API reference or optional isolated synthetic comparison; do not make Flutter depend on a second Central database. |
| **ODK Collect** | Mature Android application using OpenRosa and ODK XForms; offline downloads, drafts, submission queue, and media are client workflows. | Official documentation is a compatibility reference. Do not install a second app for routine experimentation; a runtime comparison would need a concrete gap and separate approval. | It is a standalone Android app, not an embeddable Flutter plugin; it does not supply iOS, Web, CMRG branding/auth, or supervisor review. Replacing the existing Flutter app with it would create a second enumerator application and is not recommended. |
| **JavaRosa / ODK XForms** | Java form-semantics engine, commonly used by ODK clients. | Could help investigate a semantic mismatch in a bounded Android PoC. | No Flutter widgets or Web renderer; native bridge, value mapping, lifecycle, storage, and UI remain CMRG work. Not proven compatible with CMRG's bounded Dart runtime. |
| **KoboToolbox / KoboCollect** | KPI REST API and a standalone Android client with XLSForm, offline and media flows. | Could serve as a comparison reference if a specific requirement warrants it; APIs can exchange data through custom integration. | KoboCollect is not Flutter-embeddable. KPI adds a separate AGPL-3.0 service/data model; full stack and exact client licence require review. Syncing projects/users/media/reviews would need custom mapping and duplication controls. Not a preferred integration or replacement. |
| **Survey Solutions** | REST/GraphQL APIs, separate Headquarters and Interviewer applications. | Possible exchange/automation through a purpose-built adapter if CMRG accepts a distinct platform for a defined use case. | Not a drop-in Flutter/XLSForm engine; migration guidance is not proof of lossless XLSForm compatibility. Its license conditions and separate identity, project, PostgreSQL, and media stores need legal and operational review. |
| **Current CMRG Flutter + FastAPI** | Existing authenticated APIs, assignment-pinned versions, encrypted native offline store/outbox, and supported photo/audio media flows. | Best preservation fit; no added platform database or identity provider. | Supported questionnaire subset, device reliability, iOS build, authenticated staging, and field-to-Situation-Room acceptance remain unproven. | Keep as the primary mobile path; fix only evidence-backed gaps and verify on real devices. |

XLSForm conversion is not the same as runtime compatibility: a converter such as `pyxform` can produce ODK XForms, but neither an import result nor an ODK API makes arbitrary XForms executable in the current Flutter app. Unsupported constructs must be disclosed and block assignment until tested or excluded by the instrument owner.

## Platform comparison

| Candidate | Licence and commercial use | Hosting, costs, and data ownership | Form and offline capabilities | Accounts, API, and integration fit |
|---|---|---|---|---|
| **ODK Central + ODK Collect** | Central and Collect publish Apache-2.0 licences, allowing commercial use subject to licence notices, change notices, and patent terms. Review dependencies for the chosen release. | Central self-hosting is available without a software subscription through Docker Compose, but the operator pays for compute, storage, bandwidth, DNS/domain, TLS, backups, upgrades, security, and staff operations. ODK Cloud is paid; its pricing snapshot showed Standard $199/month, Professional $499/month, and custom Enterprise pricing. Verify current terms/prices before any purchase. Self-hosting gives the operator control of infrastructure and data; managed hosting places data with the provider. | ODK Collect is Android-only and designed for offline use. Official docs describe XLSForm/XForms, relevance/constraints/calculations, repeats, translations, GPS, audio, images, video, barcode, signature, drafts, and queued synchronization. Server capabilities do not imply that CMRG Flutter can render the same forms. | Public REST API, OpenRosa, OData, staff Users, mobile App Users, and project-scoped roles/forms/submissions/attachments. Strongest interoperability PoC. Direct CMRG integration still requires form/assignment identity mapping, authentication, version pinning, submission normalization, attachment transfer, idempotency, and review/audit mapping. |
| **KoboToolbox + KoboCollect** | KPI server is AGPL-3.0. Commercial operation is permitted under AGPL, but a modified network-served version carries source-availability obligations. The full self-hosted product has multiple components; review the exact version's licences/SBOM. Kobo's official guide calls KoboCollect free/open source; a KoboCollect-specific current licence file was not independently verified in this review. | Official `kobo-install` deploys a Docker-based Kobo stack. Self-hosting avoids a required hosted subscription but not server/storage/network/maintenance costs. Hosted Community has a documented 1 GB media limit; paid Professional/Teams plans and storage/add-ons are offered, but exact current prices were not captured. Official docs say Global hosted data is in the US and EU data in Ireland/Germany. Private deployments are separately offered. | Android-only KoboCollect supports offline form download, drafts, saved/finalized interviews, queued send, language switching, GPS, photo/audio/video/file and barcode/QR capture. Kobo supports XLSForm, logic, groups/repeats, multilingual data, dynamic data attachments, and project deployments. | KPI v2 API supports exports, record operations, project create/deploy, users/permissions, and activity. Hosted use transfers data to Kobo's selected region. Self-hosted use introduces a separate project/account/form/submission/media system and reconciliation burden. |
| **World Bank Survey Solutions** | Source repository publishes the World Bank Master Community License Agreement, not an unqualified OSI permissive licence. The agreement grants royalty-free rights subject to conditions including licensed territory, no personal/household use, contribution terms, sublicensing and source-distribution obligations. Obtain legal review before commercial redistribution or embedding. | Self-host on Windows Server or Linux/amd64 Docker with PostgreSQL. Official minimum guidance for up to 100,000 interviews is 4 physical CPU cores, 16 GB RAM, and 500 GB SSD; multimedia and larger workloads need more. Hosting/support/maintenance costs are additional; no public managed-host price was verified. | Interviewer workflows are designed for offline tablets and synchronization. Docs cover complex questionnaires, multilingual forms, rosters, GIS/GPS, images/audio, barcodes, quality review, and web modes. The official ODK migration guide is a feature-mapping reference and identifies non-equivalences; it does not prove general lossless XLSForm import. Video support was not verified. | REST and GraphQL APIs are documented; an administrator creates API accounts. It would add another server, identity/role model, PostgreSQL and media store. Technical integration is possible through APIs but would require significant mapping and legal/operational review. |

### SurveyCTO parity implications

| Capability group | CMRG source baseline | Reuse opportunity | Still to prove or build |
|---|---|---|---|
| Visual questionnaire authoring | React and Flutter have basic flat-form editors with different field lists. Both mark new visual-builder schemas version 1; React performs server diagnostics before create/publish. Neither visual editor covers the full research construct set. | No reviewed candidate is an embeddable CMRG-branded builder; external ODK/Kobo/Survey Solutions designers are separate products. | Expand the CMRG editors against the versioned schema with ordering, sections/repeats, multilingual authoring, logic/calculations/constraints, and draft preview/approval without duplicating external applications. |
| AI questionnaire generation | No generation UI, API route, model adapter/provider configuration, or prompt-to-form tests were found in source. | No model/provider is approved. A language model does not replace schema validation or a questionnaire runtime. | Approve provider/hosting, data handling, cost and retention first; then generate constrained drafts only, validate, and require human review/approval before any publish. Do not send CMRG material externally without approval. |
| Canonical schema and shared engine | FastAPI has a version-1 structural/type diagnostics service. React JavaScript, Flutter Dart and FastAPI Python still implement separate bounded runtimes/validators; six shared expression vectors now run against all three, but questionnaire-level parity is not established. | ODK XForms/JavaRosa/pyxform are compatibility references, not a shared Flutter/React runtime. | Keep validation fail-closed for unsupported structure/types and warning-explicit for unverified logic; expand shared golden form/answer/error fixtures and evaluate a truly shared runtime before claiming universal compatibility or migrating either client. |
| XLSForm authoring/import and validation | CMRG importer and bounded React/Flutter runtimes; immutable form versions and assignment-pinned versions exist. Unsupported XLSForm question types now fail visibly. | `pyxform` may convert and validate supported XLSForm constructs; ODK Collect/JavaRosa can provide a semantic comparison reference. | Test approved real instruments. Report unsupported appearances/functions/metadata. Import is not runtime compatibility; full SurveyCTO/XForms parity is not established. |
| XLSForm export and round trip | Version-specific questionnaire export now writes a supported XLSForm subset; response-data exports remain separate. Synthetic CMRG import/export round-trip and an authorized/audited API test pass. | `pyxform` remains a candidate for independent conversion/validation; it is not called by CMRG export and does not provide an embedded editor. | Validate using approved CMRG instruments and an approved independent XLSForm toolchain; explicitly disposition differences in schema, expressions, translations, repeat structure and media. Full XForms/ODK compatibility remains unproven. |
| Draft review, approval and version lifecycle | Immutable form snapshots and assignment-pinned versions exist and have backend tests. Creation/publish routes persist a version immediately; no separate authoring approval state is evident. | External platform review/publish workflows do not automatically preserve CMRG permissions or business logic. | Add non-assignable drafts, pre-publish preview and validation report, named human approval/audit, and a hard publish gate. Verify old offline drafts/submissions remain bound to their original version. |
| Offline interview workflow | Flutter native assignments/forms/drafts/finalized submissions use encrypted storage and an immutable outbox, with foreground retry. React is a PWA with its own account-scoped offline mechanisms. | ODK's documented workflows inform expected behavior; ODK Collect is not a recommended second CMRG enumerator app. | Phone restart/force-stop, airplane mode, account/assignment revocation, key recovery, retry/duplicate handling, Web limitations, and live authenticated API acceptance. |
| Assignments, project permissions, and review | CMRG owns projects, enumerator assignments/targets/statuses, submission checks, review states, and audit records. | ODK/Kobo/Survey Solutions role models can inform test cases. | Preserve CMRG identity/tenant/assignment controls; verify cross-tenant and paused/completed assignment rejection with staging accounts. |
| GPS, field status, and Situation Room | CMRG has foreground GPS, location history/sync APIs, project boundaries, and a React supervisor Situation Room. | ODK/Kobo/Survey Solutions can be device and questionnaire behavior references. | Actual GPS accuracy/permission, offline location recovery, phone behavior, sync to the correct supervisor view, stale state, and privacy/retention. A GPS fix is not proof of presence. |
| Photo, audio, video, and attachments | Backend media storage and upload APIs exist. Flutter source supports native photo and audio capture with an encrypted media outbox for supported assigned-questionnaire cases, and React supervisors can review uploaded media. Video/file parity, media-inside-repeat support, and physical-device recovery are incomplete or unverified. | ODK Collect/KoboCollect provide mature Android capture behavior; their server workflows are not CMRG media integrations. | Test consent, codecs, pause/resume, uploads interrupted at each stage, hashes/receipts, authorization, encrypted local media recovery, storage limits, and supervisor playback. |
| Data management, exports, analytics | CMRG has submission review, CSV/XLSX/JSON/GeoJSON/XML exports, reporting, and a Situation Room. | OData/API patterns provide design references. | Reconcile real synthetic test submissions and media through review/export; performance, advanced cross-tabulation, and scale remain separate tests. |
| Security and operations | CMRG authentication, role checks, audit, PostgreSQL Compose, and encrypted backup code exist. Staging PostgreSQL, actual restore, external security review, production monitoring, and hosting are not verified. | PostgreSQL, pgAdmin, Grafana OSS, Uptime Kuma, and S3-compatible object stores are available. | Execute PostgreSQL staging and real restore; prove retention and off-site recovery; define alert ownership and workload/SLOs before adding services. |

The detailed feature inventory remains in [SURVEYCTO_FEATURE_REUSE_MATRIX.md](./SURVEYCTO_FEATURE_REUSE_MATRIX.md). It distinguishes implementation from acceptance evidence.

## Recommended target architecture

```text
CMRG React management console and Situation Room
                    |
CMRG Flutter client (preserve native encrypted offline workflow)
                    |
       CMRG FastAPI: identity, policy, projects,
       assignments, forms, submissions, media, review
                    |
       CMRG PostgreSQL + current media/backup storage
```

ODK/Kobo/Survey Solutions should remain documented interoperability references during evaluation. If ODK proves necessary, the preferred long-term boundary is an additive, assignment-aware adapter in the CMRG API using ODK's documented OpenRosa/XForms protocols, with normalized submissions written once to CMRG. The existing external-Central proxy is not that adapter. No alternative platform is planned for routine experimentation; a runtime deployment would require a concrete unresolved requirement, separate approval, safe infrastructure inventory, synthetic data, and an isolated rollback plan. Do not dual-write or create a hidden production source of truth.

Do not fork/rebrand ODK Collect or replace Flutter before a separate-app UX, maintenance, branding, licensing, and platform decision. Do not adopt an archived browser engine as a production form runtime without a funded maintenance and security plan.

### Infrastructure selection

- **PostgreSQL/pgAdmin:** keep existing PostgreSQL and migrations; pgAdmin is an optional administrator workstation tool, not required in the running product. PostgreSQL staging and restoration still need actual execution.
- **Object storage:** current Compose uses Docker named volumes for uploads/backups. Defer S3 until off-host backup, growth, lifecycle, and disaster-recovery requirements are quantified. SeaweedFS is an active Apache-2.0 candidate; MinIO's repository is AGPL-3.0 and reported archived in this review. Any S3-compatible service still needs encryption, access policy, versioning/retention, monitoring, and tested restore.
- **Grafana OSS:** AGPL-3.0 and active. Add only when metrics, SLOs, alert thresholds, storage, and an on-call owner exist; Grafana alone is not a complete telemetry stack.
- **Uptime Kuma:** MIT and active. Optional external availability probes; it should not share the sole host/failure domain with the service it monitors. It does not replace logs, metrics, or incident response.
- **Costs:** no current CMRG hosting or maintenance budget can be verified. Self-hosted software may have no subscription while still incurring compute, network, domain/TLS, backup storage, paid support if needed, staff time, and incident-response costs. Estimate only after staging and a representative load model.

## Safe proof-of-concept plan

No platform installation, deployment, duplicate client, or frontend migration is part of this proposal. Once prerequisites are cleared, proceed in this order:

1. **Protect and baseline.** Keep SurveyCTO available. Use a disposable isolated staging database, never production. First establish actual PostgreSQL connectivity and a verified restore procedure. Inventory any existing Docker containers/volumes before starting a Compose project.
2. **Get real test instruments.** CMRG supplies approved representative XLS/XLSX forms and an expected-answer/feature list. Use synthetic respondent data. Hash and version each file; do not invent substitute forms.
3. **Run current CMRG baseline.** On the exact forms, record which types, expressions, languages, repeats, media, GPS, and constraints the existing Flutter renderer accepts. Unsupported constructs must be reported and block assignment, not silently degraded.
4. **Review ODK compatibility.** Convert using a pinned `pyxform` and compare the resulting constructs with official ODK/XForms documentation. Do not install ODK Collect or Central for routine experimentation. If documentation reveals a concrete unresolved requirement that needs a runtime comparison, document the purpose, isolation, data, and rollback first and obtain separate CMRG approval.
5. **Test a CMRG adapter only if needed.** In an isolated branch/database, expose only the authenticated enumerator's assigned form/version; map stable CMRG IDs; enforce assignment, tenant, status and version checks; upload media with receipts/hashes; normalize and validate submissions through existing CMRG code; verify idempotency, review, exports, audit and Situation Room delivery. Do not expose Central admin credentials to clients.
6. **Cross-platform acceptance.** Keep React as the current web baseline. Test the existing Flutter Web manager/online flows against the same role/task inventory without implementing a parallel dashboard. Test target browsers and responsive/accessibility requirements; test Android phones/tablets and iPhone/iPad on physical devices. Do not claim Windows/macOS/Linux native Flutter support without desktop builds and workflow tests. Use [CROSS_PLATFORM_COMPATIBILITY_MATRIX.md](./CROSS_PLATFORM_COMPATIBILITY_MATRIX.md) as the evidence register.
7. **Field acceptance.** On at least two representative Android devices, disconnect network, download an assigned form, complete/save/interrupt/resume an interview with actual GPS/media permissions, reconnect, and confirm the same submission and attachments appear to the correct supervisor in the CMRG Situation Room. Record failures, timestamps, hashes, accuracy, device/app/OS and expected versus actual outputs.
8. **Decision gate.** Continue with the smallest option meeting required forms and field acceptance. If CMRG Flutter passes, do not replace it. If not, compare the cost/risk of a narrowly scoped adapter or an explicitly approved separate Android collection app. Do not cancel SurveyCTO until CMRG leadership accepts a complete independent pilot, production operations, security/privacy, backup/restore, rollback, and support evidence. Consider React-to-Flutter-Web consolidation only after feature parity, cross-browser accessibility/performance, measured total-cost benefit, explicit approval, and a reversible migration plan.

### PoC pass/fail criteria

- Every required form construct is either demonstrated with matching output or explicitly listed as unsupported and excluded by the instrument owner.
- An assigned enumerator cannot download or submit another user's/project's form; paused/completed assignments are denied server-side.
- Offline save/restart/resume loses no answer or media; retries produce one accepted submission and durable receipt, with no silent success fallback.
- Correct form version, enumerator, assignment, project, GPS metadata, media hashes, review status, audit event, and export row reconcile in CMRG.
- A supervisor sees the real synthetic test record in the correct Situation Room workspace and can review it; unauthorized workspaces cannot access it.
- PostgreSQL backup and restoration are executed against disposable databases and checked for data/media reconciliation.
- Browser/device, load, privacy, security, legal/licence, and operating ownership are documented. Passing source tests alone does not pass the field acceptance gate.

## Findings and blockers

| Status | Verified result / blocker |
|---|---|
| **Verified source evidence** | Existing CMRG React/FastAPI/PostgreSQL/Flutter modules are retained; native Flutter encrypted offline stores/outbox include supported photo/audio media; the ODK proxy is admin-only and targets external Central; XLSForm importer is structural and now fails explicitly on unsupported XLSForm question types. |
| **Documentation and licence research** | ODK is the leading interoperability candidate; Kobo and Survey Solutions are viable separate systems but introduce greater licensing/stack/data-model concerns. Official sources and exact links are listed below. |
| **Implemented in this increment** | Unknown XLSForm question types in a `survey` sheet now produce a clear parser error instead of importing as text. Targeted backend tests: **5 passed** (`backend/tests/test_xlsform.py`). No new dependency was installed. |
| **Prepared, not executed** | This architecture proposal and a revised PoC plan. No ODK/Kobo/Survey Solutions container or service has been installed or deployed. |
| **Blocked by infrastructure/operator safety** | Docker Desktop is not running. Existing Docker data could not be enumerated while the daemon was down; do not start a Compose project until the operator confirms the Docker instance can be safely inspected and used. PostgreSQL staging, authenticated connectivity, actual backup/restore, and frontend-to-staging API acceptance are not proven. |
| **Requires CMRG inputs/devices** | Approved representative CMRG forms, synthetic test identities, at least two Android devices, and an authorized supervisor are needed for meaningful form and field tests. iOS acceptance additionally needs macOS/Xcode and Apple devices. |
| **Requires CMRG governance** | Legal review for Survey Solutions or any copyleft deployment; approval of data residency, respondent privacy/retention/consent, and any hosted platform; hosting, security, support, and on-call ownership. No production authorization is inferred. |

## Official sources

### ODK

- [ODK Central installation and self-hosting](https://docs.getodk.org/central-install/)
- [ODK Cloud pricing](https://getodk.org/#pricing)
- [ODK Central API](https://docs.getodk.org/central-api/)
- [OpenRosa endpoints](https://docs.getodk.org/central-api-openrosa-endpoints/)
- [ODK Collect overview](https://docs.getodk.org/collect-intro/)
- [ODK question types](https://docs.getodk.org/form-question-types/)
- [ODK Central source licence](https://github.com/getodk/central/blob/master/LICENSE.md)
- [ODK Collect source licence](https://github.com/getodk/collect/blob/master/LICENSE.md)

### KoboToolbox

- [Self-host installer](https://github.com/kobotoolbox/kobo-install)
- [KoboCollect setup](https://support.kobotoolbox.org/kobocollect_on_android_latest.html)
- [KoboCollect offline data collection](https://support.kobotoolbox.org/data_collection_kobocollect.html)
- [XLSForm support](https://support.kobotoolbox.org/edit_forms_excel.html)
- [API v2 overview](https://support.kobotoolbox.org/api.html)
- [Project permissions](https://support.kobotoolbox.org/managing_permissions.html)
- [Media collection](https://support.kobotoolbox.org/photo_audio_video_file.html)
- [Hosted data storage and regions](https://support.kobotoolbox.org/data_storage.html)
- [Account plans and usage](https://support.kobotoolbox.org/account_settings.html)
- [KPI source licence](https://github.com/kobotoolbox/kpi/blob/main/LICENSE)

### Survey Solutions

- [Project home](https://mysurvey.solutions/en/)
- [World Bank Community License Agreement](https://github.com/surveysolutions/surveysolutions/blob/master/LICENSE.md)
- [Self-host/server setup](https://docs.mysurvey.solutions/headquarters/config/server-setup/)
- [Docker deployment](https://docs.mysurvey.solutions/headquarters/config/docker/)
- [Server requirements](https://docs.mysurvey.solutions/faq/server-requirements/)
- [REST and GraphQL API](https://docs.mysurvey.solutions/headquarters/api/survey-solutions-api/)
- [ODK/XLSForm migration mapping](https://docs.mysurvey.solutions/questionnaire-designer/migrating/odk/)
- [Interviewer offline synchronization](https://docs.mysurvey.solutions/interviewer/app/synchronization/)
- [Question types](https://docs.mysurvey.solutions/interviewer/app/answering-all-question-types/)

### Infrastructure

- [PostgreSQL licence](https://www.postgresql.org/about/licence/)
- [pgAdmin source licence](https://github.com/pgadmin-org/pgadmin4/blob/master/LICENSE)
- [Grafana source licence](https://github.com/grafana/grafana/blob/main/LICENSE)
- [Uptime Kuma source licence](https://github.com/louislam/uptime-kuma/blob/master/LICENSE)
- [SeaweedFS source and licence](https://github.com/seaweedfs/seaweedfs)
- [MinIO source repository](https://github.com/minio/minio)
