// Opens Razorpay Checkout. On the web this uses checkout.js (loaded in web/index.html);
// elsewhere it reports that online payment is not available in this app yet.
export 'checkout_stub.dart' if (dart.library.js_interop) 'checkout_web.dart';
