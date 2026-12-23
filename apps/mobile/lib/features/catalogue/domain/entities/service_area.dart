import 'package:kaammitra_mobile/core/localization/localized_text.dart';
import 'package:kaammitra_mobile/core/utils/geo.dart';

/// A place that customers choose and workers cover: a bazaar, a group of wards
/// or a cluster of villages.
class ServiceArea {
  const ServiceArea({
    required this.id,
    required this.name,
    required this.zoneId,
    required this.aliases,
    required this.pincodes,
    required this.centroid,
    required this.isActive,
  });

  final String id;
  final LocalizedText name;
  final String zoneId;

  /// Villages and other spellings that belong to this place.
  final List<String> aliases;
  final List<String> pincodes;
  final GeoPosition centroid;
  final bool isActive;

  Iterable<String> get searchTexts => <String>[
    ...name.values.values,
    ...aliases,
    ...pincodes,
  ];
}

/// The place closest to [position], or null when even that is further away
/// than [maxKm]. Then KaamMitra does not serve this position yet.
ServiceArea? nearestArea(
  GeoPosition position,
  List<ServiceArea> areas, {
  double maxKm = 12,
}) {
  ServiceArea? nearest;
  double best = maxKm;
  for (final ServiceArea area in areas) {
    final double distance = area.centroid.distanceKmTo(position);
    if (distance <= best) {
      nearest = area;
      best = distance;
    }
  }
  return nearest;
}
