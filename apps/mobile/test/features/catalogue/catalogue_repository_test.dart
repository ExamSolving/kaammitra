import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kaammitra_mobile/core/errors/app_failure.dart';
import 'package:kaammitra_mobile/core/utils/geo.dart';
import 'package:kaammitra_mobile/core/utils/text_search.dart';
import 'package:kaammitra_mobile/features/catalogue/data/data_sources/bundled_catalogue_data_source.dart';
import 'package:kaammitra_mobile/features/catalogue/data/data_sources/catalogue_data_source.dart';
import 'package:kaammitra_mobile/features/catalogue/data/repositories/catalogue_repository_impl.dart';
import 'package:kaammitra_mobile/features/catalogue/domain/entities/service_area.dart';
import 'package:kaammitra_mobile/features/catalogue/domain/entities/service_category.dart';

import '../../helpers/fakes.dart';

Map<String, Object?> _service(
  String id,
  int order, {
  bool active = true,
  String? name,
}) => <String, Object?>{
  'id': id,
  'name': <String, Object?>{'en': name ?? id},
  'sortOrder': order,
  'isActive': active,
};

List<Object?> _shipped(CatalogueList list) =>
    jsonDecode(
          File(BundledCatalogueDataSource.assetPath(list)).readAsStringSync(),
        )
        as List<Object?>;

void main() {
  late FakeErrorReporter reporter;
  setUp(() => reporter = FakeErrorReporter());

  CatalogueRepositoryImpl repository(
    List<Object?> bundled, [
    FakeCatalogueDataSource? remote,
  ]) => CatalogueRepositoryImpl(
    bundled: FakeCatalogueDataSource(bundled),
    remote: remote ?? FakeCatalogueDataSource(<Object?>[]),
    reporter: reporter,
  );

  Future<List<String>> names(CatalogueRepositoryImpl repository) async =>
      <String>[
        for (final ServiceCategory service
            in await repository.getActiveServices(version: 1))
          service.name.resolve('en'),
      ];

  test('changes by staff replace, add and hide items', () async {
    final CatalogueRepositoryImpl catalogue = repository(
      <Object?>[_service('a', 1), _service('b', 2), _service('c', 3)],
      FakeCatalogueDataSource(<Object?>[
        _service('b', 0, name: 'new b'),
        _service('c', 3, active: false),
        _service('d', 4),
      ]),
    );
    expect(await names(catalogue), <String>['new b', 'a', 'd']);
  });

  test('without published changes the server is never asked', () async {
    final FakeCatalogueDataSource remote = FakeCatalogueDataSource(<Object?>[]);
    await repository(<Object?>[_service('a', 1)], remote).getActiveServices(
      version: 0,
    );
    expect(remote.calls, 0);
  });

  test('offline, the lists inside the app are used', () async {
    final CatalogueRepositoryImpl catalogue = repository(
      <Object?>[_service('a', 1)],
      FakeCatalogueDataSource(
        <Object?>[],
        error: const OfflineFailure('test'),
      ),
    );
    expect(await names(catalogue), <String>['a']);
    expect(reporter.errors, hasLength(1));
  });

  test('one damaged record does not hide the others', () async {
    final CatalogueRepositoryImpl catalogue = repository(
      <Object?>[_service('a', 1)],
      FakeCatalogueDataSource(<Object?>[
        <String, Object?>{'id': 'x'},
        _service('b', 2),
      ]),
    );
    expect(await names(catalogue), <String>['a', 'b']);
  });

  test('a damaged list inside the app is a DataFailure', () async {
    await expectLater(
      repository(<Object?>[
        <String, Object?>{'id': ''},
      ]).getActiveServices(version: 0),
      throwsA(isA<DataFailure>()),
    );
  });

  test('the lists inside the app are complete in both languages', () async {
    final List<ServiceCategory> services = await repository(
      _shipped(CatalogueList.services),
    ).getActiveServices(version: 0);
    final List<ServiceArea> areas = await repository(
      _shipped(CatalogueList.areas),
    ).getActiveAreas(version: 0);

    expect(services, hasLength(5));
    expect(areas, isNotEmpty);
    for (final ServiceCategory service in services) {
      expect(service.name.values.keys, containsAll(<String>['en', 'hi']));
    }
    for (final ServiceArea area in areas) {
      expect(area.name.values.keys, containsAll(<String>['en', 'hi']));
    }
  });

  group('search', () {
    late List<ServiceCategory> services;
    setUp(() async {
      services = await repository(
        _shipped(CatalogueList.services),
      ).getActiveServices(version: 0);
    });

    String? first(String query) => searchItems(
      query,
      services,
      (ServiceCategory service) => <String>[
        ...service.name.values.values,
        ...service.keywords,
      ],
    ).firstOrNull?.id;

    test('understands Hindi, English, local words and small mistakes', () {
      const Map<String, String> expected = <String, String>{
        'Electrician': 'electrician',
        'elecrician': 'electrician',
        'bijli': 'electrician',
        'पंखा': 'electrician',
        'plumbar': 'plumber',
        'नल': 'plumber',
        'FRIDGE': 'appliance_repair',
        'फ़्रिज': 'appliance_repair',
        'puncture': 'two_wheeler_mechanic',
        'putai': 'mason_painter',
      };
      for (final MapEntry<String, String> entry in expected.entries) {
        expect(first(entry.key), entry.value, reason: entry.key);
      }
      expect(first('astronaut'), isNull);
    });
  });

  test('the nearest place is chosen, but only if it is really near', () {
    const List<ServiceArea> areas = <ServiceArea>[ramkola, padrauna];
    expect(nearestArea(const GeoPosition(26.91, 83.98), areas), padrauna);
    // Gorakhpur, about 60 km away.
    expect(nearestArea(const GeoPosition(26.76, 83.37), areas), isNull);
  });

  test('distances are correct', () {
    final double km = padrauna.centroid.distanceKmTo(ramkola.centroid);
    expect(km, closeTo(13.3, 0.2));
  });
}
