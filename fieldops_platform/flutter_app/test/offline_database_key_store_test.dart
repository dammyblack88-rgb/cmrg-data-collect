import 'package:cmrg_data_collect/data/offline_database_key_store.dart';
import 'package:flutter_test/flutter_test.dart';

class MemoryDatabaseKeyStorage implements OfflineDatabaseKeyStorage {
  final Map<String, String> values = {};

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String value) async {
    values[key] = value;
  }
}

void main() {
  late MemoryDatabaseKeyStorage storage;
  late SecureOfflineDatabaseKeyStore keyStore;

  setUp(() {
    storage = MemoryDatabaseKeyStorage();
    keyStore = SecureOfflineDatabaseKeyStore(storage: storage);
  });

  test('creates a random account-scoped key and reuses it', () async {
    final first = await keyStore.getOrCreateKey(
      userId: 42,
      databaseExists: false,
    );
    final second = await keyStore.getOrCreateKey(
      userId: 42,
      databaseExists: true,
    );
    final otherUser = await keyStore.getOrCreateKey(
      userId: 19,
      databaseExists: false,
    );

    expect(first, matches(RegExp(r'^[0-9a-f]{64}$')));
    expect(second, first);
    expect(otherUser, isNot(first));
  });

  test('reads a saved key without creating a key for another account', () async {
    final key = await keyStore.getOrCreateKey(
      userId: 42,
      databaseExists: false,
    );

    expect(await keyStore.readExistingKey(userId: 42), key);
    expect(await keyStore.readExistingKey(userId: 19), isNull);
    expect(storage.values, hasLength(1));
  });

  test('does not replace a missing key for an existing database', () async {
    await expectLater(
      keyStore.getOrCreateKey(userId: 42, databaseExists: true),
      throwsStateError,
    );
    expect(storage.values, isEmpty);
  });

  test('fails closed when the stored key is malformed', () async {
    storage.values['cmrg_offline_db_key_v1_u42'] = 'not-a-key';

    await expectLater(
      keyStore.getOrCreateKey(userId: 42, databaseExists: false),
      throwsFormatException,
    );
    expect(storage.values['cmrg_offline_db_key_v1_u42'], 'not-a-key');
  });
}
