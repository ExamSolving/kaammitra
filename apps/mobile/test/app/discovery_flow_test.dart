import 'package:flutter_test/flutter_test.dart';
import 'package:kaammitra_mobile/core/errors/app_failure.dart';
import 'package:kaammitra_mobile/core/storage/preferences_store.dart';
import 'package:kaammitra_mobile/features/auth/domain/entities/auth_user.dart';
import 'package:kaammitra_mobile/features/auth/domain/entities/user_profile.dart';
import 'package:kaammitra_mobile/features/discovery/domain/entities/listed_worker.dart';
import 'package:kaammitra_mobile/features/discovery/domain/entities/worker_details.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/fakes.dart';
import '../helpers/pump_app.dart';

void main() {
  Future<void> open(
    WidgetTester tester,
    FakeDiscoveryRepository discovery, {
    FakeSavedWorkerRepository? saved,
    FakeLinkOpener? links,
    String uid = 'anita',
    bool isGuest = false,
    bool hasArea = true,
    String language = 'en',
  }) => pumpApp(
    tester,
    store: hasArea
        ? (returning(language: language)
            ..values[PreferenceKeys.areaId] = 'padrauna')
        : returning(language: language),
    auth: isGuest
        ? null
        : FakeAuthRepository(
            user: AuthUser(uid: uid, phone: '+919800000001'),
          ),
    profiles: isGuest
        ? null
        : FakeProfileRepository(
            profile: UserProfile(
              uid: uid,
              displayName: 'Anita',
              isActive: true,
              privacyVersion: 1,
              termsVersion: 1,
              homeAreaId: hasArea ? 'padrauna' : null,
            ),
          ),
    discovery: discovery,
    saved: saved,
    links: links,
  );

  Finder worker(String name) => find.text(name);

  /// Home, service, worker: the third tap is the call.
  Future<void> openRamesh(WidgetTester tester) async {
    await tester.tap(find.text('Plumber').first);
    await tester.pumpAndSettle();
    await tapText(tester, 'Ramesh Kumar');
  }

  testWidgets('a guest finds a worker in three taps and signs in to call', (
    tester,
  ) async {
    final FakeDiscoveryRepository discovery = FakeDiscoveryRepository(
      <ListedWorker>[ramesh],
    );
    await open(tester, discovery, isGuest: true);
    await openRamesh(tester);
    expect(find.text('Verified'), findsOneWidget);
    expect(find.textContaining('+91'), findsNothing);

    await tester.tap(find.text('Call'));
    await tester.pumpAndSettle();
    expect(find.text('Send code'), findsOneWidget);
    expect(discovery.contacts, isEmpty);

    // Going back leads to the same worker, not to the start.
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.text('Call'), findsOneWidget);
    expect(worker('Ramesh Kumar'), findsWidgets);
  });

  testWidgets('a customer calls and writes on WhatsApp', (tester) async {
    final FakeDiscoveryRepository discovery = FakeDiscoveryRepository(
      <ListedWorker>[ramesh],
    );
    final FakeLinkOpener links = FakeLinkOpener();
    await open(tester, discovery, links: links);
    await openRamesh(tester);

    await tester.tap(find.text('Call'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('WhatsApp'));
    await tester.pumpAndSettle();
    expect(discovery.contacts, <(String, ContactChannel)>[
      ('ramesh', ContactChannel.call),
      ('ramesh', ContactChannel.whatsapp),
    ]);
    expect(links.opened.first, 'call +919800000002');
    expect(links.opened.last, startsWith('whatsapp +919800000003 Hello'));
    expect(links.opened.last, contains('Plumber'));

    // Without a phone app the number is still useful.
    links.canOpen = false;
    await tester.tap(find.text('Call'));
    await tester.pumpAndSettle();
    expect(find.textContaining('98000 00002'), findsOneWidget);

    discovery.error = const TooManyRequestsFailure('test', null);
    await tapText(tester, 'Call');
    expect(find.textContaining('many workers today'), findsOneWidget);
  });

  testWidgets('workers cannot call themselves', (tester) async {
    await open(
      tester,
      FakeDiscoveryRepository(<ListedWorker>[ramesh]),
      uid: 'ramesh',
    );
    await openRamesh(tester);
    expect(find.text('This is how customers see you.'), findsOneWidget);
    expect(find.text('Call'), findsNothing);
  });

  testWidgets('the list is sorted and filtered', (tester) async {
    await open(tester, FakeDiscoveryRepository(<ListedWorker>[sunil, ramesh]));
    await tester.tap(find.text('Plumber').first);
    await tester.pumpAndSettle();

    double top(String name) => tester.getTopLeft(worker(name)).dy;
    expect(top('Sunil Yadav'), lessThan(top('Ramesh Kumar')));
    await tapText(tester, 'Recommended');
    // Nobody has a review yet, so this order is not offered.
    expect(find.text('Best rated'), findsNothing);
    await tester.tap(find.text('Nearest'));
    await tester.pumpAndSettle();
    expect(top('Ramesh Kumar'), lessThan(top('Sunil Yadav')));

    await tapText(tester, '5+ years');
    expect(worker('Sunil Yadav'), findsNothing);
    expect(worker('Ramesh Kumar'), findsOneWidget);
  });

  testWidgets('long lists load more, and all of it before sorting', (
    tester,
  ) async {
    final FakeDiscoveryRepository discovery = FakeDiscoveryRepository(
      <ListedWorker>[
        for (int i = 0; i < 45; i++)
          ListedWorker(
            id: 'w$i',
            displayName: 'Worker $i',
            serviceIds: const <String>['plumber'],
            startingPricePaise: 100000 - i * 100,
          ),
      ],
    );
    await open(tester, discovery);
    await tester.tap(find.text('Plumber').first);
    await tester.pumpAndSettle();
    final int before = discovery.searches;

    await tapText(tester, 'Recommended');
    await tester.tap(find.text('Lowest price'));
    await tester.pumpAndSettle();
    expect(discovery.searches, before + 2);
    // The cheapest was on the last page.
    expect(worker('Worker 44'), findsOneWidget);
  });

  testWidgets('no worker, no area and no internet each say what to do', (
    tester,
  ) async {
    final FakeDiscoveryRepository discovery = FakeDiscoveryRepository();
    await open(tester, discovery, hasArea: false);
    await tester.tap(find.text('Plumber').first);
    await tester.pumpAndSettle();
    expect(find.textContaining('Choose your area to see'), findsOneWidget);

    await tapText(tester, 'Choose your area');
    await tapText(tester, 'Padrauna');
    expect(find.textContaining('No worker for “Plumber”'), findsOneWidget);
  });

  testWidgets('a search without internet can be repeated', (tester) async {
    final FakeDiscoveryRepository discovery = FakeDiscoveryRepository(
      <ListedWorker>[ramesh],
    )..error = const OfflineFailure('test');
    await open(tester, discovery);
    await tester.tap(find.text('Plumber').first);
    await tester.pumpAndSettle();
    discovery.error = null;
    await tapText(tester, 'Try again');
    expect(worker('Ramesh Kumar'), findsOneWidget);
  });

  testWidgets('pulling down shows a worker who was approved just now', (
    tester,
  ) async {
    final FakeDiscoveryRepository discovery = FakeDiscoveryRepository();
    await open(tester, discovery);
    expect(worker('Ramesh Kumar'), findsNothing);

    discovery.workers = <ListedWorker>[ramesh];
    await tester.drag(
      find.text('What work do you need done?'),
      const Offset(0, 400),
    );
    await tester.pumpAndSettle();
    expect(worker('Ramesh Kumar'), findsOneWidget);
  });

  testWidgets('a worker is saved, found again and removed', (tester) async {
    final FakeDiscoveryRepository discovery = FakeDiscoveryRepository(
      <ListedWorker>[ramesh],
    );
    final FakeSavedWorkerRepository saved = FakeSavedWorkerRepository();
    await open(tester, discovery, saved: saved);
    await openRamesh(tester);
    await tester.tap(find.byTooltip('Save worker'));
    await tester.pumpAndSettle();
    expect(saved.saved.single.workerId, 'ramesh');

    await tester.tap(find.text('Saved').last);
    await tester.pumpAndSettle();
    await tapText(tester, 'Ramesh Kumar');
    await tester.tap(find.byTooltip('Remove from saved'));
    await tester.pumpAndSettle();
    expect(saved.saved, isEmpty);
  });

  testWidgets('a saved worker who is not listed any more can be removed', (
    tester,
  ) async {
    final FakeSavedWorkerRepository saved = FakeSavedWorkerRepository()
      ..saved = const <SavedWorker>[
        SavedWorker(workerId: 'gone', name: 'Imran Ansari'),
      ];
    await open(tester, FakeDiscoveryRepository(), saved: saved);
    await tester.tap(find.text('Saved').last);
    await tester.pumpAndSettle();
    expect(find.text('Imran Ansari'), findsOneWidget);
    expect(find.textContaining('not available at the moment'), findsOneWidget);
    await tester.tap(find.byTooltip('Remove from saved'));
    await tester.pumpAndSettle();
    expect(find.text('Imran Ansari'), findsNothing);
  });

  testWidgets('everything fits in Hindi with text at twice the size', (
    tester,
  ) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await open(
      tester,
      FakeDiscoveryRepository(<ListedWorker>[ramesh])
        ..photos = const <WorkerPhoto>[
          WorkerPhoto(
            id: 'p1',
            path: 'a',
            thumbPath: 'b',
            serviceId: 'plumber',
          ),
        ],
      language: 'hi',
    );
    await tapText(tester, 'Ramesh Kumar');
    expect(tester.takeException(), isNull);
    expect(find.text('कॉल करें'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('काम की फ़ोटो'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    expect(tester.takeException(), isNull);
  });
}
