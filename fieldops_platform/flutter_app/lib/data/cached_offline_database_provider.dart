import 'offline_database.dart';

typedef OfflineDatabaseOpener = Future<OfflineDatabase> Function(int userId);

class CachedOfflineDatabaseProvider {
  CachedOfflineDatabaseProvider(this._opener);

  final OfflineDatabaseOpener _opener;
  final Map<int, Future<OfflineDatabase>> _databases = {};

  Future<OfflineDatabase> call(int userId) {
    if (userId <= 0) {
      throw ArgumentError.value(userId, 'userId', 'Must be a positive ID.');
    }

    final existing = _databases[userId];
    if (existing != null) return existing;

    late final Future<OfflineDatabase> opening;
    opening = Future<OfflineDatabase>.sync(() => _opener(userId)).then(
      (database) => database,
      onError: (Object error, StackTrace stackTrace) {
        _databases.remove(userId);
        Error.throwWithStackTrace(error, stackTrace);
      },
    );
    _databases[userId] = opening;
    return opening;
  }

  Future<void> close() async {
    final databases = _databases.values.toList(growable: false);
    _databases.clear();
    await Future.wait(
      databases.map((database) async => (await database).close()),
    );
  }
}
