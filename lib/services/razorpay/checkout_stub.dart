/// Razorpay's result after a successful checkout.
typedef RazorpayResult = ({String orderId, String paymentId, String signature});

/// Not available outside the web app yet.
Future<RazorpayResult?> openRazorpayCheckout({
  required String keyId,
  required String orderId,
  required int amountPaise,
  required String name,
  required String description,
  String email = '',
}) async =>
    throw UnsupportedError('Online payment is available on the website for now.');
