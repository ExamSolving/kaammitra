import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kaammitra_mobile/app/app.dart';
import 'package:kaammitra_mobile/core/errors/error_reporter.dart';
import 'package:kaammitra_mobile/core/storage/preferences_store.dart';
import 'package:kaammitra_mobile/core/storage/shared_preferences_store.dart';
import 'package:kaammitra_mobile/features/catalogue/application/catalogue_providers.dart';
import 'package:kaammitra_mobile/features/catalogue/data/data_sources/bundled_catalogue_data_source.dart';
import 'package:kaammitra_mobile/features/catalogue/data/repositories/catalogue_repository_impl.dart';

/// Starts the app. This is the only place where interfaces are connected to
/// their real implementations, so features never import a data layer directly.
Future<void> bootstrap() async {
  final WidgetsBinding binding = WidgetsFlutterBinding.ensureInitialized();

  // Crashlytics replaces this once the Firebase projects exist.
  const ErrorReporter reporter = ConsoleErrorReporter();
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
        catalogueRepositoryProvider.overrideWithValue(
          CatalogueRepositoryImpl(BundledCatalogueDataSource(rootBundle)),
        ),
      ],
      child: const KaamMitraApp(),
    ),
  );
}
