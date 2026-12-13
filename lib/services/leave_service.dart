import 'package:cloud_firestore/cloud_firestore.dart';

import 'auth_service.dart';
import 'notification_service.dart';

/// A parent's request for their child to be away from school.
class LeaveRequest {
  LeaveRequest({
    required this.id,
    required this.studentUid,
    required this.studentName,
    required this.classId,
    required this.parentUid,
    required this.parentName,
    required this.from,
    required this.to,
    required this.days,
    required this.reason,
    required this.status,
    required this.decidedByName,
    required this.teacherNote,
    required this.createdAt,
  });

  factory LeaveRequest.fromDoc(DocumentSnapshot<Map<String, dynamic>> d) {
    final m = d.data() ?? const {};
    return LeaveRequest(
      id: d.id,
      studentUid: '${m['studentUid'] ?? ''}',
      studentName: '${m['studentName'] ?? ''}',
      classId: '${m['classId'] ?? ''}',
      parentUid: '${m['parentUid'] ?? ''}',
      parentName: '${m['parentName'] ?? ''}',
      from: '${m['from'] ?? ''}',
      to: '${m['to'] ?? ''}',
      days: (m['days'] as num?)?.toInt() ?? 1,
      reason: '${m['reason'] ?? ''}',
      status: '${m['status'] ?? LeaveService.pending}',
      decidedByName: '${m['decidedByName'] ?? ''}',
      teacherNote: '${m['teacherNote'] ?? ''}',
      createdAt: (m['createdAt'] as Timestamp?)?.toDate(),
    );
  }

  final String id;
  final String studentUid;
  final String studentName;
  final String classId;
  final String parentUid;
  final String parentName;

  /// "yyyy-MM-dd", both included.
  final String from;
  final String to;
  final int days;
  final String reason;

  /// pending, approved, rejected or cancelled.
  final String status;
  final String decidedByName;
  final String teacherNote;
  final DateTime? createdAt;

  bool covers(String day) => from.compareTo(day) <= 0 && day.compareTo(to) <= 0;
}

/// Leave requests.
///
///   schools/{schoolId}/leaveRequests/{id}
///     { studentUid, studentName, classId, parentUid, parentName, from, to, days, reason,
///       status: "pending" | "approved" | "rejected" | "cancelled",
///       decidedBy, decidedByName, decidedAt, teacherNote, createdAt, updatedAt }
///
/// Rules: a parent asks only for their own child and may cancel while it is pending; the class
/// in-charge (or the school admin) approves or rejects a pending request. Approving also writes
/// "Leave" into the child's attendance months (studentAttendance), so the parent calendar shows it.
class LeaveService {
  static const pending = 'pending';
  static const approved = 'approved';
  static const rejected = 'rejected';
  static const cancelled = 'cancelled';

  /// The longest leave one request may ask for.
  static const maxDays = 60;

  static CollectionReference<Map<String, dynamic>> _leaves(String schoolId) =>
      AuthService.db.collection('schools').doc(schoolId).collection('leaveRequests');

