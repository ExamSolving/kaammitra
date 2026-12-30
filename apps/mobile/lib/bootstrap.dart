import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kaammitra_mobile/app/app.dart';
import 'package:kaammitra_mobile/core/config/app_config.dart';
import 'package:kaammitra_mobile/core/config/backend_target.dart';
import 'package:kaammitra_mobile/core/errors/crashlytics_error_reporter.dart';
import 'package:kaammitra_mobile/core/errors/error_reporter.dart';
import 'package:kaammitra_mobile/core/firebase/backend_client.dart';
import 'package:kaammitra_mobile/core/firebase/firebase_backend_client.dart';
import 'package:kaammitra_mobile/core/firebase/firestore_app_config_source.dart';
import 'package:kaammitra_mobile/core/services/checkout_service.dart';
import 'package:kaammitra_mobile/core/services/connection_service.dart';
import 'package:kaammitra_mobile/core/services/device_connection_service.dart';
import 'package:kaammitra_mobile/core/services/device_link_opener.dart';
import 'package:kaammitra_mobile/core/services/device_location_service.dart';
import 'package:kaammitra_mobile/core/services/device_photo_picker.dart';
import 'package:kaammitra_mobile/core/services/firebase_push_service.dart';
import 'package:kaammitra_mobile/core/services/google_place_map.dart';
import 'package:kaammitra_mobile/core/services/installed_version.dart';
import 'package:kaammitra_mobile/core/services/link_opener.dart';
import 'package:kaammitra_mobile/core/services/location_service.dart';
import 'package:kaammitra_mobile/core/services/photo_picker.dart';
import 'package:kaammitra_mobile/core/services/place_map.dart';
import 'package:kaammitra_mobile/core/services/push_service.dart';
import 'package:kaammitra_mobile/core/services/razorpay_checkout.dart';
import 'package:kaammitra_mobile/core/storage/preferences_store.dart';
import 'package:kaammitra_mobile/core/storage/shared_preferences_store.dart';
import 'package:kaammitra_mobile/features/auth/application/auth_providers.dart';
import 'package:kaammitra_mobile/features/auth/data/repositories/firebase_auth_repository.dart';
import 'package:kaammitra_mobile/features/auth/data/repositories/firestore_profile_repository.dart';
import 'package:kaammitra_mobile/features/catalogue/application/catalogue_providers.dart';
import 'package:kaammitra_mobile/features/catalogue/data/data_sources/bundled_catalogue_data_source.dart';
import 'package:kaammitra_mobile/features/catalogue/data/data_sources/firestore_catalogue_data_source.dart';
import 'package:kaammitra_mobile/features/catalogue/data/repositories/catalogue_repository_impl.dart';
import 'package:kaammitra_mobile/features/customer_profile/application/address_providers.dart';
import 'package:kaammitra_mobile/features/customer_profile/data/repositories/firestore_address_repository.dart';
import 'package:kaammitra_mobile/features/discovery/application/discovery_providers.dart';
import 'package:kaammitra_mobile/features/discovery/data/repositories/firestore_discovery_repository.dart';
import 'package:kaammitra_mobile/features/discovery/data/repositories/firestore_saved_worker_repository.dart';
import 'package:kaammitra_mobile/features/jobs/application/job_providers.dart';
import 'package:kaammitra_mobile/features/jobs/data/repositories/firestore_job_repository.dart';
import 'package:kaammitra_mobile/features/legal/application/legal_providers.dart';
import 'package:kaammitra_mobile/features/legal/data/bundled_legal_repository.dart';
import 'package:kaammitra_mobile/features/notifications/application/device_registrar.dart';
import 'package:kaammitra_mobile/features/notifications/application/notification_providers.dart';
import 'package:kaammitra_mobile/features/notifications/data/repositories/firestore_device_repository.dart';
import 'package:kaammitra_mobile/features/notifications/data/repositories/firestore_notification_repository.dart';
import 'package:kaammitra_mobile/features/reviews/application/review_providers.dart';
import 'package:kaammitra_mobile/features/reviews/data/repositories/firestore_review_repository.dart';
import 'package:kaammitra_mobile/features/support/application/support_providers.dart';
import 'package:kaammitra_mobile/features/support/data/repositories/firestore_support_repository.dart';
import 'package:kaammitra_mobile/features/worker_plan/application/plan_providers.dart';
import 'package:kaammitra_mobile/features/worker_plan/data/repositories/firestore_plan_repository.dart';
import 'package:kaammitra_mobile/features/worker_profile/application/worker_providers.dart';
import 'package:kaammitra_mobile/features/worker_profile/data/repositories/worker_repository_impl.dart';

