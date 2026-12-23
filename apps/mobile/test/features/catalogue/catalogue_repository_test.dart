import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kaammitra_mobile/core/errors/app_failure.dart';
import 'package:kaammitra_mobile/features/catalogue/data/repositories/catalogue_repository_impl.dart';
import 'package:kaammitra_mobile/features/catalogue/domain/entities/service_category.dart';

import '../../helpers/fakes.dart';

void main() {
  Map<String, Object?> record(String id, int order, {bool active = true}) =>
      <String, Object?>{
        'id': id,
        'name': <String, Object?>{'en': id},
        'sortOrder': order,
        'isActive': active,
      };

  test('returns only active services in display order', () async {
    final CatalogueRepositoryImpl repository = CatalogueRepositoryImpl(
      FakeCatalogueDataSource(<Object?>[
        record('b', 2),
        record('hidden', 0, active: false),
        record('a', 1),
      ]),
    );
    final List<ServiceCategory> services = await repository.getActiveServices();
    expect(services.map((ServiceCategory s) => s.id), <String>['a', 'b']);
  });

  test('damaged records become a DataFailure', () async {
    final CatalogueRepositoryImpl repository = CatalogueRepositoryImpl(
      FakeCatalogueDataSource(<Object?>[
        <String, Object?>{'id': ''},
      ]),
    );
    await expectLater(
      repository.getActiveServices(),
      throwsA(isA<DataFailure>()),
    );
  });

  test('the bundled starter catalogue is complete', () async {
    final Object? json = jsonDecode(
      File('assets/seed/services.json').readAsStringSync(),
    );
    final List<ServiceCategory> services = await CatalogueRepositoryImpl(
      FakeCatalogueDataSource(json as List<Object?>),
    ).getActiveServices();

    expect(services, hasLength(5));
    for (final ServiceCategory service in services) {
      expect(service.name.values.keys, containsAll(<String>['en', 'hi']));
    }
  });
}
