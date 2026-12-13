import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';

import 'auth_service.dart';
import 'file_service.dart';
import 'notification_service.dart';

/// A school event or an exam.
class SchoolEvent {
  SchoolEvent({
    required this.id,
    required this.kind,
    required this.title,
    required this.date,
    required this.time,
    required this.subject,
    required this.description,
    required this.audience,
    required this.createdBy,
    required this.createdByName,
    this.photos = const [],
  });

  factory SchoolEvent.fromDoc(DocumentSnapshot<Map<String, dynamic>> d) {
    final m = d.data() ?? const {};
    return SchoolEvent(
      id: d.id,
      kind: '${m['kind'] ?? EventService.event}',
      title: '${m['title'] ?? ''}',
      date: '${m['date'] ?? ''}',
      time: '${m['time'] ?? ''}',
      subject: '${m['subject'] ?? ''}',
      description: '${m['description'] ?? ''}',
      audience: '${m['audience'] ?? EventService.wholeSchool}',
      createdBy: '${m['createdBy'] ?? ''}',
      createdByName: '${m['createdByName'] ?? ''}',
      photos: StoredFile.listFrom(m['photos']),
    );
  }

  final String id;

  /// "event" or "exam".
  final String kind;
  final String title;

  /// "yyyy-MM-dd"; [time] is "HH:mm" or ''.
  final String date;
  final String time;
  final String subject;
  final String description;

  /// "school" (everyone) or a class id like "class-8-B".
  final String audience;
  final String createdBy;
  final String createdByName;

  /// Photos added to the event (Firebase Storage).
  final List<StoredFile> photos;

  bool get isExam => kind == EventService.exam;
  String get when => time.isEmpty ? date : '$date · $time';
}

/// School events and the exam planner.
///
///   schools/{schoolId}/events/{id}
///     { kind: "event" | "exam", title, date: "yyyy-MM-dd", time: "HH:mm" or "", subject, description,
///       audience: "school" | classId, createdBy, createdByName, createdAt, updatedAt }
///
/// Rules: the school admin adds for the whole school or any class; a teacher adds for a class they teach.
/// Parents see whole-school items and their children's classes'; teachers and the admin see everything.
class EventService {
  static const event = 'event';
  static const exam = 'exam';
  static const wholeSchool = 'school';

  static CollectionReference<Map<String, dynamic>> _col(String schoolId) =>
      AuthService.db.collection('schools').doc(schoolId).collection('events');

  static String dateKey(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  static String get _today => dateKey(DateTime.now());

  /// Adds an event or exam, then alerts the parents it is for.
  static Future<void> add(
    String schoolId, {
    required String kind,
    required String title,
    required DateTime date,
    String time = '',
    String subject = '',
    String description = '',
    required String audience,
    List<String> allClassIds = const [],
  }) async {
    final me = AuthService.profile;
    if (me == null) throw StateError('Not signed in');
    if (title.trim().isEmpty) throw ArgumentError('Please give it a title.');
    await _col(schoolId).add({
      'kind': kind,
      'title': title.trim(),
      'date': dateKey(date),
      'time': time.trim(),
      'subject': subject.trim(),
      'description': description.trim(),
      'audience': audience,
      'createdBy': me.uid,
      'createdByName': me.name,
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
    final what = kind == exam ? 'Exam' : 'Event';
    final section = kind == exam ? 'Exam planner' : 'Events';
    final title0 = '$what: ${title.trim()}';
    final body = '${dateKey(date)}${time.trim().isEmpty ? '' : ' · ${time.trim()}'}';
    final classes = audience == wholeSchool ? allClassIds : [audience];
    await Future.wait([
      for (final c in classes) NotificationService.toClassParents(schoolId, c, type: 'notice', title: title0, body: body, section: section),
      for (final c in classes)
        NotificationService.toClassStudents(schoolId, c, type: 'notice', title: title0, body: body, section: 'Events & exams'),
    ]);
  }

  /// Removes an event the signed-in person added (or any, for the admin).
  static Future<void> delete(String schoolId, String id) => _col(schoolId).doc(id).delete();

  /// Everything from today on, soonest first (teachers and the admin).
  static Stream<List<SchoolEvent>> watchAll(String schoolId) => _col(schoolId)
      .where('date', isGreaterThanOrEqualTo: _today)
      .orderBy('date')
      .limit(200)
      .snapshots()
      .map((s) => _sorted([for (final d in s.docs) SchoolEvent.fromDoc(d)]));

  /// What a parent sees from today on: whole-school items and their children's classes', soonest first.
  static Stream<List<SchoolEvent>> watchForParent(String schoolId, List<String> classIds) {
    final audiences = {wholeSchool, ...classIds.where((c) => c.isNotEmpty)}.toList();
    final latest = List<List<SchoolEvent>?>.filled(audiences.length, null);
    final subs = <StreamSubscription<QuerySnapshot<Map<String, dynamic>>>>[];
    late final StreamController<List<SchoolEvent>> out;
    out = StreamController<List<SchoolEvent>>(
      onListen: () {
        for (var i = 0; i < audiences.length; i++) {
          subs.add(_col(schoolId)
              .where('audience', isEqualTo: audiences[i])
              .where('date', isGreaterThanOrEqualTo: _today)
              .orderBy('date')
              .limit(100)
              .snapshots()
              .listen((s) {
            latest[i] = [for (final d in s.docs) SchoolEvent.fromDoc(d)];
            if (latest.every((l) => l != null)) out.add(_sorted([for (final l in latest) ...l!]));
          }, onError: out.addError));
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

  static List<SchoolEvent> _sorted(List<SchoolEvent> l) => l..sort((a, b) => '${a.date}${a.time}'.compareTo('${b.date}${b.time}'));
}
