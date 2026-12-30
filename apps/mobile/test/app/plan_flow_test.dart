import 'package:flutter_test/flutter_test.dart';
import 'package:kaammitra_mobile/core/config/app_config.dart';
import 'package:kaammitra_mobile/core/config/plan_settings.dart';
import 'package:kaammitra_mobile/core/errors/app_failure.dart';
import 'package:kaammitra_mobile/core/localization/localized_text.dart';
import 'package:kaammitra_mobile/core/services/checkout_service.dart';
import 'package:kaammitra_mobile/core/storage/preferences_store.dart';
import 'package:kaammitra_mobile/features/auth/domain/entities/auth_user.dart';
import 'package:kaammitra_mobile/features/auth/domain/entities/user_profile.dart';
import 'package:kaammitra_mobile/features/catalogue/domain/entities/service_category.dart';
import 'package:kaammitra_mobile/features/worker_plan/domain/entities/entitlement.dart';
import 'package:kaammitra_mobile/features/worker_plan/domain/repositories/plan_repository.dart';
import 'package:kaammitra_mobile/features/worker_profile/domain/entities/work_photo.dart';
import 'package:kaammitra_mobile/features/worker_profile/domain/entities/worker_profile.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/fakes.dart';
import '../helpers/pump_app.dart';

ServiceCategory _service(String id, String name) => ServiceCategory(
  id: id,
  name: LocalizedText(<String, String>{'en': name}),
  iconKey: id,
  sortOrder: 1,
  keywords: const <String>[],
  isActive: true,
);

PlanOffer _offer(String tier, int days, int price, PlanLimits limits) =>
    PlanOffer(
      id: '${tier}_${days}_v1',
      tier: tier,
      name: LocalizedText(<String, String>{
        'en': '${tier[0].toUpperCase()}${tier.substring(1)}',
      }),
      durationDays: days,
      pricePaise: price,
      limits: limits,
    );

