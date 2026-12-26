import 'package:kaammitra_mobile/features/jobs/domain/entities/enquiry.dart';

/// Checked again by the backend. A test compares them with
/// packages/contracts/enquiry_rules.json.
abstract final class EnquiryRules {
  static const int maxOpen = 5;
  static const int maxPhotos = 3;
  static const int daysAhead = 14;
  static const int minDescription = 10;
  static const int maxDescription = 500;
}

/// What the customer has filled in.
class EnquiryDraft {
  const EnquiryDraft({
    required this.workerId,
    required this.serviceId,
    required this.description,
    required this.photoIds,
    required this.day,
    required this.slot,
    required this.isUrgent,
    required this.addressId,
    this.isRepeat = false,
  });

  final String workerId;
  final String serviceId;
  final String description;

  /// From [JobRepository.savePhoto].
  final List<String> photoIds;
  final DateTime day;
  final TimeSlot slot;
  final bool isUrgent;
  final String addressId;

  /// Started with "book again".
  final bool isRepeat;
}

/// Today counts until one hour before the end of the time.
bool isPossibleTime(DateTime now, DateTime day, TimeSlot slot) =>
    DateTime(day.year, day.month, day.day, slot.to).difference(now) >=
    const Duration(hours: 1);

/// The next time that is still possible.
({DateTime day, TimeSlot slot}) firstPossibleTime(DateTime now) {
  final DateTime today = DateTime(now.year, now.month, now.day);
  for (final TimeSlot slot in TimeSlot.values) {
    if (isPossibleTime(now, today, slot)) {
      return (day: today, slot: slot);
    }
  }
  return (
    day: DateTime(now.year, now.month, now.day + 1),
    slot: TimeSlot.morning,
  );
}
