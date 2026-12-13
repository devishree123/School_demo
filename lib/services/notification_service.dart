import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';

import 'auth_service.dart';

/// One alert shown in the app.
class AppNotification {
  AppNotification({
    required this.id,
    required this.type,
    required this.title,
    required this.body,
    required this.section,
    required this.fromName,
    required this.createdAt,
  });

  factory AppNotification.fromDoc(DocumentSnapshot<Map<String, dynamic>> d) {
    final m = d.data() ?? const {};
    return AppNotification(
      id: d.id,
      type: '${m['type'] ?? ''}',
      title: '${m['title'] ?? ''}',
      body: '${m['body'] ?? ''}',
      section: '${m['section'] ?? ''}',
      fromName: '${m['fromName'] ?? ''}',
      createdAt: (m['createdAt'] as Timestamp?)?.toDate(),
    );
  }

  final String id;

  /// homework, marks, attendance, leave, meeting, review, message.
  final String type;
  final String title;
  final String body;

  /// The page it is about, e.g. "Homework" (matches a section label in the app).
  final String section;
  final String fromName;
  final DateTime? createdAt;
}

/// In-app alerts.
///
///   schools/{schoolId}/notifications/{id}
///     { toUid: uid or "", toClassId: classId or "", type, title, body, section, fromUid, fromName, createdAt }
///     toUid      - for one person
///     toClassId  - for the parents of every child in that class ("class-8-B"),
///                  or for its students ("students-class-8-B")
///   schools/{schoolId}/notificationSeen/{uid}
///     { seenAt } - when that person last opened their alerts; newer ones are unread
///
/// Alerts are written by the app at the moment something happens (homework posted, leave decided, ...).
/// Rules: a teacher alerts only their own classes' parents; a parent alerts only their child's teachers.
/// Push notifications (to a closed app) need a Cloud Function on the Blaze plan; these alerts are the
/// in-app part and work on the free plan.
class NotificationService {
  static CollectionReference<Map<String, dynamic>> _col(String schoolId) =>
      AuthService.db.collection('schools').doc(schoolId).collection('notifications');

  static DocumentReference<Map<String, dynamic>> _seen(String schoolId, String uid) =>
      AuthService.db.collection('schools').doc(schoolId).collection('notificationSeen').doc(uid);

  static Map<String, dynamic> _data({
    String toUid = '',
    String toClassId = '',
    required String type,
    required String title,
    String body = '',
    required String section,
  }) {
    final me = AuthService.profile;
    String cut(String s, int n) => s.length > n ? '${s.substring(0, n - 1)}…' : s;
    return {
      'toUid': toUid,
      'toClassId': toClassId,
      'type': type,
      'title': cut(title.trim(), 120),
      'body': cut(body.trim(), 300),
      'section': section,
      'fromUid': me?.uid ?? '',
      'fromName': me?.name ?? '',
      'createdAt': FieldValue.serverTimestamp(),
    };
  }

  /// Alerts one person. Never throws: an alert that cannot be sent must not undo the action it is about.
  static Future<void> toUser(String schoolId, String uid,
      {required String type, required String title, String body = '', required String section}) async {
    if (uid.isEmpty || uid == AuthService.profile?.uid) return;
    try {
      await _col(schoolId).add(_data(toUid: uid, type: type, title: title, body: body, section: section));
    } catch (_) {}
  }

  /// Alerts the parents of every child in [classId]. Never throws.
  static Future<void> toClassParents(String schoolId, String classId,
      {required String type, required String title, String body = '', required String section}) async {
    if (classId.isEmpty) return;
    try {
      await _col(schoolId).add(_data(toClassId: classId, type: type, title: title, body: body, section: section));
    } catch (_) {}
  }

  /// The toClassId used for alerts meant for the students (not the parents) of a class.
  static String studentsOf(String classId) => 'students-$classId';

  /// Alerts the students of [classId]. Never throws.
  static Future<void> toClassStudents(String schoolId, String classId,
      {required String type, required String title, String body = '', required String section}) async {
    if (classId.isEmpty) return;
    try {
      await _col(schoolId).add(_data(toClassId: studentsOf(classId), type: type, title: title, body: body, section: section));
    } catch (_) {}
  }

  /// Alerts the parent of a student (users/{studentUid}.parentUid). Never throws.
  static Future<void> toParentOf(String schoolId, String studentUid,
      {required String type, required String title, String body = '', required String section}) async {
    try {
      final d = (await AuthService.db.collection('users').doc(studentUid).get()).data();
      await toUser(schoolId, '${d?['parentUid'] ?? ''}', type: type, title: title, body: body, section: section);
    } catch (_) {}
  }

  /// The signed-in person's alerts, newest first (up to 50 of each kind): their own, and, for a parent,
  /// those for their children's classes ([classIds]).
  static Stream<List<AppNotification>> watch(String schoolId, {List<String> classIds = const []}) {
    final uid = AuthService.profile?.uid ?? '';
    final queries = <Query<Map<String, dynamic>>>[
      _col(schoolId).where('toUid', isEqualTo: uid).orderBy('createdAt', descending: true).limit(50),
      for (final c in classIds.where((c) => c.isNotEmpty).toSet())
        _col(schoolId).where('toClassId', isEqualTo: c).orderBy('createdAt', descending: true).limit(50),
    ];
    final latest = List<List<AppNotification>?>.filled(queries.length, null);
    final subs = <StreamSubscription<QuerySnapshot<Map<String, dynamic>>>>[];
    late final StreamController<List<AppNotification>> out;
    out = StreamController<List<AppNotification>>(
      onListen: () {
        for (var i = 0; i < queries.length; i++) {
          subs.add(queries[i].snapshots().listen(
            (s) {
              latest[i] = [for (final d in s.docs) AppNotification.fromDoc(d)];
              if (latest.every((l) => l != null)) {
                final all = [for (final l in latest) ...l!]
                  ..sort((a, b) => (b.createdAt ?? DateTime.now()).compareTo(a.createdAt ?? DateTime.now()));
                out.add(all);
              }
            },
            onError: out.addError,
          ));
        }
      },
      onCancel: () async {
        for (final s in subs) {
          await s.cancel();
        }
      },
    );
    return out.stream;
  }

  /// When the signed-in person last opened their alerts.
  static Stream<DateTime?> watchSeen(String schoolId) => _seen(schoolId, AuthService.profile?.uid ?? '-')
      .snapshots()
      .map((d) => (d.data()?['seenAt'] as Timestamp?)?.toDate());

  /// Marks all alerts read.
  static Future<void> markSeen(String schoolId) async {
    final uid = AuthService.profile?.uid;
    if (uid == null) return;
    await _seen(schoolId, uid).set({'seenAt': FieldValue.serverTimestamp()});
  }

  /// Removes one of the signed-in person's own alerts (not class-wide ones).
  static Future<void> delete(String schoolId, String id) => _col(schoolId).doc(id).delete();
}
