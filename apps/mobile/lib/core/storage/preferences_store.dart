import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Small settings kept on the phone. Never store tokens or private data here.
abstract interface class PreferencesStore {
  String? getString(String key);

  Future<void> setString(String key, String value);
}

abstract final class PreferenceKeys {
  static const String languageCode = 'language_code';
  static const String appMode = 'app_mode';
  static const String themeMode = 'theme_mode';
  static const String startCompleted = 'start_completed';
  static const String areaId = 'area_id';
  static const String servicesVersion = 'services_version';
  static const String areasVersion = 'areas_version';

  /// Which update somebody put off, and when.
  static const String updateLater = 'update_later';

  /// Which picture was being taken when the phone closed the app.
  static const String photoPurpose = 'photo_purpose';

  /// A random name for this installation, for push messages.
  static const String deviceId = 'device_id';
  static const String pushAddressIsOld = 'push_address_is_old';

  static const Set<String> all = <String>{
    languageCode,
    appMode,
    themeMode,
    startCompleted,
    areaId,
    servicesVersion,
    areasVersion,
    updateLater,
    photoPurpose,
    deviceId,
    pushAddressIsOld,
  };
}

final preferencesStoreProvider = Provider<PreferencesStore>(
  (ref) => throw StateError('preferencesStoreProvider is set in bootstrap.'),
);
