import 'package:flutter_test/flutter_test.dart';
import 'package:kaammitra_mobile/core/errors/app_failure.dart';
import 'package:kaammitra_mobile/core/localization/localized_text.dart';
import 'package:kaammitra_mobile/core/storage/preferences_store.dart';
import 'package:kaammitra_mobile/core/utils/rating_totals.dart';
import 'package:kaammitra_mobile/features/auth/domain/entities/auth_user.dart';
import 'package:kaammitra_mobile/features/auth/domain/entities/user_profile.dart';
import 'package:kaammitra_mobile/features/discovery/domain/entities/listed_worker.dart';
import 'package:kaammitra_mobile/features/jobs/domain/entities/booking.dart';
import 'package:kaammitra_mobile/features/jobs/domain/entities/enquiry.dart';
import 'package:kaammitra_mobile/features/notifications/domain/entities/app_notification.dart';
import 'package:kaammitra_mobile/features/reviews/domain/entities/review.dart';
import 'package:kaammitra_mobile/features/worker_profile/domain/entities/worker_profile.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/fakes.dart';
import '../helpers/pump_app.dart';

const RatingTotals _totals = RatingTotals(
  average: 3.5,
  count: 2,
  byStars: <int, int>{1: 0, 2: 1, 3: 0, 4: 0, 5: 1},
);

