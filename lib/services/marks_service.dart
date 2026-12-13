import 'package:cloud_firestore/cloud_firestore.dart';

import 'auth_service.dart';
import 'notification_service.dart';

/// One test or exam for one class and subject, e.g. "Unit Test 1 · Mathematics · Class 8 B · Term 1".
class Assessment {
  Assessment({
    required this.id,
    required this.classId,
    required this.subject,
    required this.name,
    required this.term,
    required this.maxMarks,
    required this.date,
    required this.published,
    required this.teacherUid,
    required this.teacherName,
  });

  factory Assessment.fromDoc(DocumentSnapshot<Map<String, dynamic>> d) {
    final m = d.data() ?? const {};
    return Assessment(
      id: d.id,
      classId: '${m['classId'] ?? ''}',
      subject: '${m['subject'] ?? ''}',
      name: '${m['name'] ?? ''}',
      term: '${m['term'] ?? ''}',
      maxMarks: (m['maxMarks'] as num?) ?? 100,
      date: '${m['date'] ?? ''}',
      published: m['published'] == true,
      teacherUid: '${m['teacherUid'] ?? ''}',
      teacherName: '${m['teacherName'] ?? ''}',
    );
  }

  final String id;
  final String classId;
  final String subject;
  final String name;
  final String term;
  final num maxMarks;

  /// "yyyy-MM-dd", or ''.
  final String date;

  /// Parents and students see the marks only once this is true.
  final bool published;
  final String teacherUid;
  final String teacherName;
}

/// One child's mark in one assessment.
class Mark {
  Mark({
    required this.studentUid,
    required this.assessmentId,
    required this.subject,
    required this.name,
    required this.term,
    required this.marks,
    required this.maxMarks,
    required this.absent,
    required this.remark,
  });

  factory Mark.fromMap(Map<String, dynamic> m) => Mark(
        studentUid: '${m['studentUid'] ?? ''}',
        assessmentId: '${m['assessmentId'] ?? ''}',
        subject: '${m['subject'] ?? ''}',
        name: '${m['name'] ?? ''}',
        term: '${m['term'] ?? ''}',
        marks: m['marks'] as num?,
        maxMarks: (m['maxMarks'] as num?) ?? 100,
        absent: m['absent'] == true,
        remark: '${m['remark'] ?? ''}',
      );

  final String studentUid;
  final String assessmentId;
  final String subject;
  final String name;
  final String term;

  /// null when not entered or absent.
  final num? marks;
  final num maxMarks;
  final bool absent;
  final String remark;
}

/// One line of a report card: a subject's total in a term.
class ReportRow {
  ReportRow({required this.subject, required this.obtained, required this.max, required this.tests});
  final String subject;
  final num obtained;
  final num max;
  final int tests;

  double get percent => max == 0 ? 0 : obtained * 100 / max;
  String get grade => MarksService.grade(percent);
}

/// Marks and report cards.
///
///   schools/{schoolId}/assessments/{assessmentId}
///     { classId, subject, name, term, maxMarks, date, published, teacherUid, teacherName, createdAt, updatedAt }
///   schools/{schoolId}/marks/{assessmentId}_{studentUid}
///     { assessmentId, studentUid, classId, subject, name, term, marks (number or null), maxMarks, absent,
///       remark, published, teacherUid, updatedAt }
///
/// Rules: a teacher creates assessments only for a class they teach, and enters marks only in their own
/// assessments, only for children of that class, between 0 and maxMarks. A parent reads only their own
/// child's marks, and only once the assessment is published.
class MarksService {
  static CollectionReference<Map<String, dynamic>> _assessments(String schoolId) =>
      AuthService.db.collection('schools').doc(schoolId).collection('assessments');

  static CollectionReference<Map<String, dynamic>> _marks(String schoolId) =>
      AuthService.db.collection('schools').doc(schoolId).collection('marks');

  static const terms = ['Term 1', 'Term 2', 'Term 3'];

  /// CBSE grade for a percentage.
  static String grade(num percent) {
    if (percent > 90) return 'A1';
    if (percent > 80) return 'A2';
    if (percent > 70) return 'B1';
    if (percent > 60) return 'B2';
    if (percent > 50) return 'C1';
    if (percent > 40) return 'C2';
    if (percent >= 33) return 'D';
    return 'E';
  }

