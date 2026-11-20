import 'package:drift/drift.dart';

import 'drift_offline_collection_store.dart';
import 'location_tracking.dart';
import 'offline_database.dart';

class DriftLocationHistoryStore implements LocationHistoryStore {
  DriftLocationHistoryStore(this._databaseProvider);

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

  LocationSample _fromRow(CachedLocationHistoryData row) {
    final capturedAt = DateTime.tryParse(row.capturedAt);
    if (capturedAt == null ||
        row.clientId.length < 8 ||
        !row.latitude.isFinite ||
        row.latitude < -90 ||
        row.latitude > 90 ||
        !row.longitude.isFinite ||
        row.longitude < -180 ||
        row.longitude > 180 ||
        (row.accuracy != null &&
            (!row.accuracy!.isFinite || row.accuracy! < 0)) ||
        row.attemptCount < 0) {
      throw const FormatException('The queued location is invalid.');
    }
    return LocationSample(
      userId: row.userId,
      clientId: row.clientId,
      latitude: row.latitude,
      longitude: row.longitude,
      accuracy: row.accuracy,
      battery: row.battery,
      capturedAt: capturedAt,
      assignmentId: row.assignmentId,
      attemptCount: row.attemptCount,
      lastError: row.lastError,
    );
  }

  @override
  Future<void> enqueue(LocationSample sample) async {
    if (sample.userId <= 0 ||
        !RegExp(r'^[A-Za-z0-9._:-]{8,100}$').hasMatch(sample.clientId) ||
        !sample.latitude.isFinite ||
        sample.latitude < -90 ||
        sample.latitude > 90 ||
        !sample.longitude.isFinite ||
        sample.longitude < -180 ||
        sample.longitude > 180 ||
        (sample.accuracy != null &&
            (!sample.accuracy!.isFinite || sample.accuracy! < 0)) ||
        (sample.battery != null && (sample.battery! < 0 || sample.battery! > 100))) {
      throw ArgumentError('The location sample is invalid.');
    }
    final database = await _databaseForUser(sample.userId);
    final table = database.cachedLocationHistory;
    await database.transaction(() async {
      final existing = await (database.select(table)..where(
            (row) =>
                row.userId.equals(sample.userId) &
                row.clientId.equals(sample.clientId),
          ))
          .getSingleOrNull();
      if (existing != null) {
        final existingSample = _fromRow(existing);
        if (existingSample.latitude != sample.latitude ||
            existingSample.longitude != sample.longitude ||
            existingSample.accuracy != sample.accuracy ||
            existingSample.battery != sample.battery ||
            existingSample.capturedAt.toUtc() != sample.capturedAt.toUtc() ||
            existingSample.assignmentId != sample.assignmentId) {
          throw StateError('A location ID cannot be reused for changed data.');
        }
        return;
      }
      await database.into(table).insert(
        CachedLocationHistoryCompanion.insert(
          userId: sample.userId,
          clientId: sample.clientId,
          latitude: sample.latitude,
          longitude: sample.longitude,
          accuracy: Value(sample.accuracy),
          battery: Value(sample.battery),
          capturedAt: sample.capturedAt.toUtc().toIso8601String(),
          assignmentId: Value(sample.assignmentId),
          attemptCount: Value(sample.attemptCount),
          lastError: Value(sample.lastError),
          queuedAt: DateTime.now().toUtc().toIso8601String(),
        ),
      );
    });
  }

  @override
  Future<List<LocationSample>> pendingForUser(
    int userId, {
    int limit = 100,
  }) async {
    if (limit < 1 || limit > 100) {
      throw ArgumentError.value(limit, 'limit', 'Must be between 1 and 100.');
    }
    final database = await _databaseForUser(userId);
    final rows =
        await (database.select(database.cachedLocationHistory)
              ..where((table) => table.userId.equals(userId))
              ..orderBy([(table) => OrderingTerm.asc(table.capturedAt)])
              ..limit(limit))
            .get();
    return rows.map(_fromRow).toList(growable: false);
  }

  @override
  Future<int> pendingCount(int userId) async {
    final database = await _databaseForUser(userId);
    final count = database.cachedLocationHistory.clientId.count();
    final row =
        await (database.selectOnly(database.cachedLocationHistory)
              ..addColumns([count])
              ..where(database.cachedLocationHistory.userId.equals(userId)))
            .getSingle();
    return row.read(count) ?? 0;
  }

  @override
  Future<void> recordFailure(LocationSample sample, String message) async {
    final database = await _databaseForUser(sample.userId);
    final table = database.cachedLocationHistory;
    final row =
        await (database.select(table)..where(
              (item) =>
                  item.userId.equals(sample.userId) &
                  item.clientId.equals(sample.clientId),
            ))
            .getSingleOrNull();
    if (row == null) return;
    await (database.update(table)..where(
          (item) =>
              item.userId.equals(sample.userId) &
              item.clientId.equals(sample.clientId),
        ))
        .write(
          CachedLocationHistoryCompanion(
            attemptCount: Value(row.attemptCount + 1),
            lastError: Value(message.length <= 300 ? message : message.substring(0, 300)),
          ),
        );
  }

  @override
  Future<void> markSynchronized(LocationSample sample) async {
    final database = await _databaseForUser(sample.userId);
    await (database.delete(database.cachedLocationHistory)..where(
          (table) =>
              table.userId.equals(sample.userId) &
              table.clientId.equals(sample.clientId),
        ))
        .go();
  }

  @override
  Future<void> close() async {
    final databases = _databases.values.toList(growable: false);
    _databases.clear();
    await Future.wait(
      databases.map((database) async => (await database).close()),
    );
  }
}
