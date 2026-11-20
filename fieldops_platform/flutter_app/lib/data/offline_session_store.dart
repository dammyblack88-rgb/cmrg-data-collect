import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'models.dart';

abstract interface class OfflineSessionPointerStorage {
  Future<String?> read();
  Future<void> write(String userId);
  Future<void> clear();
}

class SecureOfflineSessionPointerStorage
    implements OfflineSessionPointerStorage {
  SecureOfflineSessionPointerStorage({FlutterSecureStorage? storage})
    : _storage = storage ?? const FlutterSecureStorage();

  static const _key = 'cmrg_last_offline_session_user_v1';
  final FlutterSecureStorage _storage;

  @override
  Future<String?> read() => _storage.read(key: _key);

  @override
  Future<void> write(String userId) => _storage.write(key: _key, value: userId);

  @override
  Future<void> clear() => _storage.delete(key: _key);
}

abstract interface class OfflineSessionStore {
  Future<UserProfile?> readLast();
  Future<void> cache(UserProfile user);
  Future<void> clearLast();
}
