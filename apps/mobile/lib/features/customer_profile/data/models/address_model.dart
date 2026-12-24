import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:kaammitra_mobile/core/utils/geo.dart';
import 'package:kaammitra_mobile/features/customer_profile/domain/entities/address.dart';

abstract final class AddressModel {
  /// Without the time of the change, which only the server knows.
  static Map<String, Object?> toMap(Address address) {
    final GeoPosition? position = address.position;
    return <String, Object?>{
      'label': address.label.name,
      'line1': address.line1,
      'landmark': address.landmark,
      'areaId': address.areaId,
      'pincode': address.pincode,
      'geo': position == null
          ? null
          : GeoPoint(position.latitude, position.longitude),
      'schemaVersion': 1,
    };
  }

  static Address fromMap(String id, Map<String, Object?> data) {
    String text(String field) => switch (data[field]) {
      final String value => value,
      _ => '',
    };
    return Address(
      id: id,
      label:
          AddressLabel.values.asNameMap()[data['label']] ?? AddressLabel.other,
      line1: text('line1'),
      landmark: text('landmark'),
      areaId: text('areaId'),
      pincode: text('pincode'),
      position: switch (data['geo']) {
        final GeoPoint point => GeoPosition(point.latitude, point.longitude),
        _ => null,
      },
    );
  }
}
