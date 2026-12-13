import 'package:cloud_firestore/cloud_firestore.dart';

import 'auth_service.dart';

/// One period in a class timetable.
class Period {
  Period({required this.start, required this.end, required this.subject, required this.teacherName, this.teacherUid = ''});

  final String start; // "09:00"
  final String end; // "09:45"
  final String subject;
  final String teacherName;
  final String teacherUid;

  factory Period.fromMap(Map<String, dynamic> m) => Period(
        start: '${m['start'] ?? ''}',
        end: '${m['end'] ?? ''}',
        subject: '${m['subject'] ?? ''}',
        teacherName: '${m['teacherName'] ?? ''}',
        teacherUid: '${m['teacherUid'] ?? ''}',
      );

  Map<String, dynamic> toMap() => {
        'start': start,
        'end': end,
        'subject': subject,
        'teacherName': teacherName,
        'teacherUid': teacherUid,
      };
}

/// Class timetables, stored at schools/{schoolId}/timetables/{classId}:
///   { className, section, days: { Mon: [period, ...], Tue: [...], ... }, updatedByName, updatedAt }
/// Teachers write them; every student whose class and section match reads the same document.
class TimetableService {
  static const days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'];

  /// "Class 8" + "B" -> "class-8-B". Matches the ids in schools/{id}/classes.
  static String classIdFor(String className, String section) {
    final number = className.replaceAll(RegExp('[^0-9]'), '');
    final name = number.isEmpty ? className.trim().toLowerCase().replaceAll(RegExp('[^a-z0-9]+'), '-') : number;
    return 'class-$name-${section.trim().toUpperCase()}';
  }

  /// "class-8-B" -> "Class 8 B"
  static String labelFor(String classId) {
    final parts = classId.replaceFirst('class-', '').split('-');
    if (parts.length < 2) return classId;
    return 'Class ${parts.sublist(0, parts.length - 1).join(' ')} ${parts.last}';
  }

  /// Today's day key, or Mon on Sunday.
  static String today() {
    final i = DateTime.now().weekday - 1; // Mon = 0
    return i < days.length ? days[i] : days.first;
  }

  static DocumentReference<Map<String, dynamic>> _doc(String schoolId, String classId) =>
      AuthService.db.collection('schools').doc(schoolId).collection('timetables').doc(classId);

  static Stream<Map<String, List<Period>>> watch(String schoolId, String classId) =>
      _doc(schoolId, classId).snapshots().map((s) {
        final raw = (s.data()?['days'] as Map<String, dynamic>?) ?? {};
        return {
          for (final d in days)
            d: [
              for (final p in (raw[d] as List<dynamic>? ?? const []))
                if (p is Map<String, dynamic>) Period.fromMap(p),
            ]..sort((a, b) => a.start.compareTo(b.start)),
        };
      });

