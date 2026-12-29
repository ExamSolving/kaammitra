import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The version of this app as Android and Google Play know it, for example
/// 1.0.2. Empty when the phone did not answer; then no update is asked for.
final installedVersionProvider = Provider<String>(
  (ref) => throw StateError('installedVersionProvider is set in bootstrap.'),
);

/// Asks Android, see MainActivity.kt. The number comes from pubspec.yaml when
/// the app is built, so it is never written a second time in the code.
Future<String> readInstalledVersion() async {
  try {
    return await const MethodChannel(
          'kaammitra/app',
        ).invokeMethod<String>('version') ??
        '';
  } on PlatformException {
    return '';
  } on MissingPluginException {
    return '';
  }
}
