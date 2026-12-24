import 'package:kaammitra_mobile/core/utils/geo.dart';

/// Shared between the two people of an accepted job, until some days after it.
class JobContact {
  const JobContact({
    required this.customerPhone,
    required this.workerPhone,
    required this.line1,
    required this.landmark,
    required this.pincode,
    this.position,
  });

  final String? customerPhone;
  final String? workerPhone;
  final String line1;

  /// May be empty.
  final String landmark;
  final String pincode;
  final GeoPosition? position;
}
