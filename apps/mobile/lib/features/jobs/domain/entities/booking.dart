import 'package:kaammitra_mobile/features/jobs/domain/entities/enquiry.dart';

enum BookingStatus {
  confirmed('confirmed'),
  inProgress('in_progress'),
  awaitingConfirmation('awaiting_confirmation'),
  completed('completed'),
  cancelled('cancelled'),
  disputed('disputed');

  const BookingStatus(this.code);

  final String code;

  bool get isActive => this != completed && this != cancelled;

  static BookingStatus? byCode(Object? code) =>
      values.where((BookingStatus item) => item.code == code).firstOrNull;
}

/// The codes are shared with packages/contracts/booking_rules.json.
enum DisputeReason {
  notFinished('not_finished'),
  badWork('bad_work'),
  price('price'),
  other('other');

  const DisputeReason(this.code);

  final String code;
}

enum BookingCancelReason {
  foundOther('found_other'),
  notNeeded('not_needed'),
  emergency('emergency'),
  busy('busy'),
  other('other'),

  /// The other person was not there. Possible only after the agreed time.
  noShowWorker('no_show_worker'),
  noShowCustomer('no_show_customer'),

  /// Set by the backend when nobody said how the work went.
  noReport('no_report');

  const BookingCancelReason(this.code);

  final String code;

  bool get isNoShow => this == noShowWorker || this == noShowCustomer;

  static const List<BookingCancelReason> forCustomer = <BookingCancelReason>[
    foundOther,
    notNeeded,
    other,
    noShowWorker,
  ];
  static const List<BookingCancelReason> forWorker = <BookingCancelReason>[
    emergency,
    busy,
    other,
    noShowCustomer,
  ];
}

enum BookingSide { customer, worker, system, staff }

/// Another time that one of the two people suggested.
class TimeProposal {
  const TimeProposal({required this.day, required this.slot, required this.by});

  final DateTime day;
  final TimeSlot slot;
  final BookingSide by;
}

/// Accepted work, from the agreement to its end. It has the ID of its enquiry.
class Booking {
  const Booking({
    required this.id,
    required this.status,
    required this.day,
    required this.slot,
    required this.agreedAt,
    this.proposal,
    this.startedAt,
    this.doneAt,
    this.completedAt,
    this.isAutomatic = false,
    this.isDecidedByStaff = false,
    this.autoCompleteAt,
    this.cancelledAt,
    this.cancelledBy,
    this.cancelReason,
    this.disputedAt,
    this.disputeReason,
    this.finalAmountPaise,
    this.reviewId,
  });

  /// The same limits as in packages/contracts/booking_rules.json.
  static const int maxAmountPaise = 10000000;
  static const Duration lateBefore = Duration(hours: 2);

  final String id;
  final BookingStatus status;
  final DateTime day;
  final TimeSlot slot;
  final DateTime agreedAt;
  final TimeProposal? proposal;
  final DateTime? startedAt;
  final DateTime? doneAt;
  final DateTime? completedAt;

  /// Completed without an answer of the customer.
  final bool isAutomatic;

  /// Staff ended a complaint this way.
  final bool isDecidedByStaff;

  /// Without an answer the work counts as completed then.
  final DateTime? autoCompleteAt;
  final DateTime? cancelledAt;
  final BookingSide? cancelledBy;
  final BookingCancelReason? cancelReason;
  final DateTime? disputedAt;
  final DisputeReason? disputeReason;

  /// A note for both people, not a payment.
  final int? finalAmountPaise;

  /// Set after the customer wrote a review.
  final String? reviewId;

  bool isLateToCancelAt(DateTime now) => now.isAfter(
    DateTime(day.year, day.month, day.day, slot.from).subtract(lateBefore),
  );

  /// "Nobody came" makes sense only when the time is over.
  bool isTimeOverAt(DateTime now) =>
      !now.isBefore(DateTime(day.year, day.month, day.day, slot.to));
}
