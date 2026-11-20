import 'dart:convert';

import 'package:drift/drift.dart';

import 'drift_offline_collection_store.dart';
import 'interview_draft_store.dart';
import 'offline_database.dart';
import 'submission_outbox.dart';

class DriftSubmissionOutboxStore implements SubmissionOutboxStore {
  DriftSubmissionOutboxStore(this._databaseProvider);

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

  String _payloadJson({
    required int formId,
    required int versionId,
    required String instanceId,
    required Map<String, Object?> answers,
    required int durationSeconds,
    DateTime? startedAt,
    DateTime? finishedAt,
    DateTime? deviceSubmittedAt,
    int? elapsedDurationSeconds,
    int? activeDurationSeconds,
    List<InterviewTimingEvent> timingEvents = const [],
    double? latitude,
    double? longitude,
    double? gpsAccuracy,
    DateTime? gpsCapturedAt,
  }) {
    final payload = <String, Object?>{
      'form_id': formId,
      'form_version_id': versionId,
      'instance_id': instanceId,
      'answers': _canonicalize(answers),
      'duration_seconds': durationSeconds,
    };
    if (startedAt != null) {
      payload['device_started_at'] = startedAt.toUtc().toIso8601String();
    }
    if (finishedAt != null) {
      payload['device_finished_at'] = finishedAt.toUtc().toIso8601String();
    }
    if (deviceSubmittedAt != null) {
      payload['device_submitted_at'] = deviceSubmittedAt
          .toUtc()
          .toIso8601String();
    }
    if (elapsedDurationSeconds != null) {
      payload['elapsed_duration_seconds'] = elapsedDurationSeconds;
    }
    if (activeDurationSeconds != null) {
      payload['active_duration_seconds'] = activeDurationSeconds;
    }
    if (timingEvents.isNotEmpty) {
      payload['timing_events'] = timingEvents
          .map((event) => event.toJson())
          .toList(growable: false);
    }
    if (latitude != null) payload['latitude'] = latitude;
    if (longitude != null) payload['longitude'] = longitude;
    if (gpsAccuracy != null) payload['gps_accuracy'] = gpsAccuracy;
    if (gpsCapturedAt != null) {
      payload['gps_captured_at'] = gpsCapturedAt.toUtc().toIso8601String();
    }
    return jsonEncode(payload);
  }

  double? _optionalDouble(Object? value) =>
      value is num ? value.toDouble() : null;

  DateTime? _optionalDateTime(Object? value) =>
      value is String ? DateTime.tryParse(value) : null;

  Object? _canonicalize(Object? value) {
    if (value is Map<String, Object?>) {
      final keys = value.keys.toList()..sort();
      return {for (final key in keys) key: _canonicalize(value[key])};
    }
    if (value is List) {
      return value.map(_canonicalize).toList(growable: false);
    }
    if (value == null || value is String || value is num || value is bool) {
      return value;
    }
    throw ArgumentError('Submission answers must contain JSON values.');
  }

