class LocationSample {
  const LocationSample({
    required this.userId,
    required this.clientId,
    required this.latitude,
    required this.longitude,
    required this.capturedAt,
    this.accuracy,
    this.battery,
    this.assignmentId,
    this.attemptCount = 0,
    this.lastError,
  });

  final int userId;
  final String clientId;
  final double latitude;
  final double longitude;
  final double? accuracy;
  final int? battery;
  final DateTime capturedAt;
  final int? assignmentId;
  final int attemptCount;
  final String? lastError;

  Map<String, Object?> toApiJson() => {
    'client_id': clientId,
    'latitude': latitude,
    'longitude': longitude,
    'accuracy': accuracy,
    'battery': battery,
    'captured_at': capturedAt.toUtc().toIso8601String(),
    if (assignmentId != null) 'assignment_id': assignmentId,
  };
}

abstract interface class LocationHistoryStore {
  Future<void> enqueue(LocationSample sample);
  Future<List<LocationSample>> pendingForUser(int userId, {int limit = 100});
  Future<int> pendingCount(int userId);
  Future<void> recordFailure(LocationSample sample, String message);
  Future<void> markSynchronized(LocationSample sample);
  Future<void> close();
}

class LocationSyncReport {
  const LocationSyncReport({
    required this.accepted,
    required this.duplicates,
    required this.remaining,
  });

  final int accepted;
  final int duplicates;
  final int remaining;
}
