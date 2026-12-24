import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kaammitra_mobile/core/utils/geo.dart';

abstract interface class LocationService {
  /// Reads the position once, after asking for permission. Throws an
  /// `AppFailure` when it is not allowed or not available.
  ///
  /// The approximate position finds the locality. [isExact] is only for an
  /// address that the person wants to save, and fails when it is too vague.
  Future<GeoPosition> currentPosition({bool isExact = false});
}

final locationServiceProvider = Provider<LocationService>(
  (ref) => throw StateError('locationServiceProvider is set in bootstrap.'),
);
