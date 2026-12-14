import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';

import 'auth_service.dart';

/// One person on the school's staff: a teacher (from their login) or office staff the admin added.
class StaffMember {
  const StaffMember({required this.id, required this.name, required this.job, required this.phone, required this.isTeacher});

  /// The teacher's uid, or the id of the office staff record.
  final String id;
  final String name;

  /// "Teacher · Maths, Science" for teachers; the job the admin typed for office staff.
  final String job;
  final String phone;
  final bool isTeacher;
}

/// A teacher's request to be away.
class StaffLeave {
  StaffLeave({
    required this.id,
    required this.staffUid,
    required this.staffName,
    required this.from,
    required this.to,
    required this.days,
    required this.reason,
    required this.status,
    required this.decidedByName,
    required this.adminNote,
    required this.createdAt,
  });

  factory StaffLeave.fromDoc(DocumentSnapshot<Map<String, dynamic>> d) {
    final m = d.data() ?? const {};
    return StaffLeave(
      id: d.id,
      staffUid: '${m['staffUid'] ?? ''}',
      staffName: '${m['staffName'] ?? ''}',
      from: '${m['from'] ?? ''}',
      to: '${m['to'] ?? ''}',
      days: (m['days'] as num?)?.toInt() ?? 1,
      reason: '${m['reason'] ?? ''}',
      status: '${m['status'] ?? StaffService.pending}',
      decidedByName: '${m['decidedByName'] ?? ''}',
      adminNote: '${m['adminNote'] ?? ''}',
      createdAt: (m['createdAt'] as Timestamp?)?.toDate(),
    );
  }

  final String id;
  final String staffUid;
  final String staffName;

  /// "yyyy-MM-dd", both included.
  final String from;
  final String to;
  final int days;
  final String reason;

  /// pending, approved, rejected or cancelled.
  final String status;
  final String decidedByName;
  final String adminNote;
  final DateTime? createdAt;

  bool covers(String day) => from.compareTo(day) <= 0 && day.compareTo(to) <= 0;
}

/// One month's payroll: each person's monthly salary and whether this month is paid.
class PayrollRow {
  const PayrollRow({required this.staff, required this.salary, required this.paid});
  final StaffMember staff;
  final int salary;
  final int? paid;
}

/// Staff, staff attendance, staff leave and payroll. Only the school admin reads or changes these,
/// except that a teacher asks for, reads and cancels their own leave.
///
///   schools/{schoolId}/staff/{id}               office staff: { name, job, phone, createdAt, updatedAt }
///   schools/{schoolId}/staffAttendance/{yyyy-MM-dd}  { date, present: {staffId: bool}, markedBy, updatedAt }
///   schools/{schoolId}/staffLeave/{id}          { staffUid, staffName, from, to, days, reason, status,
///                                                 decidedBy, decidedByName, decidedAt, adminNote, createdAt, updatedAt }
///   schools/{schoolId}/salaries/{staffId}       { name, monthly, updatedBy, updatedAt }
///   schools/{schoolId}/salaryPayments/{yyyy-MM}_{staffId}  { staffId, name, month, amount, paidAt, recordedBy }
///
/// Teachers come from the school's member list, so a new teacher login appears on the staff list by itself.
class StaffService {
  static const pending = 'pending';
  static const approved = 'approved';
  static const rejected = 'rejected';
  static const cancelled = 'cancelled';
  static const maxLeaveDays = 60;

  static DocumentReference<Map<String, dynamic>> _school(String s) => AuthService.db.collection('schools').doc(s);
  static CollectionReference<Map<String, dynamic>> _office(String s) => _school(s).collection('staff');
  static CollectionReference<Map<String, dynamic>> _attendance(String s) => _school(s).collection('staffAttendance');
  static CollectionReference<Map<String, dynamic>> _leave(String s) => _school(s).collection('staffLeave');
  static CollectionReference<Map<String, dynamic>> _salaries(String s) => _school(s).collection('salaries');
  static CollectionReference<Map<String, dynamic>> _payments(String s) => _school(s).collection('salaryPayments');

  static String dateKey(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
  static String monthKey(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}';

  // ---------------------------------------------------------------- staff list

  /// Teachers (from their logins) and office staff, sorted by name.
  static Stream<List<StaffMember>> watchStaff(String schoolId) {
    List<StaffMember>? teachers;
    List<StaffMember>? office;
    final subs = <StreamSubscription<dynamic>>[];
    late final StreamController<List<StaffMember>> out;
    void emit() {
      if (teachers == null || office == null) return;
      out.add([...teachers!, ...office!]..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase())));
    }

