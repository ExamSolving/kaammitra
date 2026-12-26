import 'package:kaammitra_mobile/core/design/widgets/job_slip.dart';
import 'package:kaammitra_mobile/core/errors/app_failure.dart';
import 'package:kaammitra_mobile/core/errors/failure_messages.dart';
import 'package:kaammitra_mobile/core/localization/former_user.dart';
import 'package:kaammitra_mobile/features/jobs/domain/entities/booking.dart';
import 'package:kaammitra_mobile/features/jobs/domain/entities/enquiry.dart';
import 'package:kaammitra_mobile/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

String slotText(AppLocalizations l10n, TimeSlot slot) => switch (slot) {
  TimeSlot.morning => l10n.slotMorning,
  TimeSlot.afternoon => l10n.slotAfternoon,
  TimeSlot.evening => l10n.slotEvening,
};

/// "Today", "Tomorrow" or the date.
String dayText(BuildContext context, DateTime day) {
  final AppLocalizations l10n = AppLocalizations.of(context);
  final DateTime now = DateTime.now();
  if (DateUtils.isSameDay(day, now)) {
    return l10n.dayToday;
  }
  return DateUtils.isSameDay(day, DateTime(now.year, now.month, now.day + 1))
      ? l10n.dayTomorrow
      : MaterialLocalizations.of(context).formatMediumDate(day);
}

String momentText(BuildContext context, DateTime time) {
  final DateTime local = time.toLocal();
  final String clock = MaterialLocalizations.of(
    context,
  ).formatTimeOfDay(TimeOfDay.fromDateTime(local));
  return '${dayText(context, local)}, $clock';
}

/// The day and time of the work, for a slip.
String whenText(BuildContext context, Enquiry enquiry) {
  final AppLocalizations l10n = AppLocalizations.of(context);
  return <String>[
    if (enquiry.isUrgent) l10n.enquiryUrgent,
    dayText(context, enquiry.day),
    slotText(l10n, enquiry.slot),
  ].join(' · ');
}

JobSlipStatus slipStatus(Enquiry enquiry) =>
    switch (enquiry.statusAt(DateTime.now())) {
      EnquiryStatus.pending => JobSlipStatus.waiting,
      EnquiryStatus.accepted => switch (enquiry.bookingStatus) {
        BookingStatus.confirmed || null => JobSlipStatus.accepted,
        BookingStatus.inProgress => JobSlipStatus.inProgress,
        BookingStatus.awaitingConfirmation => JobSlipStatus.needsConfirmation,
        BookingStatus.completed => JobSlipStatus.completed,
        BookingStatus.cancelled => JobSlipStatus.closed,
        BookingStatus.disputed => JobSlipStatus.disputed,
      },
      EnquiryStatus.declined ||
      EnquiryStatus.expired ||
      EnquiryStatus.cancelled => JobSlipStatus.closed,
    };

/// More exact than the usual word of the slip, or null.
String? statusText(
  AppLocalizations l10n,
  Enquiry enquiry, {
  required bool isWorker,
}) => switch (enquiry.statusAt(DateTime.now())) {
  EnquiryStatus.pending => isWorker ? l10n.enquiryStatusNew : null,
  EnquiryStatus.accepted => switch (enquiry.bookingStatus) {
    BookingStatus.awaitingConfirmation when isWorker => l10n.jobStatusWaiting,
    BookingStatus.cancelled => l10n.enquiryStatusCancelled,
    _ => null,
  },
  EnquiryStatus.declined => l10n.enquiryStatusDeclined,
  EnquiryStatus.expired => l10n.enquiryStatusExpired,
  EnquiryStatus.cancelled => l10n.enquiryStatusCancelled,
};

/// What the state means and what to do now.
String explanation(
  BuildContext context,
  Enquiry enquiry, {
  required bool isWorker,
}) {
  final AppLocalizations l10n = AppLocalizations.of(context);
  final String until = momentText(context, enquiry.expiresAt);
  final String name = nameOrFormer(l10n, enquiry.workerName);
  return switch (enquiry.statusAt(DateTime.now())) {
    EnquiryStatus.pending =>
      isWorker
          ? l10n.enquiryPendingWorker(until)
          : l10n.enquiryPendingCustomer(name, until),
    EnquiryStatus.accepted =>
      isWorker
          ? l10n.enquiryAcceptedWorker
          : l10n.enquiryAcceptedCustomer(name),
    EnquiryStatus.declined =>
      isWorker
          ? l10n.enquiryDeclinedWorker
          : switch (enquiry.declineReason) {
              DeclineReason.busy => l10n.enquiryDeclinedBusy(name),
              DeclineReason.tooFar => l10n.enquiryDeclinedFar(name),
              DeclineReason.notMyWork => l10n.enquiryDeclinedWork(name),
              DeclineReason.other || null => l10n.enquiryDeclinedCustomer(name),
            },
    EnquiryStatus.expired =>
      isWorker ? l10n.enquiryExpiredWorker : l10n.enquiryExpiredCustomer(name),
    EnquiryStatus.cancelled =>
      isWorker ? l10n.enquiryCancelledWorker : l10n.enquiryCancelledCustomer,
  };
}

