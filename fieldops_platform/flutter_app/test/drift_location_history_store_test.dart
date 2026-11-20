import 'dart:io';

import 'package:cmrg_data_collect/data/cached_offline_database_provider.dart';
import 'package:cmrg_data_collect/data/drift_location_history_store.dart';
import 'package:cmrg_data_collect/data/location_tracking.dart';
import 'package:cmrg_data_collect/data/offline_database.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Directory directory;
  late CachedOfflineDatabaseProvider databaseProvider;
  late DriftLocationHistoryStore locations;

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('cmrg-location-queue-');
    databaseProvider = CachedOfflineDatabaseProvider(
      (userId) => OfflineDatabase.open(
        path: '${directory.path}${Platform.pathSeparator}queue-$userId.db',
        keyHex: userId.toRadixString(16).padLeft(64, '0'),
      ),
    );
    locations = DriftLocationHistoryStore(databaseProvider.call);
  });

  test('encrypted location queue is immutable, ordered, and account-scoped', () async {
    final first = LocationSample(
      userId: 42,
      clientId: 'offline-location-001',
      latitude: 6.5,
      longitude: 3.4,
      accuracy: 10,
      capturedAt: DateTime.utc(2026, 11, 19, 7),
      assignmentId: 8,
    );
    final second = LocationSample(
      userId: 42,
      clientId: 'offline-location-002',
      latitude: 6.51,
      longitude: 3.41,
      accuracy: 8,
      capturedAt: DateTime.utc(2026, 11, 19, 7, 1),
    );
    await locations.enqueue(first);
    await locations.enqueue(first);
    await locations.enqueue(second);

    await expectLater(
      locations.enqueue(LocationSample(
        userId: 42,
        clientId: first.clientId,
        latitude: 6.6,
        longitude: 3.4,
        capturedAt: first.capturedAt,
        assignmentId: first.assignmentId,
      )),
      throwsA(isA<StateError>()),
    );

    expect(await locations.pendingCount(42), 2);
    expect(await locations.pendingCount(19), 0);
    final pending = await locations.pendingForUser(42);
    expect(pending.map((item) => item.clientId), [
      first.clientId,
      second.clientId,
    ]);

    await locations.recordFailure(first, 'Network unavailable');
    final retried = (await locations.pendingForUser(42)).first;
    expect(retried.attemptCount, 1);
    expect(retried.lastError, 'Network unavailable');
    await locations.markSynchronized(first);
    expect(await locations.pendingCount(42), 1);
  });

  test('queued location survives database close and reopen', () async {
    final sample = LocationSample(
      userId: 42,
      clientId: 'offline-location-restart',
      latitude: 6.5,
      longitude: 3.4,
      accuracy: 12,
      capturedAt: DateTime.utc(2026, 11, 19, 7),
    );
    await locations.enqueue(sample);
    await databaseProvider.close();

    databaseProvider = CachedOfflineDatabaseProvider(
      (userId) => OfflineDatabase.open(
        path: '${directory.path}${Platform.pathSeparator}queue-$userId.db',
        keyHex: userId.toRadixString(16).padLeft(64, '0'),
      ),
    );
    locations = DriftLocationHistoryStore(databaseProvider.call);

    expect((await locations.pendingForUser(42)).single.clientId, sample.clientId);
  });

  tearDown(() async {
    await databaseProvider.close();
    await directory.delete(recursive: true);
  });
}