/// Sends one invented problem at the start, to see that crash reports and
/// alerts arrive: `flutter run --release --dart-define=TEST_REPORT=true`.
const bool _sendsTestReport = bool.fromEnvironment('TEST_REPORT');

/// Starts the app. This is the only place where interfaces are connected to
/// their real implementations, so features never import a data layer directly.
Future<void> bootstrap() async {
  final WidgetsBinding binding = WidgetsFlutterBinding.ensureInitialized();

  final ErrorReporter reporter = await _connectFirebase();
  FlutterError.onError = (details) {
    FlutterError.presentError(details);
    reporter.record(details.exception, details.stack, fatal: false);
  };
  binding.platformDispatcher.onError = (Object error, StackTrace stack) {
    reporter.record(error, stack, fatal: true);
    return true;
  };

  if (_sendsTestReport) {
    reporter.record(
      StateError('Test report from KaamMitra'),
      StackTrace.current,
      fatal: true,
    );
  }

  final PreferencesStore preferences = await SharedPreferencesStore.open();
  final String installedVersion = await readInstalledVersion();
  final bool hasMap = await hasMapsKey();

  runApp(
    ProviderScope(
      overrides: [
        errorReporterProvider.overrideWithValue(reporter),
        installedVersionProvider.overrideWithValue(installedVersion),
        preferencesStoreProvider.overrideWithValue(preferences),
        // Created on first use, so the app opens even if Firebase failed.
        backendClientProvider.overrideWith(
          (ref) => FirebaseBackendClient.connect(emulatorHost: emulatorHost),
        ),
        appConfigSourceProvider.overrideWith(
          (ref) => FirestoreAppConfigSource(FirebaseFirestore.instance),
        ),
        authRepositoryProvider.overrideWith(
          (ref) => FirebaseAuthRepository(FirebaseAuth.instance),
        ),
        profileRepositoryProvider.overrideWith(
          (ref) => FirestoreProfileRepository(
            FirebaseFirestore.instance,
            ref.watch(backendClientProvider),
          ),
        ),
        photoPickerProvider.overrideWithValue(DevicePhotoPicker(preferences)),
        photoUrlProvider.overrideWithValue(
          (String path) => storagePhotoUrl(
            path,
            bucket: Firebase.app().options.storageBucket ?? '',
            host: emulatorHost,
          ),
        ),
        workerRepositoryProvider.overrideWith(
          (ref) => WorkerRepositoryImpl(
            FirebaseFirestore.instance,
            ref.watch(backendClientProvider),
          ),
        ),
        planRepositoryProvider.overrideWith(
          (ref) => FirestorePlanRepository(
            FirebaseFirestore.instance,
            ref.watch(backendClientProvider),
          ),
        ),
        discoveryRepositoryProvider.overrideWith(
          (ref) => FirestoreDiscoveryRepository(
            FirebaseFirestore.instance,
            ref.watch(backendClientProvider),
          ),
        ),
        savedWorkerRepositoryProvider.overrideWith(
          (ref) => FirestoreSavedWorkerRepository(FirebaseFirestore.instance),
        ),
        jobRepositoryProvider.overrideWith(
          (ref) => FirestoreJobRepository(
            FirebaseFirestore.instance,
            ref.watch(backendClientProvider),
          ),
        ),
        reviewRepositoryProvider.overrideWith(
          (ref) => FirestoreReviewRepository(
            FirebaseFirestore.instance,
            ref.watch(backendClientProvider),
          ),
        ),
        supportRepositoryProvider.overrideWith(
          (ref) => FirestoreSupportRepository(
            FirebaseFirestore.instance,
            ref.watch(backendClientProvider),
          ),
        ),
        placeMapProvider.overrideWithValue(hasMap ? googlePlaceMap : null),
        checkoutServiceProvider.overrideWithValue(const RazorpayCheckout()),
        pushServiceProvider.overrideWithValue(const FirebasePushService()),
        deviceRepositoryProvider.overrideWith(
          (ref) => FirestoreDeviceRepository(
            FirebaseFirestore.instance,
            ref.watch(installedVersionProvider),
          ),
        ),
        notificationRepositoryProvider.overrideWith(
          (ref) => FirestoreNotificationRepository(FirebaseFirestore.instance),
        ),
        beforeSignOutProvider.overrideWith(
          (ref) => ref.watch(deviceRegistrarProvider).remove,
        ),
        connectionServiceProvider.overrideWithValue(
          const DeviceConnectionService(),
        ),
        linkOpenerProvider.overrideWithValue(const DeviceLinkOpener()),
        addressRepositoryProvider.overrideWith(
          (ref) => FirestoreAddressRepository(FirebaseFirestore.instance),
        ),
        legalRepositoryProvider.overrideWithValue(
          BundledLegalRepository(rootBundle),
        ),
        locationServiceProvider.overrideWithValue(
          const DeviceLocationService(),
        ),
        catalogueRepositoryProvider.overrideWith(
          (ref) => CatalogueRepositoryImpl(
            bundled: BundledCatalogueDataSource(rootBundle),
            remote: FirestoreCatalogueDataSource(
              FirebaseFirestore.instance,
              preferences,
            ),
            reporter: reporter,
          ),
        ),
      ],
      child: const KaamMitraApp(),
    ),
  );
}

