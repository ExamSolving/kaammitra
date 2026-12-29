import 'package:flutter_test/flutter_test.dart';
import 'package:kaammitra_mobile/app/providers/update_prompt.dart';
import 'package:kaammitra_mobile/core/config/app_config.dart';
import 'package:kaammitra_mobile/core/firebase/firestore_app_config_source.dart';
import 'package:kaammitra_mobile/core/localization/localized_text.dart';
import 'package:kaammitra_mobile/core/storage/preferences_store.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/fakes.dart';
import '../helpers/pump_app.dart';

void main() {
  const LocalizedText news = LocalizedText(<String, String>{
    'en': '• Dark theme\n\n- Faster search',
    'hi': 'डार्क थीम\nतेज़ खोज',
  });
  const AppConfig offered = AppConfig(latestVersion: '99.0.0', whatsNew: news);
  const AppConfig forced = AppConfig(
    latestVersion: '99.0.0',
    minVersion: '99.0.0',
    whatsNew: news,
  );

  testWidgets('an update can be put off', (tester) async {
    final FakePreferencesStore store = returning();
    await pumpApp(tester, store: store, config: offered);
    expect(find.text('A new version is ready'), findsOneWidget);
    expect(find.text('Version 99.0.0'), findsOneWidget);
    expect(find.text('Dark theme'), findsOneWidget);
    expect(find.text('Faster search'), findsOneWidget);

    await tapText(tester, 'Later');
    expect(find.text('A new version is ready'), findsNothing);
    expect(store.values[PreferenceKeys.updateLater], startsWith('99.0.0 '));
  });

  testWidgets('nothing is offered to somebody who has the newest version', (
    tester,
  ) async {
    await pumpApp(
      tester,
      store: returning(),
      config: forced,
      installedVersion: '99.0.0',
    );
    expect(find.text('Home'), findsOneWidget);
    expect(find.text('Update now'), findsNothing);

    // Nobody is locked out when the phone does not tell the version.
    expect(offered.offersUpdate(''), isFalse);
    expect(forced.requiresUpdate(''), isFalse);
  });

  testWidgets('it stays away after "Later"', (tester) async {
    final FakePreferencesStore store = returning();
    store.values[PreferenceKeys.updateLater] =
        '99.0.0 ${DateTime.now().millisecondsSinceEpoch}';
    await pumpApp(tester, store: store, config: offered);
    expect(find.text('A new version is ready'), findsNothing);
  });

  testWidgets('the button opens Google Play', (tester) async {
    final FakeLinkOpener links = FakeLinkOpener();
    await pumpApp(tester, store: returning(), config: offered, links: links);
    await tapText(tester, 'Update now');
    expect(links.opened, <String>['store']);
    expect(find.text('A new version is ready'), findsNothing);
  });

  testWidgets('a necessary update cannot be closed', (tester) async {
    final FakeLinkOpener links = FakeLinkOpener()..canOpen = false;
    await pumpApp(tester, store: returning(), config: forced, links: links);
    expect(find.text('Please update KaamMitra'), findsOneWidget);
    expect(find.text('Later'), findsNothing);
    expect(find.text('Home'), findsNothing);
    await tester.tap(find.text('Update now'));
    await tester.pumpAndSettle();
    expect(links.opened, <String>['store']);
    expect(find.textContaining('Google Play did not open'), findsOneWidget);
    expect(find.text('Please update KaamMitra'), findsOneWidget);
  });

  testWidgets('both forms fit with text at twice the size', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    for (final AppConfig config in <AppConfig>[offered, forced]) {
      await tester.pumpWidget(const SizedBox());
      await pumpApp(
        tester,
        store: returning(language: 'hi'),
        config: config,
      );
      expect(find.text('अभी अपडेट करें'), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
  });

  test('"Later" counts for one day and one version', () {
    final DateTime now = DateTime(2026, 12, 28, 12);
    String saved(Duration ago) =>
        '0.2.0 ${now.subtract(ago).millisecondsSinceEpoch}';
    expect(isUpdatePaused(null, '0.2.0', now), isFalse);
    expect(isUpdatePaused('damaged', '0.2.0', now), isFalse);
    expect(
      isUpdatePaused(saved(const Duration(hours: 23)), '0.2.0', now),
      isTrue,
    );
    expect(
      isUpdatePaused(saved(const Duration(hours: 23)), '0.3.0', now),
      isFalse,
    );
    expect(
      isUpdatePaused(saved(const Duration(hours: 25)), '0.2.0', now),
      isFalse,
    );
    expect(
      isUpdatePaused(saved(const Duration(hours: -5)), '0.2.0', now),
      isFalse,
    );
  });

  test('settings about versions are read, and damaged ones offer nothing', () {
    final AppConfig config = appConfigFromMap(<String, Object?>{
      'latestVersion': '0.2.0',
      'whatsNew': <String, Object?>{'en': 'Dark theme', 'hi': 'डार्क थीम'},
    });
    expect(config.offersUpdate('0.1.0'), isTrue);
    expect(config.offersUpdate('0.2.0'), isFalse);
    expect(config.whatsNewPoints('hi'), <String>['डार्क थीम']);
    final AppConfig damaged = appConfigFromMap(<String, Object?>{
      'latestVersion': 2,
      'whatsNew': 'text',
    });
    expect(damaged.offersUpdate('0.1.0'), isFalse);
    expect(damaged.whatsNewPoints('en'), isEmpty);
  });
}
