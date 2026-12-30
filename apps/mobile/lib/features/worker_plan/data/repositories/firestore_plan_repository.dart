import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:kaammitra_mobile/core/config/plan_settings.dart';
import 'package:kaammitra_mobile/core/errors/app_failure.dart';
import 'package:kaammitra_mobile/core/firebase/backend_client.dart';
import 'package:kaammitra_mobile/core/firebase/backend_error_mapper.dart';
import 'package:kaammitra_mobile/core/localization/localized_text.dart';
import 'package:kaammitra_mobile/core/services/checkout_service.dart';
import 'package:kaammitra_mobile/features/worker_plan/domain/entities/entitlement.dart';
import 'package:kaammitra_mobile/features/worker_plan/domain/repositories/plan_repository.dart';

class FirestorePlanRepository implements PlanRepository {
  const FirestorePlanRepository(this._firestore, this._backend);

  final FirebaseFirestore _firestore;
  final BackendClient _backend;

  /// Razorpay may need some seconds.
  static const Duration _timeout = Duration(seconds: 60);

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

  @override
  Future<CheckoutOrder> createOrder(String planId) async {
    final Map<String, Object?> answer = await _backend.call(
      'createPurchaseOrder',
      payload: PlanPayloads.order(planId),
      timeout: _timeout,
    );
    return switch (answer) {
      {
        'paymentId': final String paymentId,
        'orderId': final String orderId,
        'keyId': final String keyId,
        'amountPaise': final num amountPaise,
      } =>
        CheckoutOrder(
          paymentId: paymentId,
          orderId: orderId,
          keyId: keyId,
          amountPaise: amountPaise.toInt(),
        ),
      _ => throw const DataFailure('createPurchaseOrder'),
    };
  }

  @override
  Future<PlanPayment> finishPayment(
    String paymentId,
    CheckoutProof? proof,
  ) async {
    final Map<String, Object?> answer = await _backend.call(
      'confirmPayment',
      payload: PlanPayloads.finish(paymentId, proof),
      timeout: _timeout,
    );
    return switch (answer['state']) {
      'paid' => PlanPayment.paid,
      'failed' => PlanPayment.failed,
      // `review` too: somebody from the team looks at it.
      _ => PlanPayment.pending,
    };
  }
}

/// Requests to the backend. Tests compare them with packages/contracts/samples.
abstract final class PlanPayloads {
  static Map<String, Object?> order(String planId) => <String, Object?>{
    'planId': planId,
  };

  static Map<String, Object?> finish(String paymentId, CheckoutProof? proof) =>
      <String, Object?>{
        'action': proof == null ? 'check' : 'confirm',
        'paymentId': paymentId,
        if (proof != null) ...<String, Object?>{
          'razorpayPaymentId': proof.paymentId,
          'signature': proof.signature,
        },
      };
}

/// Null for a missing or damaged record, which means the free plan.
Entitlement? entitlementFromMap(Map<String, Object?>? data) {
  final Object? name = data?['name'];
  final PlanLimits? limits = PlanLimits.fromMap(data?['limits']);
  return switch ((data?['validUntil'], data?['graceUntil'])) {
    (final Timestamp validUntil, final Timestamp graceUntil)
        when limits != null =>
      Entitlement(
        tier: data?['tier'] is String ? data!['tier']! as String : '',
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