  static String dateKey(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  static List<DateTime> _daysBetween(DateTime from, DateTime to) => [
        for (var d = DateTime(from.year, from.month, from.day); !d.isAfter(to); d = DateTime(d.year, d.month, d.day + 1)) d,
      ];

  // ---------------------------------------------------------------- parents

  /// Asks for leave for the child [studentUid] from [from] to [to] (both included).
  static Future<void> request({
    required String schoolId,
    required String studentUid,
    required String studentName,
    required String classId,
    required DateTime from,
    required DateTime to,
    required String reason,
  }) async {
    final me = AuthService.profile;
    if (me == null) throw StateError('Not signed in');
    if (to.isBefore(from)) throw ArgumentError('The last day cannot be before the first day.');
    final days = _daysBetween(from, to).length;
    if (days > maxDays) throw ArgumentError('A request can be for at most $maxDays days.');
    if (reason.trim().isEmpty) throw ArgumentError('Please write a reason.');
    await _leaves(schoolId).add({
      'studentUid': studentUid,
      'studentName': studentName,
      'classId': classId,
      'parentUid': me.uid,
      'parentName': me.name,
      'from': dateKey(from),
      'to': dateKey(to),
      'days': days,
      'reason': reason.trim(),
      'status': pending,
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
    try {
      final cls = await AuthService.db.collection('schools').doc(schoolId).collection('classes').doc(classId).get();
      await NotificationService.toUser(schoolId, '${cls.data()?['classTeacherUid'] ?? ''}',
          type: 'leave', title: 'Leave request for $studentName', body: '${dateKey(from)} to ${dateKey(to)}: ${reason.trim()}', section: 'Leave requests');
    } catch (_) {}
  }

  /// Withdraws a pending request.
  static Future<void> cancel(String schoolId, String leaveId) =>
      _leaves(schoolId).doc(leaveId).update({'status': cancelled, 'updatedAt': FieldValue.serverTimestamp()});

  /// Requests for the child, newest first.
  static Stream<List<LeaveRequest>> watchForChild(String schoolId, String studentUid) => _leaves(schoolId)
      .where('studentUid', isEqualTo: studentUid)
      .orderBy('createdAt', descending: true)
      .snapshots()
      .map((s) => [for (final d in s.docs) LeaveRequest.fromDoc(d)]);

  // ---------------------------------------------------------------- class in-charge

  /// Requests for a class, newest first.
  static Stream<List<LeaveRequest>> watchForClass(String schoolId, String classId) => _leaves(schoolId)
      .where('classId', isEqualTo: classId)
      .orderBy('createdAt', descending: true)
      .snapshots()
      .map((s) => [for (final d in s.docs) LeaveRequest.fromDoc(d)]);

  /// Approves or rejects a pending request. Approving marks the days as "Leave" in the child's
  /// attendance, except days already marked Present.
  static Future<void> decide(String schoolId, LeaveRequest r, {required bool approve, String note = ''}) async {
    final me = AuthService.profile;
    if (me == null) throw StateError('Not signed in');
    final batch = AuthService.db.batch();
    batch.update(_leaves(schoolId).doc(r.id), {
      'status': approve ? approved : rejected,
      'decidedBy': me.uid,
      'decidedByName': me.name,
      'decidedAt': FieldValue.serverTimestamp(),
      'teacherNote': note.trim(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
    if (approve) {
      final byMonth = <String, Map<String, String>>{}; // yyyy-MM -> {day: "Leave"}
      for (final d in _daysBetween(DateTime.parse(r.from), DateTime.parse(r.to))) {
        if (d.weekday == DateTime.sunday) continue;
        (byMonth[dateKey(d).substring(0, 7)] ??= {})['${d.day}'] = 'Leave';
      }
      final months = AuthService.db.collection('schools').doc(schoolId).collection('studentAttendance');
      for (final e in byMonth.entries) {
        final ref = months.doc('${r.studentUid}_${e.key}');
        final existing = ((await ref.get()).data()?['days'] as Map<String, dynamic>?) ?? const {};
        final days = {for (final d in e.value.entries) if (existing[d.key] != 'Present') d.key: d.value};
        if (days.isEmpty) continue;
        batch.set(
          ref,
          {'studentUid': r.studentUid, 'classId': r.classId, 'month': e.key, 'days': days, 'updatedAt': FieldValue.serverTimestamp()},
          SetOptions(merge: true),
        );
      }
    }
    await batch.commit();
    await NotificationService.toUser(schoolId, r.parentUid,
        type: 'leave',
        title: 'Leave ${approve ? 'approved' : 'rejected'} for ${r.studentName}',
        body: '${r.from} to ${r.to}${note.trim().isEmpty ? '' : ' · ${note.trim()}'}',
        section: 'Request leave');
  }

  /// Children of [classId] on approved leave on [day]: their uids.
  static Future<Set<String>> onLeave(String schoolId, String classId, DateTime day) async {
    final key = dateKey(day);
    final s = await _leaves(schoolId).where('classId', isEqualTo: classId).where('status', isEqualTo: approved).get();
    return {for (final d in s.docs) if (LeaveRequest.fromDoc(d).covers(key)) '${d.data()['studentUid']}'};
  }
}
