import 'package:flutter_riverpod/flutter_riverpod.dart';

/// A tapped message. It says only which page to open.
class PushTap {
  const PushTap({
    required this.notificationId,
    required this.kind,
    this.targetId = '',
  });

  final String notificationId;
  final String kind;
  final String targetId;
}

/// A message that arrived while the app is open, in the person's language.
class PushMessage {
  const PushMessage({
    required this.notificationId,
    required this.kind,
    required this.title,
    this.body = '',
    this.targetId = '',
  });

  final String notificationId;
  final String kind;
  final String targetId;
  final String title;
  final String body;
}

/// Messages on the phone's own notification bar. They are only a prompt; the
/// list inside the app is complete without them.
abstract interface class PushService {
  Future<bool> isAllowed();

  /// Android shows its question at most twice. Later calls return false
  /// without asking.
  Future<bool> requestPermission();

  Future<void> openPhoneSettings();

  /// The address of this app on this phone. Null when there is none, for
  /// example without Google Play services.
  Future<String?> token();

  Stream<String> tokenChanges();

  /// Messages to the earlier address do not arrive any more.
  Future<void> deleteToken();

  /// Includes the message that opened the app.
  Stream<PushTap> taps();

  /// Messages that arrive while the app is open. Firebase does not show them.
  Stream<PushMessage> arrivals();

  /// Shows a message like any other app does, also while this one is open.
  /// Taps come through [taps]. False when the phone does not allow it.
  Future<bool> show(PushMessage message);

  /// The phone's usual message sound and a short vibration, unless the phone
  /// is silent.
  Future<void> signal();

  /// Removes messages from the phone's notification bar.
  Future<void> clear(Iterable<String> notificationIds);
}

final pushServiceProvider = Provider<PushService>(
  (ref) => throw StateError('pushServiceProvider is set in bootstrap.'),
);
