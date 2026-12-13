import 'package:cloud_firestore/cloud_firestore.dart';

import 'auth_service.dart';
import 'notification_service.dart';

/// A time a teacher is free to meet a parent.
class MeetingSlot {
  MeetingSlot({
    required this.id,
    required this.teacherUid,
    required this.teacherName,
    required this.date,
    required this.time,
    required this.minutes,
    required this.place,
    required this.booked,
  });

  factory MeetingSlot.fromDoc(DocumentSnapshot<Map<String, dynamic>> d) {
    final m = d.data() ?? const {};
    return MeetingSlot(
      id: d.id,
      teacherUid: '${m['teacherUid'] ?? ''}',
      teacherName: '${m['teacherName'] ?? ''}',
      date: '${m['date'] ?? ''}',
      time: '${m['time'] ?? ''}',
      minutes: (m['minutes'] as num?)?.toInt() ?? 15,
      place: '${m['place'] ?? ''}',
      booked: m['booked'] == true,
    );
  }

  final String id;
  final String teacherUid;
  final String teacherName;

  /// "yyyy-MM-dd" and "HH:mm".
  final String date;
  final String time;
  final int minutes;
  final String place;
  final bool booked;

  String get when => '$date $time · $minutes min${place.isEmpty ? '' : ' · $place'}';
}

/// A parent's booking of a slot.
class Meeting {
  Meeting({
    required this.id,
    required this.slotId,
    required this.teacherUid,
    required this.teacherName,
    required this.studentUid,
    required this.studentName,
    required this.classId,
    required this.parentUid,
    required this.parentName,
    required this.date,
    required this.time,
    required this.minutes,
    required this.place,
    required this.topic,
    required this.status,
    required this.teacherNote,
  });

  factory Meeting.fromDoc(DocumentSnapshot<Map<String, dynamic>> d) {
    final m = d.data() ?? const {};
    return Meeting(
      id: d.id,
      slotId: '${m['slotId'] ?? ''}',
      teacherUid: '${m['teacherUid'] ?? ''}',
      teacherName: '${m['teacherName'] ?? ''}',
      studentUid: '${m['studentUid'] ?? ''}',
      studentName: '${m['studentName'] ?? ''}',
      classId: '${m['classId'] ?? ''}',
      parentUid: '${m['parentUid'] ?? ''}',
      parentName: '${m['parentName'] ?? ''}',
      date: '${m['date'] ?? ''}',
      time: '${m['time'] ?? ''}',
      minutes: (m['minutes'] as num?)?.toInt() ?? 15,
      place: '${m['place'] ?? ''}',
      topic: '${m['topic'] ?? ''}',
      status: '${m['status'] ?? MeetingService.pending}',
      teacherNote: '${m['teacherNote'] ?? ''}',
    );
  }

  final String id;
  final String slotId;
  final String teacherUid;
  final String teacherName;
  final String studentUid;
  final String studentName;
  final String classId;
  final String parentUid;
  final String parentName;
  final String date;
  final String time;
  final int minutes;
  final String place;
  final String topic;

  /// pending, confirmed, declined or cancelled.
  final String status;
  final String teacherNote;

  bool get active => status == MeetingService.pending || status == MeetingService.confirmed;
  String get when => '$date $time · $minutes min${place.isEmpty ? '' : ' · $place'}';
}

/// Parent-teacher meetings.
///
///   schools/{schoolId}/meetingSlots/{slotId}
///     { teacherUid, teacherName, date: "yyyy-MM-dd", time: "HH:mm", minutes, place, booked, bookingId, createdAt }
///   schools/{schoolId}/meetings/{meetingId}
///     { slotId, teacherUid, teacherName, studentUid, studentName, classId, parentUid, parentName,
///       date, time, minutes, place, topic, status: "pending" | "confirmed" | "declined" | "cancelled",
///       teacherNote, createdAt, updatedAt }
///
/// Booking writes the meeting and marks its slot booked in one batch, so a slot is never booked twice.
/// Declining or cancelling frees the slot again. Rules: teachers manage their own slots and decide
/// their own meetings; a parent books only with a teacher of their child's class.
class MeetingService {
  static const pending = 'pending';
  static const confirmed = 'confirmed';
  static const declined = 'declined';
  static const cancelled = 'cancelled';

  static CollectionReference<Map<String, dynamic>> _slots(String schoolId) =>
      AuthService.db.collection('schools').doc(schoolId).collection('meetingSlots');

  static CollectionReference<Map<String, dynamic>> _meetings(String schoolId) =>
      AuthService.db.collection('schools').doc(schoolId).collection('meetings');

