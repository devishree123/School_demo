import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

/// Razorpay's result after a successful checkout.
typedef RazorpayResult = ({String orderId, String paymentId, String signature});

@JS('Razorpay')
extension type _Razorpay._(JSObject _) implements JSObject {
  external factory _Razorpay(JSObject options);
  external void open();
}

/// Opens Razorpay Checkout for an order made on the server. Returns null if the parent closes it.
Future<RazorpayResult?> openRazorpayCheckout({
  required String keyId,
  required String orderId,
  required int amountPaise,
  required String name,
  required String description,
  String email = '',
}) {
  if (!globalContext.has('Razorpay')) {
    return Future.error(StateError('The payment page could not load. Please check the internet and try again.'));
  }
  final done = Completer<RazorpayResult?>();
  final options = JSObject()
    ..setProperty('key'.toJS, keyId.toJS)
    ..setProperty('order_id'.toJS, orderId.toJS)
    ..setProperty('amount'.toJS, amountPaise.toJS)
    ..setProperty('currency'.toJS, 'INR'.toJS)
    ..setProperty('name'.toJS, name.toJS)
    ..setProperty('description'.toJS, description.toJS)
    ..setProperty(
        'handler'.toJS,
        ((JSObject r) {
          String v(String k) => (r.getProperty<JSString?>(k.toJS))?.toDart ?? '';
          if (!done.isCompleted) {
            done.complete((orderId: v('razorpay_order_id'), paymentId: v('razorpay_payment_id'), signature: v('razorpay_signature')));
          }
        }).toJS);
  final modal = JSObject()
    ..setProperty(
        'ondismiss'.toJS,
        (() {
          if (!done.isCompleted) done.complete(null);
        }).toJS);
  options.setProperty('modal'.toJS, modal);
  if (email.isNotEmpty) {
    options.setProperty('prefill'.toJS, JSObject()..setProperty('email'.toJS, email.toJS));
  }
  _Razorpay(options).open();
  return done.future;
}
