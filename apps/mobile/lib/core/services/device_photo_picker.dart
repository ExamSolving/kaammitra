import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:kaammitra_mobile/core/errors/app_failure.dart';
import 'package:kaammitra_mobile/core/services/photo_picker.dart';
import 'package:kaammitra_mobile/core/storage/preferences_store.dart';

class DevicePhotoPicker implements PhotoPicker {
  DevicePhotoPicker(this._preferences);

  /// The backend makes its own pictures of this size, so more is wasted data.
  static const double _maxSide = 1280;
  static const int _quality = 75;

  /// The same limit as in the backend.
  static const int _maxBytes = 3 * 1024 * 1024;

  final PreferencesStore _preferences;
  final ImagePicker _picker = ImagePicker();

  @override
  Future<Uint8List?> pick(PhotoSource source, {required String purpose}) async {
    await _preferences.setString(PreferenceKeys.photoPurpose, purpose);
    try {
      return await _read(
        await _picker.pickImage(
          source: switch (source) {
            PhotoSource.camera => ImageSource.camera,
            PhotoSource.gallery => ImageSource.gallery,
          },
          maxWidth: _maxSide,
          maxHeight: _maxSide,
          imageQuality: _quality,
          requestFullMetadata: false,
        ),
      );
    } on PlatformException catch (error) {
      throw UnexpectedFailure('Photo: ${error.code}');
    } finally {
      // Reached only when the app stayed open.
      await _preferences.setString(PreferenceKeys.photoPurpose, '');
    }
  }

  @override
  Future<Uint8List?> recover({required String purpose}) async {
    if (defaultTargetPlatform != TargetPlatform.android ||
        _preferences.getString(PreferenceKeys.photoPurpose) != purpose) {
      return null;
    }
    await _preferences.setString(PreferenceKeys.photoPurpose, '');
    final LostDataResponse lost = await _picker.retrieveLostData();
    return _read(lost.file);
  }

  static Future<Uint8List?> _read(XFile? file) async {
    if (file == null) {
      return null;
    }
    final Uint8List bytes = await file.readAsBytes();
    if (bytes.length > _maxBytes) {
      throw const InvalidInputFailure('Photo is too large', <String>['image']);
    }
    return bytes;
  }
}
