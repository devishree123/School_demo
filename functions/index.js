// Razorpay fee payments, verified on the server.
//
// Not deployed yet: Cloud Functions need the Blaze plan. To switch on:
//   1. firebase functions:secrets:set RAZORPAY_KEY_ID
//      firebase functions:secrets:set RAZORPAY_KEY_SECRET
//      firebase functions:secrets:set RAZORPAY_WEBHOOK_SECRET
//   2. cd functions && npm install && cd .. && firebase deploy --only functions
//   3. In the Razorpay dashboard add a webhook to the razorpayWebhook URL for "payment.captured".
//   4. Set FeeService.onlinePaymentsEnabled = true (lib/services/fee_service.dart), rebuild and deploy hosting.
//      The parent app already opens Razorpay Checkout (lib/services/razorpay/) and calls these functions.
//
// Flow: the parent app calls createFeeOrder({schoolId, feeId, studentUid}); the server checks the caller
// is that child's parent, takes the amount from the fee document (never from the app), and creates a
// Razorpay order. After checkout the app calls verifyFeePayment with Razorpay's ids and signature; the
// server checks the HMAC signature and only then writes feePayments/{feeId}_{studentUid} with method
// "online". The webhook does the same if the app closes before verifying. Writes are idempotent.

const crypto = require('crypto');
const { initializeApp } = require('firebase-admin/app');
const { getFirestore, FieldValue } = require('firebase-admin/firestore');
const { onCall, onRequest, HttpsError } = require('firebase-functions/v2/https');
const { defineSecret } = require('firebase-functions/params');

initializeApp();
const db = getFirestore();

const KEY_ID = defineSecret('RAZORPAY_KEY_ID');
const KEY_SECRET = defineSecret('RAZORPAY_KEY_SECRET');
const WEBHOOK_SECRET = defineSecret('RAZORPAY_WEBHOOK_SECRET');
const REGION = 'asia-south1';

const school = (s) => db.collection('schools').doc(s);

function safeEqual(a, b) {
  const x = Buffer.from(String(a));
  const y = Buffer.from(String(b));
  return x.length === y.length && crypto.timingSafeEqual(x, y);
}

/** Checks the caller is the parent of studentUid and the fee applies to that child. Returns {fee, student}. */
async function checkParentAndFee(uid, schoolId, feeId, studentUid) {
  if (!uid) throw new HttpsError('unauthenticated', 'Please sign in.');
  if (![schoolId, feeId, studentUid].every((v) => typeof v === 'string' && v.length > 0 && v.length < 200)) {
    throw new HttpsError('invalid-argument', 'Missing details.');
  }
  const [me, student, fee] = await Promise.all([
    db.collection('users').doc(uid).get(),
    db.collection('users').doc(studentUid).get(),
    school(schoolId).collection('fees').doc(feeId).get(),
  ]);
  const m = me.data() || {};
  if (m.role !== 'parent' || m.schoolId !== schoolId || !(m.childUids || []).includes(studentUid)) {
    throw new HttpsError('permission-denied', 'This is not your child.');
  }
  if (!fee.exists) throw new HttpsError('not-found', 'Fee not found.');
  const f = fee.data();
  const s = student.data() || {};
  if (f.audience !== 'school' && f.audience !== s.classId) {
    throw new HttpsError('permission-denied', 'This fee is not for your child.');
  }
  return { fee: f, student: s };
}

/** Writes the payment once (transaction), then alerts the parent. */
async function recordOnline(schoolId, order, paymentId) {
  const ref = school(schoolId).collection('feePayments').doc(`${order.feeId}_${order.studentUid}`);
  const wrote = await db.runTransaction(async (t) => {
    const cur = await t.get(ref);
    if (cur.exists) return false;
    t.set(ref, {
      feeId: order.feeId,
      studentUid: order.studentUid,
      classId: order.classId || '',
      amount: order.amount,
      method: 'online',
      receiptNo: `RZP-${paymentId.slice(-8)}`,
      reference: paymentId,
      paidAt: FieldValue.serverTimestamp(),
      recordedBy: 'razorpay',
      recordedByName: 'Online payment',
      razorpayOrderId: order.orderId,
      razorpayPaymentId: paymentId,
    });
    t.update(school(schoolId).collection('feeOrders').doc(order.orderId), { status: 'paid', paymentId, paidAt: FieldValue.serverTimestamp() });
    return true;
  });
  if (wrote && order.parentUid) {
    await school(schoolId).collection('notifications').add({
      toUid: order.parentUid,
      type: 'notice',
      title: `Fee paid: ${order.feeTitle || 'Fee'}`,
      body: `₹${order.amount} received online.`,
      section: 'Online payment',
      fromUid: 'system',
      fromName: 'School',
      createdAt: FieldValue.serverTimestamp(),
    });
  }
  return wrote;
}

