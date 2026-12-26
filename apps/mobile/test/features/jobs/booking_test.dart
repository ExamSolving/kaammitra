import 'dart:convert';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kaammitra_mobile/features/jobs/data/models/job_models.dart';
import 'package:kaammitra_mobile/features/jobs/domain/entities/booking.dart';
import 'package:kaammitra_mobile/features/jobs/domain/entities/enquiry.dart';

import '../../helpers/fakes.dart';

void main() {
  test('the rules are the same as in the backend', () {
    final Map<String, dynamic> rules =
        jsonDecode(
              File(
                '../../packages/contracts/booking_rules.json',
              ).readAsStringSync(),
            )
            as Map<String, dynamic>;
    expect(rules['maxAmountPaise'], Booking.maxAmountPaise);
    expect(
      rules['disputeReasons'],
      DisputeReason.values.map((DisputeReason item) => item.code),
    );
    expect(
      rules['customerCancelReasons'],
      BookingCancelReason.forCustomer.map((BookingCancelReason i) => i.code),
    );
    expect(
      rules['workerCancelReasons'],
      BookingCancelReason.forWorker.map((BookingCancelReason i) => i.code),
    );
  });

  final Map<String, dynamic> data = <String, dynamic>{
    'status': 'awaiting_confirmation',
    'scheduledDate': '2027-01-16',
    'timeSlot': 'morning',
    'createdAt': Timestamp.fromDate(DateTime(2027, 1, 15)),
    'workerDoneAt': Timestamp.fromDate(DateTime(2027, 1, 16, 11)),
    'finalAmountPaise': 45000,
    'rescheduleProposal': <String, dynamic>{
      'date': '2027-01-17',
      'slot': 'evening',
      'proposedBy': 'worker',
    },
  };

  test('a saved booking is read completely', () {
    final Booking booking = JobModels.booking('b1', data)!;
    expect(booking.status, BookingStatus.awaitingConfirmation);
    expect(booking.doneAt, DateTime(2027, 1, 16, 11));
    expect(booking.finalAmountPaise, 45000);
    expect(booking.proposal?.slot, TimeSlot.evening);
    expect(booking.proposal?.by, BookingSide.worker);
    expect(booking.startedAt, isNull);
  });

  test('a booking in an unknown state is left out', () {
    expect(
      JobModels.booking('b1', <String, dynamic>{...data, 'status': 'new'}),
      isNull,
    );
  });

  test('knows when cancelling is late, and when the time is over', () {
    final Booking booking = testBooking(day: DateTime(2027, 1, 16));
    expect(booking.isLateToCancelAt(DateTime(2027, 1, 16, 6)), isFalse);
    expect(booking.isLateToCancelAt(DateTime(2027, 1, 16, 6, 1)), isTrue);
    expect(booking.isTimeOverAt(DateTime(2027, 1, 16, 11, 59)), isFalse);
    expect(booking.isTimeOverAt(DateTime(2027, 1, 16, 12)), isTrue);
  });
}