  /// Replaces one day's periods.
  static Future<void> saveDay(String schoolId, String classId, String day, List<Period> periods) {
    final parts = labelFor(classId).split(' ');
    return _doc(schoolId, classId).set({
      'className': parts.length > 2 ? parts.sublist(0, parts.length - 1).join(' ') : classId,
      'section': parts.last,
      'days': {day: [for (final p in periods) p.toMap()]},
      'updatedByName': AuthService.profile?.name ?? '',
      'updatedBy': AuthService.profile?.uid ?? '',
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  /// The signed-in teacher's classes, subject and the classes they are in charge of (from users/{uid}).
  static Future<TeacherInfo> teacherInfo() async {
    final uid = AuthService.profile?.uid;
    if (uid == null) return (classes: <String>[], subject: '', inChargeOf: '', inCharge: <String>[]);
    final d = (await AuthService.db.collection('users').doc(uid).get()).data() ?? {};
    final first = '${d['classTeacherOf'] ?? ''}';
    final all = [for (final c in (d['classTeacherOfAll'] as List<dynamic>? ?? const [])) '$c'];
    final inCharge = all.isNotEmpty ? all : [if (first.isNotEmpty) first];
    return (
      classes: [for (final c in (d['classes'] as List<dynamic>? ?? const [])) '$c'],
      subject: '${d['subject'] ?? ''}',
      inChargeOf: inCharge.isEmpty ? '' : inCharge.first,
      inCharge: inCharge,
    );
  }

  /// The class record: its in-charge and which teacher teaches each subject.
  static Future<ClassInfo> classInfo(String schoolId, String classId) async {
    final d = (await AuthService.db.collection('schools').doc(schoolId).collection('classes').doc(classId).get()).data() ?? {};
    return ClassInfo(
      classTeacherUid: '${d['classTeacherUid'] ?? ''}',
      classTeacherName: '${d['classTeacherName'] ?? ''}',
      subjects: [
        for (final s in (d['subjects'] as List<dynamic>? ?? const []))
          if (s is Map<String, dynamic>)
            (subject: '${s['subject'] ?? ''}', teacherName: '${s['teacherName'] ?? ''}', teacherUid: '${s['teacherUid'] ?? ''}'),
      ],
    );
  }

  /// The teacher's next period today (any class), e.g. (time: "10:45", where: "Science · Class 8 B"), or null.
  static Future<({String time, String where})?> nextFor(String schoolId, String teacherUid) async {
    if (DateTime.now().weekday > days.length) return null; // Sunday
    final t = DateTime.now();
    final now = '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
    final all = await AuthService.db.collection('schools').doc(schoolId).collection('timetables').get();
    ({String time, String where})? best;
    for (final doc in all.docs) {
      final list = ((doc.data()['days'] as Map<String, dynamic>?)?[today()] as List<dynamic>?) ?? const [];
      for (final raw in list) {
        if (raw is! Map<String, dynamic>) continue;
        final p = Period.fromMap(raw);
        if (p.teacherUid != teacherUid || p.end.compareTo(now) <= 0) continue;
        if (best == null || p.start.compareTo(best.time) < 0) best = (time: p.start, where: '${p.subject} · ${labelFor(doc.id)}');
      }
    }
    return best;
  }

  static bool _overlaps(Period a, String start, String end) => start.compareTo(a.end) < 0 && a.start.compareTo(end) < 0;

  /// Why [p] cannot go on [day] of [classId], or null if it can. Checks the class's other periods
  /// ([sameDay], without the one being edited) and the teacher's periods in every other class.
  static Future<String?> clash(String schoolId, String classId, String day, Period p, List<Period> sameDay) async {
    for (final o in sameDay) {
      if (_overlaps(o, p.start, p.end)) return '${o.start}–${o.end} is already taken by ${o.subject} in this class.';
    }
    final others = await AuthService.db.collection('schools').doc(schoolId).collection('timetables').get();
    for (final doc in others.docs) {
      if (doc.id == classId) continue;
      final list = ((doc.data()['days'] as Map<String, dynamic>?)?[day] as List<dynamic>?) ?? const [];
      for (final raw in list) {
        if (raw is! Map<String, dynamic>) continue;
        final o = Period.fromMap(raw);
        final sameTeacher = p.teacherUid.isNotEmpty ? o.teacherUid == p.teacherUid : o.teacherName == p.teacherName;
        if (sameTeacher && _overlaps(o, p.start, p.end)) {
          return '${p.teacherName} already teaches ${labelFor(doc.id)} at ${o.start}–${o.end} on $day.';
        }
      }
    }
    return null;
  }
}

/// A teacher's classes and subject. [inCharge] lists every class they are the class teacher of
/// (a teacher can be class teacher of more than one); [inChargeOf] is the first of them, or ''.
typedef TeacherInfo = ({List<String> classes, String subject, String inChargeOf, List<String> inCharge});

class ClassInfo {
  ClassInfo({required this.classTeacherUid, required this.classTeacherName, required this.subjects});
  final String classTeacherUid;
  final String classTeacherName;
  final List<({String subject, String teacherName, String teacherUid})> subjects;

  List<String> get subjectNames => {for (final s in subjects) s.subject}.toList();
  List<({String subject, String teacherName, String teacherUid})> teachersFor(String subject) =>
      [for (final s in subjects) if (s.subject == subject) s];
}
