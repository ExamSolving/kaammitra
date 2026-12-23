import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kaammitra_mobile/app/app.dart';
import 'package:kaammitra_mobile/core/config/app_config.dart';
import 'package:kaammitra_mobile/core/errors/app_failure.dart';
import 'package:kaammitra_mobile/core/services/location_service.dart';
import 'package:kaammitra_mobile/core/storage/preferences_store.dart';
import 'package:kaammitra_mobile/core/utils/geo.dart';
import 'package:kaammitra_mobile/features/auth/application/auth_providers.dart';
import 'package:kaammitra_mobile/features/auth/domain/entities/auth_user.dart';
import 'package:kaammitra_mobile/features/auth/domain/entities/user_profile.dart';
import 'package:kaammitra_mobile/features/catalogue/application/catalogue_providers.dart';
import 'package:kaammitra_mobile/features/catalogue/domain/entities/service_area.dart';
import 'package:kaammitra_mobile/features/catalogue/domain/entities/service_category.dart';
import 'package:kaammitra_mobile/features/legal/application/legal_providers.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/fakes.dart';

void main() {
  Future<void> pumpApp(
    WidgetTester tester, {
    required FakePreferencesStore store,
    FakeCatalogueRepository? catalogue,
    FakeAuthRepository? auth,
    FakeProfileRepository? profiles,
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
          appConfigSourceProvider.overrideWithValue(
            const FakeAppConfigSource(),
          ),
          authRepositoryProvider.overrideWithValue(
            auth ?? FakeAuthRepository(),
          ),
          profileRepositoryProvider.overrideWithValue(
            profiles ?? FakeProfileRepository(),
          ),
          locationServiceProvider.overrideWithValue(location),
          legalRepositoryProvider.overrideWithValue(
            const FakeLegalRepository(),
          ),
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

  testWidgets('a guest signs in, completes the profile and returns', (
    tester,
  ) async {
    final FakeAuthRepository auth = FakeAuthRepository();
    final FakeProfileRepository profiles = FakeProfileRepository();
    await pumpApp(tester, store: returning(), auth: auth, profiles: profiles);

    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sign in'));
    await tester.pumpAndSettle();

    // A wrong number is refused before any SMS is paid for.
    await tester.enterText(find.byType(TextField), '12345');
    await tester.tap(find.text('Send code'));
    await tester.pumpAndSettle();
    expect(auth.sentTo, isEmpty);

    await tester.enterText(find.byType(TextField), '98000 00001');
    await tester.tap(find.text('Send code'));
    await tester.pumpAndSettle();
    expect(auth.sentTo, <String>['+919800000001']);
    expect(find.text('Sent by SMS to +91 98000 00001'), findsOneWidget);

    await tester.enterText(find.byType(TextField), '000000');
    await tester.pumpAndSettle();
    expect(find.textContaining('This code is not correct'), findsOneWidget);

    await tester.enterText(find.byType(TextField), '123456');
    await tester.pumpAndSettle();
    expect(find.text('Welcome to KaamMitra'), findsOneWidget);

    // Nothing is created without a name, age and consent.
    await tester.enterText(find.byType(TextField), 'Anita Gupta');
    await tester.ensureVisible(find.text('Continue'));
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(profiles.profile, isNull);

    for (final String sentence in <String>[
      'I am 18 years old or older',
      'I have read and agree to the privacy notice and terms',
    ]) {
      await tester.ensureVisible(find.text(sentence));
      await tester.tap(find.text(sentence));
      await tester.pumpAndSettle();
    }
    await tester.ensureVisible(find.text('Continue'));
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    expect(profiles.profile?.displayName, 'Anita Gupta');
    expect(find.text('+91 98000 00001'), findsOneWidget);
  });

  testWidgets('a mode change is saved to the account', (tester) async {
    final FakeProfileRepository profiles = FakeProfileRepository(
      profile: const UserProfile(
        uid: 'u1',
        displayName: 'Anita',
        isActive: true,
        privacyVersion: 1,
        termsVersion: 1,
      ),
    );
    await pumpApp(
      tester,
      store: returning(),
      auth: FakeAuthRepository(
        user: const AuthUser(uid: 'u1', phone: '+919800000001'),
      ),
      profiles: profiles,
    );

    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Switch to worker mode'));
    await tester.pumpAndSettle();
    expect(profiles.savedMode, 'worker');
  });

  testWidgets('a place is found by one of its villages and remembered', (
    tester,
  ) async {
    final FakePreferencesStore store = returning();
    await pumpApp(tester, store: store);

    await tester.tap(find.text('Choose your area'));
    await tester.pumpAndSettle();
    expect(find.text('Ramkola'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'subhash');
    await tester.pumpAndSettle();
    expect(find.text('Ramkola'), findsNothing);
    await tester.tap(find.text('Padrauna'));
    await tester.pumpAndSettle();

    expect(find.text('Your area'), findsOneWidget);
    expect(store.values[PreferenceKeys.areaId], 'padrauna');
  });

  testWidgets('the phone location chooses the nearest place', (tester) async {
    final FakePreferencesStore store = returning();
    await pumpApp(
      tester,
      store: store,
      location: const FakeLocationService(position: GeoPosition(26.91, 83.98)),
    );
    await tester.tap(find.text('Choose your area'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Use my location'));
    await tester.pumpAndSettle();
    expect(store.values[PreferenceKeys.areaId], 'padrauna');
  });

  testWidgets('without permission the list still works', (tester) async {
    final FakePreferencesStore store = returning();
    await pumpApp(tester, store: store);
    await tester.tap(find.text('Choose your area'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Use my location'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Location is not allowed'), findsOneWidget);
    await tester.tap(find.text('Ramkola'));
    await tester.pumpAndSettle();
    expect(store.values[PreferenceKeys.areaId], 'ramkola');
  });

  testWidgets('services are found by everyday words', (tester) async {
    await pumpApp(tester, store: returning());
    await tester.enterText(find.byType(TextField), 'nal');
    await tester.pumpAndSettle();
    expect(find.text('Plumber'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'xyz');
    await tester.pumpAndSettle();
    expect(find.text('Plumber'), findsNothing);
  });
}