/// Connects to the project in android/app/google-services.json. The app still
/// opens without crash reporting if this fails.
Future<ErrorReporter> _connectFirebase() async {
  try {
    await Firebase.initializeApp();
    final ErrorReporter reporter = CrashlyticsErrorReporter(
      FirebaseCrashlytics.instance,
    );
    try {
      // Mistakes during development stay on this computer.
      await FirebaseCrashlytics.instance.setCrashlyticsCollectionEnabled(
        kReleaseMode,
      );
      await _protectOrRedirect();
    } on Object catch (error, stack) {
      reporter.record(error, stack, fatal: false);
    }
    return reporter;
  } on Object catch (error, stack) {
    const ErrorReporter fallback = ConsoleErrorReporter();
    fallback.record(error, stack, fatal: false);
    return fallback;
  }
}

/// Uses the local emulators when asked to. Otherwise it proves to the backend
/// that this is the genuine app (App Check).
Future<void> _protectOrRedirect() async {
  debugPrint(
    isLiveBackend
        ? 'KaamMitra uses the LIVE Firebase project.'
        : 'KaamMitra uses the local backend at $emulatorHost.',
  );
  if (!isLiveBackend) {
    // Without mapping, the address also works on a real phone.
    FirebaseFirestore.instance.useFirestoreEmulator(
      emulatorHost,
      8080,
      automaticHostMapping: false,
    );
    await FirebaseAuth.instance.useAuthEmulator(
      emulatorHost,
      9099,
      automaticHostMapping: false,
    );
    return;
  }
  await FirebaseAppCheck.instance.activate(
    // A debug build prints a token once. Add it in the Firebase console under
    // App Check, Manage debug tokens.
    providerAndroid: kDebugMode
        ? const AndroidDebugProvider()
        : const AndroidPlayIntegrityProvider(),
  );
}
