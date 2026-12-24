// Google replaces these addresses ("tokens") with installation IDs. The old way
// still works, and there are open reports that messages to the new IDs do not
// arrive on some Android phones. The change is in docs/GO_LIVE_CHECKLIST.md,
// because it can only be tested with the live project.
// ignore_for_file: deprecated_member_use

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:geolocator/geolocator.dart';
import 'package:kaammitra_mobile/core/services/push_service.dart';

class FirebasePushService implements PushService {
  const FirebasePushService();

  /// Found on each use, so the app opens even if Firebase failed.
  FirebaseMessaging get _messaging => FirebaseMessaging.instance;

  static bool _isAllowed(NotificationSettings settings) =>
      settings.authorizationStatus == AuthorizationStatus.authorized ||
      settings.authorizationStatus == AuthorizationStatus.provisional;

  @override
  Future<bool> isAllowed() async =>
      _isAllowed(await _messaging.getNotificationSettings());

  @override
  Future<bool> requestPermission() async =>
      _isAllowed(await _messaging.requestPermission());

  /// The location package can already open the settings of this app.
  @override
  Future<void> openPhoneSettings() => Geolocator.openAppSettings();

  @override
  Future<String?> token() => _messaging.getToken();

  @override
  Stream<String> tokenChanges() async* {
    yield* _messaging.onTokenRefresh;
  }

  @override
  Future<void> deleteToken() => _messaging.deleteToken();

  @override
  Stream<PushTap> taps() async* {
    final RemoteMessage? first = await _messaging.getInitialMessage();
    if (first != null) {
      yield _tap(first);
    }
    yield* FirebaseMessaging.onMessageOpenedApp.map(_tap);
  }

  static PushTap _tap(RemoteMessage message) => PushTap(
    notificationId: '${message.data['notificationId'] ?? ''}',
    kind: '${message.data['kind'] ?? ''}',
    targetId: '${message.data['id'] ?? ''}',
  );
}
