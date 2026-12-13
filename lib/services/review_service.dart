import 'package:cloud_firestore/cloud_firestore.dart';

import 'auth_service.dart';
import 'notification_service.dart';

/// A teacher's review of one student.
class StudentReview {
  StudentReview({
    required this.id,
    required this.studentUid,
    required this.studentName,
    required this.classId,
    required this.teacherUid,
    required this.teacherName,
    required this.subject,
    required this.category,
    required this.rating,
    required this.text,
    required this.createdAt,
  });

  factory StudentReview.fromDoc(DocumentSnapshot<Map<String, dynamic>> d) {
    final m = d.data() ?? const {};
    return StudentReview(
      id: d.id,
      studentUid: '${m['studentUid'] ?? ''}',
      studentName: '${m['studentName'] ?? ''}',
      classId: '${m['classId'] ?? ''}',
      teacherUid: '${m['teacherUid'] ?? ''}',
      teacherName: '${m['teacherName'] ?? ''}',
      subject: '${m['subject'] ?? ''}',
      category: '${m['category'] ?? ''}',
      rating: (m['rating'] as num?)?.toInt() ?? 0,
      text: '${m['text'] ?? ''}',
      createdAt: (m['createdAt'] as Timestamp?)?.toDate(),
    );
  }

  final String id;
  final String studentUid;
  final String studentName;
  final String classId;
  final String teacherUid;
  final String teacherName;
  final String subject;
  final String category;

  /// 1 to 5 stars.
  final int rating;
  final String text;
  final DateTime? createdAt;
}

/// Teachers' reviews of students, which the students' parents read.
///
///   schools/{schoolId}/studentReviews/{id}
///     { studentUid, studentName, classId, teacherUid, teacherName, subject, category,
///       rating: 1-5, text, createdAt, updatedAt }
///
/// Rules: a teacher reviews only students of a class they teach, and changes or removes only their own
/// reviews. The child's parents, the class's teachers and the school admin read them.
class ReviewService {
  static const categories = ['Academics', 'Behaviour', 'Participation', 'Homework', 'Other'];

  static CollectionReference<Map<String, dynamic>> _reviews(String schoolId) =>
      AuthService.db.collection('schools').doc(schoolId).collection('studentReviews');

  static void _check(int rating, String text, String category) {
    if (rating < 1 || rating > 5) throw ArgumentError('Choose 1 to 5 stars.');
    if (text.trim().isEmpty) throw ArgumentError('Please write the review.');
    if (text.trim().length > 1000) throw ArgumentError('A review can be at most 1000 characters.');
    if (!categories.contains(category)) throw ArgumentError('Choose a category.');
  }

  /// Writes a review of a student as the signed-in teacher.
  static Future<void> add({
    required String schoolId,
    required String studentUid,
    required String studentName,
    required String classId,
    required String subject,
    required String category,
    required int rating,
    required String text,
  }) async {
    final me = AuthService.profile;
    if (me == null) throw StateError('Not signed in');
    _check(rating, text, category);
    await _reviews(schoolId).add({
      'studentUid': studentUid,
      'studentName': studentName,
      'classId': classId,
      'teacherUid': me.uid,
      'teacherName': me.name,
      'subject': subject.trim(),
      'category': category,
      'rating': rating,
      'text': text.trim(),
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
    await NotificationService.toParentOf(schoolId, studentUid,
        type: 'review', title: 'New review from ${me.name}', body: '$subject · $category · $rating stars', section: 'Teacher reviews');
  }

  /// Changes the signed-in teacher's own review.
  static Future<void> edit(String schoolId, String reviewId, {required String category, required int rating, required String text}) {
    _check(rating, text, category);
    return _reviews(schoolId).doc(reviewId).update({
      'category': category,
      'rating': rating,
      'text': text.trim(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  static Future<void> delete(String schoolId, String reviewId) => _reviews(schoolId).doc(reviewId).delete();

  /// Reviews the signed-in teacher wrote, newest first.
  static Stream<List<StudentReview>> watchMine(String schoolId) => _reviews(schoolId)
      .where('teacherUid', isEqualTo: AuthService.profile?.uid ?? '')
      .orderBy('createdAt', descending: true)
      .snapshots()
      .map((s) => [for (final d in s.docs) StudentReview.fromDoc(d)]);

  /// Reviews of one student (for their parents), newest first.
  static Stream<List<StudentReview>> watchForStudent(String schoolId, String studentUid) => _reviews(schoolId)
      .where('studentUid', isEqualTo: studentUid)
      .orderBy('createdAt', descending: true)
      .snapshots()
      .map((s) => [for (final d in s.docs) StudentReview.fromDoc(d)]);
}
