import 'package:kaammitra_mobile/features/catalogue/domain/entities/service_category.dart';

abstract interface class CatalogueRepository {
  /// Active services in display order. Throws an `AppFailure` on error.
  Future<List<ServiceCategory>> getActiveServices();
}