void main() {
  final DateTime now = DateTime.now();
  final AppConfig on = AppConfig(
    plans: PlanSettings(
      isOn: true,
      startedAt: now.subtract(const Duration(days: 10)),
      trialUntil: now.add(const Duration(days: 20)),
      offers: <PlanOffer>[
        _offer('free', 0, 0, PlanLimits.free),
        for (final (int days, int price) in <(int, int)>[
          (30, 9900),
          (90, 26900),
        ])
          _offer(
            'starter',
            days,
            price,
            const PlanLimits(services: 3, photos: 10, radiusKm: 12),
          ),
        _offer(
          'professional',
          30,
          19900,
          const PlanLimits(services: 30, photos: 30, radiusKm: 500),
        ),
      ],
    ),
  );
  final Entitlement starter = Entitlement(
    tier: 'starter',
    name: const LocalizedText(<String, String>{'en': 'Starter'}),
    limits: const PlanLimits(
      services: 2,
      photos: 8,
      radiusKm: 10,
      rankBoost: 4,
    ),
    validUntil: now.add(const Duration(days: 5)),
    graceUntil: now.add(const Duration(days: 8)),
  );

  Future<FakeWorkerRepository> openProfile(
    WidgetTester tester, {
    AppConfig config = const AppConfig(),
    Entitlement? plan,
    int joinedDaysAgo = 1,
    bool sellsPlans = true,
    FakePlanRepository? plans,
    FakeCheckoutService? checkout,
  }) async {
    final FakeWorkerRepository workers =
        FakeWorkerRepository(
            profile: WorkerProfile(
              uid: 'u1',
              displayName: 'Ramesh Kumar',
              photoPath: 'a.jpg',
              serviceIds: const <String>['plumber', 'electrician', 'painter'],
              experienceYears: 12,
              homeAreaId: 'padrauna',
              radiusKm: 15,
              verification: Verification.approved,
              createdAt: now.subtract(Duration(days: joinedDaysAgo)),
            ),
          )
          ..photos = <WorkPhoto>[
            for (int i = 0; i < 5; i++)
              WorkPhoto(
                id: '$i',
                path: '$i.jpg',
                thumbPath: '$i.jpg',
                serviceId: 'plumber',
                isHidden: i > 2,
              ),
          ];
    await pumpApp(
      tester,
      store: returning()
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
      catalogue: FakeCatalogueRepository(
        services: <ServiceCategory>[
          _service('plumber', 'Plumber'),
          _service('electrician', 'Electrician'),
          _service('painter', 'Painter'),
          _service('carpenter', 'Carpenter'),
        ],
        areas: [ramkola, padrauna],
      ),
      config: config,
      plan: plans ?? FakePlanRepository(plan),
      checkout: checkout,
      sellsPlans: sellsPlans,
    );
    await tester.tap(find.text('Profile').last);
    await tester.pumpAndSettle();
    return workers;
  }

  testWidgets('the free pilot never mentions plans', (
    WidgetTester tester,
  ) async {
    await openProfile(tester, plan: starter);
    expect(find.textContaining('plan'), findsNothing);
    await tapText(tester, 'Your work');
    expect(find.text('Choose up to 3 kinds of work'), findsOneWidget);
    expect(find.text('Hidden in your plan'), findsNothing);
  });

  testWidgets('a worker without a plan sees what is hidden, and no price', (
    WidgetTester tester,
  ) async {
    await openProfile(tester, config: on, sellsPlans: false);
    await tapText(tester, 'My plan');
    // As the plan now, and as a card.
    expect(find.text('Free'), findsNWidgets(2));
    expect(find.text('No end date'), findsOneWidget);
    expect(find.text('3 of 1'), findsOneWidget);
    expect(find.text('5 of 1'), findsOneWidget);
    expect(find.text('15 of 3'), findsOneWidget);
    expect(
      find.textContaining('2 kinds of work are hidden.\n4 photos are hidden.'),
      findsOneWidget,
    );
    // Google Play: nothing is sold here, and nothing leads to a shop.
    for (final String word in <String>['₹', 'Buy', 'Pay ', 'http', 'www']) {
      expect(find.textContaining(word), findsNothing);
    }
    await tapText(tester, 'Help and support');
    expect(find.text('Questions to our team'), findsWidgets);
  });

  testWidgets('a worker from the pilot keeps everything in the trial', (
    WidgetTester tester,
  ) async {
    await openProfile(tester, config: on, joinedDaysAgo: 40);
    await tapText(tester, 'My plan');
    expect(find.text('Free trial'), findsOneWidget);
    expect(find.text('3 of 3'), findsOneWidget);
    expect(find.text('Customers do not see everything'), findsNothing);
  });

  testWidgets('a plan shows its name, and the forms hold its limits', (
    WidgetTester tester,
  ) async {
    final FakeWorkerRepository workers = await openProfile(
      tester,
      config: on,
      plan: starter,
    );
    await tapText(tester, 'My plan');
    expect(find.text('Starter'), findsNWidgets(2));
    expect(find.text('Your plan now'), findsOneWidget);
    expect(find.text('3 of 2'), findsOneWidget);
    expect(find.text('5 of 8'), findsOneWidget);
    expect(find.textContaining('up a little in the results'), findsOneWidget);
    await tapBack(tester);

    // The third service was saved with a larger plan. It may stay or come
    // back, but nothing new can be added.
    await tapText(tester, 'Your work');
    expect(find.text('Choose up to 2 kinds of work'), findsOneWidget);
    expect(find.text('Hidden in your plan'), findsOneWidget);
    await tapText(tester, 'Carpenter');
    expect(find.text('You can choose 2. Remove one first.'), findsOneWidget);
    await tapText(tester, 'Painter');
    await tapText(tester, 'Painter');
    expect(find.text('Hidden in your plan'), findsOneWidget);
    await tapText(tester, 'Painter');
    await tapText(tester, 'Save');
    expect(workers.profile?.serviceIds, <String>['plumber', 'electrician']);

    await tapText(tester, 'Where you work');
    expect(
      find.text('With your plan, customers find you up to 10 km away.'),
      findsOneWidget,
    );
    expect(tester.widget<Slider>(find.byType(Slider)).max, 15);
  });

  testWidgets('photos above the plan stay, but no new one fits', (
    WidgetTester tester,
  ) async {
    await openProfile(tester, config: on);
    await tapText(tester, 'Photos');
    expect(find.textContaining('4 photos are hidden.'), findsOneWidget);
    expect(find.byIcon(Icons.visibility_off_outlined), findsNWidgets(3));
    expect(find.text('Add a work photo'), findsNothing);
  });

  testWidgets('an approved worker pays for a plan in the app', (
    WidgetTester tester,
  ) async {
    final FakePlanRepository plans = FakePlanRepository();
    final FakeCheckoutService checkout = FakeCheckoutService();
    await openProfile(tester, config: on, plans: plans, checkout: checkout);
    await tapText(tester, 'My plan');
    expect(find.textContaining('Pay ₹'), findsNothing);
    await tapText(tester, '90 days');
    await tapText(tester, 'Starter');
    await tapText(tester, 'Pay ₹269');
    expect(plans.ordered, <String>['starter_90_v1']);
    expect(plans.proofs.single?.signature, 'signed');
    expect(find.text('Payment received. Your plan is saved.'), findsOneWidget);

    // Closed without paying: a second try is possible.
    plans.payment = PlanPayment.pending;
    checkout.proof = null;
    await tapText(tester, 'Pay ₹269');
    expect(plans.proofs.last, isNull);
    expect(find.textContaining('was not completed'), findsOneWidget);

    // Paid, but the answer got lost: never a second payment.
    checkout.proof = const CheckoutProof(paymentId: 'pay_2', signature: 's');
    plans.finishError = const OfflineFailure('test');
    await tapText(tester, 'Pay ₹269');
    expect(find.textContaining('do not pay again'), findsOneWidget);
    expect(find.textContaining('Pay ₹'), findsNothing);
  });

  testWidgets('a new worker starts with Free and can fill in more for a plan', (
    WidgetTester tester,
  ) async {
    final FakeWorkerRepository workers = await openProfile(tester, config: on);
    workers.change(
      WorkerProfile(uid: 'u1', displayName: 'Ramesh', createdAt: now),
    );
    await tester.pumpAndSettle();
    await tapText(tester, 'Continue registration');
    expect(find.text('Step 3 of 7'), findsOneWidget);
    expect(find.text('Choose your kind of work'), findsOneWidget);
    await tapBack(tester);

    expect(find.text('Choose your plan'), findsOneWidget);
    expect(tester.widgetList<Icon>(find.byIcon(Icons.check_circle)).length, 1);
    await tapText(tester, 'Professional');
    expect(find.textContaining('You pay only after'), findsOneWidget);
    await tapText(tester, 'Continue');
    expect(workers.profile?.chosenTier, 'professional');
    expect(find.text('Choose your kinds of work'), findsOneWidget);
    await tapText(tester, 'Plumber');
    await tapText(tester, 'Painter');
    expect(
      find.text('Customers see it once your plan is paid'),
      findsOneWidget,
    );
    await tapText(tester, 'Continue');
    expect(workers.profile?.serviceIds, <String>['plumber', 'painter']);

    await tester.enterText(find.byKey(const ValueKey<String>('years')), '5');
    await tapText(tester, 'Continue');
    await tester.drag(find.byType(Slider), const Offset(400, 0));
    await tester.pumpAndSettle();
    expect(find.text('I go to every place'), findsOneWidget);
    await tapText(tester, 'Continue');
    expect(workers.profile?.radiusKm, 500);
  });
}
