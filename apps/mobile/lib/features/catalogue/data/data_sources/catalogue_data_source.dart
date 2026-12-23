enum CatalogueList {
  services('services'),
  areas('service_areas');

  const CatalogueList(this.collection);

  final String collection;
}

abstract interface class CatalogueDataSource {
  /// Records with their `id` inside. Map positions are
  /// `{latitude: ..., longitude: ...}`.
  Future<List<Object?>> fetch(CatalogueList list, {required int version});
}
