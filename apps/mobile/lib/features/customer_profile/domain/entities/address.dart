import 'package:kaammitra_mobile/core/utils/geo.dart';

enum AddressLabel { home, work, other }

/// Where a job takes place. Only the owner can read it. A worker gets a copy
/// after accepting the job.
class Address {
  const Address({
    required this.id,
    required this.label,
    required this.line1,
    required this.landmark,
    required this.areaId,
    required this.pincode,
    this.position,
  });

  /// One of [slots]. The database rules accept no other ID, which is how the
  /// limit of five is enforced.
  final String id;
  final AddressLabel label;

  /// House, street or mohalla.
  final String line1;

  /// May be empty.
  final String landmark;
  final String areaId;
  final String pincode;

  /// The exact place, if the person saved it while standing there.
  final GeoPosition? position;

  static const List<String> slots = <String>['1', '2', '3', '4', '5'];

  @override
  bool operator ==(Object other) =>
      other is Address &&
      other.id == id &&
      other.label == label &&
      other.line1 == line1 &&
      other.landmark == landmark &&
      other.areaId == areaId &&
      other.pincode == pincode &&
      other.position == position;

  @override
  int get hashCode =>
      Object.hash(id, label, line1, landmark, areaId, pincode, position);
}

/// Null when all five places are used.
String? freeAddressSlot(List<Address> addresses) {
  for (final String slot in Address.slots) {
    if (!addresses.any((Address address) => address.id == slot)) {
      return slot;
    }
  }
  return null;
}

/// The main address. Falls back to the first one, so there is always a main
/// address when any address exists.
Address? mainAddress(List<Address> addresses, String? defaultId) {
  for (final Address address in addresses) {
    if (address.id == defaultId) {
      return address;
    }
  }
  return addresses.isEmpty ? null : addresses.first;
}

enum AddressField { line1, landmark, area, pincode }

/// The fields that must be corrected. firebase/firestore.rules checks the same.
Set<AddressField> addressProblems({
  required String line1,
  required String landmark,
  required String? areaId,
  required String pincode,
}) => <AddressField>{
  if (line1.trim().length < 3 || line1.trim().length > 120) AddressField.line1,
  if (landmark.trim().length > 80) AddressField.landmark,
  if (areaId == null) AddressField.area,
  if (!RegExp(r'^[1-9][0-9]{5}$').hasMatch(pincode)) AddressField.pincode,
};
