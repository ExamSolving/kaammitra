import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:kaammitra_mobile/core/config/plan_settings.dart';
import 'package:kaammitra_mobile/core/firebase/backend_error_mapper.dart';
import 'package:kaammitra_mobile/core/localization/localized_text.dart';
import 'package:kaammitra_mobile/features/worker_plan/domain/entities/entitlement.dart';
import 'package:kaammitra_mobile/features/worker_plan/domain/repositories/plan_repository.dart';

class FirestorePlanRepository implements PlanRepository {
  const FirestorePlanRepository(this._firestore);

  final FirebaseFirestore _firestore;

  @override
  Stream<Entitlement?> watchEntitlement(String uid) => _firestore
      .doc('workers/$uid/private/entitlement')
      .snapshots()
      .map(
        (DocumentSnapshot<Map<String, dynamic>> snapshot) =>
            entitlementFromMap(snapshot.data()),
      )
      .handleError(
        (Object error) => throw error is FirebaseException
            ? mapBackendError(status: error.code)
            : error,
      );
}

/// Null for a missing or damaged record, which means the free plan.
Entitlement? entitlementFromMap(Map<String, Object?>? data) {
  final Object? name = data?['name'];
  final PlanLimits? limits = PlanLimits.fromMap(data?['limits']);
  return switch ((data?['validUntil'], data?['graceUntil'])) {
    (final Timestamp validUntil, final Timestamp graceUntil)
        when limits != null =>
      Entitlement(
        name: name is Map<Object?, Object?>
            ? LocalizedText.fromMap(name)
            : const LocalizedText(<String, String>{}),
        limits: limits,
        validUntil: validUntil.toDate(),
        graceUntil: graceUntil.toDate(),
      ),
    _ => null,
  };
}
