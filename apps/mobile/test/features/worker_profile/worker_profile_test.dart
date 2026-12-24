import 'dart:convert';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kaammitra_mobile/core/services/photo_picker.dart';
import 'package:kaammitra_mobile/features/catalogue/domain/entities/service_area.dart';
import 'package:kaammitra_mobile/features/worker_profile/application/worker_providers.dart';
import 'package:kaammitra_mobile/features/worker_profile/data/models/worker_payloads.dart';
import 'package:kaammitra_mobile/features/worker_profile/data/models/worker_profile_model.dart';
import 'package:kaammitra_mobile/features/worker_profile/domain/entities/worker_limits.dart';
import 'package:kaammitra_mobile/features/worker_profile/domain/entities/worker_profile.dart';
import 'package:kaammitra_mobile/features/worker_profile/domain/entities/working_hours.dart';

import '../../helpers/fakes.dart';

Map<String, Object?> _contract(String path) =>
    jsonDecode(File('../../packages/contracts/$path.json').readAsStringSync())
        as Map<String, Object?>;

Object? _payload(String name) =>
    _contract('samples/${name}_request')['payload'];

void main() {
  test('requests look exactly like the agreed samples', () {
    expect(
      WorkerPayloads.basics(
        displayName: 'रमेश कुमार',
        languages: <SpokenLanguage>[SpokenLanguage.hi, SpokenLanguage.bho],
        whatsappPhone: '+919800000002',
      ),
      _payload('save_worker_basics'),
    );
    expect(
      WorkerPayloads.services(<String>['electrician', 'appliance_repair']),
      _payload('save_worker_services'),
    );
    expect(
      WorkerPayloads.work(
        experienceYears: 12,
        visitChargePaise: 10000,
        startingPricePaise: null,
        about: 'House wiring, fan and motor repair.',
      ),
      _payload('save_worker_work'),
    );
    expect(
      WorkerPayloads.area(
        areaId: 'up_kushinagar_padrauna_padrauna_town',
        radiusKm: 5,
      ),
      _payload('save_worker_area'),
    );
    expect(
      WorkerPayloads.availability(
        Availability.off,
        availableFrom: DateTime(2027, 1, 20),
      ),
      _payload('set_worker_off'),
    );
    expect(
      WorkerPayloads.submit(languageCode: 'hi'),
      _payload('submit_worker_profile'),
    );
  });

  test('limits are the same as in the backend', () {
    expect(_contract('worker_limits'), <String, Object?>{
      'services': WorkerLimits.services,
      'radiusKm': WorkerLimits.radiusKm,
      'photos': WorkerLimits.photos,
    });
  });

  test('working hours survive saving and loading', () {
    const WorkingHours hours = WorkingHours(
      days: <Weekday>{Weekday.mon, Weekday.sun},
      from: 7 * 60 + 30,
      to: 18 * 60,
    );
    final Map<String, Object?> data = WorkerProfileModel.hoursToMap(hours);
    expect(data, <String, Object?>{
      'mon': <String>['07:30', '18:00'],
      'sun': <String>['07:30', '18:00'],
    });
    final WorkingHours loaded = WorkerProfileModel.fromMap(
      'w1',
      <String, Object?>{'workingHours': data},
    ).workingHours;
    expect(loaded.days, hours.days);
    expect((loaded.from, loaded.to), (hours.from, hours.to));
  });

  test('a profile is read, and damaged values do not break it', () {
    final WorkerProfile profile = WorkerProfileModel.fromMap(
      'w1',
      <String, Object?>{
        'displayName': 'Ramesh',
        'serviceIds': <Object?>['plumber', 7],
        'languages': <Object?>['hi', 'klingon'],
        'verificationStatus': 'changes_requested',
        'accountStatus': 'paused',
        'availability': 'off',
        'availableFrom': Timestamp.fromDate(DateTime(2027, 1, 20)),
        'workingHours': 'always',
      },
    );
    expect(profile.serviceIds, <String>['plumber']);
    expect(profile.languages, <SpokenLanguage>[SpokenLanguage.hi]);
    expect(profile.verification, Verification.changesRequested);
    expect(profile.isPaused, isTrue);
    expect(profile.isBlocked, isFalse);
    expect(profile.availableFrom, DateTime(2027, 1, 20));
    expect(profile.workingHours.isValid, isTrue);
  });

  test('phone numbers and links are found in any spelling', () {
    for (final String text in <String>[
      'Call 9800000001',
      '98000-00001',
      '९८००० ०००१',
      'www.shop',
      'ramesh@upi',
    ]) {
      expect(hasContactDetails(text), isTrue, reason: text);
    }
    for (final String text in <String>[
      '12 years, 24x7, 500+ houses',
      'घर की वायरिंग',
      '',
    ]) {
      expect(hasContactDetails(text), isFalse, reason: text);
    }
  });

  test('the places within the radius are listed, nearest first', () {
    const List<ServiceArea> areas = <ServiceArea>[ramkola, padrauna];
    expect(coveredAreas(padrauna, 5, areas), <ServiceArea>[padrauna]);
    expect(coveredAreas(padrauna, 14, areas), <ServiceArea>[padrauna, ramkola]);
  });

  test('photo addresses point to the live project or to the emulator', () {
    const String path = 'workers/w1/profile/a.jpg';
    expect(
      storagePhotoUrl(path, bucket: 'b.app'),
      'https://firebasestorage.googleapis.com/v0/b/b.app/o/'
      'workers%2Fw1%2Fprofile%2Fa.jpg?alt=media',
    );
    expect(
      storagePhotoUrl(path, bucket: 'b.app', host: '10.0.2.2'),
      startsWith('http://10.0.2.2:9199/v0/b/b.app/o/'),
    );
  });
}
