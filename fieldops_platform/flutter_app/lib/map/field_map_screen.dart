import 'dart:async';
import 'dart:math';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart'
    show kIsWeb, defaultTargetPlatform, TargetPlatform;
import 'package:material_ui/material_ui.dart';
import 'package:geolocator/geolocator.dart';
import 'package:maplibre_gl/maplibre_gl.dart' as maplibre;

import '../data/cmrg_api.dart';
import '../data/location_sync_service.dart';
import '../data/location_tracking.dart';
import '../data/models.dart';
import 'offline_map_policy.dart';

class FieldMapScreen extends StatefulWidget {
  const FieldMapScreen({
    super.key,
    required this.api,
    required this.user,
    required this.assignments,
    this.locationHistoryStore,
  });

  final CmrgApi api;
  final UserProfile user;
  final List<Assignment> assignments;
  final LocationHistoryStore? locationHistoryStore;

  @override
  State<FieldMapScreen> createState() => _FieldMapScreenState();
}

class _FieldMapScreenState extends State<FieldMapScreen>
    with WidgetsBindingObserver {
  static const String _configuredStyleUrl = String.fromEnvironment(
    'CMRG_MAP_STYLE_URL',
  );
  static const bool _customProviderLicensed = bool.fromEnvironment(
    'CMRG_CUSTOM_MAP_OFFLINE_LICENSED',
  );
  static const String _userAgent = 'CMRG-Data-Collect/1.0';
  static const String _boundarySourceId = 'cmrg-assigned-boundaries';
  static const String _boundaryFillLayerId = 'cmrg-assigned-boundaries-fill';
  static const String _boundaryLineLayerId = 'cmrg-assigned-boundaries-line';

  final TextEditingController _areaNameController = TextEditingController(
    text: 'Field area',
  );
  final Map<int, maplibre.OfflineRegionStatus> _regionStatuses = {};
  final Random _random = Random.secure();
  maplibre.MapLibreMapController? _mapController;
  maplibre.Circle? _positionMarker;
  Position? _currentPosition;
  StreamSubscription<Position>? _positionSubscription;
  StreamSubscription<List<ConnectivityResult>>? _connectivitySubscription;
  String? _setupError;
  String? _locationMessage;
  String? _trackingMessage;
  String? _boundaryMessage;
  String? _downloadMessage;
  bool _downloadMessageIsError = false;
  bool _trackingEnabled = false;
  bool _sharingRequested = false;
  bool _online = true;
  bool _boundaryLayersAdded = false;
  int _pendingLocationCount = 0;
  Map<String, dynamic> _assignedBoundaryGeoJson = const {
    'type': 'FeatureCollection',
    'features': <dynamic>[],
  };
  String? _activeDownloadName;
  double _downloadProgress = 0;
  int _downloadBytes = 0;
  int? _activeRegionId;
  bool _mapReady = false;
  bool _locating = false;
  bool _isDownloading = false;
  bool _downloadPaused = false;
  bool _styleLoaded = false;
  Timer? _statusTimer;

  LocationSyncService? get _locationSyncService {
    final store = widget.locationHistoryStore;
    return store == null
        ? null
        : LocationSyncService(api: widget.api, store: store);
  }

  bool get _offlineMapProviderAllowsDownloads =>
      offlineMapProviderAllowsDownloads(
        usingDefaultProvider: _configuredStyleUrl.isEmpty,
        customProviderLicensed: _customProviderLicensed,
      );

  bool get _mapLibreSupported =>
      kIsWeb ||
      defaultTargetPlatform == TargetPlatform.android ||
      defaultTargetPlatform == TargetPlatform.iOS;

  String? get _styleUrl {
    if (_configuredStyleUrl.isNotEmpty) return _configuredStyleUrl;
    if (kIsWeb) return null;
    return maplibre.MapLibreStyles.openfreemapLiberty;
  }

  List<maplibre.OfflineRegion> _regions = [];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _trackingEnabled = widget.user.trackingEnabled;
    if (widget.user.role == 'enumerator') {
      unawaited(_refreshPendingLocationCount());
      unawaited(_checkInitialConnectivity());
      _connectivitySubscription = Connectivity().onConnectivityChanged.listen(
        _onConnectivityChanged,
        onError: (Object error) {
          if (mounted) {
            setState(
              () =>
                  _trackingMessage = 'Connectivity status unavailable: $error',
            );
          }
        },
      );
    }
    unawaited(_prepareMap());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_positionSubscription?.cancel());
    unawaited(_connectivitySubscription?.cancel());
    _statusTimer?.cancel();
    _areaNameController.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      if (_sharingRequested) _startPositionStream();
      unawaited(_syncPendingLocations());
    } else if (!kIsWeb) {
      // Native position streams remain active in the background only when the
      // platform permission and foreground/background declaration permit it.
      // Android uses Geolocator's foreground-service notification; iOS requires
      // Always permission and UIBackgroundModes=location.
    }
  }

  Future<void> _prepareMap() async {
    if (!_mapLibreSupported) {
      setState(() {
        _setupError =
            'Interactive maps are not supported on this desktop platform. '
            'GPS sharing is available where the operating system provides '
            'location access.';
      });
      return;
    }
    if (_styleUrl == null) {
      setState(() {
        _setupError =
            'Configure CMRG_MAP_STYLE_URL with a CMRG-hosted or contracted '
            'map style to use maps on Web. Offline downloads are available '
            'only in the Android and iOS apps.';
      });
      return;
    }

    try {
      if (!kIsWeb) {
        await maplibre.setHttpHeaders({'User-Agent': _userAgent});
        await maplibre.setOfflineTileCountLimit(offlineMapMaximumTiles);
        await maplibre.setOfflineMaxConcurrentRequests(
          maxRequests: offlineMapMaximumConcurrentRequests,
          maxRequestsPerHost: offlineMapMaximumConcurrentRequests,
        );
      }
      if (!mounted) return;
      setState(() => _mapReady = true);
      if (!kIsWeb) await _refreshOfflineRegions();
    } catch (error) {
      if (!mounted) return;
      setState(() => _setupError = 'Map setup failed: $error');
    }
  }

  Future<void> _refreshOfflineRegions() async {
    try {
      final regions = await maplibre.getListOfRegions();
      final statuses = <int, maplibre.OfflineRegionStatus>{};
      for (final region in regions) {
        statuses[region.id] = await maplibre.getOfflineRegionStatus(region.id);
      }
      if (!mounted) return;
      setState(() {
        _regions = regions;
        _regionStatuses
          ..clear()
          ..addAll(statuses);
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _downloadMessage = 'Could not check saved map areas: $error';
        _downloadMessageIsError = true;
      });
    }
  }

  void _onMapCreated(maplibre.MapLibreMapController controller) {
    _mapController = controller;
  }

  Future<void> _onStyleLoaded() async {
    _styleLoaded = true;
    _boundaryLayersAdded = false;
    final position = _currentPosition;
    if (position != null) await _showPosition(position);
    await _loadAssignedBoundaries();
  }

  Future<void> _locateMe() async {
    if (_locating) return;
    setState(() {
      _locating = true;
      _locationMessage = null;
    });

    try {
      await _ensureLocationPermission();
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 20),
        ),
      );
      if (!mounted) return;
      setState(() {
        _currentPosition = position;
        _locationMessage = position.accuracy > 100
            ? 'GPS accuracy is ±${position.accuracy.toStringAsFixed(0)} m; '
                  'this fix may be too imprecise for field decisions.'
            : 'GPS accuracy ±${position.accuracy.toStringAsFixed(0)} m · '
                  '${position.timestamp.toUtc().toIso8601String()}';
      });
      await _showPosition(position);
    } catch (error) {
      if (!mounted) return;
      setState(() => _locationMessage = error.toString());
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  Future<void> _ensureLocationPermission() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      throw StateError('Turn on location services to get a GPS fix.');
    }
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied) {
      throw StateError('Location permission was denied.');
    }
    if (permission == LocationPermission.deniedForever) {
      throw StateError(
        'Location permission is blocked. Enable it in system settings.',
      );
    }
    if (!kIsWeb &&
        permission == LocationPermission.whileInUse &&
        (defaultTargetPlatform == TargetPlatform.android ||
            defaultTargetPlatform == TargetPlatform.iOS)) {
      if (!mounted) return;
      final alwaysConfirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Background location?'),
          content: const Text(
            'CMRG may continue foreground/background location updates while '
            'field tracking is enabled. Android may require location permission '
            'set to "Allow all the time". iOS requires "Always Allow". '
            'If you do not enable Always, tracking pauses when the app is in '
            'the background. This is separate from interview GPS consent.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Use foreground only'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Open permission settings'),
            ),
          ],
        ),
      );
      if (alwaysConfirmed == true) {
        await Geolocator.openAppSettings();
      }
    }
  }

  Future<void> _startSharing() async {
    if (widget.user.role != 'enumerator' || _sharingRequested) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Share foreground location?'),
        content: const Text(
          'While sharing is enabled, CMRG records your GPS position for field '
          'supervision. Points are encrypted on this device when offline and '
          'synchronize when connectivity returns. Android may keep a foreground '
          'notification and continue during brief background periods with Always '
          'permission; iOS requires Always permission and OS background location '
          'support. App-killed delivery and continuous 24/7 tracking are not '
          'guaranteed and are not enabled in Web.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Not now'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Continue'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await _ensureLocationPermission();
      final enabled = await widget.api.updateTrackingPreference(true);
      if (!enabled) {
        throw const ApiException('The server did not enable location sharing.');
      }
      if (!mounted) return;
      setState(() {
        _trackingEnabled = true;
        _sharingRequested = true;
        _trackingMessage = 'Location sharing requested. Native background delivery is OS-permission dependent.';
      });
      _startPositionStream();
      final initialFix = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 20),
        ),
      );
      await _recordLocation(initialFix);
      await _syncPendingLocations();
    } catch (error) {
      if (!mounted) return;
      setState(
        () => _trackingMessage = 'Could not start location sharing: $error',
      );
    }
  }

  Future<void> _pauseSharing() async {
    unawaited(_positionSubscription?.cancel());
    _positionSubscription = null;
    try {
      final enabled = await widget.api.updateTrackingPreference(false);
      if (!mounted) return;
      setState(() {
        _trackingEnabled = enabled;
        _sharingRequested = false;
        _trackingMessage = enabled
            ? 'The server kept location sharing enabled.'
            : 'Location sharing paused. Pending history is retained securely.';
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _sharingRequested = false;
        _trackingMessage =
            'Sharing stopped on this device, but server pause failed: $error';
      });
    }
  }

  void _startPositionStream() {
    if (!_sharingRequested || _positionSubscription != null || !mounted) return;
    final LocationSettings settings;
    if (kIsWeb) {
      settings = const LocationSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 25,
      );
    } else if (defaultTargetPlatform == TargetPlatform.android) {
      settings = AndroidSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 25,
        intervalDuration: const Duration(seconds: 15),
        foregroundNotificationConfig: const ForegroundNotificationConfig(
          notificationTitle: 'CMRG location sharing',
          notificationText:
              'Field tracking is active for authorized CMRG supervision.',
          notificationChannelName: 'CMRG field location',
          setOngoing: true,
        ),
      );
    } else if (defaultTargetPlatform == TargetPlatform.iOS) {
      settings = AppleSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 25,
        activityType: ActivityType.automotiveNavigation,
        pauseLocationUpdatesAutomatically: false,
        showBackgroundLocationIndicator: true,
        allowBackgroundLocationUpdates: true,
      );
    } else {
      settings = const LocationSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 25,
      );
    }
    _positionSubscription =
        Geolocator.getPositionStream(locationSettings: settings).listen(
          (position) => unawaited(_recordLocation(position)),
          onError: (Object error) {
            if (mounted) {
              setState(() => _trackingMessage = 'GPS tracking stopped: $error');
            }
          },
        );
  }

  String _newLocationId() {
    final bytes = List<int>.generate(16, (_) => _random.nextInt(256));
    final id = bytes
        .map((value) => value.toRadixString(16).padLeft(2, '0'))
        .join();
    return 'loc-$id';
  }

  Future<void> _recordLocation(Position position) async {
    final activeAssignments = widget.assignments.where(
      (item) => item.status == 'active',
    );
    final assignment = activeAssignments.isEmpty
        ? null
        : activeAssignments.first;
    final sample = LocationSample(
      userId: widget.user.id,
      clientId: _newLocationId(),
      latitude: position.latitude,
      longitude: position.longitude,
      accuracy: position.accuracy,
      capturedAt: position.timestamp,
      assignmentId: assignment?.id,
    );
    try {
      final syncService = _locationSyncService;
      if (syncService != null) {
        await syncService.captureLive(sample);
        await _refreshPendingLocationCount();
      } else {
        await widget.api.sendLiveLocation(sample);
      }
      if (!mounted) return;
      setState(() {
        _currentPosition = position;
        _locationMessage = position.accuracy > 100
            ? 'Weak GPS fix: ±${position.accuracy.toStringAsFixed(0)} m · '
                  '${position.timestamp.toUtc().toIso8601String()}'
            : 'GPS ±${position.accuracy.toStringAsFixed(0)} m · '
                  '${position.timestamp.toUtc().toIso8601String()}';
        _trackingMessage = _online
            ? 'Location synchronized.'
            : 'Offline: encrypted location history is queued.';
      });
      await _showPosition(position);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _trackingMessage = _locationSyncService == null
            ? 'Location could not be sent; this platform has no durable GPS queue: $error'
            : 'Location saved for retry: $error';
      });
      await _refreshPendingLocationCount();
    }
  }

  Future<void> _refreshPendingLocationCount() async {
    final store = widget.locationHistoryStore;
    if (store == null || widget.user.role != 'enumerator') return;
    try {
      final count = await store.pendingCount(widget.user.id);
      if (mounted) setState(() => _pendingLocationCount = count);
    } catch (error) {
      if (mounted) {
        setState(
          () =>
              _trackingMessage = 'Could not read encrypted GPS history: $error',
        );
      }
    }
  }

  void _onConnectivityChanged(List<ConnectivityResult> results) {
    final online = results.any((result) => result != ConnectivityResult.none);
    if (!mounted) return;
    setState(() => _online = online);
    if (online && _trackingEnabled) unawaited(_syncPendingLocations());
  }

  Future<void> _checkInitialConnectivity() async {
    try {
      final results = await Connectivity().checkConnectivity();
      final online = results.any((result) => result != ConnectivityResult.none);
      if (!mounted) return;
      setState(() => _online = online);
      if (online && _trackingEnabled) unawaited(_syncPendingLocations());
    } catch (error) {
      if (mounted) {
        setState(
          () => _trackingMessage = 'Connectivity status unavailable: $error',
        );
      }
    }
  }

  Future<void> _syncPendingLocations() async {
    final syncService = _locationSyncService;
    if (syncService == null ||
        !_trackingEnabled ||
        !_online ||
        widget.user.role != 'enumerator') {
      return;
    }
    try {
      final report = await syncService.syncPending(widget.user.id);
      if (!mounted) return;
      setState(() {
        _pendingLocationCount = report.remaining;
        if (report.accepted + report.duplicates > 0) {
          _trackingMessage =
              'GPS history synchronized: ${report.accepted} new, '
              '${report.duplicates} already received.';
        }
      });
    } catch (error) {
      await syncService.recordSyncFailure(widget.user.id, error.toString());
      await _refreshPendingLocationCount();
      if (mounted) {
        setState(
          () => _trackingMessage = 'GPS history sync will retry: $error',
        );
      }
    }
  }

  Future<void> _loadAssignedBoundaries() async {
    final controller = _mapController;
    if (!_styleLoaded || controller == null) return;
    try {
      final projectIds = widget.assignments
          .where((assignment) => assignment.status == 'active')
          .map((assignment) => assignment.projectId)
          .toSet();
      final features = <dynamic>[];
      for (final projectId in projectIds) {
        final boundary = await widget.api.projectBoundary(projectId);
        final geojson = boundary['geojson'];
        if (geojson is! Map<String, dynamic>) continue;
        final items = geojson['features'];
        if (items is! List) continue;
        for (final item in items) {
          if (item is Map<String, dynamic>) {
            features.add({
              ...item,
              'properties': {
                if (item['properties'] is Map<String, dynamic>)
                  ...(item['properties'] as Map<String, dynamic>),
                'project_id': projectId,
                'boundary_enforced': boundary['enforced'] == true,
              },
            });
          }
        }
      }
      _assignedBoundaryGeoJson = {
        'type': 'FeatureCollection',
        'features': features,
      };
      final enforcedCount = features
          .where(
            (feature) =>
                feature is Map<String, dynamic> &&
                (feature['properties']
                        as Map<String, dynamic>)['boundary_enforced'] ==
                    true,
          )
          .length;
      if (mounted) {
        setState(() {
          _boundaryMessage = features.isEmpty
              ? 'No GeoJSON boundary is assigned to an active project.'
              : '${projectIds.length} active project boundary set(s); '
                    '$enforcedCount polygon feature(s) are enforced on submissions.';
        });
      }
      if (!_boundaryLayersAdded) {
        await controller.addGeoJsonSource(
          _boundarySourceId,
          _assignedBoundaryGeoJson,
        );
        await controller.addFillLayer(
          _boundarySourceId,
          _boundaryFillLayerId,
          const maplibre.FillLayerProperties(
            fillColor: '#1565C0',
            fillOpacity: 0.16,
          ),
        );
        await controller.addLineLayer(
          _boundarySourceId,
          _boundaryLineLayerId,
          const maplibre.LineLayerProperties(
            lineColor: '#1565C0',
            lineWidth: 2,
          ),
        );
        _boundaryLayersAdded = true;
      } else {
        await controller.setGeoJsonSource(
          _boundarySourceId,
          _assignedBoundaryGeoJson,
        );
      }
    } catch (error) {
      if (mounted) {
        setState(
          () => _boundaryMessage =
              'Could not load assigned project boundary: $error',
        );
      }
    }
  }

  Future<void> _showPosition(Position position) async {
    final controller = _mapController;
    if (controller == null || !_styleLoaded) return;
    try {
      final point = maplibre.LatLng(position.latitude, position.longitude);
      await controller.animateCamera(
        maplibre.CameraUpdate.newLatLngZoom(point, 15),
      );
      final previous = _positionMarker;
      if (previous != null) await controller.removeCircle(previous);
      _positionMarker = await controller.addCircle(
        maplibre.CircleOptions(
          geometry: point,
          circleRadius: 9,
          circleColor: '#1565C0',
          circleStrokeColor: '#FFFFFF',
          circleStrokeWidth: 3,
        ),
      );
    } catch (error) {
      if (!mounted) return;
      setState(() => _locationMessage = 'Could not display GPS fix: $error');
    }
  }

  Future<void> _downloadVisibleArea() async {
    final controller = _mapController;
    final styleUrl = _styleUrl;
    final name = _areaNameController.text.trim();
    if (kIsWeb || controller == null || styleUrl == null) return;
    if (!_offlineMapProviderAllowsDownloads) {
      setState(() {
        _downloadMessage =
            'Offline downloads are disabled for this custom map provider. '
            'Enable CMRG_CUSTOM_MAP_OFFLINE_LICENSED only after confirming '
            'the provider terms allow offline use.';
        _downloadMessageIsError = true;
      });
      return;
    }
    if (name.isEmpty) {
      setState(() {
        _downloadMessage = 'Enter a name for this map area.';
        _downloadMessageIsError = true;
      });
      return;
    }
    if (_isDownloading || _activeRegionId != null) return;

    setState(() {
      _isDownloading = true;
      _downloadPaused = false;
      _activeRegionId = null;
      _activeDownloadName = name;
      _downloadProgress = 0;
      _downloadBytes = 0;
      _downloadMessage = null;
      _downloadMessageIsError = false;
    });

    var regionId = 0;
    var exceededSizeLimit = false;
    var terminalEventReceived = false;
    String? terminalError;
    String? sizeLimitCleanupError;

    Future<void> removeOversizedRegion() async {
      if (regionId == 0 || sizeLimitCleanupError != null) return;
      try {
        await maplibre.deleteOfflineRegion(regionId);
        await maplibre.clearAmbientCache();
      } catch (error) {
        sizeLimitCleanupError = error.toString();
      }
    }

    Future<void> finish(String? error) async {
      if (terminalEventReceived) return;
      terminalEventReceived = true;
      _statusTimer?.cancel();
      if (exceededSizeLimit) {
        if (regionId == 0) {
          sizeLimitCleanupError =
              'MapLibre did not return the region ID needed to verify cleanup.';
        } else {
          await removeOversizedRegion();
        }
      }
      if (!mounted) return;
      setState(() {
        _isDownloading = false;
        _downloadPaused = false;
        _activeRegionId = null;
        _downloadMessage = sizeLimitCleanupError != null
            ? 'The 50 MB limit was exceeded, but the incomplete region could '
                  'not be removed: $sizeLimitCleanupError'
            : exceededSizeLimit
            ? 'The map area exceeded 50 MB and was removed. Zoom in or '
                  'choose a smaller area.'
            : error == null
            ? 'Map area "$name" is ready. Verify it is complete before '
                  'travelling; iOS may evict cached map data under storage '
                  'pressure.'
            : 'Map download did not complete: $error';
        _downloadMessageIsError = exceededSizeLimit || error != null;
      });
      await _refreshOfflineRegions();
    }

    try {
      final bounds = await controller.getVisibleRegion();
      final region = await maplibre.downloadOfflineRegion(
        maplibre.OfflineRegionDefinition(
          bounds: bounds,
          mapStyleUrl: styleUrl,
          minZoom: 10,
          maxZoom: 14,
        ),
        metadata: offlineMapDownloadMetadata(
          name: name,
          styleUrl: styleUrl,
          startedAt: DateTime.now(),
          projectIds: widget.assignments
              .map((assignment) => assignment.projectId)
              .toList(growable: false),
          assignmentIds: widget.assignments
              .map((assignment) => assignment.id)
              .toList(growable: false),
          enumeratorId: widget.user.id,
        ),
        onEvent: (event) {
          if (event is maplibre.InProgress) {
            if (offlineMapDownloadExceedsSizeLimit(
              event.completedResourceSize,
            )) {
              exceededSizeLimit = true;
            }
            if (mounted) {
              setState(() {
                _downloadProgress = event.progress.clamp(0, 1);
                _downloadBytes = event.completedResourceSize;
              });
            }
          } else if (event is maplibre.Error) {
            terminalError =
                '${event.cause.code}: ${event.cause.message ?? 'unknown error'}';
            if (!exceededSizeLimit || regionId != 0) {
              unawaited(finish(terminalError));
            }
          } else if (event is maplibre.Success) {
            if (!exceededSizeLimit) unawaited(finish(null));
          }
        },
      );
      regionId = region.id;
      if (mounted) setState(() => _activeRegionId = region.id);
      if (exceededSizeLimit) {
        await removeOversizedRegion();
        if (!terminalEventReceived) {
          await finish(null);
        } else {
          await _refreshOfflineRegions();
        }
      } else if (terminalEventReceived) {
        if (mounted) {
          setState(() {
            _isDownloading = false;
            _activeRegionId = null;
          });
        }
        await _refreshOfflineRegions();
      } else {
        _startStatusPolling(region.id);
      }
    } catch (error) {
      if (!terminalEventReceived) {
        await finish(error.toString());
      }
    }
  }

  void _startStatusPolling(int regionId) {
    _statusTimer?.cancel();
    _statusTimer = Timer.periodic(const Duration(seconds: 3), (_) {
      unawaited(_pollRegionStatus(regionId));
    });
  }

  Future<void> _pollRegionStatus(int regionId) async {
    try {
      final status = await maplibre.getOfflineRegionStatus(regionId);
      if (!mounted) return;
      setState(() {
        _downloadProgress = status.downloadProgress.clamp(0, 1);
        _downloadBytes = status.completedResourceSize;
      });
      if (offlineMapDownloadExceedsSizeLimit(status.completedResourceSize)) {
        await maplibre.deleteOfflineRegion(regionId);
        _downloadMessage =
            'The map area exceeded 50 MB and was removed. Zoom in or '
            'choose a smaller area.';
        _downloadMessageIsError = true;
        _statusTimer?.cancel();
        await _finishPolling();
      } else if (status.isComplete) {
        _statusTimer?.cancel();
        _downloadMessage =
            'Map area is ready. Verify it is complete before travelling; '
            'iOS may evict cached map data under storage pressure.';
        _downloadMessageIsError = false;
        await _finishPolling();
      }
    } catch (error) {
      if (!mounted) return;
      _statusTimer?.cancel();
      setState(() {
        _isDownloading = false;
        _activeRegionId = null;
        _downloadMessage = 'Could not check map download progress: $error';
        _downloadMessageIsError = true;
      });
    }
  }

  Future<void> _finishPolling() async {
    if (!mounted) return;
    setState(() {
      _isDownloading = false;
      _downloadPaused = false;
      _activeRegionId = null;
    });
    await _refreshOfflineRegions();
  }

  Future<void> _pauseDownload() async {
    final id = _activeRegionId;
    if (id == null) return;
    try {
      await maplibre.pauseOfflineRegionDownload(id);
      _statusTimer?.cancel();
      if (!mounted) return;
      setState(() {
        _isDownloading = false;
        _downloadPaused = true;
        _downloadMessage = 'Download paused. Resume it before field use.';
        _downloadMessageIsError = false;
      });
      await _refreshOfflineRegions();
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _downloadMessage = 'Could not pause map download: $error';
        _downloadMessageIsError = true;
      });
    }
  }

  Future<void> _resumeDownload(maplibre.OfflineRegion region) async {
    try {
      await maplibre.resumeOfflineRegionDownload(region.id);
      if (!mounted) return;
      setState(() {
        _activeRegionId = region.id;
        _activeDownloadName = _regionName(region);
        _isDownloading = true;
        _downloadPaused = false;
        _downloadMessage = null;
        _downloadMessageIsError = false;
      });
      _startStatusPolling(region.id);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _downloadMessage = 'Could not resume map download: $error';
        _downloadMessageIsError = true;
      });
    }
  }

  Future<void> _deleteRegion(maplibre.OfflineRegion region) async {
    try {
      await maplibre.deleteOfflineRegion(region.id);
      await maplibre.clearAmbientCache();
      if (_activeRegionId == region.id) {
        _statusTimer?.cancel();
        if (mounted) {
          setState(() {
            _activeRegionId = null;
            _isDownloading = false;
            _downloadPaused = false;
          });
        }
      }
      await _refreshOfflineRegions();
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _downloadMessage = 'Could not remove map area: $error';
        _downloadMessageIsError = true;
      });
    }
  }

  String _regionName(maplibre.OfflineRegion region) {
    final name = region.metadata['name'];
    return name is String && name.isNotEmpty ? name : 'Saved map area';
  }

  String _regionStatus(maplibre.OfflineRegion region) {
    final status = _regionStatuses[region.id];
    final styleUrl = _styleUrl;
    final freshness = offlineMapFreshnessLabel(
      metadata: region.metadata,
      currentStyleFingerprint: styleUrl == null
          ? null
          : offlineMapStyleFingerprint(styleUrl),
    );
    if (status == null) return 'Status unavailable · $freshness';
    if (status.isComplete) {
      return 'Ready · ${formatMapBytes(status.completedResourceSize)} · '
          '$freshness';
    }
    return 'Incomplete · ${(status.downloadProgress * 100).toStringAsFixed(0)}% · '
        '$freshness';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final styleUrl = _styleUrl;
    return Scaffold(
      appBar: AppBar(title: const Text('Field map')),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: _mapReady && styleUrl != null
                  ? Stack(
                      children: [
                        maplibre.MapLibreMap(
                          styleString: styleUrl,
                          initialCameraPosition: const maplibre.CameraPosition(
                            target: maplibre.LatLng(0, 0),
                            zoom: 1.8,
                          ),
                          onMapCreated: _onMapCreated,
                          onStyleLoadedCallback: _onStyleLoaded,
                          attributionEnabled: true,
                          logoEnabled: true,
                        ),
                        Positioned(
                          right: 16,
                          top: 16,
                          child: FloatingActionButton.small(
                            heroTag: 'field-map-locate',
                            tooltip: 'Show my current GPS position',
                            onPressed: _locating ? null : _locateMe,
                            child: _locating
                                ? const SizedBox.square(
                                    dimension: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Icon(Icons.my_location),
                          ),
                        ),
                      ],
                    )
                  : Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: _setupError == null
                            ? const CircularProgressIndicator()
                            : Text(
                                _setupError!,
                                textAlign: TextAlign.center,
                                style: theme.textTheme.bodyLarge,
                              ),
                      ),
                    ),
            ),
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 280),
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (_locationMessage != null)
                      Text(_locationMessage!, style: theme.textTheme.bodySmall),
                    if (widget.user.role == 'enumerator') ...[
                      const Divider(height: 16),
                      Text(
                        _online ? 'Network: online' : 'Network: offline',
                        style: theme.textTheme.bodySmall,
                      ),
                      Text(
                        widget.locationHistoryStore == null
                            ? 'This platform does not provide durable offline GPS history.'
                            : 'Encrypted GPS history pending: $_pendingLocationCount',
                        style: theme.textTheme.bodySmall,
                      ),
                      if (_trackingMessage != null)
                        Text(
                          _trackingMessage!,
                          style: theme.textTheme.bodySmall,
                        ),
                      Row(
                        children: [
                          Expanded(
                            child: FilledButton.icon(
                              onPressed: _sharingRequested
                                  ? _pauseSharing
                                  : _startSharing,
                              icon: Icon(
                                _sharingRequested
                                    ? Icons.pause
                                    : Icons.location_on,
                              ),
                              label: Text(
                                _sharingRequested
                                    ? 'Pause location sharing'
                                    : 'Start location sharing',
                              ),
                            ),
                          ),
                          if (widget.locationHistoryStore != null) ...[
                            const SizedBox(width: 8),
                            IconButton(
                              tooltip: 'Synchronize queued GPS history',
                              onPressed: !_online || _pendingLocationCount == 0
                                  ? null
                                  : _syncPendingLocations,
                              icon: const Icon(Icons.sync),
                            ),
                          ],
                        ],
                      ),
                      const Text(
                        'Sharing uses foreground/background platform location streams '
                        'only while enabled, '
                        'with updates distance-filtered to about 25 m. '
                        'Android requires a persistent foreground disclosure; iOS '
                        'requires Always permission and background mode. App-killed '
                        'delivery is not guaranteed.',
                      ),
                    ],
                    if (_boundaryMessage != null)
                      Text(_boundaryMessage!, style: theme.textTheme.bodySmall),
                    if (!kIsWeb && _mapLibreSupported) ...[
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _areaNameController,
                              decoration: const InputDecoration(
                                labelText: 'Offline area name',
                                isDense: true,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          FilledButton.icon(
                            onPressed:
                                !_mapReady ||
                                    _isDownloading ||
                                    _activeRegionId != null ||
                                    !_offlineMapProviderAllowsDownloads
                                ? null
                                : _downloadVisibleArea,
                            icon: const Icon(Icons.download),
                            label: const Text('Download area'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Downloads are limited to 3,000 tiles, 50 MB and '
                        '4 concurrent requests. Pan and zoom before saving; '
                        'downloads cover the current map view at zoom levels 10–14.',
                        style: theme.textTheme.bodySmall,
                      ),
                      if (!_offlineMapProviderAllowsDownloads)
                        Text(
                          'Custom map provider downloads are blocked until its '
                          'offline licence is explicitly attested at build time.',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.error,
                          ),
                        ),
                      if (_isDownloading || _downloadPaused) ...[
                        const SizedBox(height: 8),
                        LinearProgressIndicator(
                          value: _downloadPaused ? _downloadProgress : null,
                        ),
                        Text(
                          '${_downloadPaused ? 'Paused' : 'Downloading'} '
                          '${_activeDownloadName ?? 'map area'} · '
                          '${(_downloadProgress * 100).toStringAsFixed(0)}% · '
                          '${formatMapBytes(_downloadBytes)}',
                          style: theme.textTheme.bodySmall,
                        ),
                        if (_isDownloading)
                          Align(
                            alignment: Alignment.centerRight,
                            child: TextButton.icon(
                              onPressed: _pauseDownload,
                              icon: const Icon(Icons.pause),
                              label: const Text('Pause'),
                            ),
                          ),
                      ],
                      if (_downloadMessage != null)
                        Text(
                          _downloadMessage!,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: _downloadMessageIsError
                                ? theme.colorScheme.error
                                : theme.colorScheme.primary,
                          ),
                        ),
                      if (_regions.isNotEmpty) ...[
                        const Divider(height: 16),
                        Text(
                          'Saved map areas',
                          style: theme.textTheme.titleSmall,
                        ),
                        for (final region in _regions)
                          ListTile(
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            title: Text(_regionName(region)),
                            subtitle: Text(_regionStatus(region)),
                            trailing: Wrap(
                              spacing: 0,
                              children: [
                                if (!(_regionStatuses[region.id]?.isComplete ??
                                    false))
                                  IconButton(
                                    tooltip: 'Resume map download',
                                    onPressed:
                                        _isDownloading ||
                                            (_activeRegionId != null &&
                                                _activeRegionId != region.id)
                                        ? null
                                        : () => _resumeDownload(region),
                                    icon: const Icon(Icons.play_arrow),
                                  ),
                                IconButton(
                                  tooltip: 'Delete saved map area',
                                  onPressed: () => _deleteRegion(region),
                                  icon: const Icon(Icons.delete_outline),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ] else
                      Text(
                        'Flutter Web maps are online-only. Offline map '
                        'downloads require the Android or iOS app.',
                        style: theme.textTheme.bodySmall,
                      ),
                    const SizedBox(height: 4),
                    Text(
                      'Map data attribution is provided by the map style. '
                      'Current GPS is requested only when you tap the location button.',
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