  QueuedSubmission _fromRow(CachedSubmissionOutboxData row) {
    final decoded = jsonDecode(row.payload);
    if (decoded is! Map<String, dynamic> ||
        decoded['form_id'] != row.formId ||
        decoded['form_version_id'] != row.versionId ||
        decoded['instance_id'] != row.instanceId ||
        decoded['answers'] is! Map<String, dynamic> ||
        decoded['duration_seconds'] is! int) {
      throw const FormatException('The queued submission is invalid.');
    }
    final latitudeValue = decoded['latitude'];
    final longitudeValue = decoded['longitude'];
    final accuracyValue = decoded['gps_accuracy'];
    final capturedAtText = decoded['gps_captured_at'];
    final hasGpsMetadata =
        decoded.containsKey('latitude') ||
        decoded.containsKey('longitude') ||
        decoded.containsKey('gps_accuracy') ||
        decoded.containsKey('gps_captured_at');
    final latitude = _optionalDouble(latitudeValue);
    final longitude = _optionalDouble(longitudeValue);
    final accuracy = _optionalDouble(accuracyValue);
    final capturedAt = capturedAtText is String
        ? DateTime.tryParse(capturedAtText)
        : null;
    if (hasGpsMetadata &&
        (latitude == null ||
            latitudeValue is! num ||
            longitude == null ||
            longitudeValue is! num ||
            accuracy == null ||
            accuracyValue is! num ||
            capturedAt == null ||
            capturedAtText is! String ||
            !latitude.isFinite ||
            latitude < -90 ||
            latitude > 90 ||
            !longitude.isFinite ||
            longitude < -180 ||
            longitude > 180 ||
            !accuracy.isFinite ||
            accuracy < 0)) {
      throw const FormatException(
        'The queued submission GPS metadata is incomplete or invalid.',
      );
    }
    final createdAt = DateTime.tryParse(row.createdAt);
    if (createdAt == null || row.attemptCount < 0) {
      throw const FormatException('The queued submission metadata is invalid.');
    }
    final startedAt = _optionalDateTime(decoded['device_started_at']);
    final finishedAt = _optionalDateTime(decoded['device_finished_at']);
    final deviceSubmittedAt = _optionalDateTime(decoded['device_submitted_at']);
    final elapsedDurationSeconds = decoded['elapsed_duration_seconds'];
    final activeDurationSeconds = decoded['active_duration_seconds'];
    final rawTimingEvents = decoded['timing_events'] ?? const [];
    if ((decoded.containsKey('device_started_at') && startedAt == null) ||
        (decoded.containsKey('device_finished_at') && finishedAt == null) ||
        (decoded.containsKey('device_submitted_at') &&
            deviceSubmittedAt == null) ||
        (elapsedDurationSeconds != null &&
            (elapsedDurationSeconds is! int || elapsedDurationSeconds < 0)) ||
        (activeDurationSeconds != null &&
            (activeDurationSeconds is! int || activeDurationSeconds < 0)) ||
        rawTimingEvents is! List) {
      throw const FormatException('The queued interview timing is invalid.');
    }
    final timingEvents = rawTimingEvents
        .map(InterviewTimingEvent.fromJson)
        .toList(growable: false);
    return QueuedSubmission(
      userId: row.userId,
      assignmentId: row.assignmentId,
      formId: row.formId,
      versionId: row.versionId,
      instanceId: row.instanceId,
      answers: Map<String, Object?>.from(
        decoded['answers'] as Map<String, dynamic>,
      ),
      durationSeconds: decoded['duration_seconds'] as int,
      startedAt: startedAt,
      finishedAt: finishedAt,
      deviceSubmittedAt: deviceSubmittedAt,
      elapsedDurationSeconds: elapsedDurationSeconds as int?,
      activeDurationSeconds: activeDurationSeconds as int?,
      timingEvents: timingEvents,
      latitude: latitude,
      longitude: longitude,
      gpsAccuracy: accuracy,
      gpsCapturedAt: capturedAt,
      createdAt: createdAt,
      attemptCount: row.attemptCount,
      needsAttention: row.status == 'needs_attention',
      lastError: row.lastError,
    );
  }

  Future<void> _deleteDraft(
    OfflineDatabase database, {
    required int userId,
    required int assignmentId,
    required int formId,
    required int versionId,
  }) async {
    await (database.delete(database.cachedInterviewDrafts)..where(
          (table) =>
              table.userId.equals(userId) &
              table.assignmentId.equals(assignmentId) &
              table.formId.equals(formId) &
              table.versionId.equals(versionId),
        ))
        .go();
  }

