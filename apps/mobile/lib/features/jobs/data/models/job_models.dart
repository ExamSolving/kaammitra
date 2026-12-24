import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:kaammitra_mobile/core/utils/geo.dart';
import 'package:kaammitra_mobile/features/jobs/domain/entities/enquiry.dart';
import 'package:kaammitra_mobile/features/jobs/domain/entities/enquiry_draft.dart';
import 'package:kaammitra_mobile/features/jobs/domain/entities/job_contact.dart';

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
    );
  }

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

  static Map<String, Object?> payload(EnquiryDraft draft) => <String, Object?>{
    'workerId': draft.workerId,
    'serviceId': draft.serviceId,
    'description': draft.description.trim(),
    'photoIds': draft.photoIds,
    'preferredDate': _date(draft.day),
    'timeSlot': draft.slot.name,
    'isUrgent': draft.isUrgent,
    'addressId': draft.addressId,
  };

  static String _date(DateTime day) => <String>[
    '${day.year}',
    '${day.month}'.padLeft(2, '0'),
    '${day.day}'.padLeft(2, '0'),
  ].join('-');

  static String _text(Object? value) => value is String ? value : '';

  static String? _textOrNull(Object? value) => value is String ? value : null;
}
