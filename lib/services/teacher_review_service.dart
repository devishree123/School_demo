import 'package:cloud_firestore/cloud_firestore.dart';

import 'auth_service.dart';
import 'notification_service.dart';
import 'timetable_service.dart';

/// A student's review of one of their teachers (seen by the student and the school admin).
class TeacherReview {
  TeacherReview({
    required this.id,
    required this.teacherUid,
    required this.teacherName,
    required this.subject,
    required this.classId,
    required this.studentUid,
    required this.studentName,
    required this.rating,
    required this.text,
    required this.status,
    required this.createdAt,
  });

  factory TeacherReview.fromDoc(DocumentSnapshot<Map<String, dynamic>> d) {
    final m = d.data() ?? const {};
    return TeacherReview(
      id: d.id,
      teacherUid: '${m['teacherUid'] ?? ''}',
      teacherName: '${m['teacherName'] ?? ''}',
      subject: '${m['subject'] ?? ''}',
      classId: '${m['classId'] ?? ''}',
      studentUid: '${m['studentUid'] ?? ''}',
      studentName: '${m['studentName'] ?? ''}',
      rating: (m['rating'] as num?)?.toInt() ?? 0,
      text: '${m['text'] ?? ''}',
      status: '${m['status'] ?? 'pending'}',
      createdAt: (m['createdAt'] as Timestamp?)?.toDate(),
    );
  }

  final String id;
  final String teacherUid;
  final String teacherName;
  final String subject;
  final String classId;
  final String studentUid;
  final String studentName;
  final int rating;
  final String text;

  /// pending, approved or rejected.
  final String status;
  final DateTime? createdAt;
}

/// An approved review as the teacher sees it: no student name or class.
class TeacherFeedback {
  TeacherFeedback({required this.subject, required this.rating, required this.text, required this.at});

  factory TeacherFeedback.fromDoc(DocumentSnapshot<Map<String, dynamic>> d) {
    final m = d.data() ?? const {};
    return TeacherFeedback(
      subject: '${m['subject'] ?? ''}',
      rating: (m['rating'] as num?)?.toInt() ?? 0,
      text: '${m['text'] ?? ''}',
      at: (m['approvedAt'] as Timestamp?)?.toDate(),
    );
  }

  final String subject;
  final int rating;
  final String text;
  final DateTime? at;
}

/// Students rate their teachers; the school admin approves; the teacher then sees it without the student's name.
///
///   schools/{s}/teacherReviews/{studentUid}_{teacherUid}
///     { teacherUid, teacherName, subject, classId, studentUid, studentName, rating 1-5, text, status, createdAt, decidedAt }
///   schools/{s}/teacherFeedback/{same id}   (written by the admin on approval)
///     { reviewId, teacherUid, subject, rating, text, approvedAt }
///
/// One review per student per teacher: writing again replaces it and it waits for the admin again.
class TeacherReviewService {
  static CollectionReference<Map<String, dynamic>> _col(String s, String name) =>
      AuthService.db.collection('schools').doc(s).collection(name);

  /// The teachers of the student's class: the in-charge and every subject teacher.
  static Future<List<({String uid, String name, String subject})>> teachersOf(String schoolId, String classId) async {
    final info = await TimetableService.classInfo(schoolId, classId);
    final out = <String, ({String uid, String name, String subject})>{};
    for (final s in info.subjects) {
      if (s.teacherUid.isEmpty) continue;
      final had = out[s.teacherUid];
      out[s.teacherUid] = (uid: s.teacherUid, name: s.teacherName, subject: had == null ? s.subject : '${had.subject}, ${s.subject}');
    }
    if (info.classTeacherUid.isNotEmpty) {
      out.putIfAbsent(info.classTeacherUid, () => (uid: info.classTeacherUid, name: info.classTeacherName, subject: 'Class in-charge'));
    }
    return out.values.toList()..sort((a, b) => a.name.compareTo(b.name));
  }

  // ---------------------------------------------------------------- students

  static Future<void> submit(String schoolId,
      {required String classId,
      required String teacherUid,
      required String teacherName,
      required String subject,
      required int rating,
      required String text}) {
    final p = AuthService.profile!;
    if (rating < 1 || rating > 5) throw ArgumentError('Choose 1 to 5 stars.');
    if (text.trim().length > 1000) throw ArgumentError('A review can be at most 1000 characters.');
    return _col(schoolId, 'teacherReviews').doc('${p.uid}_$teacherUid').set({
      'teacherUid': teacherUid,
      'teacherName': teacherName,
      'subject': subject.length > 100 ? subject.substring(0, 100) : subject,
      'classId': classId,
      'studentUid': p.uid,
      'studentName': p.name,
      'rating': rating,
      'text': text.trim(),
      'status': 'pending',
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  static Stream<List<TeacherReview>> watchMine(String schoolId) => _col(schoolId, 'teacherReviews')
      .where('studentUid', isEqualTo: AuthService.profile?.uid)
      .snapshots()
      .map((s) => s.docs.map(TeacherReview.fromDoc).toList()..sort((a, b) => a.teacherName.compareTo(b.teacherName)));

  // ---------------------------------------------------------------- admin

  /// Every review in the school, waiting ones first, then newest first.
  static Stream<List<TeacherReview>> watchAll(String schoolId) => _col(schoolId, 'teacherReviews').snapshots().map((s) {
        final l = s.docs.map(TeacherReview.fromDoc).toList();
        int rank(TeacherReview r) => r.status == 'pending' ? 0 : 1;
        l.sort((a, b) {
          final c = rank(a).compareTo(rank(b));
          if (c != 0) return c;
          return (b.createdAt ?? DateTime(2100)).compareTo(a.createdAt ?? DateTime(2100));
        });
        return l;
      });

  static Future<void> approve(String schoolId, TeacherReview r) async {
    final batch = AuthService.db.batch()
      ..update(_col(schoolId, 'teacherReviews').doc(r.id), {'status': 'approved', 'decidedAt': FieldValue.serverTimestamp()})
      ..set(_col(schoolId, 'teacherFeedback').doc(r.id), {
        'reviewId': r.id,
        'teacherUid': r.teacherUid,
        'subject': r.subject,
        'rating': r.rating,
        'text': r.text,
        'approvedAt': FieldValue.serverTimestamp(),
      });
    await batch.commit();
    await NotificationService.toUser(schoolId, r.teacherUid,
        type: 'review', title: 'New feedback from a student', body: '${r.rating} stars', section: 'Feedback from students');
  }

  /// Not shown to the teacher. Any earlier approved version is taken down too.
  static Future<void> reject(String schoolId, TeacherReview r) async {
    final batch = AuthService.db.batch()
      ..update(_col(schoolId, 'teacherReviews').doc(r.id), {'status': 'rejected', 'decidedAt': FieldValue.serverTimestamp()})
      ..delete(_col(schoolId, 'teacherFeedback').doc(r.id));
    await batch.commit();
  }

  // ---------------------------------------------------------------- teachers

  static Stream<List<TeacherFeedback>> watchFeedback(String schoolId) => _col(schoolId, 'teacherFeedback')
      .where('teacherUid', isEqualTo: AuthService.profile?.uid)
      .orderBy('approvedAt', descending: true)
      .snapshots()
      .map((s) => s.docs.map(TeacherFeedback.fromDoc).toList());
}
