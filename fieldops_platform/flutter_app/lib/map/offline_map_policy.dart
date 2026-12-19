import 'dart:convert';

import 'package:crypto/crypto.dart';

const int offlineMapMaximumTiles = 3000;
const int offlineMapMaximumBytes = 50000000;
const int offlineMapMaximumConcurrentRequests = 4;

bool offlineMapProviderAllowsDownloads({
  required bool usingDefaultProvider,
  required bool customProviderLicensed,
}) => usingDefaultProvider || customProviderLicensed;

bool offlineMapDownloadExceedsSizeLimit(int completedBytes) =>
    completedBytes > offlineMapMaximumBytes;

String offlineMapStyleFingerprint(String styleUrl) =>
    sha256.convert(utf8.encode(styleUrl)).toString();

Map<String, Object?> offlineMapDownloadMetadata({
  required String name,
  required String styleUrl,
  required DateTime startedAt,
  List<int> projectIds = const [],
  List<int> assignmentIds = const [],
  int? enumeratorId,
}) {
  final metadata = <String, Object?>{
    'name': name,
    'download_started_at_utc': startedAt.toUtc().toIso8601String(),
    'style_fingerprint': offlineMapStyleFingerprint(styleUrl),
    'project_ids': <int>{...projectIds}.toList(growable: false),
    'assignment_ids': <int>{...assignmentIds}.toList(growable: false),
  };
  if (enumeratorId != null) {
    metadata['enumerator_id'] = enumeratorId;
  }
  return metadata;
}

String offlineMapFreshnessLabel({
  required Map<String, dynamic> metadata,
  required String? currentStyleFingerprint,
}) {
  if (currentStyleFingerprint == null) {
    return 'Current map source unavailable; refresh before field use.';
  }

  final storedFingerprint = metadata['style_fingerprint'];
  if (storedFingerprint is String &&
      storedFingerprint.isNotEmpty &&
      storedFingerprint != currentStyleFingerprint) {
    return 'Map style changed; refresh before field use.';
  }

  final startedAt = metadata['download_started_at_utc'];
  if (storedFingerprint is! String ||
      storedFingerprint.isEmpty ||
      startedAt is! String) {
    return 'Freshness unknown; refresh before field use.';
  }
  final parsedDate = DateTime.tryParse(startedAt);
  if (parsedDate == null) {
    return 'Freshness unknown; refresh before field use.';
  }

  final date = parsedDate.toUtc().toIso8601String().substring(0, 10);
  return 'Started $date; map data freshness is unverified.';
}

String formatMapBytes(int bytes) {
  if (bytes < 1000000) return '${(bytes / 1000).toStringAsFixed(0)} KB';
  return '${(bytes / 1000000).toStringAsFixed(1)} MB';
}
