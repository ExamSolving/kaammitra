import 'package:kaammitra_mobile/core/errors/app_failure.dart';
import 'package:kaammitra_mobile/features/catalogue/data/data_sources/catalogue_data_source.dart';
import 'package:kaammitra_mobile/features/catalogue/data/models/service_category_model.dart';
import 'package:kaammitra_mobile/features/catalogue/domain/entities/service_category.dart';
import 'package:kaammitra_mobile/features/catalogue/domain/repositories/catalogue_repository.dart';

class CatalogueRepositoryImpl implements CatalogueRepository {
  const CatalogueRepositoryImpl(this._dataSource);

  final CatalogueDataSource _dataSource;

  @override
  Future<List<ServiceCategory>> getActiveServices() async {
    try {
      final List<Object?> records = await _dataSource.fetchServices();
      return records
          .map(ServiceCategoryModel.fromMap)
          .where((ServiceCategory service) => service.isActive)
          .toList()
        ..sort(
          (ServiceCategory a, ServiceCategory b) =>
              a.sortOrder.compareTo(b.sortOrder),
        );
    } on FormatException catch (error) {
      throw DataFailure('Service catalogue: ${error.message}');
    }
  }
}
