import 'dart:convert';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kaammitra_mobile/core/config/plan_settings.dart';
import 'package:kaammitra_mobile/core/firebase/firestore_app_config_source.dart';
import 'package:kaammitra_mobile/core/localization/localized_text.dart';
import 'package:kaammitra_mobile/core/services/checkout_service.dart';
import 'package:kaammitra_mobile/features/worker_plan/data/repositories/firestore_plan_repository.dart';
import 'package:kaammitra_mobile/features/worker_plan/domain/entities/entitlement.dart';
import 'package:kaammitra_mobile/features/worker_plan/domain/entities/plan_rights.dart';
import 'package:kaammitra_mobile/features/worker_profile/data/models/worker_payloads.dart';

Object? _contract(String name) =>
    jsonDecode(File('../../packages/contracts/$name.json').readAsStringSync());

void main() {
  test('starting limits are the same as in the backend', () {
    final Map<String, Object?> rules =
        _contract('plan_rules')! as Map<String, Object?>;
    expect(PlanLimits.fromMap(rules['pilotLimits']), PlanLimits.pilot);
    expect(PlanLimits.fromMap(rules['freeLimits']), PlanLimits.free);
    final PlanLimits? largest = PlanLimits.fromMap(<String, Object?>{
      for (final String field in <String>[
        'services',
        'portfolio',
        'radiusKm',
        'rankBoost',
      ])
        field: 1000,
    });
    expect(largest, PlanLimits.fromMap(rules['maxLimits']));
  });

  for (final Object? item in _contract('plan_rights')! as List<Object?>) {
    final Map<String, Object?> example = item! as Map<String, Object?>;
    test('rights: ${example['name']}', () {
      Timestamp? time(Object? value) =>
          value is String ? Timestamp.fromDate(DateTime.parse(value)) : null;
      final Map<String, Object?>? plans =
          example['plans'] as Map<String, Object?>?;
      final Map<String, Object?>? plan =
          example['entitlement'] as Map<String, Object?>?;
      final Map<String, Object?> expected =
          example['expected']! as Map<String, Object?>;

      final PlanRights rights = PlanRights.at(
        DateTime.parse(example['now']! as String),
        settings: appConfigFromMap(<String, Object?>{
          'plans': plans == null
              ? null
              : <String, Object?>{
                  ...plans,
                  'startedAt': time(plans['startedAt']),
                  'trialUntil': time(plans['trialUntil']),
                },
        }).plans,
        workerCreatedAt: time(example['workerCreatedAt'])?.toDate(),
        entitlement: entitlementFromMap(
          plan == null
              ? null
              : <String, Object?>{
                  ...plan,
                  'validUntil': time(plan['validUntil']),
                  'graceUntil': time(plan['graceUntil']),
                },
        ),
      );
      expect(rights.state.name, expected['state']);
      expect(rights.limits, PlanLimits.fromMap(expected['limits']));
      expect(rights.until?.toUtc(), time(expected['until'])?.toDate().toUtc());
    });
  }

  test('requests are what the backend expects', () {
    Object? sample(String name) =>
        (_contract('samples/${name}_request')!
            as Map<String, Object?>)['payload'];
    expect(
      PlanPayloads.order('starter_30_v1'),
      sample('create_purchase_order'),
    );
    expect(
      PlanPayloads.finish('Yq3vX0aBcDeFgHiJkLmN', null),
      sample('check_open_payment'),
    );
    expect(
      PlanPayloads.finish(
        'Yq3vX0aBcDeFgHiJkLmN',
        CheckoutProof(paymentId: 'pay_29QQoUBi66xm2f', signature: 'a' * 64),
      ),
      sample('confirm_payment'),
    );
    expect(WorkerPayloads.plan('starter'), sample('save_worker_plan'));
  });

  test('damaged plans are left out of the offer', () {
    final Map<String, Object?> good = <String, Object?>{
      'id': 'professional_30_v1',
      'tier': 'professional',
      'name': <String, Object?>{'en': 'Professional'},
      'durationDays': 30,
      'pricePaise': 19900,
      'limits': <String, Object?>{
        'services': 30,
        'portfolio': 30,
        'radiusKm': 500,
        'rankBoost': 8,
      },
    };
    final List<PlanOffer> offers = PlanOffer.listFrom(<Object?>[
      good,
      <String, Object?>{...good, 'limits': null},
      <String, Object?>{...good, 'pricePaise': '199'},
      'x',
    ]);
    expect(offers, hasLength(1));
    expect(offers.single.limits.hasAnyServices, isTrue);
    expect(offers.single.limits.hasAnyDistance, isTrue);
    expect(PlanOffer.listFrom(null), isEmpty);
  });

  test('a damaged plan is no plan', () {
    expect(entitlementFromMap(null), isNull);
    expect(
      entitlementFromMap(<String, Object?>{
        'limits': <String, Object?>{'services': 99},
        'validUntil': Timestamp.now(),
        'graceUntil': Timestamp.now(),
      }),
      isNull,
    );
    final Entitlement? plan = entitlementFromMap(<String, Object?>{
      'name': <String, Object?>{'en': 'Starter'},
      'limits': <String, Object?>{
        'services': 2,
        'portfolio': 8,
        'radiusKm': 10,
        'rankBoost': 4,
      },
      'validUntil': Timestamp.now(),
      'graceUntil': Timestamp.now(),
    });
    expect(plan?.name, const LocalizedText(<String, String>{'en': 'Starter'}));
    expect(plan?.limits.photos, 8);
  });
}