  @override
  Future<QueuedSubmission> enqueue({
    required int userId,
    required int assignmentId,
    required int formId,
    required int versionId,
    required String instanceId,
    required Map<String, Object?> answers,
    required int durationSeconds,
    DateTime? startedAt,
    DateTime? finishedAt,
    DateTime? deviceSubmittedAt,
    int? elapsedDurationSeconds,
    int? activeDurationSeconds,
    List<InterviewTimingEvent> timingEvents = const [],
    double? latitude,
    double? longitude,
    double? gpsAccuracy,
    DateTime? gpsCapturedAt,
  }) async {
    if (userId <= 0 ||
        assignmentId <= 0 ||
        formId <= 0 ||
        versionId <= 0 ||
        instanceId.length < 8 ||
        durationSeconds < 0 ||
        (elapsedDurationSeconds != null && elapsedDurationSeconds < 0) ||
        (activeDurationSeconds != null && activeDurationSeconds < 0)) {
      throw ArgumentError('Submission identifiers or duration are invalid.');
    }
    final hasGpsMetadata =
        latitude != null ||
        longitude != null ||
        gpsAccuracy != null ||
        gpsCapturedAt != null;
    if (hasGpsMetadata &&
        (latitude == null ||
            longitude == null ||
            gpsAccuracy == null ||
            gpsCapturedAt == null ||
            !latitude.isFinite ||
            latitude < -90 ||
            latitude > 90 ||
            !longitude.isFinite ||
            longitude < -180 ||
            longitude > 180 ||
            !gpsAccuracy.isFinite ||
            gpsAccuracy < 0)) {
      throw ArgumentError('GPS submission metadata is incomplete or invalid.');
    }
    final payload = _payloadJson(
      formId: formId,
      versionId: versionId,
      instanceId: instanceId,
      answers: answers,
      durationSeconds: durationSeconds,
      startedAt: startedAt,
      finishedAt: finishedAt,
      deviceSubmittedAt: deviceSubmittedAt,
      elapsedDurationSeconds: elapsedDurationSeconds,
      activeDurationSeconds: activeDurationSeconds,
      timingEvents: timingEvents,
      latitude: latitude,
      longitude: longitude,
      gpsAccuracy: gpsAccuracy,
      gpsCapturedAt: gpsCapturedAt,
    );
    final database = await _databaseForUser(userId);
    return database.transaction(() async {
      final existing =
          await (database.select(database.cachedSubmissionOutbox)..where(
                (table) =>
                    table.userId.equals(userId) &
                    table.instanceId.equals(instanceId),
              ))
              .getSingleOrNull();
      if (existing != null) {
        if (existing.payload != payload ||
            existing.assignmentId != assignmentId ||
            existing.formId != formId ||
            existing.versionId != versionId) {
          throw StateError(
            'This interview instance is already queued with different answers.',
          );
        }
        if (existing.status != 'pending') {
          throw StateError(
            'This queued interview needs attention before it can be retried.',
          );
        }
        await _deleteDraft(
          database,
          userId: userId,
          assignmentId: assignmentId,
          formId: formId,
          versionId: versionId,
        );
        return _fromRow(existing);
      }

      final createdAt = DateTime.now().toUtc();
      await database
          .into(database.cachedSubmissionOutbox)
          .insert(
            CachedSubmissionOutboxCompanion.insert(
              userId: userId,
              instanceId: instanceId,
              assignmentId: assignmentId,
              formId: formId,
              versionId: versionId,
              payload: payload,
              status: 'pending',
              createdAt: createdAt.toIso8601String(),
            ),
          );
      await _deleteDraft(
        database,
        userId: userId,
        assignmentId: assignmentId,
        formId: formId,
        versionId: versionId,
      );
      return QueuedSubmission(
        userId: userId,
        assignmentId: assignmentId,
        formId: formId,
        versionId: versionId,
        instanceId: instanceId,
        answers: Map<String, Object?>.from(answers),
        durationSeconds: durationSeconds,
        startedAt: startedAt,
        finishedAt: finishedAt,
        deviceSubmittedAt: deviceSubmittedAt,
        elapsedDurationSeconds: elapsedDurationSeconds,
        activeDurationSeconds: activeDurationSeconds,
        timingEvents: List.unmodifiable(timingEvents),
        latitude: latitude,
        longitude: longitude,
        gpsAccuracy: gpsAccuracy,
        gpsCapturedAt: gpsCapturedAt,
        createdAt: createdAt,
        attemptCount: 0,
        needsAttention: false,
      );
    });
  }

  @override
  Future<List<QueuedSubmission>> pendingForUser(int userId) async {
    final database = await _databaseForUser(userId);
    final rows =
        await (database.select(database.cachedSubmissionOutbox)
              ..where(
                (table) =>
                    table.userId.equals(userId) &
                    table.status.equals('pending'),
              )
              ..orderBy([(table) => OrderingTerm.asc(table.createdAt)]))
            .get();
    return rows.map(_fromRow).toList(growable: false);
  }

