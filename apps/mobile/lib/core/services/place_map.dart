import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kaammitra_mobile/core/utils/geo.dart';

/// Draws a map with one marker that may move.
typedef PlaceMapBuilder =
    Widget Function({
      required GeoPosition place,
      required bool showsOwnPosition,
      required bool isDark,
    });

/// Null when this version was built without a key for Google Maps. Pages then
/// offer only the way in the map app of the phone.
final placeMapProvider = Provider<PlaceMapBuilder?>((ref) => null);

/// The key comes from android/maps.properties, see MainActivity.kt.
Future<bool> hasMapsKey() async {
  try {
    return await const MethodChannel(
          'kaammitra/app',
        ).invokeMethod<bool>('hasMapsKey') ??
        false;
  } on PlatformException {
    return false;
  } on MissingPluginException {
    return false;
  }
}
