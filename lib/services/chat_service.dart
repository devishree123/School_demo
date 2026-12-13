import 'package:cloud_firestore/cloud_firestore.dart';

import 'auth_service.dart';
import 'notification_service.dart';

/// A conversation about one child between that child, their parents and one teacher.
class ChatThread {
  ChatThread({
    required this.id,
    required this.studentUid,
    required this.studentName,
    required this.classId,
    required this.teacherUid,
    required this.teacherName,
    this.lastText = '',
    this.lastAt,
    this.lastBy = '',
    this.lastRead = const {},
  });

  factory ChatThread.fromDoc(DocumentSnapshot<Map<String, dynamic>> d) {
    final m = d.data() ?? const {};
    return ChatThread(
      id: d.id,
      studentUid: '${m['studentUid'] ?? ''}',
      studentName: '${m['studentName'] ?? ''}',
      classId: '${m['classId'] ?? ''}',
      teacherUid: '${m['teacherUid'] ?? ''}',
      teacherName: '${m['teacherName'] ?? ''}',
      lastText: '${m['lastText'] ?? ''}',
      lastAt: (m['lastAt'] as Timestamp?)?.toDate(),
      lastBy: '${m['lastBy'] ?? ''}',
      lastRead: {
        for (final e in ((m['lastRead'] as Map<String, dynamic>?) ?? const {}).entries)
          if (e.value is Timestamp) e.key: (e.value as Timestamp).toDate(),
      },
    );
  }

  final String id;
  final String studentUid;
  final String studentName;
  final String classId;
  final String teacherUid;
  final String teacherName;
  final String lastText;
  final DateTime? lastAt;
  final String lastBy;

  /// uid -> when they last opened the conversation.
  final Map<String, DateTime> lastRead;

  /// True when someone else wrote after [uid] last opened it.
  bool unreadFor(String uid) {
    if (lastAt == null || lastBy == uid) return false;
    final seen = lastRead[uid];
    return seen == null || seen.isBefore(lastAt!);
  }
}

/// One message in a conversation.
class ChatMessage {
  ChatMessage({required this.id, required this.from, required this.fromName, required this.fromRole, required this.text, this.at});

  factory ChatMessage.fromDoc(DocumentSnapshot<Map<String, dynamic>> d) {
    final m = d.data() ?? const {};
    return ChatMessage(
      id: d.id,
      from: '${m['from'] ?? ''}',
      fromName: '${m['fromName'] ?? ''}',
      fromRole: '${m['fromRole'] ?? ''}',
      text: '${m['text'] ?? ''}',
      at: (m['at'] as Timestamp?)?.toDate(),
    );
  }

  final String id;
  final String from;
  final String fromName;
  final String fromRole;
  final String text;
  final DateTime? at;
}

/// Someone the signed-in person can start a conversation with.
class ChatContact {
  ChatContact({
    required this.studentUid,
    required this.studentName,
    required this.classId,
    required this.teacherUid,
    required this.teacherName,
    required this.label,
  });
  final String studentUid;
  final String studentName;
  final String classId;
  final String teacherUid;
  final String teacherName;

  /// e.g. "Priya Nair · Mathematics, class teacher" or "Parent of Aarav Sharma (roll 101)".
  final String label;

  String get threadId => ChatService.threadId(studentUid, teacherUid);
}

/// Messages between a teacher, a student and the student's parents (all three see one conversation).
///
///   schools/{schoolId}/threads/{studentUid}_{teacherUid}
///     { studentUid, studentName, classId, teacherUid, teacherName,
///       lastText, lastAt, lastBy, lastRead: {uid: time} }
///   schools/{schoolId}/threads/{threadId}/messages/{id}
///     { from, fromName, fromRole: "teacher" | "parent" | "student", text, at }
///
/// Rules: a teacher talks only about students in a class they teach; a parent or the student only with
/// teachers of the student's class. Only the teacher, the student, the student's linked parents (and the
/// school admin) read a conversation, so parents always see what is said. Messages cannot be edited or deleted.
class ChatService {
  static CollectionReference<Map<String, dynamic>> _threads(String schoolId) =>
      AuthService.db.collection('schools').doc(schoolId).collection('threads');

  static String threadId(String studentUid, String teacherUid) => '${studentUid}_$teacherUid';

  /// Sends [text] in the conversation with [to], creating the conversation on the first message.
  static Future<void> send(String schoolId, ChatContact to, String text) async {
    final me = AuthService.profile;
    if (me == null) throw StateError('Not signed in');
    final body = text.trim();
    if (body.isEmpty) return;
    if (body.length > 2000) throw ArgumentError('A message can be at most 2000 characters.');
    final thread = _threads(schoolId).doc(to.threadId);
    final batch = AuthService.db.batch();
    batch.set(
      thread,
      {
        'studentUid': to.studentUid,
        'studentName': to.studentName,
        'classId': to.classId,
        'teacherUid': to.teacherUid,
        'teacherName': to.teacherName,
        'lastText': body.length > 140 ? '${body.substring(0, 140)}…' : body,
        'lastAt': FieldValue.serverTimestamp(),
        'lastBy': me.uid,
        'lastRead': {me.uid: FieldValue.serverTimestamp()},
      },
      SetOptions(merge: true),
    );
    batch.set(thread.collection('messages').doc(), {
      'from': me.uid,
      'fromName': me.name,
      'fromRole': me.role,
      'text': body,
      'at': FieldValue.serverTimestamp(),
    });
    await batch.commit();
    if (me.uid == to.teacherUid) {
      await Future.wait([
        NotificationService.toParentOf(schoolId, to.studentUid,
            type: 'message', title: 'Message from ${me.name}', body: body, section: 'Message teacher'),
        NotificationService.toUser(schoolId, to.studentUid,
            type: 'message', title: 'Message from ${me.name}', body: body, section: 'Messages'),
      ]);
    } else {
      final who = me.uid == to.studentUid ? 'student' : 'parent of ${to.studentName}';
      await NotificationService.toUser(schoolId, to.teacherUid,
          type: 'message', title: 'Message from ${me.name} ($who)', body: body, section: 'Messages');
    }
  }

