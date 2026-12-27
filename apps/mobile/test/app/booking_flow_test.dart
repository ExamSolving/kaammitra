import 'package:flutter_test/flutter_test.dart';
import 'package:kaammitra_mobile/core/errors/app_failure.dart';
import 'package:kaammitra_mobile/core/storage/preferences_store.dart';
import 'package:kaammitra_mobile/features/auth/domain/entities/auth_user.dart';
import 'package:kaammitra_mobile/features/auth/domain/entities/user_profile.dart';
import 'package:kaammitra_mobile/features/customer_profile/domain/entities/address.dart';
import 'package:kaammitra_mobile/features/discovery/domain/entities/listed_worker.dart';
import 'package:kaammitra_mobile/features/jobs/domain/entities/booking.dart';
import 'package:kaammitra_mobile/features/jobs/domain/entities/enquiry.dart';
import 'package:kaammitra_mobile/features/worker_profile/domain/entities/worker_profile.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/fakes.dart';
import '../helpers/pump_app.dart';

void main() {
  late FakeJobRepository jobs;

  /// Opens the page of the work, as the customer or as the worker.
  Future<void> open(
    WidgetTester tester,
    Booking booking, {
    bool isWorker = false,
  }) async {
    jobs = FakeJobRepository(<Enquiry>[
      testEnquiry(
        status: EnquiryStatus.accepted,
        bookingStatus: booking.status,
      ),
    ])..booking = booking;
    await pumpApp(
      tester,
      store: returning()
        ..values[PreferenceKeys.areaId] = 'padrauna'
        ..values[PreferenceKeys.appMode] = isWorker ? 'worker' : 'customer',
      auth: FakeAuthRepository(
        user: const AuthUser(uid: 'u1', phone: '+919800000001'),
      ),
      profiles: FakeProfileRepository(
        profile: const UserProfile(
          uid: 'u1',
          displayName: 'Anita',
          isActive: true,
          privacyVersion: 1,
          termsVersion: 1,
          homeAreaId: 'padrauna',
        ),
      ),
      addresses: FakeAddressRepository(addresses: <Address>[testAddress('1')]),
      discovery: FakeDiscoveryRepository(<ListedWorker>[ramesh]),
      workers: FakeWorkerRepository(
        profile: const WorkerProfile(
          uid: 'u1',
          displayName: 'Ramesh Kumar',
          serviceIds: <String>['plumber'],
          verification: Verification.approved,
        ),
      ),
      jobs: jobs,
    );
    await tester.tap(find.text('Jobs').last);
    await tester.pumpAndSettle();
    await tapText(tester, isWorker ? 'Anita · Padrauna' : 'Ramesh Kumar');
  }

  testWidgets('a worker starts and finishes, with the amount', (tester) async {
    await open(tester, testBooking(), isWorker: true);
    await tapText(tester, 'Start work');
    expect(find.text('Work in progress'), findsOneWidget);
    expect(find.text('Cancel work'), findsNothing);

    await tapText(tester, 'Work is done');
    await tester.enterText(find.byType(TextField), '९९९९९९९');
    await tapText(tester, 'Work is done');
    expect(find.textContaining('Write a number up to'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '४५०');
    await tapText(tester, 'Work is done');
    expect(jobs.booking?.finalAmountPaise, 45000);
    expect(find.text('Waiting for the customer'), findsOneWidget);
    expect(find.text('Amount: ₹450'), findsOneWidget);
    expect(find.text('Yes, the work is done'), findsNothing);
  });

  testWidgets('a customer confirms and books again', (tester) async {
    await open(tester, testBooking(status: BookingStatus.awaitingConfirmation));
    await tapText(tester, 'Yes, the work is done');
    expect(find.text('Completed'), findsOneWidget);
    await tapText(tester, 'Book again');
    expect(find.text('The kitchen tap is leaking.'), findsOneWidget);
    await tapText(tester, 'Continue');
    await tapText(tester, 'Send enquiry');
    expect(jobs.drafts.single.isRepeat, isTrue);
  });

  testWidgets('a customer reports a problem and later settles it', (
    tester,
  ) async {
    await open(tester, testBooking(status: BookingStatus.awaitingConfirmation));
    await tapText(tester, 'Something is wrong');
    await tapText(tester, 'Report problem');
    expect(find.text('Choose at least one'), findsOneWidget);
    await tapText(tester, 'The work is not finished');
    await tester.enterText(find.byType(TextField), 'It still leaks');
    await tapText(tester, 'Report problem');
    expect(jobs.disputeNote, 'It still leaks');
    expect(find.text('Complaint raised'), findsOneWidget);
    await tapText(tester, 'The problem is solved');
    expect(find.text('Completed'), findsOneWidget);
  });

  testWidgets('another time is suggested and can be taken back', (
    tester,
  ) async {
    await open(tester, testBooking());
    await tapText(tester, 'Suggest another time');
    await tapText(tester, 'Tomorrow');
    await tapText(tester, 'Evening, 4–8');
    await tapText(tester, 'Send suggestion');
    expect(jobs.booking?.proposal?.slot, TimeSlot.evening);
    expect(find.text('Accept new time'), findsNothing);
    await tapText(tester, 'Take back');
    expect(jobs.booking?.proposal, isNull);
  });

  testWidgets('the other person accepts the new time', (tester) async {
    await open(
      tester,
      testBooking(
        proposal: TimeProposal(
          day: DateTime.now().add(const Duration(days: 2)),
          slot: TimeSlot.evening,
          by: BookingSide.customer,
        ),
      ),
      isWorker: true,
    );
    expect(find.text('Anita suggests another time:'), findsOneWidget);
    await tapText(tester, 'Accept new time');
    expect(jobs.booking?.slot, TimeSlot.evening);
  });

  testWidgets('"nobody came" is offered only after the time', (tester) async {
    await open(tester, testBooking());
    await tapText(tester, 'Cancel work');
    expect(find.text('The worker did not come'), findsNothing);
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    expect(jobs.booking?.status, BookingStatus.confirmed);
  });

  testWidgets('after the time the customer says that nobody came', (
    tester,
  ) async {
    await open(tester, testBooking(day: DateTime(2026)));
    await tapText(tester, 'Cancel work');
    await tapText(tester, 'The worker did not come');
    expect(jobs.booking?.cancelReason, BookingCancelReason.noShowWorker);
    expect(find.text('Cancelled'), findsOneWidget);
    // Numbers are not needed any more.
    expect(find.text('Call'), findsNothing);
    expect(find.text('Book again'), findsOneWidget);
  });

  testWidgets('a refused step is explained and nothing changes', (
    tester,
  ) async {
    await open(tester, testBooking(), isWorker: true);
    jobs.error = const ConflictFailure('test', <String>['status']);
    await tapText(tester, 'Start work');
    expect(find.textContaining('already changed'), findsOneWidget);
    expect(find.text('Start work'), findsOneWidget);
  });

  testWidgets('the home page shows open work', (tester) async {
    await open(tester, testBooking());
    await tapBack(tester);
    await tapText(tester, 'Home');
    await tester.ensureVisible(find.text('Your open work'));
    expect(find.text('Your open work'), findsOneWidget);
  });

  testWidgets('both people read what staff decided', (tester) async {
    await open(
      tester,
      testBooking(status: BookingStatus.completed, isDecidedByStaff: true),
    );
    expect(find.textContaining('The work counts as completed'), findsOneWidget);
  });

  testWidgets('a complaint can end without completed work', (tester) async {
    await open(
      tester,
      testBooking(
        status: BookingStatus.cancelled,
        cancelledBy: BookingSide.staff,
      ),
      isWorker: true,
    );
    expect(find.textContaining('closed this work'), findsOneWidget);
  });
}
