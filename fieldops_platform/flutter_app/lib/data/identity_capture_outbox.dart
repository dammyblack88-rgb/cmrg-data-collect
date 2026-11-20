import 'dart:typed_data';

class QueuedIdentityCapture {
  const QueuedIdentityCapture({
    required this.userId,
    required this.captureKey,
    required this.assignmentId,
    required this.latitude,
    required this.longitude,
    required this.accuracy,
    required this.capturedAt,
    required this.gpsCapturedAt,
    required this.challenge,
    required this.consentedAt,
    required this.fileName,
    required this.contentType,
    required this.bytes,
    required this.sha256,
    required this.createdAt,
    required this.attemptCount,
    this.mediaAssetId,
    this.verificationId,
    this.lastError,
  });

  final int userId;
  final String captureKey;
  final int assignmentId;
  final double latitude;
  final double longitude;
  final double accuracy;
  final DateTime capturedAt;
  final DateTime gpsCapturedAt;
  final String challenge;
  final DateTime consentedAt;
  final String fileName;
  final String contentType;
  final Uint8List bytes;
  final String sha256;
  final DateTime createdAt;
  final int attemptCount;
  final int? mediaAssetId;
  final int? verificationId;
  final String? lastError;
}

abstract interface class IdentityCaptureOutboxStore {
  Future<QueuedIdentityCapture> enqueue(QueuedIdentityCapture capture);
  Future<List<QueuedIdentityCapture>> pendingForUser(int userId);
  Future<void> recordAttempt({required int userId, required String captureKey});
  Future<void> markMediaUploaded({
    required int userId,
    required String captureKey,
    required int mediaAssetId,
  });
  Future<void> markVerificationCreated({
    required int userId,
    required String captureKey,
    required int verificationId,
  });
  Future<void> recordFailure({
    required int userId,
    required String captureKey,
    required String message,
  });
  Future<void> delete({required int userId, required String captureKey});
}

class MemoryIdentityCaptureOutboxStore implements IdentityCaptureOutboxStore {
  final Map<String, QueuedIdentityCapture> _captures = {};

  String _key(int userId, String captureKey) => '$userId:$captureKey';

  @override
  Future<QueuedIdentityCapture> enqueue(QueuedIdentityCapture capture) async {
    final key = _key(capture.userId, capture.captureKey);
    final existing = _captures[key];
    if (existing != null) {
      if (existing.userId != capture.userId ||
          existing.assignmentId != capture.assignmentId ||
          existing.sha256 != capture.sha256 ||
          existing.latitude != capture.latitude ||
          existing.longitude != capture.longitude ||
          existing.accuracy != capture.accuracy ||
          existing.capturedAt != capture.capturedAt ||
          existing.gpsCapturedAt != capture.gpsCapturedAt ||
          existing.consentedAt != capture.consentedAt ||
          existing.challenge != capture.challenge ||
          existing.fileName != capture.fileName ||
          existing.contentType != capture.contentType) {
        throw StateError(
          'This capture key is already associated with other data.',
        );
      }
      return existing;
    }
    _captures[key] = capture;
    return capture;
  }

  @override
  Future<List<QueuedIdentityCapture>> pendingForUser(int userId) async =>
      _captures.values
          .where((capture) => capture.userId == userId)
          .toList(growable: false);

  @override
  Future<void> recordAttempt({
    required int userId,
    required String captureKey,
  }) async {
    final key = _key(userId, captureKey);
    final capture = _required(userId, captureKey);
    _captures[key] = _copy(
      capture,
      attemptCount: capture.attemptCount + 1,
      lastError: null,
    );
  }

  @override
  Future<void> markMediaUploaded({
    required int userId,
    required String captureKey,
    required int mediaAssetId,
  }) async {
    final key = _key(userId, captureKey);
    final capture = _required(userId, captureKey);
    _captures[key] = _copy(
      capture,
      mediaAssetId: mediaAssetId,
      lastError: null,
    );
  }

  @override
  Future<void> markVerificationCreated({
    required int userId,
    required String captureKey,
    required int verificationId,
  }) async {
    final key = _key(userId, captureKey);
    final capture = _required(userId, captureKey);
    _captures[key] = _copy(
      capture,
      verificationId: verificationId,
      lastError: null,
    );
  }

  @override
  Future<void> recordFailure({
    required int userId,
    required String captureKey,
    required String message,
  }) async {
    final key = _key(userId, captureKey);
    final capture = _required(userId, captureKey);
    _captures[key] = _copy(
      capture,
      lastError: message.length <= 300 ? message : message.substring(0, 300),
    );
  }

  @override
  Future<void> delete({required int userId, required String captureKey}) async {
    _captures.remove(_key(userId, captureKey));
  }

  QueuedIdentityCapture _required(int userId, String captureKey) {
    final capture = _captures[_key(userId, captureKey)];
    if (capture == null) throw StateError('Queued capture no longer exists.');
    return capture;
  }

  QueuedIdentityCapture _copy(
    QueuedIdentityCapture source, {
    int? attemptCount,
    int? mediaAssetId,
    int? verificationId,
    String? lastError,
  }) => QueuedIdentityCapture(
    userId: source.userId,
    captureKey: source.captureKey,
    assignmentId: source.assignmentId,
    latitude: source.latitude,
    longitude: source.longitude,
    accuracy: source.accuracy,
    capturedAt: source.capturedAt,
    gpsCapturedAt: source.gpsCapturedAt,
    challenge: source.challenge,
    consentedAt: source.consentedAt,
    fileName: source.fileName,
    contentType: source.contentType,
    bytes: source.bytes,
    sha256: source.sha256,
    createdAt: source.createdAt,
    attemptCount: attemptCount ?? source.attemptCount,
    mediaAssetId: mediaAssetId ?? source.mediaAssetId,
    verificationId: verificationId ?? source.verificationId,
    lastError: lastError,
  );
}
