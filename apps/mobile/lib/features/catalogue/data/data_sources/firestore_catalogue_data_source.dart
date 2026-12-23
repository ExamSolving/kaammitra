import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:kaammitra_mobile/core/storage/preferences_store.dart';
import 'package:kaammitra_mobile/features/catalogue/data/data_sources/catalogue_data_source.dart';

/// Reads changes made by staff. The server is asked only when the version
/// changed; otherwise the copy on the phone is used, which costs nothing.
class FirestoreCatalogueDataSource implements CatalogueDataSource {
  const FirestoreCatalogueDataSource(this._firestore, this._preferences);

  static const Duration _timeout = Duration(seconds: 10);

  final FirebaseFirestore _firestore;
  final PreferencesStore _preferences;

  static String _versionKey(CatalogueList list) => switch (list) {
    CatalogueList.services => PreferenceKeys.servicesVersion,
    CatalogueList.areas => PreferenceKeys.areasVersion,
  };

  @override
  Future<List<Object?>> fetch(
    CatalogueList list, {
    required int version,
  }) async {
    final Query<Map<String, dynamic>> query = _firestore.collection(
      list.collection,
    );
    final String key = _versionKey(list);

    if (_preferences.getString(key) == '$version') {
      return _records(await query.get(const GetOptions(source: Source.cache)));
    }
    final QuerySnapshot<Map<String, dynamic>> fresh = await query
        .get(const GetOptions(source: Source.server))
        .timeout(_timeout);
    await _preferences.setString(key, '$version');
    return _records(fresh);
  }

  static List<Object?> _records(QuerySnapshot<Map<String, dynamic>> result) =>
      <Object?>[
        for (final QueryDocumentSnapshot<Map<String, dynamic>> document
            in result.docs)
          <String, Object?>{
            ...document.data().map(
              (String key, Object? value) => MapEntry<String, Object?>(
                key,
                value is GeoPoint
                    ? <String, Object?>{
                        'latitude': value.latitude,
                        'longitude': value.longitude,
                      }
                    : value,
              ),
            ),
            'id': document.id,
          },
      ];
}
