import 'dart:math';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

abstract interface class OfflineDatabaseKeyStorage {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
}

class FlutterSecureDatabaseKeyStorage implements OfflineDatabaseKeyStorage {
  FlutterSecureDatabaseKeyStorage({FlutterSecureStorage? storage})
    : _storage = storage ?? const FlutterSecureStorage();

  final FlutterSecureStorage _storage;

  @override
  Future<String?> read(String key) => _storage.read(key: key);

  @override
  Future<void> write(String key, String value) =>
      _storage.write(key: key, value: value);
}

class SecureOfflineDatabaseKeyStore {
  SecureOfflineDatabaseKeyStore({required this.storage});

  static final _keyPattern = RegExp(r'^[0-9a-fA-F]{64}$');
  static final _secureRandom = Random.secure();

  final OfflineDatabaseKeyStorage storage;

  String _storageKey(int userId) => 'cmrg_offline_db_key_v1_u$userId';

  Future<String?> readExistingKey({required int userId}) async {
    if (userId <= 0) {
      throw ArgumentError.value(userId, 'userId', 'Must be a positive ID.');
    }

    final existing = await storage.read(_storageKey(userId));
    if (existing != null && !_keyPattern.hasMatch(existing)) {
      throw const FormatException(
        'The saved offline database key is invalid.',
      );
    }
    return existing;
  }

  Future<String> getOrCreateKey({
    required int userId,
    required bool databaseExists,
  }) async {
    if (userId <= 0) {
      throw ArgumentError.value(userId, 'userId', 'Must be a positive ID.');
    }

    final keyName = _storageKey(userId);
    final existing = await readExistingKey(userId: userId);
    if (existing != null) {
      return existing;
    }
    if (databaseExists) {
      throw StateError(
        'The offline database exists but its encryption key is unavailable.',
      );
    }

    final key = List<String>.generate(
      32,
      (_) => _secureRandom.nextInt(256).toRadixString(16).padLeft(2, '0'),
      growable: false,
    ).join();
    await storage.write(keyName, key);
    if (await storage.read(keyName) != key) {
      throw StateError('The offline database key could not be persisted.');
    }
    return key;
  }
}
