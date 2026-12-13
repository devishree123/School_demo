import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';

import 'auth_service.dart';
import 'notification_service.dart';
import 'razorpay/checkout.dart';

/// A fee the school charges: for the whole school or one class.
class FeeItem {
  FeeItem({
    required this.id,
    required this.title,
    required this.amount,
    required this.dueDate,
    required this.term,
    required this.audience,
  });

  factory FeeItem.fromDoc(DocumentSnapshot<Map<String, dynamic>> d) {
    final m = d.data() ?? const {};
    return FeeItem(
      id: d.id,
      title: '${m['title'] ?? ''}',
      amount: (m['amount'] as num?)?.toInt() ?? 0,
      dueDate: '${m['dueDate'] ?? ''}',
      term: '${m['term'] ?? ''}',
      audience: '${m['audience'] ?? FeeService.wholeSchool}',
    );
  }

  final String id;
  final String title;

  /// Whole rupees.
  final int amount;

  /// "yyyy-MM-dd"
  final String dueDate;
  final String term;

  /// "school" or a class id.
  final String audience;
}

/// A recorded payment of one fee by one student.
class FeePayment {
  FeePayment({
    required this.feeId,
    required this.studentUid,
    required this.amount,
    required this.method,
    required this.receiptNo,
    required this.reference,
    required this.paidAt,
    required this.recordedByName,
  });

  factory FeePayment.fromMap(Map<String, dynamic> m) => FeePayment(
        feeId: '${m['feeId'] ?? ''}',
        studentUid: '${m['studentUid'] ?? ''}',
        amount: (m['amount'] as num?)?.toInt() ?? 0,
        method: '${m['method'] ?? ''}',
        receiptNo: '${m['receiptNo'] ?? ''}',
        reference: '${m['reference'] ?? ''}',
        paidAt: (m['paidAt'] as Timestamp?)?.toDate(),
        recordedByName: '${m['recordedByName'] ?? ''}',
      );

  final String feeId;
  final String studentUid;
  final int amount;

  /// cash | cheque | bank | upi | online (Razorpay, written only by the server)
  final String method;
  final String receiptNo;
  final String reference;
  final DateTime? paidAt;
  final String recordedByName;
}

/// Fees and payments.
///
///   schools/{schoolId}/fees/{feeId}
///     { title, amount (rupees), dueDate "yyyy-MM-dd", term, audience: "school" | classId, createdBy, createdAt, updatedAt }
///   schools/{schoolId}/feePayments/{feeId}_{studentUid}
///     { feeId, studentUid, classId, amount, method, receiptNo, reference, paidAt, recordedBy, recordedByName,
///       razorpayOrderId?, razorpayPaymentId? }
///
/// Rules: only the school admin adds fees and records counter payments (cash, cheque, bank, UPI).
/// Online payments are written only by the server (Cloud Functions) after checking Razorpay's signature,
/// so a parent's app can never mark a fee as paid by itself. Parents read their own children's payments.
class FeeService {
  static const wholeSchool = 'school';
  static const counterMethods = ['cash', 'cheque', 'bank', 'upi'];

  /// Switched on once the Cloud Functions in /functions are deployed (needs the Blaze plan and Razorpay keys).
  static const onlinePaymentsEnabled = false;

  static CollectionReference<Map<String, dynamic>> _fees(String s) =>
      AuthService.db.collection('schools').doc(s).collection('fees');
  static CollectionReference<Map<String, dynamic>> _payments(String s) =>
      AuthService.db.collection('schools').doc(s).collection('feePayments');

  static String paymentId(String feeId, String studentUid) => '${feeId}_$studentUid';

  // ---------------------------------------------------------------- admin

