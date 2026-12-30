// Google replaces these addresses ("tokens") with installation IDs. The old way
// still works, and there are open reports that messages to the new IDs do not
// arrive on some Android phones. The change is in docs/GO_LIVE_CHECKLIST.md,
// because it can only be tested with the live project.
// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/services.dart';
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

  /// Listens for later taps before it asks for the first one, so that none is
  /// lost in between.
  @override
  Stream<PushTap> taps() {
    final StreamController<PushTap> taps = StreamController<PushTap>();
    StreamSubscription<RemoteMessage>? later;

    Future<void> start() async {
      try {
        later = FirebaseMessaging.onMessageOpenedApp.listen(
          (RemoteMessage message) => taps.add(_tap(message)),
          onError: taps.addError,
        );
        // The same for messages that this app has shown itself.
        _phone.setMethodCallHandler((MethodCall call) async {
          if (call.method == 'openNotification') {
            _addOwn(taps, call.arguments);
          }
        });
        _addOwn(taps, await _phone.invokeMethod<Object>('firstNotification'));
        // The message that started the closed app.
        final RemoteMessage? first = await _messaging.getInitialMessage();
        if (first != null && !taps.isClosed) {
          taps.add(_tap(first));
        }
      } on Object catch (error, stack) {
        if (!taps.isClosed) {
          taps.addError(error, stack);
        }
      }
    }

    taps
      ..onListen = (() => unawaited(start()))
      ..onCancel = () async {
        _phone.setMethodCallHandler(null);
        await later?.cancel();
      };
    return taps.stream;
  }

  static void _addOwn(StreamController<PushTap> taps, Object? data) {
    if (data is Map<Object?, Object?> && !taps.isClosed) {
      taps.add(
        PushTap(
          notificationId: '${data['notificationId'] ?? ''}',
          kind: '${data['kind'] ?? ''}',
          targetId: '${data['id'] ?? ''}',
        ),
      );
    }
  }

  /// The channels are created in Notifications.kt and chosen as in push.ts.
  @override
  Future<bool> show(PushMessage message) async =>
      await _phone.invokeMethod<bool>('showNotification', <String, String>{
        'notificationId': message.notificationId,
        'kind': message.kind,
        'id': message.targetId,
        'title': message.title,
        'body': message.body,
        'channel': message.kind.endsWith('_enquiry')
            ? 'jobs'
            : message.kind == 'news'
            ? 'news'
            : 'updates',
      }) ??
      false;

  @override
  Stream<PushMessage> arrivals() => FirebaseMessaging.onMessage
      .where((RemoteMessage message) => message.notification?.title != null)
      .map((RemoteMessage message) {
        final PushTap about = _tap(message);
        return PushMessage(
          notificationId: about.notificationId,
          kind: about.kind,
          targetId: about.targetId,
          title: message.notification?.title ?? '',
          body: message.notification?.body ?? '',
        );
      });

  /// See Notifications.kt.
  static const MethodChannel _phone = MethodChannel('kaammitra/app');

  @override
  Future<void> signal() async {
    await HapticFeedback.mediumImpact();
    await _phone.invokeMethod<void>('playSound');
  }

  @override
  Future<void> clear(Iterable<String> notificationIds) =>
      _phone.invokeMethod<void>('clearNotifications', notificationIds.toList());

  static PushTap _tap(RemoteMessage message) => PushTap(
    notificationId: '${message.data['notificationId'] ?? ''}',
    kind: '${message.data['kind'] ?? ''}',
    targetId: '${message.data['id'] ?? ''}',
  );
}
