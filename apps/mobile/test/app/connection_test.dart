import 'package:flutter_test/flutter_test.dart';
import 'package:kaammitra_mobile/core/errors/app_failure.dart';
import 'package:kaammitra_mobile/core/services/connection_service.dart';

import '../helpers/fakes.dart';
import '../helpers/pump_app.dart';

void main() {
  const String offline = 'No internet connection';

  Future<void> change(
    WidgetTester tester,
    FakeConnectionService connection, {
    required bool isOnline,
  }) async {
    connection.changes.add(isOnline);
    await tester.pump();
    if (!isOnline) {
      await tester.pump(offlineDelay);
    }
    await tester.pumpAndSettle();
  }

  testWidgets('the bar comes and goes with the connection', (tester) async {
    final FakeConnectionService connection = FakeConnectionService();
    await pumpApp(tester, store: returning(), connection: connection);
    expect(find.text(offline), findsNothing);

    await change(tester, connection, isOnline: false);
    expect(find.text(offline), findsOneWidget);
    // The app stays usable.
    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    expect(find.text('Theme'), findsOneWidget);

    await change(tester, connection, isOnline: true);
    expect(find.text('Back online'), findsOneWidget);
    // The open page was not started again.
    expect(find.text('Theme'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    expect(find.text('Back online'), findsNothing);
  });

  testWidgets('a short gap between two networks is not shown', (tester) async {
    final FakeConnectionService connection = FakeConnectionService();
    await pumpApp(tester, store: returning(), connection: connection);
    connection.changes.add(false);
    await tester.pump(const Duration(seconds: 1));
    connection.changes.add(true);
    await tester.pump(offlineDelay);
    await tester.pumpAndSettle();
    expect(find.text(offline), findsNothing);
    expect(find.text('Back online'), findsNothing);
  });

  testWidgets('a page that failed loads again by itself', (tester) async {
    final FakeConnectionService connection = FakeConnectionService();
    final FakeCatalogueRepository catalogue = FakeCatalogueRepository(
      services: [plumber],
      areas: [ramkola, padrauna],
    )..error = const OfflineFailure('test');
    await pumpApp(
      tester,
      store: returning(),
      connection: connection,
      catalogue: catalogue,
    );
    await change(tester, connection, isOnline: false);
    expect(find.textContaining('loads by itself'), findsOneWidget);

    catalogue.error = null;
    await change(tester, connection, isOnline: true);
    expect(find.textContaining('loads by itself'), findsNothing);
    expect(find.text('Plumber'), findsWidgets);
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
  });

  testWidgets('the bar fits with text at twice the size', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final FakeConnectionService connection = FakeConnectionService();
    await pumpApp(
      tester,
      store: returning(language: 'hi'),
      connection: connection,
    );
    await change(tester, connection, isOnline: false);
    expect(find.text('इंटरनेट कनेक्शन नहीं है'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
