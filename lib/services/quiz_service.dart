import 'package:cloud_firestore/cloud_firestore.dart';

import 'auth_service.dart';
import 'notification_service.dart';

/// One multiple-choice question.
class QuizQuestion {
  const QuizQuestion(this.text, this.options);
  final String text;
  final List<String> options;

  Map<String, dynamic> toMap() => {'q': text, 'options': options};

  static List<QuizQuestion> listFrom(Object? v) => [
        for (final m in (v is List ? v : const []))
          if (m is Map) QuizQuestion('${m['q'] ?? ''}', [for (final o in (m['options'] as List? ?? const [])) '$o']),
      ];
}

/// An online test for one class. The correct answers are not in here (see [QuizService]).
class Quiz {
  Quiz({
    required this.id,
    required this.classId,
    required this.subject,
    required this.title,
    required this.questions,
    required this.resultsOpen,
    required this.teacherUid,
    required this.teacherName,
    required this.createdAt,
  });

  factory Quiz.fromDoc(DocumentSnapshot<Map<String, dynamic>> d) {
    final m = d.data() ?? const {};
    return Quiz(
      id: d.id,
      classId: '${m['classId'] ?? ''}',
      subject: '${m['subject'] ?? ''}',
      title: '${m['title'] ?? ''}',
      questions: QuizQuestion.listFrom(m['questions']),
      resultsOpen: m['resultsOpen'] == true,
      teacherUid: '${m['teacherUid'] ?? ''}',
      teacherName: '${m['teacherName'] ?? ''}',
      createdAt: (m['createdAt'] as Timestamp?)?.toDate(),
    );
  }

  final String id;
  final String classId;
  final String subject;
  final String title;
  final List<QuizQuestion> questions;

  /// Whether students may see their score (and the right answers) once they have submitted.
  final bool resultsOpen;
  final String teacherUid;
  final String teacherName;
  final DateTime? createdAt;
}

/// One student's answers to one quiz (index of the chosen option per question).
class QuizSubmission {
  QuizSubmission({required this.quizId, required this.studentUid, required this.studentName, required this.answers, this.at});

  factory QuizSubmission.fromDoc(DocumentSnapshot<Map<String, dynamic>> d) {
    final m = d.data() ?? const {};
    return QuizSubmission(
      quizId: '${m['quizId'] ?? ''}',
      studentUid: '${m['studentUid'] ?? ''}',
      studentName: '${m['studentName'] ?? ''}',
      answers: [for (final a in (m['answers'] as List? ?? const [])) (a as num).toInt()],
      at: (m['submittedAt'] as Timestamp?)?.toDate(),
    );
  }

  final String quizId;
  final String studentUid;
  final String studentName;
  final List<int> answers;
  final DateTime? at;
}

/// Online quizzes, marked automatically against an answer key that students cannot read.
///
///   schools/{s}/quizzes/{id}          { classId, subject, title, questions: [{q, options}], resultsOpen, teacherUid, teacherName, createdAt }
///   schools/{s}/quizKeys/{id}         { classId, teacherUid, answers: [index of right option] }
///   schools/{s}/quizSubmissions/{id}_{studentUid}  { quizId, classId, studentUid, studentName, answers, submittedAt }
///
/// A student submits once. The score is worked out from the stored answers and the key, so it
/// cannot be faked. Students read the key only after submitting, and only if the teacher has
/// results open.
class QuizService {
  static CollectionReference<Map<String, dynamic>> _col(String s, String name) =>
      AuthService.db.collection('schools').doc(s).collection(name);

  static const maxQuestions = 20;

  /// Right answers out of the total.
  static int score(List<int> answers, List<int> key) {
    var n = 0;
    for (var i = 0; i < key.length && i < answers.length; i++) {
      if (answers[i] == key[i]) n++;
    }
    return n;
  }

  // ---------------------------------------------------------------- teachers

  static Future<void> create(String schoolId,
      {required String classId,
      required String subject,
      required String title,
      required List<QuizQuestion> questions,
      required List<int> answers,
      required bool resultsOpen}) async {
    final p = AuthService.profile!;
    final ref = _col(schoolId, 'quizzes').doc();
    final batch = AuthService.db.batch()
      ..set(ref, {
        'classId': classId,
        'subject': subject,
        'title': title,
        'questions': [for (final q in questions) q.toMap()],
        'resultsOpen': resultsOpen,
        'teacherUid': p.uid,
        'teacherName': p.name,
        'createdAt': FieldValue.serverTimestamp(),
      })
      ..set(_col(schoolId, 'quizKeys').doc(ref.id), {'classId': classId, 'teacherUid': p.uid, 'answers': answers});
    await batch.commit();
    await NotificationService.toClassStudents(schoolId, classId,
        type: 'test', title: 'New test: $title', body: '$subject · ${questions.length} questions', section: 'Tests');
  }

