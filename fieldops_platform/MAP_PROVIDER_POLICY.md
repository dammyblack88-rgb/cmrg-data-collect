# Map provider and offline-map policy

Reviewed: 20 November 2026

## Offline map/GPS acceptance record

The Flutter implementation now stores local region metadata with a UTC
download timestamp, style fingerprint, enumerator ID and de-duplicated project
and assignment IDs. GPS samples retain the authenticated enumerator account
and assignment ID; the FastAPI server resolves the assignment to the project
and rejects cross-account/cross-project assignment IDs.

Automated verification has passed for metadata, 50 MB bounds, style-change
warnings, encrypted queue close/reopen, duplicate client IDs, failed live
capture, batching, duplicate synchronization receipts and failed-sync retry
retention. It does not prove an actual regional package or physical-device
airplane-mode behavior.

## Current development configuration

The Flutter native field map defaults to OpenFreeMap Liberty:

`https://tiles.openfreemap.org/styles/liberty`

OpenFreeMap states that commercial use is allowed and permits each offline download up to 3,000 tiles or 50 MB, with no more than four parallel requests and a unique User-Agent identifying the application. The app applies both size limits, sets a stable `CMRG-Data-Collect/1.0` User-Agent, and keeps MapLibre attribution enabled. MapLibre automatically displays OpenFreeMap/OpenMapTiles/OpenStreetMap attribution.

OpenFreeMap's public service is provided as-is and has no SLA or availability guarantee. It may change or be discontinued. It is suitable for development and controlled evaluation, not a CMRG production availability commitment.

References:

- [OpenFreeMap usage and attribution](https://openfreemap.org/)
- [OpenFreeMap Terms of Service](https://openfreemap.org/tos/)
- [OpenFreeMap mobile quick start](https://openfreemap.org/quick_start/)

## React Situation Room

The existing React Leaflet map uses the standard interactive endpoint:

`https://tile.openstreetmap.org/{z}/{x}/{y}.png`

It provides visible OpenStreetMap contributor attribution and is used only for normal interactive viewport display. The app must not use this endpoint for offline-area downloads, prefetching, tile archives, or bulk requests. The OSM Foundation tile service is donation-funded, best-effort, and may block access without notice.

Reference: [OpenStreetMap Foundation Tile Usage Policy](https://operations.osmfoundation.org/policies/tiles/)

## Custom providers and production requirements

- Flutter custom map styles may render online when configured with `CMRG_MAP_STYLE_URL`.
- Offline downloads for a custom style are blocked by default. A build may set `--dart-define=CMRG_CUSTOM_MAP_OFFLINE_LICENSED=true` only after a named provider's current contract or licence has been reviewed and explicitly permits offline downloads. The flag is an operator attestation, not an automated legal check.
- Do not configure OSM's public raster tile endpoint as an offline provider.
- Before production, CMRG must select a contracted provider or CMRG-hosted tile service, approve coverage and attribution, confirm redistribution/storage rights, and document service capacity, retention, update, and support arrangements.
- MapLibre stores native offline regions locally. iOS may evict cached regions under storage pressure; the UI warns users to verify completeness before travel. No physical-device download/airplane-mode test has passed yet, so the current implementation does not guarantee durable offline map availability.

## Nigeria and regional offline packages

The current app downloads only the visible viewport from its configured style and enforces the OpenFreeMap per-download limits above. This is not a packaged Nigeria/state map solution. The React map's OSMF raster endpoint must never be used for tile scraping, prefetching, or bulk archives.

Geofabrik publishes regional `.osm.pbf` extracts, generally updated daily. These are source data, not ready-to-render offline map packages. A CMRG package still needs an approved conversion pipeline, regional boundaries, a MapLibre-compatible style and its sprite/font resources, attribution, package hashes/version/date, storage limits, and a signed-off update/rollback process. OSM-derived data is under ODbL; CMRG legal review must approve distribution, attribution, and any applicable share-alike obligations before creating or distributing Nigeria-wide, state, or survey-area packages. The availability of a particular Nigerian state extract must be verified rather than assumed.

[MapLibre Flutter v0.4.0](https://github.com/maplibre/flutter-maplibre/releases/tag/v0.4.0) is an evaluation candidate for newer offline data formats and native rendering. It is not a drop-in update to the currently used `maplibre_gl 0.28.0`: the v0.4.0 release changes native backends and APIs and raises/defines platform requirements (Android API 24, iOS 15, macOS 14.3). No migration, package build, or physical-device acceptance has been performed. PMTiles/MBTiles support must be proven with the exact style/assets and package on supported CMRG devices before replacing or extending the current map path.

Offline routing is separate from offline map display. GraphHopper and Valhalla require regional routing data/graphs and operational or device-side packaging decisions; neither is integrated. Do not present route/distance navigation as an offline feature until a licensed, versioned graph and device/service workflow pass acceptance.

Saved native map regions record a UTC download-start date and a SHA-256 fingerprint of the style URL without storing the URL itself. Missing metadata and a changed style fingerprint are marked for refresh. The fingerprint cannot detect changed tile data served from the same URL, so the UI explicitly states that data freshness is unverified.

References:

- [Geofabrik regional OSM downloads](https://www.geofabrik.de/data/download.html)
- [OpenStreetMap copyright and ODbL](https://www.openstreetmap.org/copyright)
- [PMTiles project and format](https://github.com/protomaps/PMTiles)
- [MapLibre Flutter v0.4.0 release and migration notes](https://github.com/maplibre/flutter-maplibre/releases/tag/v0.4.0)

