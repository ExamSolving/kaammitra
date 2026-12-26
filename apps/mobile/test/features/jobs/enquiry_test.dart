import 'dart:convert';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kaammitra_mobile/features/jobs/data/models/job_models.dart';
import 'package:kaammitra_mobile/features/jobs/domain/entities/booking.dart';
import 'package:kaammitra_mobile/features/jobs/domain/entities/enquiry.dart';
import 'package:kaammitra_mobile/features/jobs/domain/entities/enquiry_draft.dart';

import '../../helpers/fakes.dart';

Map<String, dynamic> _json(String path) =>
    jsonDecode(File('../../packages/contracts/$path').readAsStringSync())
        as Map<String, dynamic>;

void main() {
  test('the rules are the same as in the backend', () {
    final Map<String, dynamic> rules = _json('enquiry_rules.json');
    expect(rules['maxOpen'], EnquiryRules.maxOpen);
    expect(rules['maxPhotos'], EnquiryRules.maxPhotos);
    expect(rules['daysAhead'], EnquiryRules.daysAhead);
    expect(rules['minDescription'], EnquiryRules.minDescription);
    expect(rules['maxDescription'], EnquiryRules.maxDescription);
    expect(rules['slots'], <String, dynamic>{
      for (final TimeSlot slot in TimeSlot.values)
        slot.name: <String, dynamic>{'from': slot.from, 'to': slot.to},
    });
    expect(
      rules['declineReasons'],
      DeclineReason.values.map((DeclineReason item) => item.code),
    );
    expect(
      rules['cancelReasons'],
      CancelReason.values.map((CancelReason item) => item.code),
    );
  });

  test('sends what the backend expects', () {
    final Map<String, dynamic> sample = _json(
      'samples/create_enquiry_request.json',
    );
    expect(
      JobModels.payload(
        EnquiryDraft(
          workerId: 'w_ramesh',
          serviceId: 'plumber',
          description: ' The kitchen tap is leaking. ',
          photoIds: const <String>['photo-id-number-0001'],
          day: DateTime(2027, 1, 15),
          slot: TimeSlot.evening,
          isUrgent: false,
          addressId: '1',
        ),
      ),
      sample['payload'],
    );
  });

  test('offers the next possible time', () {
    ({DateTime day, TimeSlot slot}) first(int hour, [int minute = 0]) =>
        firstPossibleTime(DateTime(2027, 1, 15, hour, minute));
    final DateTime today = DateTime(2027, 1, 15);
    expect(first(6), (day: today, slot: TimeSlot.morning));
    expect(first(11), (day: today, slot: TimeSlot.morning));
    expect(first(11, 1), (day: today, slot: TimeSlot.afternoon));
    expect(first(19, 30), (day: DateTime(2027, 1, 16), slot: TimeSlot.morning));
  });

  group('a saved enquiry', () {
    final DateTime end = DateTime(2027, 1, 15, 20);
    final Map<String, dynamic> data = <String, dynamic>{
      'customerId': 'anita',
      'workerId': 'ramesh',
      'customerFirstName': 'Anita',
      'workerName': 'Ramesh Kumar',
      'serviceId': 'plumber',
      'areaId': 'padrauna',
      'description': 'Tap',
      'photoPaths': <dynamic>['enquiries/anita/a.jpg'],
      'preferredDate': '2027-01-15',
      'timeSlot': 'evening',
      'isUrgent': true,
      'status': 'pending',
      'expiresAt': Timestamp.fromDate(end),
      'declineReason': null,
    };

    test('is read completely', () {
      final Enquiry item = JobModels.enquiry('ab12cd34', data)!;
      expect(item.day, DateTime(2027, 1, 15));
      expect(item.slot, TimeSlot.evening);
      expect(item.isUrgent, isTrue);
      expect(item.number, 'AB12CD');
      expect(
        Enquiry.smallPhoto(item.photoPaths.single),
        'enquiries/anita/a_thumb.jpg',
      );
    });

    test('is over at its deadline, before the backend has closed it', () {
      final Enquiry item = JobModels.enquiry('a', data)!;
      expect(
        item.statusAt(end.subtract(const Duration(minutes: 1))),
        EnquiryStatus.pending,
      );
      expect(item.statusAt(end), EnquiryStatus.expired);
    });

    test('in an unknown state is left out', () {
      expect(
        JobModels.enquiry('a', <String, dynamic>{...data, 'status': 'new'}),
        isNull,
      );
    });
  });

  test('work that was accepted before the bookings existed is open', () {
    expect(testEnquiry().isActiveJob, isFalse);
    expect(
      testEnquiry(
        status: EnquiryStatus.accepted,
        bookingStatus: BookingStatus.completed,
      ).isActiveJob,
      isFalse,
    );
    final Enquiry old = JobModels.enquiry('a', <String, dynamic>{
      'status': 'accepted',
      'timeSlot': 'evening',
      'preferredDate': '2027-01-15',
      'expiresAt': Timestamp.fromDate(DateTime(2027)),
    })!;
    expect(old.isActiveJob, isTrue);
  });
}