  static String dateKey(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  static String get _today => dateKey(DateTime.now());

  // ---------------------------------------------------------------- teachers

  /// Adds a free slot for the signed-in teacher.
  static Future<void> addSlot(String schoolId, {required DateTime date, required String time, required int minutes, String place = ''}) {
    final me = AuthService.profile;
    if (me == null) throw StateError('Not signed in');
    if (!RegExp(r'^\d{2}:\d{2}$').hasMatch(time)) throw ArgumentError('Time must look like 10:30.');
    if (minutes < 5 || minutes > 120) throw ArgumentError('A meeting is 5 to 120 minutes.');
    return _slots(schoolId).add({
      'teacherUid': me.uid,
      'teacherName': me.name,
      'date': dateKey(date),
      'time': time,
      'minutes': minutes,
      'place': place.trim(),
      'booked': false,
      'bookingId': '',
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  /// Removes one of the teacher's own slots that nobody has booked.
  static Future<void> deleteSlot(String schoolId, String slotId) => _slots(schoolId).doc(slotId).delete();

  /// The signed-in teacher's slots from today on, soonest first.
  static Stream<List<MeetingSlot>> watchMySlots(String schoolId) => _slots(schoolId)
      .where('teacherUid', isEqualTo: AuthService.profile?.uid ?? '')
      .where('date', isGreaterThanOrEqualTo: _today)
      .orderBy('date')
      .snapshots()
      .map((s) => [for (final d in s.docs) MeetingSlot.fromDoc(d)]..sort((a, b) => '${a.date}${a.time}'.compareTo('${b.date}${b.time}')));

  /// Meetings booked with the signed-in teacher, newest first.
  static Stream<List<Meeting>> watchTeacherMeetings(String schoolId) => _meetings(schoolId)
      .where('teacherUid', isEqualTo: AuthService.profile?.uid ?? '')
      .orderBy('createdAt', descending: true)
      .snapshots()
      .map((s) => [for (final d in s.docs) Meeting.fromDoc(d)]);

  /// The teacher confirms or declines a pending meeting. Declining frees the slot.
  static Future<void> decide(String schoolId, Meeting m, {required bool confirm, String note = ''}) async {
    final batch = AuthService.db.batch();
    batch.update(_meetings(schoolId).doc(m.id), {
      'status': confirm ? confirmed : declined,
      'teacherNote': note.trim(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
    if (!confirm) batch.update(_slots(schoolId).doc(m.slotId), {'booked': false, 'bookingId': ''});
    await batch.commit();
    await NotificationService.toUser(schoolId, m.parentUid,
        type: 'meeting',
        title: 'Meeting ${confirm ? 'confirmed' : 'declined'} by ${m.teacherName}',
        body: '${m.when}${note.trim().isEmpty ? '' : ' · ${note.trim()}'}',
        section: 'Book meeting');
  }

  // ---------------------------------------------------------------- parents

  /// Free slots of one teacher from today on, soonest first.
  static Stream<List<MeetingSlot>> watchOpenSlots(String schoolId, String teacherUid) => _slots(schoolId)
      .where('teacherUid', isEqualTo: teacherUid)
      .where('booked', isEqualTo: false)
      .where('date', isGreaterThanOrEqualTo: _today)
      .orderBy('date')
      .snapshots()
      .map((s) => [for (final d in s.docs) MeetingSlot.fromDoc(d)]..sort((a, b) => '${a.date}${a.time}'.compareTo('${b.date}${b.time}')));

  /// Books [slot] for the child. Fails if someone else booked it first.
  static Future<void> book(
    String schoolId,
    MeetingSlot slot, {
    required String studentUid,
    required String studentName,
    required String classId,
    required String topic,
  }) async {
    final me = AuthService.profile;
    if (me == null) throw StateError('Not signed in');
    if (topic.trim().length > 300) throw ArgumentError('The topic can be at most 300 characters.');
    final meeting = _meetings(schoolId).doc();
    final batch = AuthService.db.batch();
    batch.set(meeting, {
      'slotId': slot.id,
      'teacherUid': slot.teacherUid,
      'teacherName': slot.teacherName,
      'studentUid': studentUid,
      'studentName': studentName,
      'classId': classId,
      'parentUid': me.uid,
      'parentName': me.name,
      'date': slot.date,
      'time': slot.time,
      'minutes': slot.minutes,
      'place': slot.place,
      'topic': topic.trim(),
      'status': pending,
      'teacherNote': '',
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
    batch.update(_slots(schoolId).doc(slot.id), {'booked': true, 'bookingId': meeting.id});
    await batch.commit();
    await NotificationService.toUser(schoolId, slot.teacherUid,
        type: 'meeting', title: 'Meeting request from ${me.name}', body: '$studentName · ${slot.when}${topic.trim().isEmpty ? '' : ' · ${topic.trim()}'}', section: 'Meetings');
  }

  /// Meetings booked for the child, newest first.
  static Stream<List<Meeting>> watchForChild(String schoolId, String studentUid) => _meetings(schoolId)
      .where('studentUid', isEqualTo: studentUid)
      .orderBy('createdAt', descending: true)
      .snapshots()
      .map((s) => [for (final d in s.docs) Meeting.fromDoc(d)]);

  /// Cancels a pending or confirmed meeting (parent or teacher) and frees its slot.
  static Future<void> cancel(String schoolId, Meeting m) async {
    final batch = AuthService.db.batch();
    batch.update(_meetings(schoolId).doc(m.id), {'status': cancelled, 'updatedAt': FieldValue.serverTimestamp()});
    batch.update(_slots(schoolId).doc(m.slotId), {'booked': false, 'bookingId': ''});
    await batch.commit();
    final byTeacher = AuthService.profile?.uid == m.teacherUid;
    await NotificationService.toUser(schoolId, byTeacher ? m.parentUid : m.teacherUid,
        type: 'meeting', title: 'Meeting cancelled', body: '${m.studentName} · ${m.when}', section: byTeacher ? 'Book meeting' : 'Meetings');
  }
}
