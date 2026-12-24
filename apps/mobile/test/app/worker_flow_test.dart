import 'package:flutter_test/flutter_test.dart';
import 'package:kaammitra_mobile/core/errors/app_failure.dart';
import 'package:kaammitra_mobile/core/storage/preferences_store.dart';
import 'package:kaammitra_mobile/features/auth/domain/entities/auth_user.dart';
import 'package:kaammitra_mobile/features/auth/domain/entities/user_profile.dart';
import 'package:kaammitra_mobile/features/worker_profile/domain/entities/prepared_profile.dart';
import 'package:kaammitra_mobile/features/worker_profile/domain/entities/worker_profile.dart';
import 'package:kaammitra_mobile/features/worker_profile/domain/entities/worker_review.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/fakes.dart';
import '../helpers/pump_app.dart';

const WorkerProfile _complete = WorkerProfile(
  uid: 'u1',
  displayName: 'Ramesh Kumar',
  photoPath: 'workers/u1/profile/a.jpg',
  serviceIds: <String>['plumber'],
  experienceYears: 12,
  languages: <SpokenLanguage>[SpokenLanguage.hi],
  homeAreaId: 'padrauna',
  radiusKm: 5,
  verification: Verification.approved,
);

const WorkerProfile _suspended = WorkerProfile(
  uid: 'u1',
  displayName: 'Ramesh Kumar',
  verification: Verification.approved,
  isBlocked: true,
);

