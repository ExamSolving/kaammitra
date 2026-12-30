import 'dart:async';

import 'package:kaammitra_mobile/core/services/checkout_service.dart';
import 'package:razorpay_flutter/razorpay_flutter.dart';

/// Razorpay's own payment window. Card and UPI details never reach this app.
class RazorpayCheckout implements CheckoutService {
  const RazorpayCheckout();

  @override
  Future<CheckoutProof?> pay(
    CheckoutOrder order, {
    required String description,
    required String? phone,
  }) async {
    final Razorpay window = Razorpay();
    final Completer<CheckoutProof?> result = Completer<CheckoutProof?>();
    void finish(CheckoutProof? proof) {
      if (!result.isCompleted) {
        result.complete(proof);
      }
    }

    window
      ..on(Razorpay.EVENT_PAYMENT_SUCCESS, (PaymentSuccessResponse response) {
        final String? id = response.paymentId;
        final String? signature = response.signature;
        finish(
          id == null || signature == null
              ? null
              : CheckoutProof(paymentId: id, signature: signature),
        );
      })
      ..on(
        Razorpay.EVENT_PAYMENT_ERROR,
        (PaymentFailureResponse response) => finish(null),
      )
      ..open(<String, Object>{
        'key': order.keyId,
        'order_id': order.orderId,
        'amount': order.amountPaise,
        'currency': 'INR',
        'name': 'KaamMitra',
        'description': description,
        'theme': <String, String>{'color': '#0B4FC4'},
        'timeout': 900,
        if (phone != null && phone.isNotEmpty)
          'prefill': <String, String>{'contact': phone},
      });
    try {
      return await result.future;
    } finally {
      window.clear();
    }
  }
}
