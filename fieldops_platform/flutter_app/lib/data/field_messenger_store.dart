import 'dart:typed_data';

class CachedFieldMessengerMessage {
  const CachedFieldMessengerMessage({
    required this.threadId,
    required this.clientId,
    required this.payload,
    required this.pending,
    this.photoBytes,
    this.photoMime,
  });

  final int threadId;
  final String clientId;
  final Map<String, dynamic> payload;
  final bool pending;
  final Uint8List? photoBytes;
  final String? photoMime;
}

abstract interface class FieldMessengerStore {
  Future<List<Map<String, dynamic>>> readThreads(int userId);
  Future<void> writeThreads(int userId, List<Map<String, dynamic>> threads);
  Future<List<CachedFieldMessengerMessage>> readMessages(
    int userId,
    int threadId,
  );
  Future<void> writeMessage({
    required int userId,
    required int threadId,
    required String clientId,
    required Map<String, dynamic> payload,
    required bool pending,
    List<int>? photoBytes,
    String? photoMime,
  });
  Future<List<CachedFieldMessengerMessage>> pendingMessages(int userId);
}

class MemoryFieldMessengerStore implements FieldMessengerStore {
  final Map<int, Map<int, Map<String, dynamic>>> _threads = {};
  final Map<int, Map<String, CachedFieldMessengerMessage>> _messages = {};

  @override
  Future<List<Map<String, dynamic>>> readThreads(int userId) async =>
      (_threads[userId]?.values ?? const <Map<String, dynamic>>[])
          .map((thread) => Map<String, dynamic>.from(thread))
          .toList(growable: false);

  @override
  Future<void> writeThreads(
    int userId,
    List<Map<String, dynamic>> threads,
  ) async {
    _threads[userId] = {
      for (final thread in threads)
        if (thread['id'] is int)
          thread['id'] as int: Map<String, dynamic>.from(thread),
    };
  }

  @override
  Future<List<CachedFieldMessengerMessage>> readMessages(
    int userId,
    int threadId,
  ) async =>
      (_messages[userId]?.values ?? const <CachedFieldMessengerMessage>[])
          .where((message) => message.threadId == threadId)
          .toList(growable: false);

  @override
  Future<void> writeMessage({
    required int userId,
    required int threadId,
    required String clientId,
    required Map<String, dynamic> payload,
    required bool pending,
    List<int>? photoBytes,
    String? photoMime,
  }) async {
    final messages = _messages.putIfAbsent(userId, () => {});
    final previous = messages[clientId];
    messages[clientId] = CachedFieldMessengerMessage(
      threadId: threadId,
      clientId: clientId,
      payload: Map<String, dynamic>.from(payload),
      pending: pending,
      photoBytes: photoBytes == null
          ? previous?.photoBytes
          : Uint8List.fromList(photoBytes),
      photoMime: photoMime ?? previous?.photoMime,
    );
  }

  @override
  Future<List<CachedFieldMessengerMessage>> pendingMessages(int userId) async =>
      (_messages[userId]?.values ?? const <CachedFieldMessengerMessage>[])
          .where((message) => message.pending)
          .toList(growable: false);
}