void main() {
  Future<void> openProfile(
    WidgetTester tester,
    FakeWorkerRepository workers, {
    FakePhotoPicker? photos,
    String language = 'en',
    String tab = 'Profile',
  }) async {
    await pumpApp(
      tester,
      store: returning(language: language)
        ..values[PreferenceKeys.appMode] = 'worker'
        ..values[PreferenceKeys.areaId] = 'padrauna',
      auth: FakeAuthRepository(
        user: const AuthUser(uid: 'u1', phone: '+919800000001'),
      ),
      profiles: FakeProfileRepository(
        profile: const UserProfile(
          uid: 'u1',
          displayName: 'Ramesh',
          isActive: true,
          privacyVersion: 1,
          termsVersion: 1,
          homeAreaId: 'padrauna',
        ),
      ),
      workers: workers,
      photos: photos,
    );
    await tester.tap(find.text(tab).last);
    await tester.pumpAndSettle();
  }

  Finder field(String key) => find.byKey(ValueKey<String>(key));

  testWidgets('a worker registers step by step and sends the profile', (
    tester,
  ) async {
    final FakeWorkerRepository workers = FakeWorkerRepository();
    await openProfile(tester, workers);
    await tapText(tester, 'Register as a worker');

    expect(find.text('Step 1 of 6'), findsOneWidget);
    await tapText(tester, 'Continue');
    expect(workers.profile?.displayName, 'Ramesh');
    expect(workers.whatsappPhone, '+919800000001');

    expect(find.text('Step 2 of 6'), findsOneWidget);
    await tapText(tester, 'Continue');
    expect(find.text('Choose at least one'), findsOneWidget);
    await tapText(tester, 'Plumber');
    expect(find.text('Main work'), findsOneWidget);
    await tapText(tester, 'Continue');

    expect(find.text('Step 3 of 6'), findsOneWidget);
    await tester.enterText(field('years'), '१२');
    await tester.enterText(field('about'), 'Call 98000 00001');
    await tapText(tester, 'Continue');
    expect(
      find.text('Do not write phone numbers or links here'),
      findsOneWidget,
    );
    await tester.enterText(field('about'), 'Pipes and taps');
    await tapText(tester, 'Continue');
    expect(workers.profile?.experienceYears, 12);

    expect(find.text('Step 4 of 6'), findsOneWidget);
    expect(find.text('You will reach 1 place'), findsOneWidget);
    await tapText(tester, 'Continue');
    expect(workers.profile?.homeAreaId, 'padrauna');

    expect(find.text('Step 5 of 6'), findsOneWidget);
    await tapText(tester, 'Continue');
    expect(find.text('Your photo is needed'), findsOneWidget);
    await tapText(tester, 'Add your photo');
    await tester.tap(find.text('Take a photo'));
    await tester.pumpAndSettle();
    await tapText(tester, 'Continue');

    expect(find.text('Is everything correct?'), findsOneWidget);
    await tapText(tester, 'Send for checking');
    expect(find.text('Please agree to continue'), findsOneWidget);
    expect(workers.profile?.verification, Verification.draft);
    await tapText(tester, 'My details are true and I agree to this');
    await tapText(tester, 'Send for checking');

    expect(workers.profile?.verification, Verification.submitted);
    expect(find.text('We are checking your profile'), findsOneWidget);
  });

  testWidgets('a draft continues at the first missing step', (tester) async {
    await openProfile(
      tester,
      FakeWorkerRepository(
        profile: const WorkerProfile(
          uid: 'u1',
          displayName: 'Ramesh',
          serviceIds: <String>['plumber'],
        ),
      ),
    );
    await tapText(tester, 'Continue registration');
    expect(find.text('Step 3 of 6'), findsOneWidget);
  });

  testWidgets('a photo that did not arrive is sent again, not taken again', (
    tester,
  ) async {
    final FakeWorkerRepository workers = FakeWorkerRepository(
      profile: _complete,
    )..error = const OfflineFailure('test');
    await openProfile(tester, workers);
    await tapText(tester, 'Photos');
    await tapText(tester, 'Add a work photo');
    await tester.tap(find.text('Choose from phone'));
    await tester.pumpAndSettle();
    expect(find.textContaining('No internet'), findsOneWidget);

    workers.error = null;
    await tapText(tester, 'Try again');
    expect(workers.photos, hasLength(1));
    // The same request, so the backend cannot save it twice.
    expect(workers.photoRequests, hasLength(2));
    expect(workers.photoRequests.toSet(), hasLength(1));
  });

  testWidgets('a photo is kept when the phone closed the app meanwhile', (
    tester,
  ) async {
    final FakeWorkerRepository workers = FakeWorkerRepository(
      profile: _complete,
    );
    await openProfile(
      tester,
      workers,
      photos: FakePhotoPicker(lostFor: 'plumber'),
    );
    await tapText(tester, 'Photos');
    expect(workers.photos.single.serviceId, 'plumber');
  });

  testWidgets('name and services are locked during the check', (tester) async {
    final FakeWorkerRepository workers = FakeWorkerRepository(
      profile: const WorkerProfile(
        uid: 'u1',
        displayName: 'Ramesh Kumar',
        serviceIds: <String>['plumber'],
        verification: Verification.submitted,
      ),
    );
    await openProfile(tester, workers);
    await tapText(tester, 'Your work');
    expect(find.textContaining('cannot be changed'), findsOneWidget);
    await tapText(tester, 'Plumber');
    await tapText(tester, 'Save');
    expect(workers.profile?.serviceIds, <String>['plumber']);
  });

  testWidgets('an approved worker sets availability and can hide', (
    tester,
  ) async {
    final FakeWorkerRepository workers = FakeWorkerRepository(
      profile: _complete,
    );
    await openProfile(tester, workers);
    await tapText(tester, 'Busy today');
    expect(workers.profile?.availability, Availability.busy);

    await tapText(tester, 'Hide my profile');
    expect(workers.profile?.isPaused, isFalse);
    await tester.tap(find.text('Hide my profile').last);
    await tester.pumpAndSettle();
    expect(workers.profile?.isPaused, isTrue);
    expect(find.text('Your profile is hidden.'), findsOneWidget);
  });

  testWidgets('a prepared profile is taken over and continues with the photo', (
    tester,
  ) async {
    final FakeWorkerRepository workers = FakeWorkerRepository()
      ..prepared = const PreparedProfile(
        displayName: 'Sunil Yadav',
        serviceIds: <String>['plumber'],
      );
    await openProfile(tester, workers);
    expect(find.text('Sunil Yadav'), findsOneWidget);
    await tapText(tester, 'Check my profile');
    await tapText(tester, 'Continue registration');
    expect(find.text('Step 5 of 6'), findsOneWidget);
  });

  testWidgets('the worker reads what staff want to have changed', (
    tester,
  ) async {
    final FakeWorkerRepository workers =
        FakeWorkerRepository(
            profile: const WorkerProfile(
              uid: 'u1',
              displayName: 'Ramesh Kumar',
              verification: Verification.changesRequested,
            ),
          )
          ..review = const WorkerReview(
            reasonCode: 'photo_unclear',
            message: 'Please take it outside',
          );
    await openProfile(tester, workers);
    expect(
      find.text('Your photo is not clear\nPlease take it outside'),
      findsOneWidget,
    );
  });

  testWidgets('a suspended worker sees the reason and can appeal', (
    tester,
  ) async {
    final FakeWorkerRepository workers = FakeWorkerRepository(
      profile: _suspended,
    )..review = const WorkerReview(reasonCode: 'complaint');
    await openProfile(tester, workers);
    expect(find.text('A customer complained'), findsOneWidget);
    // Nothing can be changed meanwhile.
    expect(find.text('Working hours'), findsNothing);

    await tapText(tester, 'Ask us to check again');
    await tapText(tester, 'Send');
    expect(find.text('Write at least a short sentence'), findsOneWidget);
    await tester.enterText(field('appeal'), 'The customer cancelled by phone');
    await tapText(tester, 'Send');
    expect(workers.appealNote, 'The customer cancelled by phone');
    expect(find.text('A customer complained'), findsOneWidget);
  });

  testWidgets('after the last day the worker returns alone', (tester) async {
    final FakeWorkerRepository workers =
        FakeWorkerRepository(profile: _suspended)
          ..review = WorkerReview(
            reasonCode: 'no_show',
            suspendedUntil: DateTime(2020),
          );
    await openProfile(tester, workers);
    expect(find.text('Ask us to check again'), findsNothing);
    await tapText(tester, 'Show my profile again');
    expect(workers.profile?.isBlocked, isFalse);
    expect(find.text('Your profile is approved'), findsOneWidget);
  });

  testWidgets('a guest signs in before registering', (tester) async {
    await pumpApp(
      tester,
      store: returning()..values[PreferenceKeys.appMode] = 'worker',
    );
    await tester.tap(find.text('Profile').last);
    await tester.pumpAndSettle();
    await tapText(tester, 'Register as a worker');
    expect(find.text('Send code'), findsOneWidget);
  });

  testWidgets('every form works in Hindi with text at twice the size', (
    tester,
  ) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    for (final String title in <String>[
      'आपके बारे में',
      'आपका काम',
      'अनुभव और रेट',
      'काम का इलाका',
      'फ़ोटो',
      'काम का समय',
    ]) {
      await openProfile(
        tester,
        FakeWorkerRepository(profile: _complete),
        language: 'hi',
        tab: 'प्रोफ़ाइल',
      );
      await tester.scrollUntilVisible(
        find.text(title),
        200,
        scrollable: find.byType(Scrollable).last,
      );
      await tapText(tester, title);
      expect(tester.takeException(), isNull, reason: title);
      await tester.pumpWidget(const SizedBox());
    }
  });
}
