import 'package:kaammitra_mobile/core/localization/localized_text.dart';
import 'package:kaammitra_mobile/core/storage/preferences_store.dart';
import 'package:kaammitra_mobile/features/catalogue/data/data_sources/catalogue_data_source.dart';
import 'package:kaammitra_mobile/features/catalogue/domain/entities/service_category.dart';
import 'package:kaammitra_mobile/features/catalogue/domain/repositories/catalogue_repository.dart';

class FakePreferencesStore implements PreferencesStore {
  FakePreferencesStore([Map<String, String>? initial])
    : values = <String, String>{...?initial};

  final Map<String, String> values;

  @override
  String? getString(String key) => values[key];

  @override
  Future<void> setString(String key, String value) async {
    values[key] = value;
  }
}

class FakeCatalogueRepository implements CatalogueRepository {
  FakeCatalogueRepository({this.services = const <ServiceCategory>[]});

  final List<ServiceCategory> services;

  /// When set, the next loads fail with this error.
  Exception? error;

  @override
  Future<List<ServiceCategory>> getActiveServices() async {
    final Exception? failure = error;
    if (failure != null) {
      throw failure;
    }
    return services;
  }
}

class FakeCatalogueDataSource implements CatalogueDataSource {
  FakeCatalogueDataSource(this.records);

  final List<Object?> records;

  @override
  Future<List<Object?>> fetchServices() async => records;
}

const ServiceCategory plumber = ServiceCategory(
  id: 'plumber',
  name: LocalizedText(<String, String>{'en': 'Plumber', 'hi': 'प्लंबर'}),
  iconKey: 'plumber',
  keywords: <String>['nal'],
  sortOrder: 1,
  isActive: true,
);
