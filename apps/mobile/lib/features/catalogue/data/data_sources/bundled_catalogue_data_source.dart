import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:kaammitra_mobile/features/catalogue/data/data_sources/catalogue_data_source.dart';

/// Reads the starter catalogue inside the app. Module M04 adds a Firestore
/// source; nothing outside the data layer changes.
class BundledCatalogueDataSource implements CatalogueDataSource {
  const BundledCatalogueDataSource(this._bundle);

  static const String assetPath = 'assets/seed/services.json';

  final AssetBundle _bundle;

  @override
  Future<List<Object?>> fetchServices() async {
    final Object? decoded = jsonDecode(await _bundle.loadString(assetPath));
    if (decoded is! List<Object?>) {
      throw const FormatException('The service catalogue must be a list.');
    }
    return decoded;
  }
}
