import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:kaammitra_mobile/core/utils/geo.dart';
import 'package:kaammitra_mobile/features/jobs/domain/entities/booking.dart';
import 'package:kaammitra_mobile/features/jobs/domain/entities/enquiry.dart';
import 'package:kaammitra_mobile/features/jobs/domain/entities/enquiry_draft.dart';
import 'package:kaammitra_mobile/features/jobs/domain/entities/job_contact.dart';
import 'package:kaammitra_mobile/features/jobs/domain/entities/live_location.dart';

abstract final class JobModels {
  /// Null for a damaged record or a state that this app does not know.
  static Enquiry? enquiry(String id, Map<String, dynamic> data) {
    final EnquiryStatus? status = EnquiryStatus.values
        .asNameMap()[data['status']];
    final TimeSlot? slot = TimeSlot.values.asNameMap()[data['timeSlot']];
    final DateTime? day = DateTime.tryParse(_text(data['preferredDate']));
    final Object? expiresAt = data['expiresAt'];
    if (status == null ||
        slot == null ||
        day == null ||
        expiresAt is! Timestamp) {
      return null;
    }
    return Enquiry(
      id: id,
      customerId: _text(data['customerId']),
      workerId: _text(data['workerId']),
      customerName: _text(data['customerFirstName']),
      workerName: _text(data['workerName']),
      serviceId: _text(data['serviceId']),
      areaId: _text(data['areaId']),
      description: _text(data['description']),
      photoPaths: switch (data['photoPaths']) {
        final List<Object?> paths => paths.whereType<String>().toList(),
        _ => const <String>[],
      },
      day: day,
      slot: slot,
      isUrgent: data['isUrgent'] == true,
      status: status,
      expiresAt: expiresAt.toDate(),
      declineReason: DeclineReason.values
          .where((DeclineReason item) => item.code == data['declineReason'])
          .firstOrNull,
      // Work that was accepted before module M12 has no copy of the state.
      bookingStatus:
          BookingStatus.byCode(data['bookingStatus']) ??
          (status == EnquiryStatus.accepted ? BookingStatus.confirmed : null),
    );
  }

  /// Null for a damaged record or a state that this app does not know.
  static Booking? booking(String id, Map<String, dynamic> data) {
    final BookingStatus? status = BookingStatus.byCode(data['status']);
    final TimeSlot? slot = TimeSlot.values.asNameMap()[data['timeSlot']];
    final DateTime? day = DateTime.tryParse(_text(data['scheduledDate']));
    if (status == null || slot == null || day == null) {
      return null;
    }
    return Booking(
      id: id,
      status: status,
      day: day,
      slot: slot,
      agreedAt: _time(data['createdAt']) ?? day,
      proposal: _proposal(data['rescheduleProposal']),
      startedAt: _time(data['startedAt']),
      doneAt: _time(data['workerDoneAt']),
      completedAt: _time(data['completedAt']),
      reviewId: switch (data['reviewId']) {
        final String id => id,
        _ => null,
      },
      isAutomatic: data['completionType'] == 'automatic',
      isDecidedByStaff: data['completionType'] == 'staff',
      autoCompleteAt: _time(data['autoCompleteAt']),
      cancelledAt: _time(data['cancelledAt']),
      cancelledBy: BookingSide.values.asNameMap()[data['cancelledBy']],
      cancelReason: BookingCancelReason.values
          .where(
            (BookingCancelReason item) => item.code == data['cancelReason'],
          )
          .firstOrNull,
      disputedAt: _time(data['disputedAt']),
      disputeReason: DisputeReason.values
          .where((DisputeReason item) => item.code == data['disputeReason'])
          .firstOrNull,
      finalAmountPaise: switch (data['finalAmountPaise']) {
        final num paise => paise.toInt(),
        _ => null,
      },
    );
  }

  static TimeProposal? _proposal(Object? data) {
    if (data case {
      'date': final String date,
      'slot': final String slotName,
      'proposedBy': final String side,
    }) {
      final DateTime? day = DateTime.tryParse(date);
      final TimeSlot? slot = TimeSlot.values.asNameMap()[slotName];
      final BookingSide? by = BookingSide.values.asNameMap()[side];
      return day == null || slot == null || by == null
          ? null
          : TimeProposal(day: day, slot: slot, by: by);
    }
    return null;
  }

  static DateTime? _time(Object? value) =>
      value is Timestamp ? value.toDate() : null;

  static JobContact contact(Map<String, dynamic> data) => JobContact(
    customerPhone: _textOrNull(data['customerPhone']),
    workerPhone: _textOrNull(data['workerPhone']),
    line1: _text(data['line1']),
    landmark: _text(data['landmark']),
    pincode: _text(data['pincode']),
    position: switch (data['geo']) {
      final GeoPoint point => GeoPosition(point.latitude, point.longitude),
      _ => null,
    },
  );

  /// Null for a missing or damaged record.
  static LiveLocation? liveLocation(Map<String, dynamic>? data) =>
      switch ((data?['geo'], data?['expireAt'])) {
        (final GeoPoint point, final Timestamp until) => LiveLocation(
          position: GeoPosition(point.latitude, point.longitude),
          // Empty on the customer's own phone until the server has answered.
          updatedAt: _time(data?['updatedAt']) ?? DateTime.now(),
          until: until.toDate(),
        ),
        _ => null,
      };

  static Map<String, Object?> payload(EnquiryDraft draft) => <String, Object?>{
    'workerId': draft.workerId,
    'serviceId': draft.serviceId,
    'description': draft.description.trim(),
    'photoIds': draft.photoIds,
    'preferredDate': date(draft.day),
    'timeSlot': draft.slot.name,
    'isUrgent': draft.isUrgent,
    'addressId': draft.addressId,
    'isRepeat': draft.isRepeat,
  };

  /// The day as the backend writes it.
  static String date(DateTime day) => <String>[
    '${day.year}',
    '${day.month}'.padLeft(2, '0'),
    '${day.day}'.padLeft(2, '0'),
  ].join('-');

  static String _text(Object? value) => value is String ? value : '';

  static String? _textOrNull(Object? value) => value is String ? value : null;
}
