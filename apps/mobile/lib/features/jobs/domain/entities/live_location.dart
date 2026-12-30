import 'package:kaammitra_mobile/core/utils/geo.dart';

/// Where the customer is now, shared with the worker of one job.
class LiveLocation {
  const LiveLocation({
    required this.position,
    required this.updatedAt,
    required this.until,
  });

  /// Sharing ends by itself after this time. The database rules allow no more.
  static const Duration longest = Duration(hours: 2);

  final GeoPosition position;
  final DateTime updatedAt;
  final DateTime until;

  bool isSharedAt(DateTime now) => now.isBefore(until);
}
