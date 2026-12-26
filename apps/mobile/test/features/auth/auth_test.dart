import 'dart:convert';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kaammitra_mobile/core/config/app_config.dart';
import 'package:kaammitra_mobile/core/errors/app_failure.dart';
import 'package:kaammitra_mobile/core/firebase/firestore_app_config_source.dart';
import 'package:kaammitra_mobile/features/auth/application/login_controller.dart';
import 'package:kaammitra_mobile/features/auth/data/auth_error_mapper.dart';
import 'package:kaammitra_mobile/features/auth/data/models/user_profile_model.dart';
import 'package:kaammitra_mobile/features/auth/domain/entities/indian_phone.dart';
import 'package:kaammitra_mobile/features/auth/domain/entities/user_profile.dart';
import 'package:kaammitra_mobile/features/legal/data/bundled_legal_repository.dart';
import 'package:kaammitra_mobile/features/legal/domain/entities/legal_notice.dart';

Map<String, Object?> _payload(String name) {
  final Map<String, Object?> sample =
      jsonDecode(
            File(
              '../../packages/contracts/samples/$name.json',
            ).readAsStringSync(),
          )
          as Map<String, Object?>;
  return sample['payload']! as Map<String, Object?>;
}

void main() {
  test('phone numbers are accepted the way people write them', () {
    for (final String input in <String>[
      '9800000001',
      '98000 00001',
      '+91 98000-00001',
      '919800000001',
      '09800000001',
      '९८०००००००१',
    ]) {
      expect(IndianPhone.tryParse(input)?.e164, '+919800000001', reason: input);
    }
    for (final String input in <String>[
      '',
      '12345',
      '5800000001',
      '98000000012',
      '+1 9800000001',
    ]) {
      expect(IndianPhone.tryParse(input), isNull, reason: input);
    }
    expect(IndianPhone.format('+919800000001'), '+91 98000 00001');
  });

  test('requests match the shared contract', () {
    expect(
      UserProfileModel.createPayload(
        displayName: 'अनीता गुप्ता',
        languageCode: 'hi',
        activeMode: 'customer',
        privacyVersion: 1,
        termsVersion: 1,
      ),
      _payload('bootstrap_user_request'),
    );
    expect(
      UserProfileModel.consentPayload(
        languageCode: 'hi',
        privacyVersion: 1,
        termsVersion: 1,
      ),
      _payload('record_consent_request'),
    );
  });

  test('a damaged profile is never treated as active or accepted', () {
    final UserProfile profile = UserProfileModel.fromMap(
      'u1',
      <String, Object?>{'acceptedVersions': 'yes'},
    );
    expect(profile.isActive, isFalse);
    expect(profile.hasAccepted(privacy: 1, terms: 1), isFalse);
  });

  test('login errors have clear meanings', () {
    expect(
      mapAuthErrorCode('invalid-verification-code'),
      isA<WrongCodeFailure>(),
    );
    expect(mapAuthErrorCode('session-expired'), isA<CodeExpiredFailure>());
    expect(
      mapAuthErrorCode('too-many-requests'),
      isA<TooManyRequestsFailure>(),
    );
    expect(mapAuthErrorCode('operation-not-allowed'), isA<UnexpectedFailure>());
  });

  test('each new code needs a longer wait', () {
    expect(
      <int>[
        for (int sent = 1; sent <= 6; sent++)
          LoginState(sentCount: sent).resendWait.inSeconds,
      ],
      <int>[30, 60, 120, 240, 300, 300],
    );
  });

  test('versions are compared as numbers', () {
    expect(compareVersions('0.10.0', '0.9.9'), greaterThan(0));
    expect(compareVersions('1.0', '1.0.0'), 0);
    expect(compareVersions('1.0.0', '1.0.1'), lessThan(0));
    expect(const AppConfig(minVersion: 'x').requiresUpdate('0.1.0'), isFalse);
  });

  test('the version in the code equals pubspec.yaml', () {
    final String pubspec = File('pubspec.yaml').readAsStringSync();
    expect(pubspec, contains('\nversion: $appVersion+'));
  });

  test('missing public settings keep the app open', () {
    final AppConfig config = appConfigFromMap(null);
    expect(config.maintenance, isFalse);
    expect(config.privacyVersion, 1);
  });

  test('both legal texts are complete in Hindi and English', () {
    final String source = File(
      BundledLegalRepository.assetPath,
    ).readAsStringSync();
    for (final String id in <String>['privacy', 'terms']) {
      final LegalNotice notice = parseLegalNotice(source, id);
      expect(notice.sections, isNotEmpty);
      for (final LegalSection section in notice.sections) {
        for (final String language in <String>['en', 'hi']) {
          expect(section.title.values[language], isNotEmpty);
          expect(section.body.values[language], isNotEmpty);
        }
      }
    }
  });

  test('reads why staff stopped an account', () {
    final Map<String, Object?> rules =
        jsonDecode(
              File(
                '../../packages/contracts/operation_rules.json',
              ).readAsStringSync(),
            )
            as Map<String, Object?>;
    expect(
      rules['blockReasons'],
      BlockReason.values.map((BlockReason item) => item.code),
    );
    AccountBlock? read(Object? block) => UserProfileModel.fromMap(
      'u1',
      <String, Object?>{'accountStatus': 'suspended', 'block': block},
    ).block;
    final DateTime until = DateTime(2027, 1, 22);
    expect(
      read(<String, Object?>{
        'reasonCode': 'fraud',
        'until': Timestamp.fromDate(until),
      }),
      (reason: BlockReason.fraud, until: until),
    );
    // A reason from a newer portal.
    expect(read(<String, Object?>{'reasonCode': 'new', 'until': null}), (
      reason: BlockReason.other,
      until: null,
    ));
    expect(read(null), isNull);
  });
}
