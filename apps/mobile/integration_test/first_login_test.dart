import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:kaammitra_mobile/bootstrap.dart';
import 'package:material_ui/material_ui.dart';

/// Runs the real app on a phone against the local backend. Start it with
/// `bash scripts/test_app.sh`, which prepares both.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('a new customer chooses an area, signs in and gets a profile', (
    tester,
  ) async {
    // The app reports errors itself; the test wants its own way back.
    final FlutterExceptionHandler? reportToTest = FlutterError.onError;
    await bootstrap();
    FlutterError.onError = reportToTest;

    await _tap(tester, find.text('English'));
    await _tap(tester, find.text('Continue'));
    await _waitFor(tester, find.text('What work do you need done?'));

    await _tap(tester, find.text('Choose your area'));
    await _waitFor(tester, find.byType(TextField));
    await tester.enterText(find.byType(TextField).last, 'subhash');
    await _tap(tester, find.text('Padrauna town'));
    await _waitFor(tester, find.text('Your area'));

    await _tap(tester, find.text('Profile'));
    await _tap(tester, find.text('Sign in'));
    // A new number each time, so the account never exists already.
    final int seconds = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    final String number =
        '9${(seconds % 1000000000).toString().padLeft(9, '0')}';
    await _waitFor(tester, find.text('Send code'));
    await tester.enterText(find.byType(TextField).last, number);
    await _tap(tester, find.text('Send code'));
    await _waitFor(tester, find.text('Enter the code'));
    await tester.enterText(
      find.byType(TextField).last,
      await _codeFor('+91$number'),
    );

    await _waitFor(tester, find.text('Welcome to KaamMitra'));
    await tester.enterText(find.byType(TextField).last, 'Anita Test');
    await _tap(tester, find.text('I am 18 years old or older'));
    await _tap(
      tester,
      find.text('I have read and agree to the privacy notice and terms'),
    );
    await _tap(tester, find.text('Continue'));
    await _waitFor(tester, find.text('Anita Test'));
    await _waitFor(tester, find.text('Switch to worker mode'));
  });
}

/// The app talks to a real database here, so a fixed waiting time would be
/// either too short or too long.
Future<void> _waitFor(WidgetTester tester, Finder finder) async {
  final DateTime end = DateTime.now().add(const Duration(seconds: 40));
  while (finder.evaluate().isEmpty) {
    if (DateTime.now().isAfter(end)) {
      fail('This did not appear within 40 seconds: $finder');
    }
    await tester.pump(const Duration(milliseconds: 200));
  }
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await _waitFor(tester, finder);
  await tester.ensureVisible(finder.last);
  await tester.pump(const Duration(milliseconds: 500));
  await tester.tap(finder.last);
  await tester.pump(const Duration(milliseconds: 500));
}

/// The local login never sends an SMS. It shows its codes at this address.
Future<String> _codeFor(String phone) async {
  final HttpClient client = HttpClient();
  try {
    final HttpClientRequest request = await client.getUrl(
      Uri.parse(
        'http://127.0.0.1:9099/emulator/v1/projects/kaammitra-c4b5f'
        '/verificationCodes',
      ),
    );
    final HttpClientResponse response = await request.close();
    final Object? body = jsonDecode(
      await response.transform(utf8.decoder).join(),
    );
    final Object? codes = body is Map<String, Object?>
        ? body['verificationCodes']
        : null;
    if (codes is List<Object?>) {
      for (final Object? item in codes.reversed) {
        if (item is Map<String, Object?> && item['phoneNumber'] == phone) {
          return item['code'].toString();
        }
      }
    }
    fail('The local login shows no code for $phone.');
  } finally {
    client.close();
  }
}
