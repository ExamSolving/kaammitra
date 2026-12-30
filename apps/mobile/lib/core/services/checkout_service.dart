import 'package:flutter_riverpod/flutter_riverpod.dart';

/// What the backend sends to open the payment window. Never a secret.
class CheckoutOrder {
  const CheckoutOrder({
    required this.paymentId,
    required this.orderId,
    required this.keyId,
    required this.amountPaise,
  });

  /// Our own number for this payment.
  final String paymentId;
  final String orderId;
  final String keyId;
  final int amountPaise;
}

/// What the payment window gives after a payment. The backend checks it.
class CheckoutProof {
  const CheckoutProof({required this.paymentId, required this.signature});

  final String paymentId;
  final String signature;
}

abstract interface class CheckoutService {
  /// Null means closed or declined, which does not mean that nothing was paid.
  Future<CheckoutProof?> pay(
    CheckoutOrder order, {
    required String description,
    required String? phone,
  });
}

final checkoutServiceProvider = Provider<CheckoutService>(
  (ref) => throw StateError('checkoutServiceProvider is set in bootstrap.'),
);
