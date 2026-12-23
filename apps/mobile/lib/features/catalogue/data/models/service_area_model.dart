import 'package:kaammitra_mobile/core/localization/localized_text.dart';
import 'package:kaammitra_mobile/core/utils/geo.dart';
import 'package:kaammitra_mobile/features/catalogue/domain/entities/service_area.dart';

abstract final class ServiceAreaModel {
  /// Returns null for zones and districts, which people do not choose.
  static ServiceArea? fromMap(Map<Object?, Object?> source) {
    if (source['type'] != 'locality') {
      return null;
    }
    final Object? id = source['id'];
    final Object? zoneId = source['zoneId'];
    final Object? name = source['name'];
    final Object? centroid = source['centroid'];
    if (id is! String ||
        zoneId is! String ||
        name is! Map<Object?, Object?> ||
        centroid is! Map<Object?, Object?>) {
      throw const FormatException('A locality is incomplete.');
    }
    final Object? latitude = centroid['latitude'];
    final Object? longitude = centroid['longitude'];
    if (latitude is! num || longitude is! num) {
      throw const FormatException('A locality has no map position.');
    }
    return ServiceArea(
      id: id,
      name: LocalizedText.fromMap(name),
      zoneId: zoneId,
      aliases: _strings(source['aliases']),
      pincodes: _strings(source['pincodes']),
      centroid: GeoPosition(latitude.toDouble(), longitude.toDouble()),
      isActive: source['isActive'] == true,
    );
  }

  static List<String> _strings(Object? value) => value is List<Object?>
      ? value.whereType<String>().toList(growable: false)
      : const <String>[];
}
