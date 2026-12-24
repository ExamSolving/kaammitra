import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Opens other apps on the phone. Both methods return false when no app can.
abstract interface class LinkOpener {
  /// Opens the phone app with the number. The person still presses "call".
  Future<bool> call(String phone);

  /// Opens a WhatsApp chat with [text] already written, but not sent.
  Future<bool> whatsapp(String phone, {required String text});
}

final linkOpenerProvider = Provider<LinkOpener>(
  (ref) => throw StateError('linkOpenerProvider is set in bootstrap.'),
);
