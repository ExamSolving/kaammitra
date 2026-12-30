import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:kaammitra_mobile/core/config/app_config.dart';
import 'package:kaammitra_mobile/core/config/plan_settings.dart';
import 'package:kaammitra_mobile/core/localization/localized_text.dart';

class FirestoreAppConfigSource implements AppConfigSource {
  const FirestoreAppConfigSource(this._firestore);

  final FirebaseFirestore _firestore;

  @override
  Stream<AppConfig> watch() => _firestore
      .doc('app_config/public')
      .snapshots()
      .map(
        (DocumentSnapshot<Map<String, dynamic>> snapshot) =>
            appConfigFromMap(snapshot.data()),
      );
}

AppConfig appConfigFromMap(Map<String, Object?>? data) {
  const AppConfig defaults = AppConfig();
  final Object? minVersion = data?['minVersion'];
  final Object? latestVersion = data?['latestVersion'];
  final Object? whatsNew = data?['whatsNew'];
  final Object? legal = data?['legalVersions'];
  final Object? catalogue = data?['catalogueVersion'];
  final Object? phone = data?['supportPhone'];
  int version(String id, int fallback) {
    final Object? value = legal is Map<Object?, Object?> ? legal[id] : null;
    return value is num ? value.toInt() : fallback;
  }

  return AppConfig(
    minVersion: minVersion is String ? minVersion : defaults.minVersion,
    latestVersion: latestVersion is String
        ? latestVersion
        : defaults.latestVersion,
    whatsNew: whatsNew is Map<Object?, Object?>
        ? LocalizedText.fromMap(whatsNew)
        : defaults.whatsNew,
    maintenance: data?['maintenance'] == true,
    privacyVersion: version('privacy', defaults.privacyVersion),
    termsVersion: version('terms', defaults.termsVersion),
    catalogueVersion: catalogue is num ? catalogue.toInt() : 0,
    supportPhone: phone is String && phone.isNotEmpty ? phone : null,
    plans: _plans(data?['plans']),
  );
}

/// Anything damaged means the free pilot or the usual free limits.
PlanSettings _plans(Object? value) {
  if (value is! Map<Object?, Object?>) {
    return const PlanSettings();
  }
  DateTime? time(String field) => switch (value[field]) {
    final Timestamp time => time.toDate(),
    _ => null,
  };
  return PlanSettings(
    isOn: value['isOn'] == true,
    startedAt: time('startedAt'),
    trialUntil: time('trialUntil'),
    freeLimits: PlanLimits.fromMap(value['freeLimits']) ?? PlanLimits.free,
    offers: PlanOffer.listFrom(value['offer']),
  );
}