void main() {
  late FakeReviewRepository reviews;
  late FakeJobRepository jobs;

  setUp(() => reviews = FakeReviewRepository());

  Future<void> open(
    WidgetTester tester, {
    Booking? booking,
    bool isWorker = false,
    bool isGuest = false,
    FakeNotificationRepository? notifications,
  }) {
    jobs = FakeJobRepository(<Enquiry>[
      if (booking != null)
        testEnquiry(
          status: EnquiryStatus.accepted,
          bookingStatus: booking.status,
        ),
    ])..booking = booking;
    return pumpApp(
      tester,
      store: returning()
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
      discovery: FakeDiscoveryRepository(const <ListedWorker>[
        ListedWorker(
          id: 'ramesh',
          displayName: 'Ramesh Kumar',
          serviceIds: <String>['plumber'],
          rating: _totals,
        ),
      ]),
      workers: FakeWorkerRepository(
        profile: const WorkerProfile(
          uid: 'u1',
          displayName: 'Ramesh Kumar',
          serviceIds: <String>['plumber'],
          verification: Verification.approved,
          rating: _totals,
        ),
      ),
      jobs: jobs,
      reviews: reviews,
      notifications: notifications,
    );
  }

  Future<void> openJob(WidgetTester tester, Booking booking) async {
    await open(tester, booking: booking);
    await tester.tap(find.text('Jobs').last);
    await tester.pumpAndSettle();
    await tapText(tester, 'Ramesh Kumar');
  }

  Future<void> tapStars(WidgetTester tester, int stars) async {
    await tester.ensureVisible(find.byTooltip('$stars of 5 stars'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('$stars of 5 stars'));
    await tester.pumpAndSettle();
  }

  testWidgets('a customer rates finished work', (tester) async {
    await openJob(tester, testBooking(status: BookingStatus.completed));
    expect(find.text('How was the work?'), findsOneWidget);
    await tapStars(tester, 5);
    expect(find.text('Very good'), findsOneWidget);
    await tapText(tester, 'On time');

    // Other stars offer other labels.
    await tapStars(tester, 2);
    expect(find.text('On time'), findsNothing);
    await tapText(tester, 'Came late');

    await tester.enterText(find.byType(TextField), 'Call 98000 00001');
    await tapText(tester, 'Send review');
    expect(find.textContaining('Do not write phone numbers'), findsOneWidget);
    expect(reviews.requests, isEmpty);

    // The same review again after a lost connection is the same request.
    await tester.enterText(find.byType(TextField), 'Two hours late');
    reviews.error = const OfflineFailure('test');
    await tapText(tester, 'Send review');
    expect(find.textContaining('No internet'), findsOneWidget);
    reviews
      ..error = null
      ..own = testReview(stars: 2, comment: 'Two hours late');
    await tapText(tester, 'Send review');
    expect(reviews.requests, hasLength(2));
    expect(reviews.requests.toSet(), hasLength(1));
    expect(reviews.drafts.single.stars, 2);
    expect(reviews.drafts.single.tags, <ReviewTag>[ReviewTag.late]);

    await jobs.markReviewed();
    await tester.pumpAndSettle();
    expect(find.text('Your review'), findsOneWidget);
    expect(find.text('How was the work?'), findsNothing);
  });

  testWidgets('nobody is asked after 30 days', (tester) async {
    await openJob(
      tester,
      testBooking(
        status: BookingStatus.completed,
        completedAt: DateTime.now().subtract(const Duration(days: 31)),
      ),
    );
    expect(find.text('How was the work?'), findsNothing);
    expect(find.text('Book again'), findsOneWidget);
  });

  testWidgets('a review can be changed for a short time', (tester) async {
    reviews.own = testReview(
      editableUntil: DateTime.now().add(const Duration(hours: 5)),
    );
    await openJob(
      tester,
      testBooking(status: BookingStatus.completed, reviewId: 'enquiry1'),
    );
    await tapText(tester, 'Change review');
    expect(find.textContaining('only this one time'), findsOneWidget);
    expect(find.text('Quick and clean work'), findsOneWidget);
    await tapStars(tester, 4);
    await tapText(tester, 'Send review');
    expect(reviews.drafts.single.stars, 4);
    expect(reviews.drafts.single.tags, <ReviewTag>[ReviewTag.onTime]);
  });

  testWidgets('the customer reads why a review was removed', (tester) async {
    reviews.own = testReview(
      status: ReviewStatus.removed,
      removeReason: RemoveReason.abusive,
      editableUntil: DateTime.now().add(const Duration(hours: 5)),
    );
    await openJob(
      tester,
      testBooking(status: BookingStatus.completed, reviewId: 'enquiry1'),
    );
    expect(find.textContaining('it contains insults'), findsOneWidget);
    expect(find.text('Change review'), findsNothing);
  });

  testWidgets('a guest reads and filters the reviews', (tester) async {
    reviews.items = <Review>[
      testReview(id: 'r1', reply: 'Thank you'),
      testReview(id: 'r2', stars: 2, comment: 'Came too late'),
    ];
    await open(tester, isGuest: true);
    await tester.tap(find.text('Plumber').first);
    await tester.pumpAndSettle();
    await tapText(tester, 'Ramesh Kumar');
    await tester.scrollUntilVisible(
      find.text('All reviews'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tapText(tester, 'All reviews');
    expect(find.text('Reviews: 2'), findsOneWidget);
    expect(find.text('Thank you'), findsOneWidget);
    expect(find.text('Reply'), findsNothing);

    await tester.tap(find.byType(ChoiceChip).last);
    await tester.pumpAndSettle();
    expect(find.text('Came too late'), findsOneWidget);
    expect(find.text('Quick and clean work'), findsNothing);
  });

  testWidgets('a worker answers once', (tester) async {
    reviews.items = <Review>[testReview(id: 'r1')];
    await open(tester, isWorker: true);
    await tapText(tester, 'My reviews');
    await tapText(tester, 'Reply');
    await tapText(tester, 'Send reply');
    expect(find.text('Write a short reply'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'Thank you, Anita');
    await tapText(tester, 'Send reply');
    expect(reviews.replies, <(String, String)>[('r1', 'Thank you, Anita')]);
    expect(find.text('Thank you, Anita'), findsOneWidget);
    expect(find.text('Reply'), findsNothing);
  });

  testWidgets('a message leads the worker to the reviews', (tester) async {
    reviews.items = <Review>[testReview(id: 'r1')];
    await open(
      tester,
      notifications: FakeNotificationRepository(<AppNotification>[
        AppNotification(
          id: 'n1',
          title: const LocalizedText(<String, String>{'en': 'New review'}),
          body: const LocalizedText(<String, String>{'en': 'Read it'}),
          kind: 'own_reviews',
          targetId: 'r1',
          createdAt: DateTime(2026),
          isRead: false,
        ),
      ]),
    );
    await tester.tap(find.byTooltip('New notifications: 1'));
    await tester.pumpAndSettle();
    await tapText(tester, 'New review');
    expect(find.text('My reviews'), findsOneWidget);
    expect(find.text('Quick and clean work'), findsOneWidget);
  });
}
