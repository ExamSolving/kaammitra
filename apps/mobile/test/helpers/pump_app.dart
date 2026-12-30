import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kaammitra_mobile/app/app.dart';
import 'package:kaammitra_mobile/core/config/app_config.dart';
import 'package:kaammitra_mobile/core/config/plan_sales.dart';
import 'package:kaammitra_mobile/core/config/test_login.dart';
import 'package:kaammitra_mobile/core/design/widgets/app_button.dart';
import 'package:kaammitra_mobile/core/services/checkout_service.dart';
import 'package:kaammitra_mobile/core/services/connection_service.dart';
import 'package:kaammitra_mobile/core/services/installed_version.dart';
import 'package:kaammitra_mobile/core/services/link_opener.dart';
import 'package:kaammitra_mobile/core/services/location_service.dart';
import 'package:kaammitra_mobile/core/services/photo_picker.dart';
import 'package:kaammitra_mobile/core/services/place_map.dart';
import 'package:kaammitra_mobile/core/services/push_service.dart';
import 'package:kaammitra_mobile/core/storage/preferences_store.dart';
import 'package:kaammitra_mobile/features/auth/application/auth_providers.dart';
import 'package:kaammitra_mobile/features/catalogue/application/catalogue_providers.dart';
import 'package:kaammitra_mobile/features/catalogue/domain/entities/service_area.dart';
import 'package:kaammitra_mobile/features/catalogue/domain/entities/service_category.dart';
import 'package:kaammitra_mobile/features/catalogue/presentation/service_tile.dart';
import 'package:kaammitra_mobile/features/customer_profile/application/address_providers.dart';
import 'package:kaammitra_mobile/features/discovery/application/discovery_providers.dart';
import 'package:kaammitra_mobile/features/jobs/application/job_providers.dart';
import 'package:kaammitra_mobile/features/legal/application/legal_providers.dart';
import 'package:kaammitra_mobile/features/notifications/application/device_registrar.dart';
import 'package:kaammitra_mobile/features/notifications/application/notification_providers.dart';
import 'package:kaammitra_mobile/features/reviews/application/review_providers.dart';
import 'package:kaammitra_mobile/features/support/application/support_providers.dart';
import 'package:kaammitra_mobile/features/worker_plan/application/plan_providers.dart';
import 'package:kaammitra_mobile/features/worker_profile/application/worker_providers.dart';
import 'package:material_ui/material_ui.dart';

import 'fakes.dart';

