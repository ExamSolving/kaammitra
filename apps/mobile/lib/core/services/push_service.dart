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
}

final pushServiceProvider = Provider<PushService>(
  (ref) => throw StateError('pushServiceProvider is set in bootstrap.'),
);
