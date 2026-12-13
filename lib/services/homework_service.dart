import 'package:cloud_firestore/cloud_firestore.dart';

import 'auth_service.dart';
import 'file_service.dart';
import 'notification_service.dart';

/// One piece of homework for one class.
class Homework {
  Homework({
    required this.id,
    required this.classId,
    required this.subject,
    required this.task,
    required this.dueDate,
    required this.dueText,
    required this.teacherUid,
    required this.teacherName,
    required this.createdAt,
    this.attachments = const [],
  });

  factory Homework.fromDoc(DocumentSnapshot<Map<String, dynamic>> d) {
    final m = d.data() ?? const {};
    return Homework(
      id: d.id,
      classId: '${m['classId'] ?? ''}',
      subject: '${m['subject'] ?? ''}',
      task: '${m['task'] ?? ''}',
      dueDate: '${m['dueDate'] ?? ''}',
      dueText: '${m['dueText'] ?? ''}',
      teacherUid: '${m['teacherUid'] ?? ''}',
      teacherName: '${m['teacherName'] ?? ''}',
      createdAt: (m['createdAt'] as Timestamp?)?.toDate(),
      attachments: StoredFile.listFrom(m['attachments']),
    );
  }

  final String id;
  final String classId;
  final String subject;
  final String task;

  /// "yyyy-MM-dd", or '' when no date was set.
  final String dueDate;

  /// What the teacher typed, e.g. "Friday" (shown when there is no date).
  final String dueText;
  final String teacherUid;
  final String teacherName;
  final DateTime? createdAt;

  /// Files the teacher attached (Firebase Storage).
  final List<StoredFile> attachments;

  /// What to show as the due date.
  String get due => dueDate.isNotEmpty ? dueDate : (dueText.isNotEmpty ? dueText : 'Not set');
}

/// Homework that teachers post and parents tick off.
///
///   schools/{schoolId}/homework/{homeworkId}
///     { classId, subject, task, dueDate: "yyyy-MM-dd" or "", dueText, teacherUid, teacherName, createdAt, updatedAt }
///   schools/{schoolId}/homeworkStatus/{homeworkId}_{studentUid}
///     { homeworkId, studentUid, classId, done: true/false, by: uid of who ticked it, updatedAt }
///
/// Rules: a teacher posts only to a class they teach and changes only their own homework.
/// A parent reads their child's class's homework and ticks only their own child's status.
/// The class teacher and subject teachers of that class see every child's status.
class HomeworkService {
  static CollectionReference<Map<String, dynamic>> _homework(String schoolId) =>
      AuthService.db.collection('schools').doc(schoolId).collection('homework');

  static CollectionReference<Map<String, dynamic>> _status(String schoolId) =>
      AuthService.db.collection('schools').doc(schoolId).collection('homeworkStatus');

  static String _dateKey(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  // ---------------------------------------------------------------- teachers

  /// Posts homework to [classId] as the signed-in teacher. Returns the new homework id.
  static Future<String> post({
    required String schoolId,
    required String classId,
    required String subject,
    required String task,
    DateTime? dueDate,
    String dueText = '',
  }) async {
    final me = AuthService.profile;
    if (me == null) throw StateError('Not signed in');
    final ref = await _homework(schoolId).add({
      'classId': classId,
      'subject': subject.trim(),
      'task': task.trim(),
      'dueDate': dueDate == null ? '' : _dateKey(dueDate),
      'dueText': dueText.trim(),
      'teacherUid': me.uid,
      'teacherName': me.name,
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
    await Future.wait([
      NotificationService.toClassParents(schoolId, classId,
          type: 'homework', title: 'New homework: ${subject.trim()}', body: task, section: 'Homework'),
      NotificationService.toClassStudents(schoolId, classId,
          type: 'homework', title: 'New homework: ${subject.trim()}', body: task, section: 'Homework'),
    ]);
    return ref.id;
  }

  /// Changes the task or due date of the teacher's own homework.
  static Future<void> edit(String schoolId, String homeworkId, {String? task, DateTime? dueDate, String? dueText}) =>
      _homework(schoolId).doc(homeworkId).update({
        if (task != null) 'task': task.trim(),
        if (dueDate != null) 'dueDate': _dateKey(dueDate),
        if (dueText != null) 'dueText': dueText.trim(),
        'updatedAt': FieldValue.serverTimestamp(),
      });

  /// Removes the teacher's own homework.
  static Future<void> delete(String schoolId, String homeworkId) => _homework(schoolId).doc(homeworkId).delete();

  /// Homework the signed-in teacher posted, newest first.
  static Stream<List<Homework>> watchMine(String schoolId) {
    final uid = AuthService.profile?.uid ?? '';
    return _homework(schoolId)
        .where('teacherUid', isEqualTo: uid)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((s) => [for (final d in s.docs) Homework.fromDoc(d)]);
  }

  /// How many children of the class have ticked [homeworkId] done: (done, of the class).
  static Future<({int done, int total})> progress(String schoolId, String homeworkId, String classId) async {
    final cls = await AuthService.db.collection('schools').doc(schoolId).collection('classes').doc(classId).get();
    final total = (cls.data()?['studentUids'] as List<dynamic>? ?? const []).length;
    final done = await _status(schoolId)
        .where('classId', isEqualTo: classId)
        .where('homeworkId', isEqualTo: homeworkId)
        .where('done', isEqualTo: true)
        .count()
        .get();
    return (done: done.count ?? 0, total: total);
  }

  // ---------------------------------------------------------------- parents (and teachers of the class)

  /// The homework of [classId], newest first.
  static Stream<List<Homework>> watchClass(String schoolId, String classId) => _homework(schoolId)
      .where('classId', isEqualTo: classId)
      .orderBy('createdAt', descending: true)
      .snapshots()
      .map((s) => [for (final d in s.docs) Homework.fromDoc(d)]);

  /// Which homework [studentUid] has done: homework id -> true.
  static Stream<Map<String, bool>> watchDone(String schoolId, String studentUid) => _status(schoolId)
      .where('studentUid', isEqualTo: studentUid)
      .snapshots()
      .map((s) => {for (final d in s.docs) '${d.data()['homeworkId']}': d.data()['done'] == true});

  /// Ticks (or unticks) [hw] as done for [studentUid]. A parent may do this only for their own child.
  static Future<void> setDone(String schoolId, Homework hw, String studentUid, bool done) =>
      _status(schoolId).doc('${hw.id}_$studentUid').set({
        'homeworkId': hw.id,
        'studentUid': studentUid,
        'classId': hw.classId,
        'done': done,
        'by': AuthService.user?.uid ?? '',
        'updatedAt': FieldValue.serverTimestamp(),
      });
}
