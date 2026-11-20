import 'dart:convert';

import 'package:drift/drift.dart';

import 'offline_database.dart';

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

class DriftFieldMessengerStore implements FieldMessengerStore {
  DriftFieldMessengerStore(this._databaseProvider);

  final Future<OfflineDatabase> Function(int userId) _databaseProvider;

  @override
  Future<List<Map<String, dynamic>>> readThreads(int userId) async {
    final database = await _databaseProvider(userId);
    final rows = await (database.select(
      database.cachedMessengerThreads,
    )..where((row) => row.userId.equals(userId))).get();
    return rows
        .map((row) => (jsonDecode(row.payload) as Map).cast<String, dynamic>())
        .toList(growable: false);
  }

  @override
  Future<void> writeThreads(
    int userId,
    List<Map<String, dynamic>> threads,
  ) async {
    final database = await _databaseProvider(userId);
    await database.batch((batch) {
      for (final thread in threads) {
        final threadId = thread['id'];
        if (threadId is! int || threadId <= 0) {
          throw const FormatException('A dispatch thread has an invalid ID.');
        }
        batch.insert(
          database.cachedMessengerThreads,
          CachedMessengerThreadsCompanion.insert(
            userId: userId,
            threadId: threadId,
            payload: jsonEncode(thread),
          ),
          onConflict: DoUpdate(
            (old) => CachedMessengerThreadsCompanion(
              payload: Value(jsonEncode(thread)),
            ),
          ),
        );
      }
    });
  }

  @override
  Future<List<CachedFieldMessengerMessage>> readMessages(
    int userId,
    int threadId,
  ) async {
    final database = await _databaseProvider(userId);
    final rows =
        await (database.select(database.cachedMessengerMessages)
              ..where(
                (row) =>
                    row.userId.equals(userId) & row.threadId.equals(threadId),
              )
              ..orderBy([(row) => OrderingTerm.asc(row.createdAt)]))
            .get();
    return rows
        .map(
          (row) => CachedFieldMessengerMessage(
            threadId: row.threadId,
            clientId: row.clientId,
            payload: (jsonDecode(row.payload) as Map).cast<String, dynamic>(),
            pending: row.pending,
            photoBytes: row.photoBytes,
            photoMime: row.photoMime,
          ),
        )
        .toList(growable: false);
  }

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
    final database = await _databaseProvider(userId);
    await database
        .into(database.cachedMessengerMessages)
        .insertOnConflictUpdate(
          CachedMessengerMessagesCompanion.insert(
            userId: userId,
            threadId: threadId,
            clientId: clientId,
            payload: jsonEncode(payload),
            createdAt:
                payload['created_at'] as String? ??
                DateTime.now().toUtc().toIso8601String(),
            photoBytes: photoBytes == null
                ? const Value.absent()
                : Value(Uint8List.fromList(photoBytes)),
            photoMime: photoMime == null
                ? const Value.absent()
                : Value(photoMime),
            pending: Value(pending),
          ),
        );
  }

  @override
  Future<List<CachedFieldMessengerMessage>> pendingMessages(int userId) async {
    final database = await _databaseProvider(userId);
    final rows =
        await (database.select(database.cachedMessengerMessages)
              ..where(
                (row) => row.userId.equals(userId) & row.pending.equals(true),
              )
              ..orderBy([(row) => OrderingTerm.asc(row.createdAt)]))
            .get();
    return rows
        .map(
          (row) => CachedFieldMessengerMessage(
            threadId: row.threadId,
            clientId: row.clientId,
            payload: (jsonDecode(row.payload) as Map).cast<String, dynamic>(),
            pending: row.pending,
            photoBytes: row.photoBytes,
            photoMime: row.photoMime,
          ),
        )
        .toList(growable: false);
  }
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
