import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kaammitra_mobile/features/catalogue/domain/entities/service_category.dart';
import 'package:kaammitra_mobile/features/catalogue/domain/repositories/catalogue_repository.dart';

final catalogueRepositoryProvider = Provider<CatalogueRepository>(
  (ref) => throw StateError('catalogueRepositoryProvider is set in bootstrap.'),
);

/// Kept for the whole session because the catalogue rarely changes.
final activeServicesProvider = FutureProvider<List<ServiceCategory>>(
  (ref) => ref.watch(catalogueRepositoryProvider).getActiveServices(),
);
