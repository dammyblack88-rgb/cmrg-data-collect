import 'package:crypto/crypto.dart';
import 'package:drift/drift.dart';

import 'drift_offline_collection_store.dart';
import 'identity_capture_outbox.dart';
import 'offline_database.dart';

const maxQueuedIdentityImageBytes = 20 * 1024 * 1024;
const _identityChallenges = {'blink', 'turn_head', 'hold_still'};
const _identityImageTypes = {'image/jpeg', 'image/png', 'image/webp'};

class DriftIdentityCaptureOutboxStore implements IdentityCaptureOutboxStore {
  DriftIdentityCaptureOutboxStore(this._databaseProvider);

  final OfflineDatabaseProvider _databaseProvider;
  final Map<int, Future<OfflineDatabase>> _databases = {};

  Future<OfflineDatabase> _databaseForUser(int userId) {
    if (userId <= 0) {
      throw ArgumentError.value(userId, 'userId', 'Must be a positive ID.');
    }
    final existing = _databases[userId];
    if (existing != null) return existing;
    late final Future<OfflineDatabase> opening;
    opening = Future<OfflineDatabase>.sync(() => _databaseProvider(userId))
        .then(
          (database) => database,
          onError: (Object error, StackTrace stackTrace) {
            _databases.remove(userId);
            Error.throwWithStackTrace(error, stackTrace);
          },
        );
    _databases[userId] = opening;
    return opening;
  }

