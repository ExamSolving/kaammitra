import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kaammitra_mobile/core/config/app_config.dart';
import 'package:kaammitra_mobile/features/catalogue/domain/entities/service_area.dart';
import 'package:kaammitra_mobile/features/catalogue/domain/entities/service_category.dart';
import 'package:kaammitra_mobile/features/catalogue/domain/repositories/catalogue_repository.dart';

final catalogueRepositoryProvider = Provider<CatalogueRepository>(
  (ref) => throw StateError('catalogueRepositoryProvider is set in bootstrap.'),
);

/// Changes only when staff publish a change, so the lists load again then.
final _catalogueVersionProvider = Provider<int>(
  (ref) => ref.watch(
    appConfigProvider.select((AppConfig config) => config.catalogueVersion),
  ),
);

/// Kept for the whole session because the catalogue rarely changes.
final activeServicesProvider = FutureProvider<List<ServiceCategory>>(
  (ref) => ref
      .watch(catalogueRepositoryProvider)
      .getActiveServices(version: ref.watch(_catalogueVersionProvider)),
);

final activeAreasProvider = FutureProvider<List<ServiceArea>>(
  (ref) => ref
      .watch(catalogueRepositoryProvider)
      .getActiveAreas(version: ref.watch(_catalogueVersionProvider)),
);

/// Null while loading and when the place is no longer served.
final areaByIdProvider = Provider.autoDispose.family<ServiceArea?, String>((
  ref,
  String id,
) {
  final List<ServiceArea> areas =
      ref.watch(activeAreasProvider).value ?? const <ServiceArea>[];
  for (final ServiceArea area in areas) {
    if (area.id == id) {
      return area;
    }
  }
  return null;
});
