import 'package:cloud_firestore/cloud_firestore.dart';

import 'auth_service.dart';

/// A finished study session from the student's focus timer.
class FocusSession {
  FocusSession({required this.subject, required this.minutes, required this.at});

  factory FocusSession.fromMap(Map<String, dynamic> m) => FocusSession(
        subject: '${m['subject'] ?? ''}',
        minutes: (m['minutes'] as num?)?.toInt() ?? 0,
        at: (m['at'] as Timestamp?)?.toDate(),
      );

  final String subject;
  final int minutes;
  final DateTime? at;
}

/// Focus timer sessions.
///
///   schools/{schoolId}/focusSessions/{id}  { studentUid, classId, subject, minutes (15 | 25 | 45), at }
///
/// Rules: a student saves only their own finished sessions (never edits or deletes them);
/// the student, their parents, the teachers of their class and the school admin read them.
class FocusService {
  static const lengths = [15, 25, 45];

  static CollectionReference<Map<String, dynamic>> _col(String schoolId) =>
      AuthService.db.collection('schools').doc(schoolId).collection('focusSessions');

  static Future<void> save(String schoolId, String subject, int minutes) => _col(schoolId).add({
        'studentUid': AuthService.profile?.uid ?? '',
        if ((AuthService.profile?.classId ?? '').isNotEmpty) 'classId': AuthService.profile!.classId,
        'subject': subject,
        'minutes': minutes,
        'at': FieldValue.serverTimestamp(),
      });

  /// The start of this week (Monday 00:00).
  static DateTime weekStart() {
    final n = DateTime.now();
    return DateTime(n.year, n.month, n.day).subtract(Duration(days: n.weekday - 1));
  }

  /// [studentUid]'s sessions since [since], newest first.
  static Stream<List<FocusSession>> watch(String schoolId, String studentUid, DateTime since) => _col(schoolId)
      .where('studentUid', isEqualTo: studentUid)
      .where('at', isGreaterThanOrEqualTo: Timestamp.fromDate(since))
      .orderBy('at', descending: true)
      .snapshots()
      .map((s) => [for (final d in s.docs) FocusSession.fromMap(d.data())]);

  /// Focus minutes per student of [classId] since [since] (for the class's teachers).
  static Stream<Map<String, int>> watchClassMinutes(String schoolId, String classId, DateTime since) => _col(schoolId)
      .where('classId', isEqualTo: classId)
      .where('at', isGreaterThanOrEqualTo: Timestamp.fromDate(since))
      .snapshots()
      .map((s) {
        final out = <String, int>{};
        for (final d in s.docs) {
          final uid = '${d.data()['studentUid'] ?? ''}';
          out[uid] = (out[uid] ?? 0) + ((d.data()['minutes'] as num?)?.toInt() ?? 0);
        }
        return out;
      });
}
