import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kaammitra_mobile/core/services/push_service.dart';
import 'package:kaammitra_mobile/core/storage/preferences_store.dart';
import 'package:kaammitra_mobile/features/notifications/domain/repositories/device_repository.dart';

/// Connects this phone to the person who is signed in, and to nobody else.
class DeviceRegistrar {
  const DeviceRegistrar({
    required this._push,
    required this._devices,
    required this._store,
  });

  final PushService _push;
  final DeviceRepository _devices;
  final PreferencesStore _store;

  /// Also tells the backend that the app is in use. Safe to repeat.
  Future<void> register(String uid) async {
    if (_store.getString(PreferenceKeys.pushAddressIsOld) == 'true') {
      // Signing out did not finish, perhaps without internet. A new address
      // keeps messages for the earlier person away from this one.
      await _push.deleteToken();
      await _store.setString(PreferenceKeys.pushAddressIsOld, 'false');
    }
    final String? token = await _push.token();
    if (token != null) {
      await _devices.save(uid, deviceId: await _deviceId(), token: token);
    }
  }

  /// Call this before signing out; afterwards the backend refuses it.
  Future<void> remove(String uid) async {
    await _store.setString(PreferenceKeys.pushAddressIsOld, 'true');
    await _devices.remove(uid, await _deviceId());
    await _push.deleteToken();
    await _store.setString(PreferenceKeys.pushAddressIsOld, 'false');
  }

  /// A random name for this installation. It says nothing about the phone.
  Future<String> _deviceId() async {
    final String? known = _store.getString(PreferenceKeys.deviceId);
    if (known != null) {
      return known;
    }
    final Random random = Random.secure();
    final String id = <String>[
      for (int i = 0; i < 16; i++)
        random.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ].join();
    await _store.setString(PreferenceKeys.deviceId, id);
    return id;
  }
}

final deviceRepositoryProvider = Provider<DeviceRepository>(
  (ref) => throw StateError('deviceRepositoryProvider is set in bootstrap.'),
);

final deviceRegistrarProvider = Provider<DeviceRegistrar>(
  (ref) => DeviceRegistrar(
    push: ref.watch(pushServiceProvider),
    devices: ref.watch(deviceRepositoryProvider),
    store: ref.watch(preferencesStoreProvider),
  ),
);
