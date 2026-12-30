import 'dart:convert';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:kaammitra_mobile/core/errors/app_failure.dart';
import 'package:kaammitra_mobile/core/firebase/backend_client.dart';
import 'package:kaammitra_mobile/core/firebase/backend_error_mapper.dart';
import 'package:kaammitra_mobile/core/utils/geo.dart';
import 'package:kaammitra_mobile/features/jobs/data/models/job_models.dart';
import 'package:kaammitra_mobile/features/jobs/domain/entities/booking.dart';
import 'package:kaammitra_mobile/features/jobs/domain/entities/enquiry.dart';
import 'package:kaammitra_mobile/features/jobs/domain/entities/enquiry_draft.dart';
import 'package:kaammitra_mobile/features/jobs/domain/entities/job_contact.dart';
import 'package:kaammitra_mobile/features/jobs/domain/entities/live_location.dart';
import 'package:kaammitra_mobile/features/jobs/domain/repositories/job_repository.dart';

typedef _Snapshot = DocumentSnapshot<Map<String, dynamic>>;

/// Reads directly, limited by the database rules. Cloud Functions make every
/// change.
class FirestoreJobRepository implements JobRepository {
  const FirestoreJobRepository(this._firestore, this._backend);

  static const int _shown = 50;

  /// A picture can take a while on a slow connection.
  static const Duration _uploadTimeout = Duration(minutes: 2);

  final FirebaseFirestore _firestore;
  final BackendClient _backend;

  @override
  Stream<List<Enquiry>> watchSent(String uid) => _watch('customerId', uid);

  @override
  Stream<List<Enquiry>> watchReceived(String uid) => _watch('workerId', uid);

  Stream<List<Enquiry>> _watch(String field, String uid) => _firestore
      .collection('enquiries')
      .where(field, isEqualTo: uid)
      .orderBy('createdAt', descending: true)
      .limit(_shown)
      .snapshots()
      .map(
        (QuerySnapshot<Map<String, dynamic>> result) => result.docs
            .map(
              (QueryDocumentSnapshot<Map<String, dynamic>> document) =>
                  JobModels.enquiry(document.id, document.data()),
            )
            .nonNulls
            .toList(),
      )
      .handleError(_rethrow);

  @override
  Stream<Enquiry?> watchEnquiry(String id) =>
      _watchOne('enquiries/$id', JobModels.enquiry);

  @override
  Stream<Booking?> watchBooking(String id) =>
      _watchOne('bookings/$id', JobModels.booking);

  Stream<T?> _watchOne<T>(
    String path,
    T? Function(String id, Map<String, dynamic> data) read,
  ) => _firestore
      .doc(path)
      .snapshots(includeMetadataChanges: true)
      // Offline, an unknown record looks missing.
      .where(
        (_Snapshot snapshot) =>
            snapshot.exists || !snapshot.metadata.isFromCache,
      )
      .map((_Snapshot snapshot) {
        final Map<String, dynamic>? data = snapshot.data();
        return data == null ? null : read(snapshot.id, data);
      })
      .handleError(_rethrow);

  @override
  Future<JobContact?> getContact(String id) async {
    try {
      final _Snapshot snapshot = await _firestore
          .doc('bookings/$id/contact/details')
          .get();
      final Map<String, dynamic>? data = snapshot.data();
      return data == null ? null : JobModels.contact(data);
    } on FirebaseException catch (error) {
      if (error.code == 'permission-denied') {
        // The rules hide it some days after the work.
        return null;
      }
      throw mapBackendError(status: error.code);
    }
  }

  DocumentReference<Map<String, dynamic>> _live(String id) =>
      _firestore.doc('bookings/$id/live/customer');

  @override
  Stream<LiveLocation?> watchLiveLocation(String id) async* {
    while (true) {
      try {
        await for (final _Snapshot snapshot in _live(id).snapshots()) {
          yield JobModels.liveLocation(snapshot.data());
        }
      } on FirebaseException {
        // The rules hide an old one. A new one may come while the page is open.
        yield null;
      }
      await Future<void>.delayed(const Duration(minutes: 1));
    }
  }

