import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kaammitra_mobile/app/app.dart';
import 'package:kaammitra_mobile/core/errors/crashlytics_error_reporter.dart';
import 'package:kaammitra_mobile/core/errors/error_reporter.dart';
import 'package:kaammitra_mobile/core/firebase/backend_client.dart';
import 'package:kaammitra_mobile/core/firebase/firebase_backend_client.dart';
import 'package:kaammitra_mobile/core/storage/preferences_store.dart';
import 'package:kaammitra_mobile/core/storage/shared_preferences_store.dart';
import 'package:kaammitra_mobile/features/catalogue/application/catalogue_providers.dart';
import 'package:kaammitra_mobile/features/catalogue/data/data_sources/bundled_catalogue_data_source.dart';
import 'package:kaammitra_mobile/features/catalogue/data/repositories/catalogue_repository_impl.dart';

/// Set only while testing with scripts/test_backend.sh --serve:
/// `flutter run --dart-define=EMULATOR_HOST=10.0.2.2`
const String _emulatorHost = String.fromEnvironment('EMULATOR_HOST');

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

  final PreferencesStore preferences = await SharedPreferencesStore.open();

  runApp(
    ProviderScope(
      overrides: [
        errorReporterProvider.overrideWithValue(reporter),
        preferencesStoreProvider.overrideWithValue(preferences),
        // Created on first use, so the app opens even if Firebase failed.
        backendClientProvider.overrideWith(
          (ref) => FirebaseBackendClient.connect(
            emulatorHost: kDebugMode ? _emulatorHost : '',
          ),
        ),
        catalogueRepositoryProvider.overrideWithValue(
          CatalogueRepositoryImpl(BundledCatalogueDataSource(rootBundle)),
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
    return CrashlyticsErrorReporter(FirebaseCrashlytics.instance);
  } on Object catch (error, stack) {
    const ErrorReporter fallback = ConsoleErrorReporter();
    fallback.record(error, stack, fatal: false);
    return fallback;
  }
}
