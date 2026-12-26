import 'dart:convert';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kaammitra_mobile/core/services/device_link_opener.dart';
import 'package:kaammitra_mobile/core/utils/geo.dart';
import 'package:kaammitra_mobile/core/utils/rating_totals.dart';
import 'package:kaammitra_mobile/features/discovery/data/models/listed_worker_model.dart';
import 'package:kaammitra_mobile/features/discovery/data/repositories/firestore_discovery_repository.dart';
import 'package:kaammitra_mobile/features/discovery/domain/entities/listed_worker.dart';
import 'package:kaammitra_mobile/features/discovery/domain/entities/worker_details.dart';
import 'package:kaammitra_mobile/features/discovery/domain/entities/worker_order.dart';

import '../../helpers/fakes.dart';

Map<String, Object?> _sample(String name) =>
    jsonDecode(
          File(
            '../../packages/contracts/samples/$name.json',
          ).readAsStringSync(),
        )
        as Map<String, Object?>;

void main() {
  final DateTime now = DateTime(2027, 1, 15, 12);

  List<String> arrange(
    List<ListedWorker> workers, {
    WorkerSort sort = WorkerSort.recommended,
    WorkerFilter filter = const WorkerFilter(),
  }) => <String>[
    for (final ListedWorker worker in arrangeWorkers(
      workers,
      sort: sort,
      filter: filter,
      place: const GeoPosition(26.9008, 83.9738),
      now: now,
    ))
      worker.id,
  ];

  test('the contact request and answer fit the agreed samples', () {
    expect(
      FirestoreDiscoveryRepository.contactPayload(
        'w_ramesh',
        ContactChannel.call,
      ),
      _sample('get_worker_contact_request')['payload'],
    );
    final WorkerContact? contact = ListedWorkerModel.contactFromMap(
      _sample('get_worker_contact_response'),
    );
    expect(contact?.phone, '+919800000002');
    expect(contact?.whatsappPhone, isNull);
  });

  test('a record is read, and damaged values do not break it', () {
    final ListedWorker worker = ListedWorkerModel.fromMap(
      'w1',
      <String, Object?>{
        'displayName': 'Ramesh',
        'serviceIds': <Object?>['plumber', 7],
        'centroid': const GeoPoint(26.9, 83.9),
        'homeAreaName': <String, Object?>{'en': 'Padrauna'},
        'workingHours': <String, Object?>{
          'mon': <Object?>['09:00', '19:00'],
          'tue': 'always',
          'sun': <Object?>['10:00', '14:30'],
        },
        'badges': <Object?>['verified'],
        'ratingAvg': 4,
        'ratingCount': 2,
        'ratingBreakdown': <String, Object?>{'3': 1, '5': 1, '4': 'x'},
        'startingPricePaise': 'cheap',
      },
    );
    expect(worker.serviceIds, <String>['plumber']);
    expect(worker.position, const GeoPosition(26.9, 83.9));
    expect(worker.hours, <int, OpenHours>{
      1: (from: 540, to: 1140),
      7: (from: 600, to: 870),
    });
    expect(worker.isVerified, isTrue);
    expect(worker.rating.average, 4);
    expect(worker.rating.count, 2);
    expect(worker.rating.byStars, <int, int>{1: 0, 2: 0, 3: 1, 4: 0, 5: 1});
    expect(worker.startingPricePaise, isNull);
    expect(worker.hasWhatsapp, isFalse);
  });

  test('unknown prices, distances and ratings come last', () {
    const List<ListedWorker> workers = <ListedWorker>[
      ListedWorker(id: 'none', displayName: 'A'),
      sunil,
      ramesh,
      ListedWorker(
        id: 'rated',
        displayName: 'B',
        rating: RatingTotals(average: 4.5, count: 3),
        startingPricePaise: 9000,
      ),
    ];
    expect(arrange(workers), <String>['none', 'sunil', 'ramesh', 'rated']);
    expect(arrange(workers, sort: WorkerSort.price), <String>[
      'rated',
      'ramesh',
      'none',
      'sunil',
    ]);
    expect(arrange(workers, sort: WorkerSort.nearest), <String>[
      'ramesh',
      'sunil',
      'none',
      'rated',
    ]);
    expect(arrange(workers, sort: WorkerSort.rating).first, 'rated');
    expect(
      arrange(workers, filter: const WorkerFilter(isWellRated: true)),
      <String>['rated'],
    );
    expect(
      arrange(workers, filter: const WorkerFilter(isExperienced: true)),
      <String>['ramesh'],
    );
    expect(
      arrange(workers, filter: const WorkerFilter(isAvailable: true)),
      isNot(contains('sunil')),
    );
  });

  test('a break ends by itself', () {
    ListedWorker away(DateTime? from) => ListedWorker(
      id: 'w',
      displayName: 'W',
      availability: WorkerAvailability.off,
      availableFrom: from,
    );
    expect(
      away(DateTime(2027, 1, 14)).availabilityAt(now),
      WorkerAvailability.available,
    );
    expect(
      away(DateTime(2027, 1, 16)).availabilityAt(now),
      WorkerAvailability.off,
    );
    expect(away(null).availabilityAt(now), WorkerAvailability.off);
  });

  test('the WhatsApp link keeps spaces and Hindi letters', () {
    final Uri link = DeviceLinkOpener.whatsappLink(
      '+919800000003',
      'नमस्ते, fan & motor',
    );
    expect(link.toString(), startsWith('https://wa.me/919800000003?text='));
    expect(link.toString(), isNot(contains('+')));
    expect(link.queryParameters['text'], 'नमस्ते, fan & motor');
  });
}