  QueuedIdentityCapture _fromRow(CachedIdentityCapture row) {
    final capturedAt = DateTime.tryParse(row.capturedAt);
    final gpsCapturedAt = DateTime.tryParse(row.gpsCapturedAt);
    final consentedAt = DateTime.tryParse(row.consentedAt);
    final createdAt = DateTime.tryParse(row.createdAt);
    if (capturedAt == null ||
        gpsCapturedAt == null ||
        consentedAt == null ||
        createdAt == null ||
        row.userId <= 0 ||
        row.assignmentId <= 0 ||
        !RegExp(r'^[A-Za-z0-9._:-]{8,100}$').hasMatch(row.captureKey) ||
        !row.latitude.isFinite ||
        row.latitude < -90 ||
        row.latitude > 90 ||
        !row.longitude.isFinite ||
        row.longitude < -180 ||
        row.longitude > 180 ||
        !row.accuracy.isFinite ||
        row.accuracy < 0 ||
        row.attemptCount < 0 ||
        row.mediaAssetId != null && row.mediaAssetId! <= 0 ||
        row.verificationId != null && row.verificationId! <= 0 ||
        !_identityChallenges.contains(row.challenge) ||
        !_identityImageTypes.contains(row.contentType) ||
        row.bytes.isEmpty ||
        row.bytes.length > maxQueuedIdentityImageBytes ||
        row.fileName.trim().isEmpty ||
        row.fileName.contains('/') ||
        row.fileName.contains(r'\') ||
        sha256.convert(row.bytes).toString() != row.sha256) {
      throw const FormatException('The queued identity capture is invalid.');
    }
    return QueuedIdentityCapture(
      userId: row.userId,
      captureKey: row.captureKey,
      assignmentId: row.assignmentId,
      latitude: row.latitude,
      longitude: row.longitude,
      accuracy: row.accuracy,
      capturedAt: capturedAt,
      gpsCapturedAt: gpsCapturedAt,
      challenge: row.challenge,
      consentedAt: consentedAt,
      fileName: row.fileName,
      contentType: row.contentType,
      bytes: Uint8List.fromList(row.bytes),
      sha256: row.sha256,
      createdAt: createdAt,
      attemptCount: row.attemptCount,
      mediaAssetId: row.mediaAssetId,
      verificationId: row.verificationId,
      lastError: row.lastError,
    );
  }

  @override
  Future<QueuedIdentityCapture> enqueue(QueuedIdentityCapture capture) async {
    final safeName = capture.fileName.trim();
    if (capture.userId <= 0 ||
        capture.assignmentId <= 0 ||
        !RegExp(r'^[A-Za-z0-9._:-]{8,100}$').hasMatch(capture.captureKey) ||
        !capture.latitude.isFinite ||
        capture.latitude < -90 ||
        capture.latitude > 90 ||
        !capture.longitude.isFinite ||
        capture.longitude < -180 ||
        capture.longitude > 180 ||
        !capture.accuracy.isFinite ||
        capture.accuracy < 0 ||
        !_identityChallenges.contains(capture.challenge) ||
        safeName.isEmpty ||
        safeName.contains('/') ||
        safeName.contains(r'\') ||
        !_identityImageTypes.contains(capture.contentType) ||
        capture.bytes.isEmpty ||
        capture.bytes.length > maxQueuedIdentityImageBytes ||
        sha256.convert(capture.bytes).toString() != capture.sha256) {
      throw ArgumentError('Identity capture metadata or image is invalid.');
    }

    final database = await _databaseForUser(capture.userId);
    return database.transaction(() async {
      final existing =
          await (database.select(database.cachedIdentityCaptures)..where(
                (table) =>
                    table.userId.equals(capture.userId) &
                    table.captureKey.equals(capture.captureKey),
              ))
              .getSingleOrNull();
      if (existing != null) {
        if (existing.assignmentId != capture.assignmentId ||
            existing.sha256 != capture.sha256 ||
            existing.latitude != capture.latitude ||
            existing.longitude != capture.longitude ||
            existing.accuracy != capture.accuracy ||
            existing.capturedAt !=
                capture.capturedAt.toUtc().toIso8601String() ||
            existing.gpsCapturedAt !=
                capture.gpsCapturedAt.toUtc().toIso8601String() ||
            existing.consentedAt !=
                capture.consentedAt.toUtc().toIso8601String() ||
            existing.challenge != capture.challenge ||
            existing.fileName != safeName ||
            existing.contentType != capture.contentType) {
          throw StateError(
            'This capture key is already associated with other data.',
          );
        }
        return _fromRow(existing);
      }
      final createdAt = DateTime.now().toUtc();
      await database
          .into(database.cachedIdentityCaptures)
          .insert(
            CachedIdentityCapturesCompanion.insert(
              userId: capture.userId,
              captureKey: capture.captureKey,
              assignmentId: capture.assignmentId,
              latitude: capture.latitude,
              longitude: capture.longitude,
              accuracy: capture.accuracy,
              capturedAt: capture.capturedAt.toUtc().toIso8601String(),
              gpsCapturedAt: capture.gpsCapturedAt.toUtc().toIso8601String(),
              challenge: capture.challenge,
              consentedAt: capture.consentedAt.toUtc().toIso8601String(),
              fileName: safeName,
              contentType: capture.contentType,
              bytes: Uint8List.fromList(capture.bytes),
              sha256: capture.sha256,
              createdAt: createdAt.toIso8601String(),
            ),
          );
      return QueuedIdentityCapture(
        userId: capture.userId,
        captureKey: capture.captureKey,
        assignmentId: capture.assignmentId,
        latitude: capture.latitude,
        longitude: capture.longitude,
        accuracy: capture.accuracy,
        capturedAt: capture.capturedAt.toUtc(),
        gpsCapturedAt: capture.gpsCapturedAt.toUtc(),
        challenge: capture.challenge,
        consentedAt: capture.consentedAt.toUtc(),
        fileName: safeName,
        contentType: capture.contentType,
        bytes: Uint8List.fromList(capture.bytes),
        sha256: capture.sha256,
        createdAt: createdAt,
        attemptCount: 0,
      );
    });
  }

  @override
  Future<List<QueuedIdentityCapture>> pendingForUser(int userId) async {
    final database = await _databaseForUser(userId);
    final rows =
        await (database.select(database.cachedIdentityCaptures)
              ..where((table) => table.userId.equals(userId))
              ..orderBy([(table) => OrderingTerm.asc(table.createdAt)]))
            .get();
    return rows.map(_fromRow).toList(growable: false);
  }

  @override
  Future<void> recordAttempt({
    required int userId,
    required String captureKey,
  }) async {
    final row = await _rowForKey(userId, captureKey);
    final database = await _databaseForUser(userId);
    await (database.update(database.cachedIdentityCaptures)..where(
          (table) =>
              table.userId.equals(userId) & table.captureKey.equals(captureKey),
        ))
        .write(
          CachedIdentityCapturesCompanion(
            attemptCount: Value(row.attemptCount + 1),
            lastError: const Value(null),
          ),
        );
  }

  @override
  Future<void> markMediaUploaded({
    required int userId,
    required String captureKey,
    required int mediaAssetId,
  }) async {
    if (mediaAssetId <= 0) {
      throw ArgumentError.value(
        mediaAssetId,
        'mediaAssetId',
        'Must be positive.',
      );
    }
    await _update(
      userId,
      captureKey,
      CachedIdentityCapturesCompanion(
        mediaAssetId: Value(mediaAssetId),
        lastError: const Value(null),
      ),
    );
  }

  @override
  Future<void> markVerificationCreated({
    required int userId,
    required String captureKey,
    required int verificationId,
  }) async {
    if (verificationId <= 0) {
      throw ArgumentError.value(
        verificationId,
        'verificationId',
        'Must be positive.',
      );
    }
    await _update(
      userId,
      captureKey,
      CachedIdentityCapturesCompanion(
        verificationId: Value(verificationId),
        lastError: const Value(null),
      ),
    );
  }

  @override
  Future<void> recordFailure({
    required int userId,
    required String captureKey,
    required String message,
  }) async {
    await _update(
      userId,
      captureKey,
      CachedIdentityCapturesCompanion(
        lastError: Value(
          message.length <= 300 ? message : message.substring(0, 300),
        ),
      ),
    );
  }

  @override
  Future<void> delete({required int userId, required String captureKey}) async {
    final database = await _databaseForUser(userId);
    await (database.delete(database.cachedIdentityCaptures)..where(
          (table) =>
              table.userId.equals(userId) & table.captureKey.equals(captureKey),
        ))
        .go();
  }

  Future<CachedIdentityCapture> _rowForKey(
    int userId,
    String captureKey,
  ) async {
    final database = await _databaseForUser(userId);
    final row =
        await (database.select(database.cachedIdentityCaptures)..where(
              (table) =>
                  table.userId.equals(userId) &
                  table.captureKey.equals(captureKey),
            ))
            .getSingleOrNull();
    if (row != null) return row;
    throw StateError('Queued capture no longer exists.');
  }

  Future<void> _update(
    int userId,
    String captureKey,
    CachedIdentityCapturesCompanion value,
  ) async {
    await _rowForKey(userId, captureKey);
    final database = await _databaseForUser(userId);
    await (database.update(database.cachedIdentityCaptures)..where(
          (table) =>
              table.userId.equals(userId) & table.captureKey.equals(captureKey),
        ))
        .write(value);
  }
}
