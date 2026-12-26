import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kaammitra_mobile/app/app.dart';
import 'package:kaammitra_mobile/core/config/app_config.dart';
import 'package:kaammitra_mobile/core/services/link_opener.dart';
import 'package:kaammitra_mobile/core/services/location_service.dart';
import 'package:kaammitra_mobile/core/services/photo_picker.dart';
import 'package:kaammitra_mobile/core/services/push_service.dart';
import 'package:kaammitra_mobile/core/storage/preferences_store.dart';
import 'package:kaammitra_mobile/features/auth/application/auth_providers.dart';
import 'package:kaammitra_mobile/features/catalogue/application/catalogue_providers.dart';
import 'package:kaammitra_mobile/features/catalogue/domain/entities/service_area.dart';
import 'package:kaammitra_mobile/features/catalogue/domain/entities/service_category.dart';
import 'package:kaammitra_mobile/features/customer_profile/application/address_providers.dart';
import 'package:kaammitra_mobile/features/discovery/application/discovery_providers.dart';
import 'package:kaammitra_mobile/features/jobs/application/job_providers.dart';
import 'package:kaammitra_mobile/features/legal/application/legal_providers.dart';
import 'package:kaammitra_mobile/features/notifications/application/device_registrar.dart';
import 'package:kaammitra_mobile/features/notifications/application/notification_providers.dart';
import 'package:kaammitra_mobile/features/reviews/application/review_providers.dart';
import 'package:kaammitra_mobile/features/support/application/support_providers.dart';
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
  FakeJobRepository? jobs,
  FakeReviewRepository? reviews,
  FakeSupportRepository? support,
  AppConfig config = const AppConfig(),
  FakePushService? push,
  FakeDeviceRepository? devices,
  FakeNotificationRepository? notifications,
  LocationService location = const FakeLocationService(),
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
        appConfigSourceProvider.overrideWithValue(FakeAppConfigSource(config)),
        authRepositoryProvider.overrideWithValue(auth ?? FakeAuthRepository()),
        profileRepositoryProvider.overrideWithValue(
          profiles ?? FakeProfileRepository(),
        ),
        locationServiceProvider.overrideWithValue(location),
        photoUrlProvider.overrideWithValue(
          (String path) => 'https://example.com/$path',
        ),
        discoveryRepositoryProvider.overrideWithValue(
          discovery ?? FakeDiscoveryRepository(),
        ),
        savedWorkerRepositoryProvider.overrideWithValue(
          saved ?? FakeSavedWorkerRepository(),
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

/// Taps a text, also when it must first be scrolled into view.
Future<void> tapText(WidgetTester tester, String text) async {
  // The message about the last change can cover a button.
  await tester.pump(const Duration(seconds: 5));
  await tester.pumpAndSettle();
  await tester.ensureVisible(find.text(text).last);
  await tester.pumpAndSettle();
  await tester.tap(find.text(text).last);
  await tester.pumpAndSettle();
}
