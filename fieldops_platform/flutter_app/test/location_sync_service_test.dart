import 'dart:convert';

import 'package:cmrg_data_collect/data/cmrg_api.dart';
import 'package:cmrg_data_collect/data/location_sync_service.dart';
import 'package:cmrg_data_collect/data/location_tracking.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

class _TokenStore implements TokenStore {
  @override
  Future<String?> read() async => 'test-token';

  @override
  Future<void> write(String token) async {}

  @override
  Future<void> clear() async {}
}

class _MemoryLocationStore implements LocationHistoryStore {
  final List<LocationSample> pending = [];

  @override
  Future<void> enqueue(LocationSample sample) async {
    pending.add(sample);
  }

  @override
  Future<List<LocationSample>> pendingForUser(
    int userId, {
    int limit = 100,
  }) async =>
      pending.where((sample) => sample.userId == userId).take(limit).toList();

  @override
  Future<int> pendingCount(int userId) async =>
      pending.where((sample) => sample.userId == userId).length;

  @override
  Future<void> recordFailure(LocationSample sample, String message) async {
    final index = pending.indexWhere(
      (item) => item.clientId == sample.clientId,
    );
    if (index >= 0) {
      pending[index] = LocationSample(
        userId: sample.userId,
        clientId: sample.clientId,
        latitude: sample.latitude,
        longitude: sample.longitude,
        accuracy: sample.accuracy,
        capturedAt: sample.capturedAt,
        assignmentId: sample.assignmentId,
        attemptCount: sample.attemptCount + 1,
        lastError: message,
      );
    }
  }

  @override
  Future<void> markSynchronized(LocationSample sample) async {
    pending.removeWhere((item) => item.clientId == sample.clientId);
  }

  @override
  Future<void> close() async {}
}

LocationSample _sample() => LocationSample(
  userId: 7,
  clientId: 'location-client-0001',
  latitude: 6.5,
  longitude: 3.4,
  accuracy: 9,
  capturedAt: DateTime.utc(2026, 11, 19, 7),
  assignmentId: 19,
);

void main() {
  test(
    'live capture persists before a network failure and remains retryable',
    () async {
      final store = _MemoryLocationStore();
      final api = CmrgApi(
        baseUri: Uri.parse('https://cmrg.example/api/'),
        tokenStore: _TokenStore(),
        client: MockClient((_) async => throw http.ClientException('offline')),
      );
      final service = LocationSyncService(api: api, store: store);

      await expectLater(
        service.captureLive(_sample()),
        throwsA(isA<ApiException>()),
      );

      expect(store.pending, hasLength(1));
      expect(store.pending.single.clientId, 'location-client-0001');
      expect(store.pending.single.attemptCount, 1);
      expect(store.pending.single.lastError, contains('offline'));
    },
  );

  test(
    'successful history sync removes only acknowledged queued points',
    () async {
      final store = _MemoryLocationStore()..pending.add(_sample());
      final api = CmrgApi(
        baseUri: Uri.parse('https://cmrg.example/api/'),
        tokenStore: _TokenStore(),
        client: MockClient((request) async {
          expect(request.method, 'POST');
          expect(request.url.path, '/api/location/sync');
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          expect(
            (body['points'] as List).single['client_id'],
            'location-client-0001',
          );
          expect((body['points'] as List).single['assignment_id'], 19);
          return http.Response(
            jsonEncode({
              'ok': true,
              'tracking_enabled': true,
              'accepted': 1,
              'duplicates': 0,
            }),
            200,
          );
        }),
      );
      final service = LocationSyncService(api: api, store: store);

      final report = await service.syncPending(7);

      expect(report.accepted, 1);
      expect(report.duplicates, 0);
      expect(report.remaining, 0);
      expect(store.pending, isEmpty);
    },
  );

  test('history sync drains the queue in API-sized batches', () async {
    final samples = List.generate(
      101,
      (index) => LocationSample(
        userId: 7,
        clientId: 'location-client-${index.toString().padLeft(4, '0')}',
        latitude: 6.5,
        longitude: 3.4,
        capturedAt: DateTime.utc(2026, 11, 19, 7).add(Duration(seconds: index)),
      ),
    );
    final store = _MemoryLocationStore()..pending.addAll(samples);
    final batchSizes = <int>[];
    final api = CmrgApi(
      baseUri: Uri.parse('https://cmrg.example/api/'),
      tokenStore: _TokenStore(),
      client: MockClient((request) async {
        final points =
            (jsonDecode(request.body) as Map<String, dynamic>)['points']
                as List;
        batchSizes.add(points.length);
        return http.Response(
          jsonEncode({
            'ok': true,
            'tracking_enabled': true,
            'accepted': points.length,
            'duplicates': 0,
          }),
          200,
        );
      }),
    );
    final service = LocationSyncService(api: api, store: store);

    final report = await service.syncPending(7);

    expect(batchSizes, [100, 1]);
    expect(report.accepted, 101);
    expect(report.remaining, 0);
    expect(store.pending, isEmpty);
  });

  test(
    'duplicate history sync acknowledgements drain each queued point',
    () async {
      final store = _MemoryLocationStore()..pending.add(_sample());
      var requestCount = 0;
      final api = CmrgApi(
        baseUri: Uri.parse('https://cmrg.example/api/'),
        tokenStore: _TokenStore(),
        client: MockClient((request) async {
          requestCount++;
          return http.Response(
            jsonEncode({
              'ok': true,
              'tracking_enabled': true,
              'accepted': 0,
              'duplicates': 1,
            }),
            200,
          );
        }),
      );
      final service = LocationSyncService(api: api, store: store);

      final report = await service.syncPending(7);

      expect(requestCount, 1);
      expect(report.accepted, 0);
      expect(report.duplicates, 1);
      expect(report.remaining, 0);
      expect(store.pending, isEmpty);
    },
  );

  test('failed history sync retains the queue for retry', () async {
    final store = _MemoryLocationStore()
      ..pending.addAll([
        _sample(),
        LocationSample(
          userId: 7,
          clientId: 'location-client-0002',
          latitude: 6.51,
          longitude: 3.41,
          accuracy: 9,
          capturedAt: DateTime.utc(2026, 11, 19, 7, 1),
          assignmentId: 19,
        ),
      ]);
    var requestCount = 0;
    final api = CmrgApi(
      baseUri: Uri.parse('https://cmrg.example/api/'),
      tokenStore: _TokenStore(),
      client: MockClient((request) async {
        requestCount++;
        throw http.ClientException('network unavailable');
      }),
    );
    final service = LocationSyncService(api: api, store: store);

    await expectLater(service.syncPending(7), throwsA(isA<ApiException>()));

    expect(requestCount, 1);
    expect(store.pending, hasLength(2));
    expect(store.pending.first.attemptCount, 1);
  });
}
