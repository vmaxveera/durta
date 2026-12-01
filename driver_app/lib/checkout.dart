import 'dart:async';

import 'package:razorpay_flutter/razorpay_flutter.dart';

import 'api.dart';

/// Opens Razorpay Checkout (UPI, cards, netbanking) and confirms the payment with our server.
/// Create one per screen and call dispose() when the screen closes.
class Checkout {
  final Razorpay _razorpay = Razorpay();
  Completer<void>? _pending;

  Checkout() {
    _razorpay.on(Razorpay.EVENT_PAYMENT_SUCCESS, _onSuccess);
    _razorpay.on(Razorpay.EVENT_PAYMENT_ERROR, _onError);
    _razorpay.on(Razorpay.EVENT_EXTERNAL_WALLET, _onWallet);
  }

  /// [options] is exactly what the API returned from rides/{id}/pay or wallet/topup.
  /// Completes when the server has verified the payment; throws ApiException otherwise.
  Future<void> pay(Map<String, dynamic> options) {
    final c = Completer<void>();
    _pending = c;
    try {
      _razorpay.open({
        ...options,
        'theme': {'color': '#14131A'},
      });
    } catch (_) {
      _finish(error: ApiException('Could not open the payment screen.', 0));
    }
    return c.future;
  }

  Future<void> _onSuccess(PaymentSuccessResponse r) async {
    try {
      await Api.post('driver/payments/verify', {
        'razorpay_order_id': r.orderId,
        'razorpay_payment_id': r.paymentId,
        'razorpay_signature': r.signature,
      });
      _finish();
    } catch (e) {
      _finish(error: e is ApiException ? e : ApiException('Payment could not be confirmed.', 0));
    }
  }

  void _onError(PaymentFailureResponse r) {
    _finish(error: ApiException('Payment was not completed.', 0));
  }

  void _onWallet(ExternalWalletResponse r) {
    _finish(error: ApiException('That payment option is not supported. Please use UPI or a card.', 0));
  }

  void _finish({Object? error}) {
    final c = _pending;
    _pending = null;
    if (c == null || c.isCompleted) return;
    if (error == null) {
      c.complete();
    } else {
      c.completeError(error);
    }
  }

  void dispose() => _razorpay.clear();
}
