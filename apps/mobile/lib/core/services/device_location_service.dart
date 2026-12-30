import 'package:geolocator/geolocator.dart';
import 'package:kaammitra_mobile/core/errors/app_failure.dart';
import 'package:kaammitra_mobile/core/services/location_service.dart';
import 'package:kaammitra_mobile/core/utils/geo.dart';

class DeviceLocationService implements LocationService {
  const DeviceLocationService();

  /// Good enough to find a house.
  static const double _maxErrorMetres = 100;

  @override
  Future<GeoPosition> currentPosition({bool isExact = false}) async {
    try {
      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        throw const LocationDeniedFailure('No permission');
      }
      if (isExact && !await _isExactAllowed()) {
        throw const LocationInexactFailure('Only approximate is allowed');
      }
      if (!await Geolocator.isLocationServiceEnabled()) {
        throw const LocationUnavailableFailure('Location is off');
      }
      final Position position = await Geolocator.getCurrentPosition(
        locationSettings: LocationSettings(
          accuracy: isExact ? LocationAccuracy.best : LocationAccuracy.low,
          timeLimit: Duration(seconds: isExact ? 25 : 15),
        ),
      );
      if (isExact && position.accuracy > _maxErrorMetres) {
        throw const LocationInexactFailure('Weak signal');
      }
      return GeoPosition(position.latitude, position.longitude);
    } on AppFailure {
      rethrow;
    } on Object catch (error) {
      throw LocationUnavailableFailure(error.runtimeType.toString());
    }
  }

  @override
  Stream<GeoPosition> watchPosition() async* {
    final LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      throw const LocationDeniedFailure('No permission');
    }
    yield* Geolocator.getPositionStream(
      // Few updates: enough to find somebody, and kind to the battery.
      locationSettings: const LocationSettings(distanceFilter: 25),
    ).map(
      (Position position) => GeoPosition(position.latitude, position.longitude),
    );
  }

  /// Android lets people allow only the approximate position. Asking again
  /// shows the choice once more.
  static Future<bool> _isExactAllowed() async {
    if (await Geolocator.getLocationAccuracy() ==
        LocationAccuracyStatus.precise) {
      return true;
    }
    await Geolocator.requestPermission();
    return await Geolocator.getLocationAccuracy() ==
        LocationAccuracyStatus.precise;
  }
}