  @override
  Future<List<QueuedSubmission>> needsAttentionForUser(int userId) async {
    final database = await _databaseForUser(userId);
    final rows =
        await (database.select(database.cachedSubmissionOutbox)
              ..where(
                (table) =>
                    table.userId.equals(userId) &
                    table.status.equals('needs_attention'),
              )
              ..orderBy([(table) => OrderingTerm.asc(table.createdAt)]))
            .get();
    return rows.map(_fromRow).toList(growable: false);
  }

  @override
  Future<int> needsAttentionCount(int userId) async {
    final database = await _databaseForUser(userId);
    final row =
        await (database.selectOnly(database.cachedSubmissionOutbox)
              ..addColumns([database.cachedSubmissionOutbox.instanceId.count()])
              ..where(
                database.cachedSubmissionOutbox.userId.equals(userId) &
                    database.cachedSubmissionOutbox.status.equals(
                      'needs_attention',
                    ),
              ))
            .getSingle();
    return row.read(database.cachedSubmissionOutbox.instanceId.count()) ?? 0;
  }

  @override
  Future<void> retryNeedsAttention(QueuedSubmission submission) async {
    final database = await _databaseForUser(submission.userId);
    await (database.update(database.cachedSubmissionOutbox)..where(
          (table) =>
              table.userId.equals(submission.userId) &
              table.instanceId.equals(submission.instanceId) &
              table.status.equals('needs_attention'),
        ))
        .write(
          const CachedSubmissionOutboxCompanion(
            status: Value('pending'),
            lastError: Value(null),
          ),
        );
  }

  @override
  Future<void> recordAttempt(QueuedSubmission submission) async {
    final database = await _databaseForUser(submission.userId);
    await (database.update(database.cachedSubmissionOutbox)..where(
          (table) =>
              table.userId.equals(submission.userId) &
              table.instanceId.equals(submission.instanceId) &
              table.status.equals('pending'),
        ))
        .write(
          CachedSubmissionOutboxCompanion(
            attemptCount: Value(submission.attemptCount + 1),
            lastError: const Value(null),
          ),
        );
  }

  @override
  Future<void> recordFailure(
    QueuedSubmission submission, {
    required String message,
    required bool needsAttention,
  }) async {
    final database = await _databaseForUser(submission.userId);
    final storedMessage = message.length <= 300
        ? message
        : message.substring(0, 300);
    await (database.update(database.cachedSubmissionOutbox)..where(
          (table) =>
              table.userId.equals(submission.userId) &
              table.instanceId.equals(submission.instanceId),
        ))
        .write(
          CachedSubmissionOutboxCompanion(
            status: Value(needsAttention ? 'needs_attention' : 'pending'),
            lastError: Value(storedMessage),
          ),
        );
  }

  @override
  Future<void> complete(QueuedSubmission submission) async {
    final database = await _databaseForUser(submission.userId);
    await database.transaction(() async {
      await (database.delete(database.cachedSubmissionOutbox)..where(
            (table) =>
                table.userId.equals(submission.userId) &
                table.instanceId.equals(submission.instanceId),
          ))
          .go();
      await (database.delete(database.cachedOfflineMedia)..where(
            (table) =>
                table.userId.equals(submission.userId) &
                table.instanceId.equals(submission.instanceId),
          ))
          .go();
      await (database.delete(database.cachedAudioRecordingChunks)..where(
            (table) =>
                table.userId.equals(submission.userId) &
                table.instanceId.equals(submission.instanceId),
          ))
          .go();
      await _deleteDraft(
        database,
        userId: submission.userId,
        assignmentId: submission.assignmentId,
        formId: submission.formId,
        versionId: submission.versionId,
      );
    });
  }

  Future<void> close() async {
    final databases = _databases.values.toList(growable: false);
    _databases.clear();
    await Future.wait(
      databases.map((database) async => (await database).close()),
    );
  }
}
