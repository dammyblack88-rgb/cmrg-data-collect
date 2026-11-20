import 'dart:convert';

import 'package:drift/drift.dart';

import 'drift_offline_collection_store.dart';
import 'models.dart';
import 'offline_database.dart';
import 'offline_session_store.dart';

class DriftOfflineSessionStore implements OfflineSessionStore {
  DriftOfflineSessionStore(
    this._databaseProvider, {
    required this._pointerStorage,
  });

  final OfflineDatabaseProvider _databaseProvider;
  final OfflineSessionPointerStorage _pointerStorage;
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

  @override
  Future<UserProfile?> readLast() async {
    final storedId = await _pointerStorage.read();
    if (storedId == null) return null;
    final userId = int.tryParse(storedId);
    if (userId == null || userId <= 0) {
      throw const FormatException(
        'The saved offline session reference is invalid.',
      );
    }

    final database = await _databaseForUser(userId);
    final row = await (database.select(
      database.cachedUserSessions,
    )..where((table) => table.userId.equals(userId))).getSingleOrNull();
    if (row == null) return null;

    final decoded = jsonDecode(row.payload);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('The saved offline profile is invalid.');
    }
    final cachedAt = DateTime.tryParse(
      decoded['cached_at']?.toString() ?? '',
    );
    if (cachedAt == null ||
        DateTime.now().toUtc().difference(cachedAt.toUtc()) >
            const Duration(days: 14)) {
      await (database.delete(
        database.cachedUserSessions,
      )..where((table) => table.userId.equals(userId))).go();
      await _pointerStorage.clear();
      return null;
    }
    final user = UserProfile.fromJson(decoded);
    if (user.id != userId) {
      throw const FormatException(
        'The saved offline profile does not match its encrypted account.',
      );
    }
    return user;
  }

  @override
  Future<void> cache(UserProfile user) async {
    if (user.id <= 0) {
      throw ArgumentError.value(user.id, 'user.id', 'Must be a positive ID.');
    }

    final database = await _databaseForUser(user.id);
    await database
        .into(database.cachedUserSessions)
        .insertOnConflictUpdate(
          CachedUserSessionsCompanion.insert(
            userId: Value(user.id),
            payload: jsonEncode({
              ...user.toJson(),
              'cached_at': DateTime.now().toUtc().toIso8601String(),
            }),
          ),
        );
    await _pointerStorage.write(user.id.toString());
    if (await _pointerStorage.read() != user.id.toString()) {
      throw StateError('The offline session reference could not be persisted.');
    }
  }

  @override
  Future<void> clearLast() async {
    final storedId = await _pointerStorage.read();
    await _pointerStorage.clear();
    if (storedId == null) return;

    final userId = int.tryParse(storedId);
    if (userId == null || userId <= 0) {
      throw const FormatException(
        'The saved offline session reference is invalid.',
      );
    }

    final database = await _databaseForUser(userId);
    await (database.delete(
      database.cachedUserSessions,
    )..where((table) => table.userId.equals(userId))).go();
  }

  Future<void> close() async {
    final databases = await Future.wait(_databases.values);
    _databases.clear();
    for (final database in databases) {
      await database.close();
    }
  }
}
