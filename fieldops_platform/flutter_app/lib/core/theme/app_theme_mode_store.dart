import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:material_ui/material_ui.dart';

abstract interface class AppThemeModeStore {
  Future<ThemeMode?> read();
  Future<void> write(ThemeMode mode);
}

class MemoryAppThemeModeStore implements AppThemeModeStore {
  ThemeMode? _mode;

  @override
  Future<ThemeMode?> read() async => _mode;

  @override
  Future<void> write(ThemeMode mode) async => _mode = mode;
}

class SecureAppThemeModeStore implements AppThemeModeStore {
  const SecureAppThemeModeStore() : _storage = const FlutterSecureStorage();

  static const _key = 'cmrg_app_theme_mode';
  final FlutterSecureStorage _storage;

  @override
  Future<ThemeMode?> read() async {
    final value = await _storage.read(key: _key);
    return switch (value) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      'system' => ThemeMode.system,
      null => null,
      _ => throw FormatException('Unknown saved CMRG theme mode: $value'),
    };
  }

  @override
  Future<void> write(ThemeMode mode) =>
      _storage.write(key: _key, value: mode.name);
}