  static Future<void> setResultsOpen(String schoolId, String quizId, bool open) =>
      _col(schoolId, 'quizzes').doc(quizId).update({'resultsOpen': open});

  static Future<void> delete(String schoolId, Quiz q) async {
    final subs = await _col(schoolId, 'quizSubmissions')
        .where('quizId', isEqualTo: q.id)
        .where('classId', isEqualTo: q.classId)
        .get();
    final batch = AuthService.db.batch();
    for (final d in subs.docs) {
      batch.delete(d.reference);
    }
    batch
      ..delete(_col(schoolId, 'quizKeys').doc(q.id))
      ..delete(_col(schoolId, 'quizzes').doc(q.id));
    await batch.commit();
  }

  static Stream<List<Quiz>> watchMine(String schoolId) => _col(schoolId, 'quizzes')
      .where('teacherUid', isEqualTo: AuthService.profile?.uid)
      .orderBy('createdAt', descending: true)
      .snapshots()
      .map((s) => s.docs.map(Quiz.fromDoc).toList());

  static Stream<List<QuizSubmission>> watchSubmissions(String schoolId, Quiz q) => _col(schoolId, 'quizSubmissions')
      .where('quizId', isEqualTo: q.id)
      .where('classId', isEqualTo: q.classId)
      .snapshots()
      .map((s) => s.docs.map(QuizSubmission.fromDoc).toList()..sort((a, b) => a.studentName.compareTo(b.studentName)));

  // ---------------------------------------------------------------- both

  /// The answer key; null when the reader is not allowed to see it yet.
  static Future<List<int>?> key(String schoolId, String quizId) async {
    try {
      final d = await _col(schoolId, 'quizKeys').doc(quizId).get();
      return [for (final a in (d.data()?['answers'] as List? ?? const [])) (a as num).toInt()];
    } on FirebaseException catch (e) {
      if (e.code == 'permission-denied') return null;
      rethrow;
    }
  }

  // ---------------------------------------------------------------- students

  static Stream<List<Quiz>> watchClass(String schoolId, String classId) => _col(schoolId, 'quizzes')
      .where('classId', isEqualTo: classId)
      .orderBy('createdAt', descending: true)
      .snapshots()
      .map((s) => s.docs.map(Quiz.fromDoc).toList());

  /// The signed-in student's submissions, by quiz id.
  static Stream<Map<String, QuizSubmission>> watchMySubmissions(String schoolId) => _col(schoolId, 'quizSubmissions')
      .where('studentUid', isEqualTo: AuthService.profile?.uid)
      .snapshots()
      .map((s) => {for (final d in s.docs) '${d.data()['quizId']}': QuizSubmission.fromDoc(d)});

  /// One student's submissions (for their parent), by quiz id.
  static Stream<Map<String, QuizSubmission>> watchStudentSubmissions(String schoolId, String studentUid) =>
      _col(schoolId, 'quizSubmissions')
          .where('studentUid', isEqualTo: studentUid)
          .snapshots()
          .map((s) => {for (final d in s.docs) '${d.data()['quizId']}': QuizSubmission.fromDoc(d)});

  /// One quiz, or null if it was deleted or cannot be read.
  static Future<Quiz?> quiz(String schoolId, String quizId) async {
    try {
      final d = await _col(schoolId, 'quizzes').doc(quizId).get();
      return d.exists ? Quiz.fromDoc(d) : null;
    } on FirebaseException {
      return null;
    }
  }

  static Future<void> submit(String schoolId, Quiz q, List<int> answers) {
    final p = AuthService.profile!;
    return _col(schoolId, 'quizSubmissions').doc('${q.id}_${p.uid}').set({
      'quizId': q.id,
      'classId': q.classId,
      'studentUid': p.uid,
      'studentName': p.name,
      'answers': answers,
      'submittedAt': FieldValue.serverTimestamp(),
    });
  }
}
