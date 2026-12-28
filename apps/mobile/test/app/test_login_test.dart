import 'package:flutter_test/flutter_test.dart';
import 'package:kaammitra_mobile/core/config/test_login.dart';
import 'package:kaammitra_mobile/core/storage/preferences_store.dart';
import 'package:material_ui/material_ui.dart';
import '../helpers/fakes.dart';
import '../helpers/pump_app.dart';

const TestLogin _login = TestLogin(
  customer: '9800000001',
  worker: '9800000002',
  code: '123456',
);

Future<void> _openLogin(WidgetTester tester) async {
  await tester.tap(find.text('Profile'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Sign in'));
  await tester.pumpAndSettle();
}

void main() {
  test('a debug version on the live project offers the two accounts', () {
    final TestLogin? login = TestLogin.fromBuild();
    expect(login?.customer, '6306937005');
    expect(login?.worker, '6301995727');
    expect(login?.code, '123456');
  });

  testWidgets('a normal version asks for the own number', (tester) async {
    await pumpApp(tester, store: returning());
    await _openLogin(tester);
    expect(find.byType(TextField), findsOneWidget);
    expect(find.text('Choose a test account'), findsNothing);
  });

  for (final bool isWorker in <bool>[false, true]) {
    testWidgets(
      'closed testing: signs in as ${isWorker ? 'worker' : 'customer'}',
      (tester) async {
        final FakePreferencesStore store = returning();
        final FakeAuthRepository auth = FakeAuthRepository();
        await pumpApp(tester, store: store, auth: auth, testLogin: _login);
        await _openLogin(tester);

        // Both accounts say who they are, and no other number can be written.
        expect(find.text('+91 98000 00001'), findsOneWidget);
        expect(find.text('+91 98000 00002'), findsOneWidget);
        expect(find.byType(TextField), findsNothing);

        await tester.tap(
          find.textContaining(isWorker ? 'Worker:' : 'Customer:'),
        );
        await tester.pumpAndSettle();
        expect(auth.sentTo, <String>[
          if (isWorker) '+919800000002' else '+919800000001',
        ]);
        expect(find.text('123456'), findsOneWidget);
        expect(find.textContaining('New code in'), findsNothing);

        await tester.tap(find.text('Confirm code'));
        await tester.pumpAndSettle();
        expect(find.text('Welcome to KaamMitra'), findsOneWidget);
        expect(
          store.values[PreferenceKeys.appMode],
          isWorker ? 'worker' : 'customer',
        );
      },
    );
  }

  testWidgets('closed testing: the other account can still be chosen', (
    tester,
  ) async {
    await pumpApp(tester, store: returning(), testLogin: _login);
    await _openLogin(tester);
    await tester.tap(find.textContaining('Customer:'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Use a different number'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Worker:'), findsOneWidget);
  });
}
