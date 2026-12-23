import 'package:geolocator/geolocator.dart';
import 'package:kaammitra_mobile/core/errors/app_failure.dart';
import 'package:kaammitra_mobile/core/services/location_service.dart';
import 'package:kaammitra_mobile/core/utils/geo.dart';

/// Uses only the approximate location, which is enough to find the locality.
class DeviceLocationService implements LocationService {
  const DeviceLocationService();

  @override
  Future<GeoPosition> currentPosition() async {
    try {
      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        throw const LocationDeniedFailure('No permission');
      }
      if (!await Geolocator.isLocationServiceEnabled()) {
        throw const LocationUnavailableFailure('Location is off');
      }
      final Position position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.low,
          timeLimit: Duration(seconds: 15),
        ),
      );
      return GeoPosition(position.latitude, position.longitude);
    } on AppFailure {
      rethrow;
    } on Object catch (error) {
      throw LocationUnavailableFailure(error.runtimeType.toString());
    }
  }
}
