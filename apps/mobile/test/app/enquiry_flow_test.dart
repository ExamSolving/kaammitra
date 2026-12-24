import 'package:flutter_test/flutter_test.dart';
import 'package:kaammitra_mobile/core/errors/app_failure.dart';
import 'package:kaammitra_mobile/core/localization/localized_text.dart';
import 'package:kaammitra_mobile/core/storage/preferences_store.dart';
import 'package:kaammitra_mobile/features/auth/domain/entities/auth_user.dart';
import 'package:kaammitra_mobile/features/auth/domain/entities/user_profile.dart';
import 'package:kaammitra_mobile/features/customer_profile/domain/entities/address.dart';
import 'package:kaammitra_mobile/features/discovery/domain/entities/listed_worker.dart';
import 'package:kaammitra_mobile/features/jobs/domain/entities/enquiry.dart';
import 'package:kaammitra_mobile/features/notifications/domain/entities/app_notification.dart';
import 'package:kaammitra_mobile/features/worker_profile/domain/entities/worker_profile.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/fakes.dart';
import '../helpers/pump_app.dart';

void main() {
  late FakeJobRepository jobs;
  late FakeLinkOpener links;
  late FakeAddressRepository addresses;

  setUp(() {
    jobs = FakeJobRepository();
    links = FakeLinkOpener();
    addresses = FakeAddressRepository(addresses: <Address>[testAddress('1')]);
  });

  Future<void> open(
    WidgetTester tester, {
    bool isWorker = false,
    bool isGuest = false,
    WorkerProfile? profile,
    FakeNotificationRepository? notifications,
    String language = 'en',
  }) => pumpApp(
    tester,
    store: returning(language: language)
      ..values[PreferenceKeys.areaId] = 'padrauna'
      ..values[PreferenceKeys.appMode] = isWorker ? 'worker' : 'customer',
    auth: isGuest
        ? null
        : FakeAuthRepository(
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
    addresses: addresses,
    discovery: FakeDiscoveryRepository(<ListedWorker>[ramesh, sunil]),
    workers: FakeWorkerRepository(profile: profile),
    jobs: jobs,
    links: links,
    notifications: notifications,
  );

  const WorkerProfile approved = WorkerProfile(
    uid: 'u1',
    displayName: 'Ramesh Kumar',
    serviceIds: <String>['plumber'],
    verification: Verification.approved,
  );

  Future<void> openForm(WidgetTester tester) async {
    await tester.tap(find.text('Plumber').first);
    await tester.pumpAndSettle();
    await tapText(tester, 'Ramesh Kumar');
    await tester.tap(find.text('Send enquiry'));
    await tester.pumpAndSettle();
  }

  Finder description() => find.byType(TextField).first;

  testWidgets('a customer sends an enquiry and sees it', (tester) async {
    await open(tester);
    await openForm(tester);
    await tapText(tester, 'Continue');
    expect(find.textContaining('Describe the work'), findsOneWidget);

    await tester.enterText(description(), 'Call me: 98000 00001');
    await tester.pumpAndSettle();
    expect(find.textContaining('Do not write phone numbers'), findsOneWidget);

    await tester.enterText(description(), 'The kitchen tap is leaking');
    await tapText(tester, 'Add a photo');
    await tester.tap(find.text('Take a photo'));
    await tester.pumpAndSettle();
    await tapText(tester, 'Tomorrow');
    await tapText(tester, 'Evening, 4–8');
    await tapText(tester, 'Continue');

    expect(find.text('Is everything correct?'), findsOneWidget);
    expect(find.textContaining('House 12'), findsOneWidget);
    await tapText(tester, 'Send enquiry');

    expect(jobs.drafts.single.workerId, 'ramesh');
    expect(jobs.drafts.single.slot, TimeSlot.evening);
    expect(jobs.drafts.single.photoIds, hasLength(1));
    expect(jobs.drafts.single.addressId, '1');
    expect(find.text('Enquiry'), findsOneWidget);
    expect(find.textContaining('can answer until'), findsOneWidget);

    // The form is not open any more in the first tab.
    await tapText(tester, 'Home');
    expect(find.text('Is everything correct?'), findsNothing);
  });

  testWidgets('a lost connection repeats the same request', (tester) async {
    await open(tester);
    await openForm(tester);
    await tester.enterText(description(), 'The kitchen tap is leaking');
    await tapText(tester, 'Continue');
    jobs.error = const OfflineFailure('test');
    await tapText(tester, 'Send enquiry');
    expect(find.textContaining('No internet'), findsOneWidget);
    jobs.error = null;
    await tapText(tester, 'Send enquiry');
    expect(jobs.requests, hasLength(2));
    expect(jobs.requests.toSet(), hasLength(1));
  });

  testWidgets('says exactly why it was refused', (tester) async {
    await open(tester);
    await openForm(tester);
    await tester.enterText(description(), 'The kitchen tap is leaking');
    await tapText(tester, 'Continue');
    jobs.error = const ConflictFailure('test', <String>['openEnquiries']);
    await tapText(tester, 'Send enquiry');
    expect(find.textContaining('5 open enquiries'), findsOneWidget);
    // The details are still there.
    await tapText(tester, 'Edit');
    expect(find.text('The kitchen tap is leaking'), findsOneWidget);
  });

  testWidgets('the address can be added on the way', (tester) async {
    addresses = FakeAddressRepository();
    await open(tester);
    await openForm(tester);
    await tester.enterText(description(), 'The kitchen tap is leaking');
    await tapText(tester, 'Continue');
    expect(find.text('Add the address of the work'), findsOneWidget);
    await tapText(tester, 'Add address');
    await tester.enterText(find.byType(TextField).first, 'House 7');
    await tapText(tester, 'Save address');
    expect(find.text('The kitchen tap is leaking'), findsOneWidget);
    expect(find.textContaining('House 7'), findsOneWidget);
  });

  testWidgets('a guest signs in first', (tester) async {
    await open(tester, isGuest: true);
    await openForm(tester);
    expect(find.text('Send code'), findsOneWidget);
  });

  testWidgets('a worker accepts, then sees number and address', (tester) async {
    jobs = FakeJobRepository(<Enquiry>[testEnquiry()]);
    await open(tester, isWorker: true, profile: approved);
    expect(find.text('New enquiries'), findsOneWidget);
    await tapText(tester, 'Anita · Padrauna');
    expect(find.text('The kitchen tap is leaking.'), findsOneWidget);
    expect(find.textContaining('House 12'), findsNothing);

    await tapText(tester, 'Accept work');
    await tester.tap(find.text('Accept work').last);
    await tester.pumpAndSettle();
    expect(find.text('Accepted'), findsOneWidget);
    expect(find.text('House 12'), findsOneWidget);
    await tapText(tester, 'Call');
    await tapText(tester, 'Show the way');
    expect(links.opened, <String>['call +919800000001', 'directions 26.9']);
    expect(find.text('Accept work'), findsNothing);
  });

  testWidgets('a worker declines with a reason', (tester) async {
    jobs = FakeJobRepository(<Enquiry>[testEnquiry()]);
    await open(tester, isWorker: true, profile: approved);
    await tapText(tester, 'Anita · Padrauna');
    await tapText(tester, 'I cannot come');
    await tester.tap(find.text('Too far'));
    await tester.pumpAndSettle();
    expect(jobs.items.single.declineReason, DeclineReason.tooFar);
    expect(find.text('Declined'), findsOneWidget);
  });

  testWidgets('a customer cancels', (tester) async {
    jobs = FakeJobRepository(<Enquiry>[testEnquiry()]);
    await open(tester);
    await tapText(tester, 'Jobs');
    await tapText(tester, 'Ramesh Kumar');
    await tapText(tester, 'Cancel enquiry');
    await tester.tap(find.text('I found another worker'));
    await tester.pumpAndSettle();
    expect(jobs.cancelReason, CancelReason.foundOther);
    expect(find.text('Cancelled'), findsOneWidget);
  });

  testWidgets('without an answer other workers are offered', (tester) async {
    jobs = FakeJobRepository(<Enquiry>[
      testEnquiry(expiresAt: DateTime.now().subtract(const Duration(hours: 1))),
    ]);
    await open(tester);
    await tapText(tester, 'Jobs');
    expect(find.text('No answer'), findsOneWidget);
    await tapText(tester, 'Ramesh Kumar');
    expect(find.textContaining('did not reply in time'), findsOneWidget);
    expect(find.text('Cancel enquiry'), findsNothing);
    await tapText(tester, 'Sunil Yadav');
    expect(find.text('Send enquiry'), findsOneWidget);
  });

  testWidgets('a message opens the enquiry in the right mode', (tester) async {
    jobs = FakeJobRepository(<Enquiry>[testEnquiry()]);
    await open(
      tester,
      profile: approved,
      notifications: FakeNotificationRepository(<AppNotification>[
        AppNotification(
          id: 'n1',
          title: const LocalizedText(<String, String>{'en': 'New job request'}),
          body: const LocalizedText(<String, String>{'en': 'Open it'}),
          kind: 'received_enquiry',
          targetId: 'enquiry1',
          createdAt: DateTime(2026),
          isRead: false,
        ),
      ]),
    );
    await tester.tap(find.byTooltip('New notifications: 1'));
    await tester.pumpAndSettle();
    await tapText(tester, 'New job request');
    expect(find.text('Accept work'), findsOneWidget);
  });

  testWidgets('a new worker is led to the registration', (tester) async {
    await open(tester, isWorker: true);
    await tapText(tester, 'Go to my profile');
    expect(find.text('Register as a worker'), findsOneWidget);
  });

  testWidgets('the form also works in Hindi', (tester) async {
    await open(tester, language: 'hi');
    await tester.tap(find.text('प्लंबर').first);
    await tester.pumpAndSettle();
    await tapText(tester, 'Ramesh Kumar');
    await tester.tap(find.text('काम का अनुरोध भेजें'));
    await tester.pumpAndSettle();
    expect(find.text('क्या समस्या है?'), findsOneWidget);
  });
}
