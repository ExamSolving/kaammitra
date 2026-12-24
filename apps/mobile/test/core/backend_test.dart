import 'dart:convert';
import 'dart:io';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:kaammitra_mobile/core/errors/app_failure.dart';
import 'package:kaammitra_mobile/core/errors/failure_messages.dart';
import 'package:kaammitra_mobile/core/firebase/backend_client.dart';
import 'package:kaammitra_mobile/core/firebase/backend_error_mapper.dart';
import 'package:kaammitra_mobile/l10n/generated/app_localizations.dart';

Map<String, Object?> _contract(String name) =>
    jsonDecode(File('../../packages/contracts/$name').readAsStringSync())
        as Map<String, Object?>;

void main() {
  test('every backend error code has its own meaning in the app', () {
    for (final MapEntry<String, Object?> entry in _contract(
      'error_codes.json',
    ).entries) {
      final AppFailure failure = mapBackendError(
        status: entry.value! as String,
        details: <Object?, Object?>{'code': entry.key},
      );
      expect(
        failure is UnexpectedFailure,
        entry.key == 'unexpected',
        reason: entry.key,
      );
    }
  });

  test('every failure has a different sentence in both languages', () {
    const List<AppFailure> failures = <AppFailure>[
      OfflineFailure(''),
      PermissionFailure(''),
      DataFailure(''),
      SignInRequiredFailure(''),
      UnverifiedAppFailure(''),
      ProfileRequiredFailure(''),
      AccountBlockedFailure(''),
      InvalidInputFailure('', <String>[]),
      TooManyRequestsFailure('', null),
      ConflictFailure(''),
      InvalidPhoneFailure(''),
      WrongCodeFailure(''),
      CodeExpiredFailure(''),
      LocationDeniedFailure(''),
      LocationUnavailableFailure(''),
      LocationInexactFailure(''),
      UnexpectedFailure(''),
    ];
    for (final Locale locale in AppLocalizations.supportedLocales) {
      final AppLocalizations l10n = lookupAppLocalizations(locale);
      final Set<String> messages = <String>{
        for (final AppFailure failure in failures)
          failureMessage(l10n, failure),
      };
      expect(messages, hasLength(failures.length));
    }
  });

  test('details of a refusal are kept', () {
    final AppFailure input = mapBackendError(
      status: 'invalid-argument',
      details: <Object?, Object?>{
        'code': 'invalid-input',
        'fields': <Object?>['name', 5],
      },
    );
    expect((input as InvalidInputFailure).fields, <String>['name']);

    final AppFailure limit = mapBackendError(
      status: 'resource-exhausted',
      details: <Object?, Object?>{
        'code': 'too-many-requests',
        'retryAfterSeconds': 90,
      },
    );
    expect(
      (limit as TooManyRequestsFailure).retryAfter,
      const Duration(seconds: 90),
    );
  });

  test('a call that did not get through is shown as offline', () {
    expect(mapBackendError(status: 'unavailable'), isA<OfflineFailure>());
    expect(mapBackendError(status: 'internal'), isA<OfflineFailure>());
    expect(mapBackendError(status: 'aborted'), isA<UnexpectedFailure>());
  });

  test('requests have the agreed shape and a safe ID', () {
    final Map<String, Object?> sample = _contract(
      'samples/core_check_request.json',
    );
    expect(
      buildEnvelope(<String, Object?>{
        'message': 'Namaste',
      }, sample['requestId']! as String),
      sample,
    );

    final Set<String> ids = <String>{
      for (int i = 0; i < 100; i++) newRequestId(),
    };
    expect(ids, hasLength(100));
    // The same rule as in functions/src/core/secure_call.ts.
    expect(ids.every(RegExp(r'^[A-Za-z0-9-]{16,64}$').hasMatch), isTrue);
  });
}
