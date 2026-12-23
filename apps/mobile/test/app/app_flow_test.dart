import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kaammitra_mobile/app/app.dart';
import 'package:kaammitra_mobile/core/errors/app_failure.dart';
import 'package:kaammitra_mobile/core/storage/preferences_store.dart';
import 'package:kaammitra_mobile/features/catalogue/application/catalogue_providers.dart';
import 'package:kaammitra_mobile/features/catalogue/domain/entities/service_category.dart';

import '../helpers/fakes.dart';

void main() {
  Future<void> pumpApp(
    WidgetTester tester, {
    required FakePreferencesStore store,
    FakeCatalogueRepository? catalogue,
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
          catalogueRepositoryProvider.overrideWithValue(
            catalogue ??
                FakeCatalogueRepository(services: <ServiceCategory>[plumber]),
          ),
        ],
        child: const KaamMitraApp(),
      ),
    );
    await tester.pumpAndSettle();
  }

  FakePreferencesStore returning({String language = 'en'}) =>
      FakePreferencesStore(<String, String>{
        PreferenceKeys.languageCode: language,
        PreferenceKeys.startCompleted: 'true',
      });

  testWidgets('language choice changes the text at once', (tester) async {
    final FakePreferencesStore store = FakePreferencesStore(<String, String>{
      PreferenceKeys.languageCode: 'en',
    });
    await pumpApp(tester, store: store);
    expect(find.text('Choose your language'), findsOneWidget);

    await tester.tap(find.text('हिन्दी'));
    await tester.pumpAndSettle();

    expect(find.text('अपनी भाषा चुनें'), findsOneWidget);
    expect(store.values[PreferenceKeys.languageCode], 'hi');
  });

  testWidgets('customer finishes the start screen and sees services', (
    tester,
  ) async {
    final FakePreferencesStore store = FakePreferencesStore(<String, String>{
      PreferenceKeys.languageCode: 'en',
    });
    await pumpApp(tester, store: store);

    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    expect(find.text('What work do you need done?'), findsOneWidget);
    expect(find.text('Plumber'), findsOneWidget);
    expect(store.values[PreferenceKeys.startCompleted], 'true');
  });

  testWidgets('service names follow the chosen language', (tester) async {
    await pumpApp(tester, store: returning(language: 'hi'));
    expect(find.text('प्लंबर'), findsOneWidget);
  });

  testWidgets('a load error can be retried', (tester) async {
    final FakeCatalogueRepository catalogue = FakeCatalogueRepository(
      services: <ServiceCategory>[plumber],
    )..error = const OfflineFailure('test');
    await pumpApp(tester, store: returning(), catalogue: catalogue);
    expect(
      find.text('No internet. Check your connection and try again.'),
      findsOneWidget,
    );

    catalogue.error = null;
    await tester.ensureVisible(find.text('Try again'));
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();

    expect(find.text('Plumber'), findsOneWidget);
  });

  testWidgets('mode can be switched from the profile tab', (tester) async {
    final FakePreferencesStore store = returning();
    await pumpApp(tester, store: store);

    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Switch to worker mode'));
    await tester.pumpAndSettle();

    expect(find.text('Worker mode'), findsOneWidget);
    expect(store.values[PreferenceKeys.appMode], 'worker');
  });

  testWidgets('home works with text at twice the size', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await pumpApp(tester, store: returning(language: 'hi'));
    expect(tester.takeException(), isNull);
  });
}
