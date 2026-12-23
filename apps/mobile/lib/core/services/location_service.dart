import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kaammitra_mobile/core/utils/geo.dart';

abstract interface class LocationService {
  /// Reads the approximate position once, after asking for permission. Throws
  /// an `AppFailure` when it is not allowed or not available.
  Future<GeoPosition> currentPosition();
}

final locationServiceProvider = Provider<LocationService>(
  (ref) => throw StateError('locationServiceProvider is set in bootstrap.'),
);
