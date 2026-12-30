import 'package:kaammitra_mobile/core/services/checkout_service.dart';
import 'package:kaammitra_mobile/features/worker_plan/domain/entities/entitlement.dart';

/// Our own record of a payment, after the backend has asked Razorpay.
enum PlanPayment { paid, pending, failed }

/// Only the backend starts a plan, and only for a payment that it has checked.
abstract interface class PlanRepository {
  /// Null when the worker never had a plan.
  Stream<Entitlement?> watchEntitlement(String uid);

  /// Sends a plan, never a price.
  Future<CheckoutOrder> createOrder(String planId);

  /// Without a [proof] the backend looks whether something was paid anyway.
  Future<PlanPayment> finishPayment(String paymentId, CheckoutProof? proof);
}
