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
///   schools/{schoolId}/focusSessions/{id}  { studentUid, subject, minutes (15 | 25 | 45), at }
///
/// Rules: a student saves only their own finished sessions (never edits or deletes them);
/// the student, their parents and the school admin read them.
class FocusService {
  static const lengths = [15, 25, 45];

  static CollectionReference<Map<String, dynamic>> _col(String schoolId) =>
      AuthService.db.collection('schools').doc(schoolId).collection('focusSessions');

  static Future<void> save(String schoolId, String subject, int minutes) => _col(schoolId).add({
        'studentUid': AuthService.profile?.uid ?? '',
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
}
