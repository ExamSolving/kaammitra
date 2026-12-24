import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

enum PhotoSource { camera, gallery }

/// Takes or chooses one picture and makes it small enough to send.
abstract interface class PhotoPicker {
  /// Null when the person changed their mind. [purpose] names the picture, so
  /// that [recover] can hand it to the right place.
  Future<Uint8List?> pick(PhotoSource source, {required String purpose});

  /// Phones with little memory can close the app while the camera is open.
  /// This returns the picture that was taken for [purpose] just before.
  Future<Uint8List?> recover({required String purpose});
}

final photoPickerProvider = Provider<PhotoPicker>(
  (ref) => throw StateError('photoPickerProvider is set in bootstrap.'),
);

/// Turns the storage path of a public picture into its address.
typedef PhotoUrl = String Function(String path);

final photoUrlProvider = Provider<PhotoUrl>(
  (ref) => throw StateError('photoUrlProvider is set in bootstrap.'),
);

/// Public pictures need no login. [host] is the emulator on a computer, or
/// empty for the live project.
String storagePhotoUrl(
  String path, {
  required String bucket,
  String host = '',
}) {
  final String base = host.isEmpty
      ? 'https://firebasestorage.googleapis.com'
      : 'http://$host:9199';
  return '$base/v0/b/$bucket/o/${Uri.encodeComponent(path)}?alt=media';
}