/// Starts the whole app with stand-ins for everything outside it.
Future<void> pumpApp(
  WidgetTester tester, {
  required FakePreferencesStore store,
  FakeCatalogueRepository? catalogue,
  FakeAuthRepository? auth,
  FakeProfileRepository? profiles,
  FakeAddressRepository? addresses,
  FakeWorkerRepository? workers,
  FakePhotoPicker? photos,
  FakeDiscoveryRepository? discovery,
  FakeSavedWorkerRepository? saved,
  FakeLinkOpener? links,
  FakeConnectionService? connection,
  String installedVersion = '0.1.0',
  FakeJobRepository? jobs,
  FakeReviewRepository? reviews,
  FakeSupportRepository? support,
  AppConfig config = const AppConfig(),
  FakePushService? push,
  FakeDeviceRepository? devices,
  FakeNotificationRepository? notifications,
  FakePlanRepository? plan,
  FakeCheckoutService? checkout,
  bool sellsPlans = true,
  LocationService location = const FakeLocationService(),
  TestLogin? testLogin,
  PlaceMapBuilder? map,
}) async {
  // Size of a small, common Android phone.
  tester.view.physicalSize = const Size(360 * 3, 780 * 3);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    ProviderScope(
      // Automatic retry would leave timers running after a test.
      retry: (int count, Object error) => null,
      overrides: [
        preferencesStoreProvider.overrideWithValue(store),
        testLoginProvider.overrideWithValue(testLogin),
        appConfigSourceProvider.overrideWithValue(FakeAppConfigSource(config)),
        authRepositoryProvider.overrideWithValue(auth ?? FakeAuthRepository()),
        profileRepositoryProvider.overrideWithValue(
          profiles ?? FakeProfileRepository(),
        ),
        planRepositoryProvider.overrideWithValue(plan ?? FakePlanRepository()),
        checkoutServiceProvider.overrideWithValue(
          checkout ?? FakeCheckoutService(),
        ),
        sellsPlansProvider.overrideWithValue(sellsPlans),
        locationServiceProvider.overrideWithValue(location),
        placeMapProvider.overrideWithValue(map),
        photoUrlProvider.overrideWithValue(
          (String path) => 'https://example.com/$path',
        ),
        discoveryRepositoryProvider.overrideWithValue(
          discovery ?? FakeDiscoveryRepository(),
        ),
        savedWorkerRepositoryProvider.overrideWithValue(
          saved ?? FakeSavedWorkerRepository(),
        ),
        installedVersionProvider.overrideWithValue(installedVersion),
        connectionServiceProvider.overrideWithValue(
          connection ?? FakeConnectionService(),
        ),
        linkOpenerProvider.overrideWithValue(links ?? FakeLinkOpener()),
        jobRepositoryProvider.overrideWithValue(jobs ?? FakeJobRepository()),
        reviewRepositoryProvider.overrideWithValue(
          reviews ?? FakeReviewRepository(),
        ),
        supportRepositoryProvider.overrideWithValue(
          support ?? FakeSupportRepository(),
        ),
        pushServiceProvider.overrideWithValue(push ?? FakePushService()),
        deviceRepositoryProvider.overrideWithValue(
          devices ?? FakeDeviceRepository(),
        ),
        notificationRepositoryProvider.overrideWithValue(
          notifications ?? FakeNotificationRepository(),
        ),
        beforeSignOutProvider.overrideWith(
          (ref) => ref.watch(deviceRegistrarProvider).remove,
        ),
        photoPickerProvider.overrideWithValue(photos ?? FakePhotoPicker()),
        workerRepositoryProvider.overrideWithValue(
          workers ?? FakeWorkerRepository(),
        ),
        addressRepositoryProvider.overrideWithValue(
          addresses ?? FakeAddressRepository(),
        ),
        legalRepositoryProvider.overrideWithValue(const FakeLegalRepository()),
        catalogueRepositoryProvider.overrideWithValue(
          catalogue ??
              FakeCatalogueRepository(
                services: <ServiceCategory>[plumber],
                areas: <ServiceArea>[ramkola, padrauna],
              ),
        ),
      ],
      child: const KaamMitraApp(),
    ),
  );
  await tester.pumpAndSettle();
}

/// Somebody who has finished the start screen.
FakePreferencesStore returning({String language = 'en'}) =>
    FakePreferencesStore(<String, String>{
      PreferenceKeys.languageCode: language,
      PreferenceKeys.startCompleted: 'true',
    });

/// Opens the results of a service from the home page.
Future<void> tapService(WidgetTester tester, String name) async {
  final Finder tile = find.widgetWithText(ServiceTile, name).first;
  await tester.ensureVisible(tile);
  await tester.pumpAndSettle();
  await tester.tap(tile);
  await tester.pumpAndSettle();
}

/// The back arrow of the page.
Future<void> tapBack(WidgetTester tester) async {
  await tester.tap(find.byType(BackButton).last);
  await tester.pumpAndSettle();
}

/// Taps a text, also when it must first be scrolled into view. A button comes
/// before a page title with the same words.
Future<void> tapText(WidgetTester tester, String text) async {
  // The message about the last change can cover a button.
  await tester.pump(const Duration(seconds: 5));
  await tester.pumpAndSettle();
  final Finder button = find.widgetWithText(AppButton, text);
  final Finder target = button.evaluate().isEmpty
      ? find.text(text).last
      : button.last;
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pumpAndSettle();
}
