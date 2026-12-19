import 'package:cmrg_data_collect/data/drift_offline_session_store.dart';
import 'package:cmrg_data_collect/data/models.dart';
import 'package:cmrg_data_collect/data/offline_database.dart';
import 'package:cmrg_data_collect/data/offline_session_store.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

class MemorySessionPointerStorage implements OfflineSessionPointerStorage {
  String? userId;

  @override
  Future<String?> read() async => userId;

  @override
  Future<void> write(String value) async => userId = value;

  @override
  Future<void> clear() async => userId = null;
}

void main() {
  late MemorySessionPointerStorage pointerStorage;
  late DriftOfflineSessionStore store;
  final databases = <int, OfflineDatabase>{};

  setUp(() {
    pointerStorage = MemorySessionPointerStorage();
    store = DriftOfflineSessionStore(
      (userId) async => databases.putIfAbsent(
        userId,
        () => OfflineDatabase(NativeDatabase.memory()),
      ),
      pointerStorage: pointerStorage,
    );
  });

  tearDown(() async {
    await store.close();
    databases.clear();
  });

  test(
    'restores only a profile cached in its per-user encrypted database',
    () async {
      const user = UserProfile(
        id: 42,
        name: 'Field Enumerator',
        email: 'field@example.org',
        role: 'enumerator',
        department: 'Field Operations',
        organizationName: 'CMRG',
        organizationId: 7,
      );

      await store.cache(user);

      expect(await pointerStorage.read(), '42');
      expect((await store.readLast())?.toJson(), user.toJson());
    },
  );

  test('clears the device session pointer on explicit sign out', () async {
    const user = UserProfile(
      id: 42,
      name: 'Field Enumerator',
      email: 'field@example.org',
      role: 'enumerator',
      department: 'Field Operations',
      organizationName: 'CMRG',
      organizationId: 7,
    );
    await store.cache(user);

    await store.clearLast();

    expect(await store.readLast(), isNull);
    pointerStorage.userId = '42';
    expect(await store.readLast(), isNull);
  });
}
