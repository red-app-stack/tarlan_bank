import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:tarlan_bank/core/storage/key_value_store.dart';

import 'package:tarlan_bank/core/storage/user_settings.dart';

class SecureStore implements KeyValueStore {
  static const String settingsKey = 'user_settings';
  static const String favoritesKey = 'favorite_transfers';
  final FlutterSecureStorage secureStorage;
  UserSettings? currentSettings;

  SecureStore(this.secureStorage);

  @override
  Future<void> write(String key, String data) async {
    try {
      await secureStorage.write(key: key, value: data);
    } catch (e) {
      print('Error storing data securely: $key, $data');
    }
  }

  @override
  Future<String?> read(String key) async {
    return await secureStorage.read(key: key);
  }

  Future<void> deleteAll() async {
    return await secureStorage.deleteAll();
  }

  @override
  Future<void> delete(String key) async {
    return await secureStorage.delete(key: key);
  }

  Future<void> saveSettings(UserSettings settings) async {
    final settingsJson = jsonEncode(settings.toJson());
    currentSettings = settings;
    await write(settingsKey, settingsJson);
  }

  Future<UserSettings?> loadSettings() async {
    if (currentSettings == null) {
      final settingsJson = await read(settingsKey);
      if (settingsJson != null) {
        currentSettings = UserSettings.fromJson(jsonDecode(settingsJson));
        return currentSettings;
      }
      currentSettings = null;
      return null;
    } else {
      return currentSettings;
    }
  }
}
