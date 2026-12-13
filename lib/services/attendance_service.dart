import 'package:cloud_firestore/cloud_firestore.dart';

import 'auth_service.dart';
import 'notification_service.dart';

/// A student on a class list (from schools/{id}/classes/{classId}.students).
typedef ClassStudent = ({String uid, String name, String rollNo});

/// Daily attendance, one document per class per day:
///   schools/{schoolId}/attendance/{classId}_{yyyy-MM-dd}
///   { classId, date, present: {uid: true/false}, names: {uid: name}, markedBy, markedByName, updatedAt }
///
/// Each save also writes a private month record per student, which is what parents read
/// (they never see classmates' attendance):
///   schools/{schoolId}/studentAttendance/{studentUid}_{yyyy-MM}
///   { studentUid, classId, month: "2026-12", days: {"7": "Present", "8": "Absent", "9": "Leave"}, updatedAt }
/// Only the class in-charge (or the school admin) can save; the rules check this.
class AttendanceService {
  static String dateKey(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  static DocumentReference<Map<String, dynamic>> _doc(String schoolId, String classId, DateTime day) =>
      AuthService.db.collection('schools').doc(schoolId).collection('attendance').doc('${classId}_${dateKey(day)}');

  /// The students of a class, sorted by roll number.
  static Future<List<ClassStudent>> students(String schoolId, String classId) async {
    final d = (await AuthService.db.collection('schools').doc(schoolId).collection('classes').doc(classId).get()).data() ?? {};
    final list = <ClassStudent>[
      for (final s in (d['students'] as List<dynamic>? ?? const []))
        if (s is Map<String, dynamic>) (uid: '${s['uid'] ?? ''}', name: '${s['name'] ?? ''}', rollNo: '${s['rollNo'] ?? ''}'),
    ];
    list.sort((a, b) => (int.tryParse(a.rollNo) ?? 0).compareTo(int.tryParse(b.rollNo) ?? 0));
    return list;
  }

  /// Saved attendance for that day (uid -> present), or null if not taken yet.
  static Future<Map<String, bool>?> load(String schoolId, String classId, DateTime day) async {
    final s = await _doc(schoolId, classId, day).get();
    final raw = s.data()?['present'] as Map<String, dynamic>?;
    if (raw == null) return null;
    return {for (final e in raw.entries) e.key: e.value == true};
  }

  /// "2026-12"
  static String monthKey(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}';

  static DocumentReference<Map<String, dynamic>> _studentMonth(String schoolId, String studentUid, DateTime month) =>
      AuthService.db.collection('schools').doc(schoolId).collection('studentAttendance').doc('${studentUid}_${monthKey(month)}');

  /// Saves the class's attendance for [day], and each student's own month record, in one batch.
  /// Children in [onLeave] (approved leave that day) who are absent are recorded as "Leave".
  static Future<void> save(String schoolId, String classId, DateTime day, List<ClassStudent> students, Map<String, bool> present,
      {Set<String> onLeave = const {}}) async {
    final batch = AuthService.db.batch();
    batch.set(_doc(schoolId, classId, day), {
      'classId': classId,
      'date': dateKey(day),
      'present': {for (final s in students) s.uid: present[s.uid] ?? true},
      'names': {for (final s in students) s.uid: s.name},
      'markedBy': AuthService.profile?.uid ?? '',
      'markedByName': AuthService.profile?.name ?? '',
      'updatedAt': FieldValue.serverTimestamp(),
    });
    for (final s in students) {
      batch.set(
        _studentMonth(schoolId, s.uid, day),
        {
          'studentUid': s.uid,
          'classId': classId,
          'month': monthKey(day),
          'days': {'${day.day}': (present[s.uid] ?? true) ? 'Present' : (onLeave.contains(s.uid) ? 'Leave' : 'Absent')},
          'updatedAt': FieldValue.serverTimestamp(),
        },
        SetOptions(merge: true), // merges into the month's other days
      );
    }
    await batch.commit();
    // Tell the parents of children marked absent (not those on approved leave).
    await Future.wait([
      for (final s in students)
        if (present[s.uid] == false && !onLeave.contains(s.uid))
          NotificationService.toParentOf(schoolId, s.uid,
              type: 'attendance', title: '${s.name} was marked absent', body: 'On ${dateKey(day)}', section: 'Attendance'),
    ]);
  }

  /// One student's attendance for the month of [month]: day of month -> "Present" / "Absent".
  /// Empty if nothing was marked that month. Parents call this for their own child.
  static Future<Map<int, String>> studentMonth(String schoolId, String studentUid, DateTime month) async {
    final s = await _studentMonth(schoolId, studentUid, month).get();
    final days = s.data()?['days'] as Map<String, dynamic>? ?? const {};
    return {for (final e in days.entries) if (int.tryParse(e.key) != null) int.parse(e.key): '${e.value}'};
  }
}