  static Future<void> addFee(String schoolId,
      {required String title, required int amount, required String dueDate, String term = '', required String audience,
      List<String> allClassIds = const []}) async {
    if (title.trim().isEmpty) throw ArgumentError('Please give the fee a name.');
    if (amount <= 0) throw ArgumentError('Enter an amount above zero.');
    await _fees(schoolId).add({
      'title': title.trim(),
      'amount': amount,
      'dueDate': dueDate,
      'term': term.trim(),
      'audience': audience,
      'createdBy': AuthService.profile?.uid ?? '',
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
    final classes = audience == wholeSchool ? allClassIds : [audience];
    await Future.wait([
      for (final c in classes)
        NotificationService.toClassParents(schoolId, c,
            type: 'notice', title: 'New fee: ${title.trim()}', body: '₹$amount, due $dueDate', section: 'Online payment'),
    ]);
  }

  /// Deletes a fee (admin). Payments already recorded stay on record.
  static Future<void> deleteFee(String schoolId, String feeId) => _fees(schoolId).doc(feeId).delete();

  static Stream<List<FeeItem>> watchAll(String schoolId) => _fees(schoolId)
      .orderBy('dueDate')
      .snapshots()
      .map((s) => [for (final d in s.docs) FeeItem.fromDoc(d)]);

  /// Payments of one fee (admin): studentUid -> payment.
  static Stream<Map<String, FeePayment>> watchFeePayments(String schoolId, String feeId) => _payments(schoolId)
      .where('feeId', isEqualTo: feeId)
      .snapshots()
      .map((s) => {for (final d in s.docs) '${d.data()['studentUid']}': FeePayment.fromMap(d.data())});

  /// Records a payment taken at the school office, then tells the parent.
  static Future<void> recordCounterPayment(String schoolId, FeeItem fee,
      {required String studentUid, required String classId, required String method, String reference = ''}) async {
    final me = AuthService.profile;
    final receipt = 'R-${DateTime.now().millisecondsSinceEpoch.toString().substring(3)}';
    await _payments(schoolId).doc(paymentId(fee.id, studentUid)).set({
      'feeId': fee.id,
      'studentUid': studentUid,
      'classId': classId,
      'amount': fee.amount,
      'method': method,
      'receiptNo': receipt,
      'reference': reference.trim(),
      'paidAt': FieldValue.serverTimestamp(),
      'recordedBy': me?.uid ?? '',
      'recordedByName': me?.name ?? '',
    });
    // The admin reads the parent from members/{studentUid} (written by the parent link).
    String parentUid = '';
    try {
      parentUid = '${(await AuthService.members(schoolId).doc(studentUid).get()).data()?['parentUid'] ?? ''}';
    } catch (_) {}
    await NotificationService.toUser(schoolId, parentUid,
        type: 'notice', title: 'Fee paid: ${fee.title}', body: '₹${fee.amount} received. Receipt $receipt', section: 'Online payment');
  }

  /// Undo a wrongly recorded counter payment (admin only).
  static Future<void> removePayment(String schoolId, String feeId, String studentUid) =>
      _payments(schoolId).doc(paymentId(feeId, studentUid)).delete();

  // ---------------------------------------------------------------- parents

  /// Fees for a class: whole-school fees and the class's own, by due date.
  static Stream<List<FeeItem>> watchForClass(String schoolId, String classId) {
    final audiences = [wholeSchool, if (classId.isNotEmpty) classId];
    final latest = List<List<FeeItem>?>.filled(audiences.length, null);
    final subs = <StreamSubscription<QuerySnapshot<Map<String, dynamic>>>>[];
    late final StreamController<List<FeeItem>> out;
    out = StreamController<List<FeeItem>>(
      onListen: () {
        for (var i = 0; i < audiences.length; i++) {
          subs.add(_fees(schoolId).where('audience', isEqualTo: audiences[i]).snapshots().listen((s) {
            latest[i] = [for (final d in s.docs) FeeItem.fromDoc(d)];
            if (latest.every((l) => l != null)) {
              out.add([for (final l in latest) ...l!]..sort((a, b) => a.dueDate.compareTo(b.dueDate)));
            }
          }, onError: out.addError));
        }
      },
      onCancel: () async {
        for (final s in subs) {
          await s.cancel();
        }
      },
    );
    return out.stream;
  }

  /// A student's payments: feeId -> payment.
  static Stream<Map<String, FeePayment>> watchStudentPayments(String schoolId, String studentUid) => _payments(schoolId)
      .where('studentUid', isEqualTo: studentUid)
      .snapshots()
      .map((s) => {for (final d in s.docs) '${d.data()['feeId']}': FeePayment.fromMap(d.data())});

  // ---------------------------------------------------------------- online (Razorpay, via Cloud Functions)

  static HttpsCallable _fn(String name) => FirebaseFunctions.instanceFor(region: 'asia-south1').httpsCallable(name);

  /// Pays [fee] for [studentUid] online. The server makes the order (amount from the fee record), Razorpay
  /// takes the money, and the server checks Razorpay's signature before marking it paid.
  /// Returns true when paid, false if the parent closed the payment window.
  static Future<bool> payOnline(String schoolId, FeeItem fee, String studentUid) async {
    final order = Map<String, dynamic>.from((await _fn('createFeeOrder').call<Map<String, dynamic>>({
      'schoolId': schoolId,
      'feeId': fee.id,
      'studentUid': studentUid,
    }))
        .data);
    final r = await openRazorpayCheckout(
      keyId: '${order['keyId']}',
      orderId: '${order['orderId']}',
      amountPaise: (order['amount'] as num).toInt(),
      name: 'School fee',
      description: fee.title,
      email: AuthService.profile?.email ?? '',
    );
    if (r == null) return false;
    await _fn('verifyFeePayment').call<Map<String, dynamic>>({
      'schoolId': schoolId,
      'orderId': r.orderId,
      'paymentId': r.paymentId,
      'signature': r.signature,
    });
    return true;
  }
}
