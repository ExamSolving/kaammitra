import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kaammitra_mobile/core/utils/geo.dart';

/// Opens other apps on the phone. Every method returns false when no app can.
abstract interface class LinkOpener {
  /// Opens the phone app with the number. The person still presses "call".
  Future<bool> call(String phone);

  /// Opens a WhatsApp chat with [text] already written, but not sent.
  Future<bool> whatsapp(String phone, {required String text});

  /// Opens the way to a place in the map app.
  Future<bool> directions(GeoPosition place);

  /// Opens the page of this app in Google Play.
  Future<bool> store();
}

final linkOpenerProvider = Provider<LinkOpener>(
  (ref) => throw StateError('linkOpenerProvider is set in bootstrap.'),
);
