import 'package:flutter_test/flutter_test.dart';
import 'package:kaammitra_mobile/core/errors/app_failure.dart';
import 'package:kaammitra_mobile/core/services/location_service.dart';
import 'package:kaammitra_mobile/core/storage/preferences_store.dart';
import 'package:kaammitra_mobile/core/utils/geo.dart';
import 'package:kaammitra_mobile/features/auth/domain/entities/auth_user.dart';
import 'package:kaammitra_mobile/features/auth/domain/entities/user_profile.dart';
import 'package:kaammitra_mobile/features/catalogue/domain/entities/service_category.dart';
import 'package:kaammitra_mobile/features/customer_profile/domain/entities/address.dart';
import 'package:material_ui/material_ui.dart';
import '../helpers/fakes.dart';
import '../helpers/pump_app.dart';

void main() {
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

  testWidgets('the theme follows the phone until somebody chooses one', (
    tester,
  ) async {
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    Brightness shown() =>
        Theme.of(tester.element(find.byType(Scaffold).last)).brightness;
    final FakePreferencesStore store = returning();
    await pumpApp(tester, store: store);
    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    expect(shown(), Brightness.dark);

    await tester.ensureVisible(find.text('Light'));
    await tester.tap(find.text('Light'));
    await tester.pumpAndSettle();
    expect(shown(), Brightness.light);
    expect(store.values[PreferenceKeys.themeMode], 'light');

    await tester.tap(find.text('Same as phone'));
    await tester.pumpAndSettle();
    expect(shown(), Brightness.dark);
    expect(store.values[PreferenceKeys.themeMode], 'system');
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

  group('addresses', () {
    late FakeProfileRepository profiles;
    late FakePreferencesStore store;

    setUp(() {
      profiles = FakeProfileRepository(
        profile: const UserProfile(
          uid: 'u1',
          displayName: 'Anita',
          isActive: true,
          privacyVersion: 1,
          termsVersion: 1,
          homeAreaId: 'padrauna',
        ),
      );
      store = returning()..values[PreferenceKeys.areaId] = 'padrauna';
    });

    Future<FakeAddressRepository> openList(
      WidgetTester tester, {
      List<Address> saved = const <Address>[],
      LocationService location = const FakeLocationService(),
    }) async {
      final FakeAddressRepository addresses = FakeAddressRepository(
        profiles: profiles,
        addresses: saved,
      );
      await pumpApp(
        tester,
        store: store,
        auth: FakeAuthRepository(
          user: const AuthUser(uid: 'u1', phone: '+919800000001'),
        ),
        profiles: profiles,
        addresses: addresses,
        location: location,
      );
      await tester.tap(find.text('Profile'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('My addresses'));
      await tester.pumpAndSettle();
      return addresses;
    }

    testWidgets('the first address uses the chosen place and becomes main', (
      tester,
    ) async {
      final FakeAddressRepository addresses = await openList(tester);
      await tapText(tester, 'Add address');

      // Nothing is saved without a house or street.
      await tapText(tester, 'Save address');
      expect(find.text('Write at least the house or street'), findsOneWidget);
      expect(addresses.addresses, isEmpty);

      await tester.enterText(
        find.byKey(const ValueKey<String>('line1')),
        ' House 12, Tilak Nagar ',
      );
      await tapText(tester, 'Save address');

      expect(find.text('House 12, Tilak Nagar'), findsOneWidget);
      expect(find.text('Main address'), findsOneWidget);
      expect(addresses.addresses.single.areaId, 'padrauna');
      expect(addresses.addresses.single.pincode, '274304');
      expect(profiles.profile?.defaultAddressId, '1');
    });

    testWidgets('a sixth address cannot be added', (tester) async {
      await openList(
        tester,
        saved: <Address>[
          for (final String slot in Address.slots) testAddress(slot),
        ],
      );
      await tester.scrollUntilVisible(
        find.textContaining('You can save 5 addresses'),
        300,
        scrollable: find.byType(Scrollable).last,
      );
      expect(find.text('Add address'), findsNothing);
    });

    testWidgets('deleting the main address moves the mark', (tester) async {
      final FakeAddressRepository addresses = await openList(
        tester,
        saved: <Address>[
          testAddress('1', line1: 'First house'),
          testAddress('2', line1: 'Second house'),
        ],
      );
      await tapText(tester, 'Use as main address');
      expect(profiles.profile?.defaultAddressId, '2');

      await tester.tap(find.text('Edit').last);
      await tester.pumpAndSettle();
      await tapText(tester, 'Delete address');
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();

      expect(addresses.addresses.single.line1, 'First house');
      expect(profiles.profile?.defaultAddressId, '1');
    });

    testWidgets('another place for an address keeps the home place', (
      tester,
    ) async {
      await openList(tester);
      await tapText(tester, 'Add address');
      await tapText(tester, 'Padrauna');
      await tester.tap(find.text('Ramkola'));
      await tester.pumpAndSettle();

      // The PIN code follows the place.
      expect(find.text('Ramkola'), findsOneWidget);
      expect(find.text('274305'), findsOneWidget);
      expect(store.values[PreferenceKeys.areaId], 'padrauna');
    });

    testWidgets('the exact location is saved only near the chosen place', (
      tester,
    ) async {
      final FakeAddressRepository addresses = await openList(
        tester,
        saved: <Address>[testAddress('1')],
        // Gorakhpur, about 60 km away.
        location: const FakeLocationService(
          position: GeoPosition(26.76, 83.37),
        ),
      );
      await tapText(tester, 'Edit');
      await tapText(tester, 'Add exact location');
      expect(find.textContaining('You are far from'), findsOneWidget);
      await tapText(tester, 'Save address');
      expect(addresses.addresses.single.position, isNull);
    });

    testWidgets('an error keeps what was typed', (tester) async {
      final FakeAddressRepository addresses = await openList(tester);
      addresses.error = const PermissionFailure('test');
      await tapText(tester, 'Add address');
      await tester.enterText(
        find.byKey(const ValueKey<String>('line1')),
        'House 12',
      );
      await tapText(tester, 'Save address');
      expect(find.text('House 12'), findsOneWidget);
      expect(addresses.addresses, isEmpty);
    });

    testWidgets('the form works in Hindi with text at twice the size', (
      tester,
    ) async {
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      store.values[PreferenceKeys.languageCode] = 'hi';
      await pumpApp(
        tester,
        store: store,
        auth: FakeAuthRepository(
          user: const AuthUser(uid: 'u1', phone: '+919800000001'),
        ),
        profiles: profiles,
      );
      await tester.tap(find.text('प्रोफ़ाइल').last);
      await tester.pumpAndSettle();
      await tapText(tester, 'मेरे पते');
      await tapText(tester, 'पता जोड़ें');
      expect(tester.takeException(), isNull);
      expect(find.text('मकान, गली या मोहल्ला'), findsOneWidget);
    });
  });

  testWidgets('the place of a guest is kept in the account after login', (
    tester,
  ) async {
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
      store: returning()..values[PreferenceKeys.areaId] = 'ramkola',
      auth: FakeAuthRepository(
        user: const AuthUser(uid: 'u1', phone: '+919800000001'),
      ),
      profiles: profiles,
    );
    expect(profiles.profile?.homeAreaId, 'ramkola');
  });

  testWidgets('a new phone gets the place of the account', (tester) async {
    final FakePreferencesStore store = returning();
    await pumpApp(
      tester,
      store: store,
      auth: FakeAuthRepository(
        user: const AuthUser(uid: 'u1', phone: '+919800000001'),
      ),
      profiles: FakeProfileRepository(
        profile: const UserProfile(
          uid: 'u1',
          displayName: 'Anita',
          isActive: true,
          privacyVersion: 1,
          termsVersion: 1,
          homeAreaId: 'ramkola',
        ),
      ),
    );
    expect(store.values[PreferenceKeys.areaId], 'ramkola');
    expect(find.text('Ramkola'), findsOneWidget);
  });

  testWidgets('the name and the choice about offers can be changed', (
    tester,
  ) async {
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
    await tester.tap(find.text('Change name'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'Call 9800000001');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(profiles.profile?.displayName, 'Anita');

    await tester.enterText(find.byType(TextField), 'Anita Gupta');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(profiles.profile?.displayName, 'Anita Gupta');

    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Offers and news'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.tap(find.text('Offers and news'));
    await tester.pumpAndSettle();
    expect(profiles.profile?.marketingOptIn, isTrue);
  });
}
