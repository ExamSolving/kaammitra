import 'package:kaammitra_mobile/core/storage/preferences_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SharedPreferencesStore implements PreferencesStore {
  const SharedPreferencesStore._(this._preferences);

  final SharedPreferencesWithCache _preferences;

  static Future<SharedPreferencesStore> open() async {
    final SharedPreferencesWithCache preferences =
        await SharedPreferencesWithCache.create(
          cacheOptions: const SharedPreferencesWithCacheOptions(
            allowList: PreferenceKeys.all,
          ),
        );
    return SharedPreferencesStore._(preferences);
  }

  @override
  String? getString(String key) => _preferences.getString(key);

  @override
  Future<void> setString(String key, String value) =>
      _preferences.setString(key, value);
}