  static String _dateKey(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  // ---------------------------------------------------------------- teachers

  /// Creates a test for one of the signed-in teacher's classes. Not published yet. Returns its id.
  static Future<String> createAssessment({
    required String schoolId,
    required String classId,
    required String subject,
    required String name,
    required String term,
    required num maxMarks,
    DateTime? date,
  }) async {
    final me = AuthService.profile;
    if (me == null) throw StateError('Not signed in');
    final ref = await _assessments(schoolId).add({
      'classId': classId,
      'subject': subject.trim(),
      'name': name.trim(),
      'term': term.trim(),
      'maxMarks': maxMarks,
      'date': date == null ? '' : _dateKey(date),
      'published': false,
      'teacherUid': me.uid,
      'teacherName': me.name,
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
    return ref.id;
  }

  /// Tests the signed-in teacher created, newest first.
  static Stream<List<Assessment>> watchMine(String schoolId) => _assessments(schoolId)
      .where('teacherUid', isEqualTo: AuthService.profile?.uid ?? '')
      .orderBy('createdAt', descending: true)
      .snapshots()
      .map((s) => [for (final d in s.docs) Assessment.fromDoc(d)]);

  /// The marks already entered for [a]: student uid -> mark.
  static Future<Map<String, Mark>> marksFor(String schoolId, Assessment a) async {
    final s = await _marks(schoolId)
        .where('classId', isEqualTo: a.classId)
        .where('assessmentId', isEqualTo: a.id)
        .get();
    return {for (final d in s.docs) '${d.data()['studentUid']}': Mark.fromMap(d.data())};
  }

  /// Saves marks for [a]. [marks]: student uid -> mark (null = not entered). [absent]: uids absent for the test.
  /// [remarks]: optional uid -> remark.
  static Future<void> saveMarks(
    String schoolId,
    Assessment a,
    Map<String, num?> marks, {
    Set<String> absent = const {},
    Map<String, String> remarks = const {},
  }) async {
    for (final e in marks.entries) {
      final v = e.value;
      if (v != null && (v < 0 || v > a.maxMarks)) {
        throw ArgumentError('Marks must be between 0 and ${a.maxMarks}.');
      }
    }
    final batch = AuthService.db.batch();
    for (final uid in {...marks.keys, ...absent}) {
      final isAbsent = absent.contains(uid);
      batch.set(_marks(schoolId).doc('${a.id}_$uid'), {
        'assessmentId': a.id,
        'studentUid': uid,
        'classId': a.classId,
        'subject': a.subject,
        'name': a.name,
        'term': a.term,
        'marks': isAbsent ? null : marks[uid],
        'maxMarks': a.maxMarks,
        'absent': isAbsent,
        'remark': (remarks[uid] ?? '').trim(),
        'published': a.published,
        'teacherUid': a.teacherUid,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    }
    await batch.commit();
  }

  /// Shows (or hides) [a]'s marks to parents and students.
  static Future<void> setPublished(String schoolId, Assessment a, bool published) async {
    final existing = await _marks(schoolId)
        .where('classId', isEqualTo: a.classId)
        .where('assessmentId', isEqualTo: a.id)
        .get();
    final batch = AuthService.db.batch();
    batch.update(_assessments(schoolId).doc(a.id), {'published': published, 'updatedAt': FieldValue.serverTimestamp()});
    for (final d in existing.docs) {
      batch.update(d.reference, {'published': published, 'updatedAt': FieldValue.serverTimestamp()});
    }
    await batch.commit();
    if (published) {
      await Future.wait([
        NotificationService.toClassParents(schoolId, a.classId,
            type: 'marks', title: 'Marks published: ${a.name} · ${a.subject}', body: '${a.term}, out of ${a.maxMarks}', section: 'Report card'),
        NotificationService.toClassStudents(schoolId, a.classId,
            type: 'marks', title: 'Marks published: ${a.name} · ${a.subject}', body: '${a.term}, out of ${a.maxMarks}', section: 'My marks'),
      ]);
    }
  }

  /// Removes [a] and all its marks.
  static Future<void> deleteAssessment(String schoolId, Assessment a) async {
    final existing = await _marks(schoolId)
        .where('classId', isEqualTo: a.classId)
        .where('assessmentId', isEqualTo: a.id)
        .get();
    final batch = AuthService.db.batch();
    for (final d in existing.docs) {
      batch.delete(d.reference);
    }
    batch.delete(_assessments(schoolId).doc(a.id));
    await batch.commit();
  }

  // ---------------------------------------------------------------- parents

  /// The published marks of [studentUid].
  static Stream<List<Mark>> watchStudentMarks(String schoolId, String studentUid) => _marks(schoolId)
      .where('studentUid', isEqualTo: studentUid)
      .where('published', isEqualTo: true)
      .snapshots()
      .map((s) => [for (final d in s.docs) Mark.fromMap(d.data())]);

  /// Builds the report card from [marks]: term -> one row per subject, subjects in A-Z order.
  /// Tests the child was absent for, or with no mark entered, are left out of the totals.
  static Map<String, List<ReportRow>> reportCard(List<Mark> marks) {
    final sums = <String, Map<String, (num, num, int)>>{};
    for (final m in marks) {
      if (m.absent || m.marks == null) continue;
      final bySubject = sums[m.term] ??= {};
      final (o, x, n) = bySubject[m.subject] ?? (0, 0, 0);
      bySubject[m.subject] = (o + m.marks!, x + m.maxMarks, n + 1);
    }
    final termNames = sums.keys.toList()
      ..sort((a, b) {
        final ia = terms.indexOf(a), ib = terms.indexOf(b);
        return (ia < 0 ? 99 : ia).compareTo(ib < 0 ? 99 : ib);
      });
    return {
      for (final t in termNames)
        t: [
          for (final e in (sums[t]!.entries.toList()..sort((a, b) => a.key.compareTo(b.key))))
            ReportRow(subject: e.key, obtained: e.value.$1, max: e.value.$2, tests: e.value.$3),
        ],
    };
  }
}
