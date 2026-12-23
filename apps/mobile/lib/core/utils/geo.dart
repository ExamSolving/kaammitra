import 'dart:math';

/// A point on the map.
class GeoPosition {
  const GeoPosition(this.latitude, this.longitude);

  final double latitude;
  final double longitude;

  /// Straight-line distance. Roads are longer, so show it as "about".
  double distanceKmTo(GeoPosition other) {
    double radians(double degrees) => degrees * pi / 180;
    final double dLat = radians(other.latitude - latitude);
    final double dLng = radians(other.longitude - longitude);
    double square(double value) => value * value;
    final double a =
        square(sin(dLat / 2)) +
        cos(radians(latitude)) *
            cos(radians(other.latitude)) *
            square(sin(dLng / 2));
    return 2 * 6371 * asin(sqrt(a));
  }

  @override
  bool operator ==(Object other) =>
      other is GeoPosition &&
      other.latitude == latitude &&
      other.longitude == longitude;

  @override
  int get hashCode => Object.hash(latitude, longitude);
}
