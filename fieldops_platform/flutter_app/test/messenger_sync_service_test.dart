import 'package:flutter_test/flutter_test.dart';

import 'package:cmrg_data_collect/data/cmrg_api.dart';
import 'package:cmrg_data_collect/data/field_messenger_store.dart';
import 'package:cmrg_data_collect/data/messenger_sync_service.dart';

class _TokenStore implements TokenStore {
  @override
  Future<String?> read() async => 'test-token';

  @override
  Future<void> write(String token) async {}

  @override
  Future<void> clear() async {}
}

class _MessengerApi extends CmrgApi {
  _MessengerApi() : super(baseUri: null, tokenStore: _TokenStore());

  bool online = false;
  final List<Map<String, dynamic>> received = [];

  @override
  Future<List<Map<String, dynamic>>> messengerMessages(
    int threadId, {
    int? afterId,
  }) async => received;

  @override
  Future<Map<String, dynamic>> sendMessengerMessage({
    required int threadId,
    required String clientId,
    required String body,
    List<int>? photoBytes,
    String? photoMime,
    double? latitude,
    double? longitude,
    int? submissionId,
  }) async {
    if (!online) {
      throw const ApiException('offline', isConnectivityFailure: true);
    }
    final message = {
      'id': received.length + 1,
      'thread_id': threadId,
      'sender_id': 9,
      'sender_name': 'Field enumerator',
      'client_id': clientId,
      'body': body,
      'photo_url': null,
      'photo_mime': photoMime,
      'latitude': latitude,
      'longitude': longitude,
      'submission_id': submissionId,
      'created_at': DateTime.now().toUtc().toIso8601String(),
      'read_receipts': <Map<String, dynamic>>[],
    };
    received.add(message);
    return message;
  }
}

void main() {
  test(
    'offline replies with photo and GPS persist then sync idempotently',
    () async {
      final api = _MessengerApi();
      final store = MemoryFieldMessengerStore();
      final service = MessengerSyncService(
        api: api,
        store: store,
        userId: 9,
        userName: 'Field enumerator',
      );

      await service.queueMessage(
        threadId: 42,
        body: 'At the interview site',
        photoBytes: [1, 2, 3],
        photoMime: 'image/jpeg',
        latitude: 6.5244,
        longitude: 3.3792,
      );

      final offlineMessages = await service.loadMessages(42);
      expect(offlineMessages, hasLength(1));
      expect(offlineMessages.single['delivery_status'], 'queued');
      expect(offlineMessages.single['latitude'], 6.5244);
      expect(offlineMessages.single['local_photo_bytes'], [1, 2, 3]);

      api.online = true;
      await service.syncPending();
      await service.syncPending();

      expect(api.received, hasLength(1));
      expect(
        api.received.single['client_id'],
        offlineMessages.single['client_id'],
      );
      expect((await store.pendingMessages(9)), isEmpty);
      expect(
        (await service.loadMessages(42)).single['delivery_status'],
        isNot('queued'),
      );
    },
  );

  test('linked QC message keeps its submission reference in the offline cache', () async {
    final api = _MessengerApi()
      ..received.add({
        'id': 7,
        'thread_id': 42,
        'sender_id': 3,
        'sender_name': 'Supervisor',
        'client_id': 'qc-reference-7',
        'body': 'Please redo this interview.',
        'photo_url': null,
        'photo_mime': null,
        'latitude': null,
        'longitude': null,
        'submission_id': 91,
        'created_at': DateTime.now().toUtc().toIso8601String(),
        'read_receipts': <Map<String, dynamic>>[],
      });
    final service = MessengerSyncService(
      api: api,
      store: MemoryFieldMessengerStore(),
      userId: 9,
      userName: 'Field enumerator',
    );

    final messages = await service.loadMessages(42);

    expect(messages.single['submission_id'], 91);
  });
}
