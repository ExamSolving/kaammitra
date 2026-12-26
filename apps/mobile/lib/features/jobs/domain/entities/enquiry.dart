import 'package:kaammitra_mobile/features/jobs/domain/entities/booking.dart';

/// Part of the day for the work, in full hours.
enum TimeSlot {
  morning(8, 12),
  afternoon(12, 16),
  evening(16, 20);

  const TimeSlot(this.from, this.to);

  final int from;
  final int to;
}

enum EnquiryStatus { pending, accepted, declined, expired, cancelled }

/// The codes are shared with packages/contracts/enquiry_rules.json.
enum DeclineReason {
  busy('busy'),
  tooFar('too_far'),
  notMyWork('not_my_work'),
  other('other');

  const DeclineReason(this.code);

  final String code;
}

enum CancelReason {
  foundOther('found_other'),
  notNeeded('not_needed'),
  mistake('mistake'),
  other('other');

  const CancelReason(this.code);

  final String code;
}

/// A customer's request to one worker. It names only the locality; phone
/// numbers and the address are in `JobContact` after the worker accepts.
class Enquiry {
  const Enquiry({
    required this.id,
    required this.customerId,
    required this.workerId,
    required this.customerName,
    required this.workerName,
    required this.serviceId,
    required this.areaId,
    required this.description,
    required this.day,
    required this.slot,
    required this.status,
    required this.expiresAt,
    this.photoPaths = const <String>[],
    this.isUrgent = false,
    this.declineReason,
    this.bookingStatus,
  });

  final String id;
  final String customerId;
  final String workerId;

  /// First name only.
  final String customerName;
  final String workerName;
  final String serviceId;
  final String areaId;
  final String description;
  final List<String> photoPaths;
  final DateTime day;
  final TimeSlot slot;
  final bool isUrgent;
  final EnquiryStatus status;
  final DateTime expiresAt;
  final DeclineReason? declineReason;

  /// How the accepted work goes on. Null before the worker accepts.
  final BookingStatus? bookingStatus;

  /// Short enough to read out on the phone.
  String get number => (id.length > 6 ? id.substring(0, 6) : id).toUpperCase();

  /// The backend closes old enquiries every 15 minutes. Until then the phone
  /// already shows that the time is over.
  EnquiryStatus statusAt(DateTime now) =>
      status == EnquiryStatus.pending && !expiresAt.isAfter(now)
      ? EnquiryStatus.expired
      : status;

  /// Accepted work that has not ended yet.
  bool get isActiveJob => bookingStatus?.isActive ?? false;

  static String smallPhoto(String path) =>
      path.replaceFirst(RegExp(r'\.jpg$'), '_thumb.jpg');
}
