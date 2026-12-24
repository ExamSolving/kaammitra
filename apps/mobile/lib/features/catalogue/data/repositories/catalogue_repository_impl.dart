import 'package:kaammitra_mobile/core/errors/app_failure.dart';
import 'package:kaammitra_mobile/core/errors/error_reporter.dart';
import 'package:kaammitra_mobile/features/catalogue/data/data_sources/catalogue_data_source.dart';
import 'package:kaammitra_mobile/features/catalogue/data/models/service_area_model.dart';
import 'package:kaammitra_mobile/features/catalogue/data/models/service_category_model.dart';
import 'package:kaammitra_mobile/features/catalogue/domain/entities/service_area.dart';
import 'package:kaammitra_mobile/features/catalogue/domain/entities/service_category.dart';
import 'package:kaammitra_mobile/features/catalogue/domain/repositories/catalogue_repository.dart';

/// Starts with the lists inside the app and replaces items that staff changed.
class CatalogueRepositoryImpl implements CatalogueRepository {
  const CatalogueRepositoryImpl({
    required CatalogueDataSource bundled,
    required CatalogueDataSource remote,
    required ErrorReporter reporter,
  }) : _bundled = bundled,
       _remote = remote,
       _reporter = reporter;

  final CatalogueDataSource _bundled;
  final CatalogueDataSource _remote;
  final ErrorReporter _reporter;

  @override
  Future<List<ServiceCategory>> getActiveServices({
    required int version,
  }) async {
    final List<ServiceCategory> services = await _load(
      CatalogueList.services,
      version,
      ServiceCategoryModel.fromMap,
    );
    return services
        .where((ServiceCategory service) => service.isActive)
        .toList()
      ..sort(
        (ServiceCategory a, ServiceCategory b) =>
            a.sortOrder.compareTo(b.sortOrder),
      );
  }

  @override
  Future<List<ServiceArea>> getActiveAreas({required int version}) async {
    final List<ServiceArea?> areas = await _load(
      CatalogueList.areas,
      version,
      ServiceAreaModel.fromMap,
    );
    return areas
        .whereType<ServiceArea>()
        .where((ServiceArea area) => area.isActive)
        .toList();
  }

  Future<List<T>> _load<T>(
    CatalogueList list,
    int version,
    T Function(Map<Object?, Object?> record) parse,
  ) async {
    final Map<String, T> items = <String, T>{};
    void add(Object? record) {
      if (record is! Map<Object?, Object?>) {
        throw const FormatException('A record must be an object.');
      }
      final T item = parse(record);
      items[record['id'].toString()] = item;
    }

    try {
      final List<Object?> records = await _bundled.fetch(list, version: 0);
      records.forEach(add);
    } on FormatException catch (error) {
      throw DataFailure('${list.collection}: ${error.message}');
    }

    if (version > 0) {
      try {
        for (final Object? record in await _remote.fetch(
          list,
          version: version,
        )) {
          try {
            add(record);
          } on FormatException catch (error, stack) {
            // One damaged record must not hide the whole list.
            _reporter.record(error, stack, fatal: false);
          }
        }
      } on Object catch (error, stack) {
        // Offline or not allowed: the lists inside the app are good enough.
        _reporter.record(error, stack, fatal: false);
      }
    }
    return items.values.toList();
  }
}
