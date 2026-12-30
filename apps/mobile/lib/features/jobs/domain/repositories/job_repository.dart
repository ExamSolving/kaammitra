import 'dart:typed_data';

import 'package:kaammitra_mobile/core/utils/geo.dart';
import 'package:kaammitra_mobile/features/jobs/domain/entities/booking.dart';
import 'package:kaammitra_mobile/features/jobs/domain/entities/enquiry.dart';
import 'package:kaammitra_mobile/features/jobs/domain/entities/enquiry_draft.dart';
import 'package:kaammitra_mobile/features/jobs/domain/entities/job_contact.dart';
import 'package:kaammitra_mobile/features/jobs/domain/entities/live_location.dart';

/// Every method throws an `AppFailure` on error.
abstract interface class JobRepository {
  /// The newest first.
  Stream<List<Enquiry>> watchSent(String uid);

  Stream<List<Enquiry>> watchReceived(String uid);

  /// Null when it does not exist.
  Stream<Enquiry?> watchEnquiry(String id);

  /// Null when it is not shown any more.
  Future<JobContact?> getContact(String id);

  /// Gives the ID for [EnquiryDraft.photoIds]. A retry uses the same
  /// [requestId], so the picture is saved once.
  Future<String> savePhoto(Uint8List image, {required String requestId});

  /// `isExisting` means that an open enquiry for this work was found, and
  /// nothing new was sent.
  Future<({String id, bool isExisting})> send(
    EnquiryDraft draft, {
    required String requestId,
  });

  Future<void> accept(String id);

  Future<void> decline(String id, DeclineReason reason);

  Future<void> cancel(String id, CancelReason reason);

  /// The accepted work. Null when there is none.
  Stream<Booking?> watchBooking(String id);

  Future<void> startWork(String id);

  Future<void> finishWork(String id, {required int? finalAmountPaise});

  /// Also settles a complaint.
  Future<void> confirmWork(String id);

  /// Only staff read the [note].
  Future<void> dispute(String id, DisputeReason reason, {required String note});

  Future<void> proposeTime(String id, DateTime day, TimeSlot slot);

  Future<void> answerProposal(String id, {required bool isAccepted});

  /// Null while the customer shares nothing.
  Stream<LiveLocation?> watchLiveLocation(String id);

  /// Written directly, without a Cloud Function, so it costs almost nothing.
  /// The rules allow it only to the customer, and only before the work is done.
  Future<void> shareLocation(
    Enquiry enquiry,
    GeoPosition position, {
    required DateTime until,
  });

  Future<void> stopSharing(String id);

  Future<void> cancelBooking(String id, BookingCancelReason reason);
}
