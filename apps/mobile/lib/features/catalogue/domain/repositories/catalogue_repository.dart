import 'package:kaammitra_mobile/features/catalogue/domain/entities/service_area.dart';
import 'package:kaammitra_mobile/features/catalogue/domain/entities/service_category.dart';

/// Services and places. [version] comes from the public settings: 0 means that
/// only the lists inside the app exist. Methods throw an `AppFailure` only when
/// those lists are damaged, never because the phone is offline.
abstract interface class CatalogueRepository {
  /// Active services in display order.
  Future<List<ServiceCategory>> getActiveServices({required int version});

  /// Active localities, in the order of the list.
  Future<List<ServiceArea>> getActiveAreas({required int version});
}