  @override
  Future<void> shareLocation(
    Enquiry enquiry,
    GeoPosition position, {
    required DateTime until,
  }) async {
    try {
      await _live(enquiry.id).set(<String, Object?>{
        'customerId': enquiry.customerId,
        'participants': <String>[enquiry.customerId, enquiry.workerId],
        'geo': GeoPoint(position.latitude, position.longitude),
        'updatedAt': FieldValue.serverTimestamp(),
        'expireAt': Timestamp.fromDate(until),
      });
    } on FirebaseException catch (error) {
      throw mapBackendError(status: error.code);
    }
  }

  @override
  Future<void> stopSharing(String id) async {
    try {
      await _live(id).delete();
    } on FirebaseException catch (error) {
      throw mapBackendError(status: error.code);
    }
  }

  @override
  Future<String> savePhoto(
    Uint8List image, {
    required String requestId,
  }) async => _id(
    await _backend.call(
      'saveEnquiryPhoto',
      payload: <String, Object?>{'image': base64Encode(image)},
      requestId: requestId,
      timeout: _uploadTimeout,
    ),
    'photoId',
  );

  @override
  Future<({String id, bool isExisting})> send(
    EnquiryDraft draft, {
    required String requestId,
  }) async {
    final Map<String, Object?> result = await _backend.call(
      'createEnquiry',
      payload: JobModels.payload(draft),
      requestId: requestId,
    );
    return (
      id: _id(result, 'enquiryId'),
      isExisting: result['isExisting'] == true,
    );
  }

  @override
  Future<void> accept(String id) => _backend.call(
    'respondToEnquiry',
    payload: <String, Object?>{'action': 'accept', 'enquiryId': id},
  );

  @override
  Future<void> decline(String id, DeclineReason reason) => _backend.call(
    'respondToEnquiry',
    payload: <String, Object?>{
      'action': 'decline',
      'enquiryId': id,
      'reasonCode': reason.code,
    },
  );

  @override
  Future<void> cancel(String id, CancelReason reason) => _backend.call(
    'cancelEnquiry',
    payload: <String, Object?>{'enquiryId': id, 'reasonCode': reason.code},
  );

  @override
  Future<void> startWork(String id) => _update(id, 'start');

  @override
  Future<void> finishWork(String id, {required int? finalAmountPaise}) =>
      _update(id, 'done', <String, Object?>{
        'finalAmountPaise': finalAmountPaise,
      });

  @override
  Future<void> confirmWork(String id) => _update(id, 'confirm');

  @override
  Future<void> dispute(
    String id,
    DisputeReason reason, {
    required String note,
  }) => _update(id, 'dispute', <String, Object?>{
    'reasonCode': reason.code,
    'note': note.trim(),
  });

  @override
  Future<void> proposeTime(String id, DateTime day, TimeSlot slot) => _update(
    id,
    'propose',
    <String, Object?>{'date': JobModels.date(day), 'timeSlot': slot.name},
  );

  @override
  Future<void> answerProposal(String id, {required bool isAccepted}) =>
      _update(id, isAccepted ? 'accept_time' : 'refuse_time');

  @override
  Future<void> cancelBooking(String id, BookingCancelReason reason) =>
      _backend.call(
        'cancelBooking',
        payload: <String, Object?>{'bookingId': id, 'reasonCode': reason.code},
      );

  Future<void> _update(
    String id,
    String action, [
    Map<String, Object?> values = const <String, Object?>{},
  ]) => _backend.call(
    'updateBookingStatus',
    payload: <String, Object?>{'action': action, 'bookingId': id, ...values},
  );

  static String _id(Map<String, Object?> result, String field) =>
      switch (result[field]) {
        final String id => id,
        _ => throw UnexpectedFailure('$field is missing'),
      };

  static Never _rethrow(Object error) => throw error is FirebaseException
      ? mapBackendError(status: error.code)
      : error;
}