String declineText(AppLocalizations l10n, DeclineReason reason) =>
    switch (reason) {
      DeclineReason.busy => l10n.declineBusy,
      DeclineReason.tooFar => l10n.declineFar,
      DeclineReason.notMyWork => l10n.declineWork,
      DeclineReason.other => l10n.declineOther,
    };

String cancelText(AppLocalizations l10n, CancelReason reason) =>
    switch (reason) {
      CancelReason.foundOther => l10n.cancelFound,
      CancelReason.notNeeded => l10n.cancelNotNeeded,
      CancelReason.mistake => l10n.cancelMistake,
      CancelReason.other => l10n.cancelOther,
    };

/// How accepted work goes on, and what to do now.
String jobExplanation(
  BuildContext context,
  Enquiry enquiry,
  Booking booking, {
  required bool isWorker,
}) {
  final AppLocalizations l10n = AppLocalizations.of(context);
  final String name = nameOrFormer(l10n, enquiry.workerName);
  switch (booking.status) {
    case BookingStatus.confirmed:
      return explanation(context, enquiry, isWorker: isWorker);
    case BookingStatus.inProgress:
      return isWorker ? l10n.jobRunningWorker : l10n.jobRunningCustomer(name);
    case BookingStatus.awaitingConfirmation:
      final DateTime? end = booking.autoCompleteAt;
      final String until = end == null ? '' : momentText(context, end);
      return isWorker
          ? l10n.jobDoneWorker(until)
          : l10n.jobDoneCustomer(name, until);
    case BookingStatus.completed:
      return booking.isDecidedByStaff
          ? l10n.jobEndedStaff
          : booking.isAutomatic
          ? l10n.jobEndedAutomatic
          : l10n.jobEnded;
    case BookingStatus.disputed:
      final String reason = disputeText(
        l10n,
        booking.disputeReason ?? DisputeReason.other,
      );
      return isWorker
          ? l10n.jobDisputedWorker(reason)
          : l10n.jobDisputedCustomer(reason, name);
    case BookingStatus.cancelled:
      return _cancelledText(l10n, booking, name, isWorker: isWorker);
  }
}

String _cancelledText(
  AppLocalizations l10n,
  Booking booking,
  String workerName, {
  required bool isWorker,
}) => switch (booking.cancelReason) {
  BookingCancelReason.noShowWorker =>
    isWorker ? l10n.jobNoShowWorkerSelf : l10n.jobNoShowWorker(workerName),
  BookingCancelReason.noShowCustomer =>
    isWorker ? l10n.jobNoShowCustomer : l10n.jobNoShowCustomerSelf(workerName),
  BookingCancelReason.noReport => l10n.jobNoReport,
  _ => switch (booking.cancelledBy) {
    BookingSide.customer =>
      isWorker ? l10n.jobCancelledByCustomer : l10n.jobCancelledSelf,
    BookingSide.worker =>
      isWorker ? l10n.jobCancelledSelf : l10n.jobCancelledByWorker(workerName),
    BookingSide.staff => l10n.jobCancelledStaff,
    BookingSide.system || null => l10n.enquiryStatusCancelled,
  },
};

String disputeText(AppLocalizations l10n, DisputeReason reason) =>
    switch (reason) {
      DisputeReason.notFinished => l10n.disputeNotFinished,
      DisputeReason.badWork => l10n.disputeBadWork,
      DisputeReason.price => l10n.disputePrice,
      DisputeReason.other => l10n.disputeOther,
    };

String bookingCancelText(AppLocalizations l10n, BookingCancelReason reason) =>
    switch (reason) {
      BookingCancelReason.foundOther => l10n.cancelFound,
      BookingCancelReason.notNeeded => l10n.cancelNotNeeded,
      BookingCancelReason.emergency => l10n.cancelEmergency,
      BookingCancelReason.busy => l10n.declineBusy,
      BookingCancelReason.noShowWorker => l10n.cancelNoShowWorker,
      BookingCancelReason.noShowCustomer => l10n.cancelNoShowCustomer,
      BookingCancelReason.other ||
      BookingCancelReason.noReport => l10n.cancelOther,
    };

/// More helpful than the general message where the reason is known.
String enquiryFailureMessage(AppLocalizations l10n, Object error) {
  final List<String> fields = switch (error) {
    ConflictFailure(:final List<String> fields) => fields,
    InvalidInputFailure(:final List<String> fields) => fields,
    _ => const <String>[],
  };
  return switch (error) {
    TooManyRequestsFailure() => l10n.enquiryDailyLimit,
    DataFailure() => l10n.findWorkerGone,
    _ when fields.contains('openEnquiries') => l10n.enquiryTooManyOpen,
    _ when fields.contains('blocked') => l10n.enquiryBlocked,
    _ when fields.contains('areaId') => l10n.enquiryTooFar,
    _ when fields.contains('addressId') => l10n.enquiryAddressWaiting,
    _ when fields.contains('preferredDate') => l10n.enquiryTimeOver,
    _ when fields.contains('sameTime') => l10n.jobSameTime,
    _ when fields.contains('rescheduleCount') => l10n.jobTooManyTimes,
    _ when fields.contains('expiresAt') => l10n.enquiryExpiredWorker,
    _ => failureMessage(l10n, error),
  };
}
