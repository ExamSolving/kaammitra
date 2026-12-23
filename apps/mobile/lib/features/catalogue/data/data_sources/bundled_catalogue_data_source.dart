import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:kaammitra_mobile/features/catalogue/data/data_sources/catalogue_data_source.dart';

/// Reads the lists inside the app. They make the first start quick and work
/// without internet.
class BundledCatalogueDataSource implements CatalogueDataSource {
  const BundledCatalogueDataSource(this._bundle);

  final AssetBundle _bundle;

  static String assetPath(CatalogueList list) =>
      'assets/seed/${list.collection}.json';

  @override
  Future<List<Object?>> fetch(
    CatalogueList list, {
    required int version,
  }) async {
    final Object? decoded = jsonDecode(
      await _bundle.loadString(assetPath(list)),
    );
    if (decoded is! List<Object?>) {
      throw const FormatException('The catalogue must be a list.');
    }
    return decoded;
  }
}
