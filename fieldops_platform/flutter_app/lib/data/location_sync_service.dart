import 'cmrg_api.dart';
import 'location_tracking.dart';

class LocationSyncService {
  const LocationSyncService({required this.api, required this.store});

  final CmrgApi api;
  final LocationHistoryStore store;

  Future<void> captureLive(LocationSample sample) async {
    await store.enqueue(sample);
    try {
      await api.sendLiveLocation(sample);
      await store.markSynchronized(sample);
    } catch (error) {
      await store.recordFailure(sample, error.toString());
      rethrow;
    }
  }

  Future<LocationSyncReport> syncPending(int userId) async {
    var pendingCount = await store.pendingCount(userId);
    var accepted = 0;
    var duplicates = 0;
    while (pendingCount > 0) {
      final pending = await store.pendingForUser(userId);
      if (pending.isEmpty) break;
      LocationSyncReceipt receipt;
      try {
        receipt = await api.syncLocationHistory(pending);
      } catch (error) {
        await recordSyncFailure(userId, error.toString());
        rethrow;
      }
      final acknowledgedCount = receipt.accepted + receipt.duplicates;
      if (acknowledgedCount >= pending.length) {
        for (final sample in pending) {
          await store.markSynchronized(sample);
        }
        accepted += receipt.accepted;
        duplicates += receipt.duplicates;
        pendingCount -= pending.length;
      } else {
        await store.recordFailure(
          pending.first,
          'Sync acknowledged $acknowledgedCount of ${pending.length} queued points',
        );
        break;
      }
    }
    return LocationSyncReport(
      accepted: accepted,
      duplicates: duplicates,
      remaining: await store.pendingCount(userId),
    );
  }

  Future<void> recordSyncFailure(int userId, String message) async {
    final pending = await store.pendingForUser(userId);
    for (final sample in pending) {
      await store.recordFailure(sample, message);
    }
  }
}