    out = StreamController<List<StaffMember>>(
      onListen: () {
        subs.add(AuthService.members(schoolId).where('role', isEqualTo: Roles.teacher).snapshots().listen((s) {
          teachers = [
            for (final d in s.docs)
              StaffMember(
                id: d.id,
                name: '${d.data()['name'] ?? 'Teacher'}',
                job: _teacherJob(d.data()),
                phone: '${d.data()['phone'] ?? ''}',
                isTeacher: true,
              ),
          ];
          emit();
        }, onError: out.addError));
        subs.add(_office(schoolId).snapshots().listen((s) {
          office = [
            for (final d in s.docs)
              StaffMember(
                id: d.id,
                name: '${d.data()['name'] ?? ''}',
                job: '${d.data()['job'] ?? ''}',
                phone: '${d.data()['phone'] ?? ''}',
                isTeacher: false,
              ),
          ];
          emit();
        }, onError: out.addError));
      },
      onCancel: () async {
        for (final s in subs) {
          await s.cancel();
        }
      },
    );
    return out.stream;
  }

  static String _teacherJob(Map<String, dynamic> m) {
    final subjects = [for (final s in (m['subjects'] as List<dynamic>? ?? const [])) '$s'].where((s) => s.isNotEmpty).toList();
    return subjects.isEmpty ? 'Teacher' : 'Teacher · ${subjects.join(', ')}';
  }

  static void _checkPerson(String name, String job, String phone) {
    if (name.trim().isEmpty) throw ArgumentError('Please write a name.');
    if (name.trim().length > 100) throw ArgumentError('The name is too long.');
    if (job.trim().length > 60) throw ArgumentError('The job is too long (60 letters at most).');
    if (phone.trim().length > 20) throw ArgumentError('The phone number is too long.');
  }

  /// Adds office staff (people without a teacher login, such as the front office or a driver).
  static Future<void> addOffice(String schoolId, {required String name, required String job, String phone = ''}) {
    _checkPerson(name, job, phone);
    return _office(schoolId).add({
      'name': name.trim(),
      'job': job.trim(),
      'phone': phone.trim(),
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  static Future<void> editOffice(String schoolId, String id, {required String name, required String job, String phone = ''}) {
    _checkPerson(name, job, phone);
    return _office(schoolId).doc(id).update({
      'name': name.trim(),
      'job': job.trim(),
      'phone': phone.trim(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  /// Removes office staff and their salary. Past attendance and salary payments stay as a record.
  static Future<void> removeOffice(String schoolId, String id) async {
    final batch = AuthService.db.batch()
      ..delete(_office(schoolId).doc(id))
      ..delete(_salaries(schoolId).doc(id));
    await batch.commit();
  }

  // ---------------------------------------------------------------- attendance

  /// Who was marked present on [day]: staff id -> present. Empty when nobody has been marked yet.
  static Stream<Map<String, bool>> watchDay(String schoolId, DateTime day) => _attendance(schoolId).doc(dateKey(day)).snapshots().map((s) {
        final raw = (s.data()?['present'] as Map<String, dynamic>?) ?? const {};
        return {for (final e in raw.entries) e.key: e.value == true};
      });

  /// Saves the whole day's register.
  static Future<void> saveDay(String schoolId, DateTime day, Map<String, bool> present) {
    final me = AuthService.profile;
    if (me == null) throw StateError('Not signed in');
    return _attendance(schoolId).doc(dateKey(day)).set({
      'date': dateKey(day),
      'present': present,
      'markedBy': me.uid,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  // ---------------------------------------------------------------- leave

  static List<DateTime> _daysBetween(DateTime from, DateTime to) => [
        for (var d = DateTime(from.year, from.month, from.day); !d.isAfter(to); d = DateTime(d.year, d.month, d.day + 1)) d,
      ];

  /// A teacher asks for leave for themselves.
  static Future<void> requestLeave(String schoolId, {required DateTime from, required DateTime to, required String reason}) async {
    final me = AuthService.profile;
    if (me == null) throw StateError('Not signed in');
    if (to.isBefore(from)) throw ArgumentError('The last day cannot be before the first day.');
    final days = _daysBetween(from, to).length;
    if (days > maxLeaveDays) throw ArgumentError('A request can be for at most $maxLeaveDays days.');
    if (reason.trim().isEmpty) throw ArgumentError('Please write a reason.');
    if (reason.trim().length > 500) throw ArgumentError('The reason is too long (500 letters at most).');
    await _leave(schoolId).add({
      'staffUid': me.uid,
      'staffName': me.name,
      'from': dateKey(from),
      'to': dateKey(to),
      'days': days,
      'reason': reason.trim(),
      'status': pending,
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  /// A teacher withdraws their own pending request.
  static Future<void> cancelLeave(String schoolId, String id) =>
      _leave(schoolId).doc(id).update({'status': cancelled, 'updatedAt': FieldValue.serverTimestamp()});

  /// The signed-in teacher's own requests, newest first.
  static Stream<List<StaffLeave>> watchMyLeave(String schoolId) => _leave(schoolId)
      .where('staffUid', isEqualTo: AuthService.profile?.uid ?? '-')
      .orderBy('createdAt', descending: true)
      .snapshots()
      .map((s) => [for (final d in s.docs) StaffLeave.fromDoc(d)]);

  /// Every staff request, newest first (admin).
  static Stream<List<StaffLeave>> watchAllLeave(String schoolId) => _leave(schoolId)
      .orderBy('createdAt', descending: true)
      .limit(200)
      .snapshots()
      .map((s) => [for (final d in s.docs) StaffLeave.fromDoc(d)]);

  /// How many requests wait for the admin.
  static Stream<int> watchPendingCount(String schoolId) =>
      _leave(schoolId).where('status', isEqualTo: pending).snapshots().map((s) => s.docs.length);

  /// The admin approves or rejects a pending request.
  static Future<void> decideLeave(String schoolId, StaffLeave l, {required bool approve, String note = ''}) {
    final me = AuthService.profile;
    if (me == null) throw StateError('Not signed in');
    if (note.trim().length > 300) throw ArgumentError('The note is too long (300 letters at most).');
    return _leave(schoolId).doc(l.id).update({
      'status': approve ? approved : rejected,
      'decidedBy': me.uid,
      'decidedByName': me.name,
      'decidedAt': FieldValue.serverTimestamp(),
      'adminNote': note.trim(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  // ---------------------------------------------------------------- payroll

  /// Each person's monthly salary: staff id -> rupees.
  static Stream<Map<String, int>> watchSalaries(String schoolId) => _salaries(schoolId).snapshots().map(
        (s) => {for (final d in s.docs) d.id: (d.data()['monthly'] as num?)?.toInt() ?? 0},
      );

  /// What was paid in [month] ("yyyy-MM"): staff id -> rupees.
  static Stream<Map<String, int>> watchPaid(String schoolId, String month) =>
      _payments(schoolId).where('month', isEqualTo: month).snapshots().map(
            (s) => {for (final d in s.docs) '${d.data()['staffId']}': (d.data()['amount'] as num?)?.toInt() ?? 0},
          );

  /// Sets a person's monthly salary in whole rupees.
  static Future<void> setSalary(String schoolId, StaffMember p, int monthly) {
    final me = AuthService.profile;
    if (me == null) throw StateError('Not signed in');
    if (monthly < 0 || monthly > 10000000) throw ArgumentError('Enter a salary between 0 and 1,00,00,000.');
    return _salaries(schoolId).doc(p.id).set({
      'name': p.name,
      'monthly': monthly,
      'updatedBy': me.uid,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  /// Records that [p] was paid [amount] for [month] ("yyyy-MM"). A payment cannot be edited, only undone.
  static Future<void> markPaid(String schoolId, StaffMember p, String month, int amount) {
    final me = AuthService.profile;
    if (me == null) throw StateError('Not signed in');
    if (amount <= 0) throw ArgumentError('Set a salary first.');
    return _payments(schoolId).doc('${month}_${p.id}').set({
      'staffId': p.id,
      'name': p.name,
      'month': month,
      'amount': amount,
      'paidAt': FieldValue.serverTimestamp(),
      'recordedBy': me.uid,
    });
  }

  /// Removes a payment entered by mistake.
  static Future<void> undoPaid(String schoolId, String staffId, String month) =>
      _payments(schoolId).doc('${month}_$staffId').delete();
}
