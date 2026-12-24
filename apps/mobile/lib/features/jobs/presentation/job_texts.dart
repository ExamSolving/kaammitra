import 'package:kaammitra_mobile/core/design/widgets/job_slip.dart';
import 'package:kaammitra_mobile/core/errors/app_failure.dart';
import 'package:kaammitra_mobile/core/errors/failure_messages.dart';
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

JobSlipStatus slipStatus(EnquiryStatus status) => switch (status) {
  EnquiryStatus.pending => JobSlipStatus.waiting,
  EnquiryStatus.accepted => JobSlipStatus.accepted,
  EnquiryStatus.declined ||
  EnquiryStatus.expired ||
  EnquiryStatus.cancelled => JobSlipStatus.closed,
};

String statusText(
  AppLocalizations l10n,
  EnquiryStatus status, {
  required bool isWorker,
}) => switch (status) {
  EnquiryStatus.pending => isWorker ? l10n.enquiryStatusNew : l10n.slipWaiting,
  EnquiryStatus.accepted => l10n.slipAccepted,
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
  final String name = enquiry.workerName;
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
    _ when fields.contains('areaId') => l10n.enquiryTooFar,
    _ when fields.contains('addressId') => l10n.enquiryAddressWaiting,
    _ when fields.contains('preferredDate') => l10n.enquiryTimeOver,
    _ when fields.contains('expiresAt') => l10n.enquiryExpiredWorker,
    _ => failureMessage(l10n, error),
  };
}
