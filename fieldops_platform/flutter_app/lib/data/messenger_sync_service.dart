import 'dart:math';

import 'cmrg_api.dart';
import 'field_messenger_store.dart';

class MessengerSyncService {
  MessengerSyncService({
    required this.api,
    required this.store,
    required this.userId,
    required this.userName,
  });

  final CmrgApi api;
  final FieldMessengerStore store;
  final int userId;
  final String userName;

  Future<List<Map<String, dynamic>>> loadThreads() async {
    try {
      final threads = await api.messengerThreads();
      await store.writeThreads(userId, threads);
      return threads;
    } on ApiException catch (error) {
      if (!error.isConnectivityFailure) rethrow;
      return store.readThreads(userId);
    }
  }

  Future<List<Map<String, dynamic>>> loadMessages(int threadId) async {
    try {
      final serverMessages = await api.messengerMessages(threadId);
      for (final message in serverMessages) {
        await store.writeMessage(
          userId: userId,
          threadId: threadId,
          clientId: message['client_id'] as String,
          payload: message,
          pending: false,
        );
      }
      final cached = await store.readMessages(userId, threadId);
      final cachedById = {
        for (final message in cached) message.clientId: message,
      };
      final knownIds = serverMessages
          .map((message) => message['client_id'])
          .toSet();
      final delivered = serverMessages
          .map((message) {
            final local = cachedById[message['client_id']];
            return {
              ...message,
              if (local?.photoBytes != null)
                'local_photo_bytes': local!.photoBytes,
            };
          })
          .toList(growable: false);
      final queued = cached
          .where(
            (message) =>
                message.pending && !knownIds.contains(message.clientId),
          )
          .map(_messageWithDeliveryStatus)
          .toList(growable: false);
      return [...delivered, ...queued];
    } on ApiException catch (error) {
      if (!error.isConnectivityFailure) rethrow;
      final cached = await store.readMessages(userId, threadId);
      return cached.map(_messageWithDeliveryStatus).toList(growable: false);
    }
  }

  Future<void> queueMessage({
    required int threadId,
    required String body,
    List<int>? photoBytes,
    String? photoMime,
    double? latitude,
    double? longitude,
  }) async {
    final clientId =
        '${DateTime.now().microsecondsSinceEpoch}-${Random.secure().nextInt(1 << 32)}';
    final payload = <String, dynamic>{
      'thread_id': threadId,
      'sender_id': userId,
      'sender_name': userName,
      'client_id': clientId,
      'body': body.trim(),
      'photo_url': null,
      'photo_mime': photoMime,
      'latitude': latitude,
      'longitude': longitude,
      'created_at': DateTime.now().toUtc().toIso8601String(),
      'read_receipts': <Map<String, dynamic>>[],
      'delivery_status': 'queued',
    };
    await store.writeMessage(
      userId: userId,
      threadId: threadId,
      clientId: clientId,
      payload: payload,
      pending: true,
      photoBytes: photoBytes,
      photoMime: photoMime,
    );
    await syncPending();
  }

  Future<void> syncPending() async {
    final pending = await store.pendingMessages(userId);
    for (final message in pending) {
      final payload = message.payload;
      try {
        final sent = await api.sendMessengerMessage(
          threadId: message.threadId,
          clientId: message.clientId,
          body: payload['body'] as String? ?? '',
          submissionId: (payload['submission_id'] as num?)?.toInt(),
          photoBytes: message.photoBytes,
          photoMime: message.photoMime,
          latitude: (payload['latitude'] as num?)?.toDouble(),
          longitude: (payload['longitude'] as num?)?.toDouble(),
        );
        await store.writeMessage(
          userId: userId,
          threadId: message.threadId,
          clientId: message.clientId,
          payload: sent,
          pending: false,
        );
      } on ApiException catch (error) {
        if (error.isConnectivityFailure) return;
        rethrow;
      }
    }
  }

  Map<String, dynamic> _messageWithDeliveryStatus(
    CachedFieldMessengerMessage message,
  ) => {
    ...message.payload,
    if (message.pending) 'delivery_status': 'queued',
    if (message.photoBytes != null) 'has_local_photo': true,
    if (message.photoBytes != null) 'local_photo_bytes': message.photoBytes,
  };
}