exports.createFeeOrder = onCall({ region: REGION, secrets: [KEY_ID, KEY_SECRET] }, async (req) => {
  const { schoolId, feeId, studentUid } = req.data || {};
  const { fee, student } = await checkParentAndFee(req.auth && req.auth.uid, schoolId, feeId, studentUid);
  const paid = await school(schoolId).collection('feePayments').doc(`${feeId}_${studentUid}`).get();
  if (paid.exists) throw new HttpsError('already-exists', 'This fee is already paid.');

  const res = await fetch('https://api.razorpay.com/v1/orders', {
    method: 'POST',
    headers: {
      'Content-Type': 'application/json',
      Authorization: 'Basic ' + Buffer.from(`${KEY_ID.value()}:${KEY_SECRET.value()}`).toString('base64'),
    },
    body: JSON.stringify({
      amount: fee.amount * 100, // paise
      currency: 'INR',
      receipt: `${feeId}_${studentUid}`.slice(0, 40),
      notes: { schoolId, feeId, studentUid },
    }),
  });
  if (!res.ok) throw new HttpsError('unavailable', 'Could not start the payment. Please try again.');
  const order = await res.json();

  await school(schoolId).collection('feeOrders').doc(order.id).set({
    orderId: order.id,
    feeId,
    feeTitle: fee.title || '',
    studentUid,
    classId: student.classId || '',
    parentUid: req.auth.uid,
    amount: fee.amount,
    status: 'created',
    createdAt: FieldValue.serverTimestamp(),
  });
  return { orderId: order.id, amount: fee.amount * 100, currency: 'INR', keyId: KEY_ID.value(), name: fee.title || 'School fee' };
});

exports.verifyFeePayment = onCall({ region: REGION, secrets: [KEY_SECRET] }, async (req) => {
  const { schoolId, orderId, paymentId, signature } = req.data || {};
  if (!req.auth) throw new HttpsError('unauthenticated', 'Please sign in.');
  if (![schoolId, orderId, paymentId, signature].every((v) => typeof v === 'string' && v.length > 0 && v.length < 300)) {
    throw new HttpsError('invalid-argument', 'Missing details.');
  }
  const expected = crypto.createHmac('sha256', KEY_SECRET.value()).update(`${orderId}|${paymentId}`).digest('hex');
  if (!safeEqual(expected, signature)) throw new HttpsError('permission-denied', 'Payment could not be verified.');
  const o = await school(schoolId).collection('feeOrders').doc(orderId).get();
  if (!o.exists || o.data().parentUid !== req.auth.uid) throw new HttpsError('not-found', 'Order not found.');
  await recordOnline(schoolId, o.data(), paymentId);
  return { ok: true };
});

exports.razorpayWebhook = onRequest({ region: REGION, secrets: [WEBHOOK_SECRET] }, async (req, res) => {
  const sig = req.get('X-Razorpay-Signature') || '';
  const expected = crypto.createHmac('sha256', WEBHOOK_SECRET.value()).update(req.rawBody).digest('hex');
  if (!safeEqual(expected, sig)) {
    res.status(400).send('bad signature');
    return;
  }
  const event = req.body || {};
  if (event.event === 'payment.captured') {
    const p = event.payload && event.payload.payment && event.payload.payment.entity;
    const schoolId = p && p.notes && p.notes.schoolId;
    if (p && schoolId && p.order_id) {
      const o = await school(schoolId).collection('feeOrders').doc(p.order_id).get();
      if (o.exists && p.amount === o.data().amount * 100) await recordOnline(schoolId, o.data(), p.id);
    }
  }
  res.status(200).send('ok');
});