  /// Records that the signed-in person has read [t] up to now.
  static Future<void> markRead(String schoolId, ChatThread t) => _threads(schoolId).doc(t.id).set({
        'studentUid': t.studentUid,
        'studentName': t.studentName,
        'classId': t.classId,
        'teacherUid': t.teacherUid,
        'teacherName': t.teacherName,
        'lastRead': {AuthService.profile?.uid ?? '': FieldValue.serverTimestamp()},
      }, SetOptions(merge: true));

  /// The messages of a conversation, oldest first (the latest 200).
  static Stream<List<ChatMessage>> watchMessages(String schoolId, String threadId) => _threads(schoolId)
      .doc(threadId)
      .collection('messages')
      .orderBy('at', descending: true)
      .limit(200)
      .snapshots()
      .map((s) => [for (final d in s.docs.reversed) ChatMessage.fromDoc(d)]);

  /// One conversation (null if no message was sent yet).
  static Stream<ChatThread?> watchThread(String schoolId, String threadId) =>
      _threads(schoolId).doc(threadId).snapshots().map((d) => d.exists ? ChatThread.fromDoc(d) : null);

  // ---------------------------------------------------------------- teachers

  /// The signed-in teacher's conversations, latest first.
  static Stream<List<ChatThread>> watchTeacherThreads(String schoolId) => _threads(schoolId)
      .where('teacherUid', isEqualTo: AuthService.profile?.uid ?? '')
      .orderBy('lastAt', descending: true)
      .snapshots()
      .map((s) => [for (final d in s.docs) ChatThread.fromDoc(d)]);

  /// Parents the signed-in teacher can write to: one per student in the classes they teach.
  static Future<List<ChatContact>> teacherContacts(String schoolId) async {
    final me = AuthService.profile;
    if (me == null) return const [];
    final mine = (await AuthService.db.collection('users').doc(me.uid).get()).data() ?? {};
    final classIds = [for (final c in (mine['classes'] as List<dynamic>? ?? const [])) '$c']..sort();
    final result = <ChatContact>[];
    for (final classId in classIds) {
      final cls = (await AuthService.db.collection('schools').doc(schoolId).collection('classes').doc(classId).get()).data();
      for (final s in (cls?['students'] as List<dynamic>? ?? const [])) {
        if (s is! Map) continue;
        result.add(ChatContact(
          studentUid: '${s['uid']}',
          studentName: '${s['name']}',
          classId: classId,
          teacherUid: me.uid,
          teacherName: me.name,
          label: '${s['name']} and parent${'${s['rollNo'] ?? ''}'.isEmpty ? '' : ' (roll ${s['rollNo']})'}',
        ));
      }
    }
    return result;
  }

  // ---------------------------------------------------------------- students

  /// Teachers of the signed-in student's class.
  static Future<List<ChatContact>> studentContacts(String schoolId, String classId) {
    final me = AuthService.profile;
    if (me == null) return Future.value(const []);
    return parentContacts(schoolId, me.uid, me.name, classId);
  }

  // ---------------------------------------------------------------- parents

  /// Conversations about [studentUid] (the parent's child, or the signed-in student), latest first.
  static Stream<List<ChatThread>> watchChildThreads(String schoolId, String studentUid) => _threads(schoolId)
      .where('studentUid', isEqualTo: studentUid)
      .orderBy('lastAt', descending: true)
      .snapshots()
      .map((s) => [for (final d in s.docs) ChatThread.fromDoc(d)]);

  /// Teachers of the child's class: the class teacher and every subject teacher.
  static Future<List<ChatContact>> parentContacts(
      String schoolId, String studentUid, String studentName, String classId) async {
    if (classId.isEmpty) return const [];
    final cls = (await AuthService.db.collection('schools').doc(schoolId).collection('classes').doc(classId).get()).data() ?? {};
    final subjects = <String, List<String>>{}; // teacher uid -> subjects
    final names = <String, String>{};
    for (final s in (cls['subjects'] as List<dynamic>? ?? const [])) {
      if (s is! Map || '${s['teacherUid'] ?? ''}'.isEmpty) continue;
      (subjects['${s['teacherUid']}'] ??= []).add('${s['subject']}');
      names['${s['teacherUid']}'] = '${s['teacherName'] ?? ''}';
    }
    final inCharge = '${cls['classTeacherUid'] ?? ''}';
    if (inCharge.isNotEmpty) names[inCharge] = '${cls['classTeacherName'] ?? names[inCharge] ?? ''}';
    final uids = names.keys.toList()
      ..sort((a, b) => a == inCharge ? -1 : (b == inCharge ? 1 : names[a]!.compareTo(names[b]!)));
    return [
      for (final uid in uids)
        ChatContact(
          studentUid: studentUid,
          studentName: studentName,
          classId: classId,
          teacherUid: uid,
          teacherName: names[uid]!,
          label: [
            names[uid]!,
            [...?subjects[uid], if (uid == inCharge) 'class teacher'].join(', '),
          ].where((x) => x.isNotEmpty).join(' · '),
        ),
    ];
  }
}
