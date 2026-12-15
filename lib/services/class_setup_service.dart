import 'package:cloud_firestore/cloud_firestore.dart';

import 'auth_service.dart';
import 'timetable_service.dart';

/// Teacher setup: which teacher teaches which subject in which class, and who is each class's in-charge.
///
/// The class document is the one place this is decided:
///   schools/{schoolId}/classes/{classId}
///     className, section, schoolId
///     classTeacherUid, classTeacherName          - the class in-charge
///     subjects: [{subject, teacherUid, teacherName}]
///     students: [{uid, name, rollNo}], studentUids  - kept in step with users/{uid}.classId
///
/// [syncSchool] copies it onto each teacher (users/{uid} and members/{uid}):
///     classes        - every class they teach or are in charge of (Firestore rules use this)
///     subjects       - every subject they teach
///     subject        - their first subject (kept for older screens)
///     classTeacherOf    - the first class they are in charge of, or ''
///     classTeacherOfAll - every class they are in charge of (a teacher can have more than one)
///     teaching       - [{classId, subject}]
/// Only the school admin (or the owner) can run these; the rules check it.
class ClassSetupService {
  static final _db = AuthService.db;

  static CollectionReference<Map<String, dynamic>> _classes(String schoolId) =>
      _db.collection('schools').doc(schoolId).collection('classes');

  /// Creates the class if it does not exist yet. Returns its id, e.g. "class-8-B".
  static Future<String> ensureClass(String schoolId, String className, String section) async {
    final id = TimetableService.classIdFor(className, section);
    final ref = _classes(schoolId).doc(id);
    if (!(await ref.get()).exists) {
      await ref.set({
        'schoolId': schoolId,
        'className': className.trim(),
        'section': section.trim().toUpperCase(),
        'classTeacherUid': '',
        'classTeacherName': '',
        'subjects': <Map<String, dynamic>>[],
        'students': <Map<String, dynamic>>[],
        'studentUids': <String>[],
        'updatedAt': FieldValue.serverTimestamp(),
      });
    }
    return id;
  }

  /// Makes [teacherUid] teach [subject] in [classId] (replacing whoever taught it). Then syncs the school.
  static Future<void> assignSubject(String schoolId, String classId, String subject, String teacherUid) async {
    final name = await _teacherName(schoolId, teacherUid);
    final ref = _classes(schoolId).doc(classId);
    final subjects = _subjectsOf((await ref.get()).data())..removeWhere((s) => _same(s['subject'], subject));
    subjects.add({'subject': subject.trim(), 'teacherUid': teacherUid, 'teacherName': name});
    await ref.set({'subjects': subjects, 'updatedAt': FieldValue.serverTimestamp()}, SetOptions(merge: true));
    await syncSchool(schoolId);
  }

  /// Removes [subject] from [classId]. Then syncs the school.
  static Future<void> removeSubject(String schoolId, String classId, String subject) async {
    final ref = _classes(schoolId).doc(classId);
    final subjects = _subjectsOf((await ref.get()).data())..removeWhere((s) => _same(s['subject'], subject));
    await ref.set({'subjects': subjects, 'updatedAt': FieldValue.serverTimestamp()}, SetOptions(merge: true));
    await syncSchool(schoolId);
  }

  /// Makes [teacherUid] the in-charge of [classId], or clears it when [teacherUid] is empty.
  /// A teacher may be the in-charge of more than one class; each class has one in-charge.
  static Future<void> setClassTeacher(String schoolId, String classId, String teacherUid) async {
    final batch = _db.batch();
    batch.set(
      _classes(schoolId).doc(classId),
      {
        'classTeacherUid': teacherUid,
        'classTeacherName': teacherUid.isEmpty ? '' : await _teacherName(schoolId, teacherUid),
        'updatedAt': FieldValue.serverTimestamp(),
      },
      SetOptions(merge: true),
    );
    await batch.commit();
    await syncSchool(schoolId);
  }

  /// Gives many teachers their class and subject in one go (an Excel import, or one new teacher).
  /// Each item adds [subject] for [teacherUid] to [classId]; [inCharge] also makes them the class's in-charge.
  /// Then syncs the school once. A subject that already has a teacher in that class is replaced, so callers
  /// check that first (see Onboarding.teacherProblem).
  static Future<void> assignMany(
      String schoolId, List<({String classId, String subject, String teacherUid, bool inCharge})> items) async {
    if (items.isEmpty) return;
    final names = {
      for (final d in (await AuthService.members(schoolId).where('role', isEqualTo: Roles.teacher).get()).docs)
        d.id: '${d.data()['name'] ?? ''}',
    };
    final byClass = <String, List<({String classId, String subject, String teacherUid, bool inCharge})>>{};
    for (final i in items) {
      (byClass[i.classId] ??= []).add(i);
    }
    final batch = _db.batch();
    for (final e in byClass.entries) {
      final ref = _classes(schoolId).doc(e.key);
      final data = (await ref.get()).data();
      if (data == null) continue;
      final subjects = _subjectsOf(data);
      var inChargeUid = '${data['classTeacherUid'] ?? ''}';
      var inChargeName = '${data['classTeacherName'] ?? ''}';
      for (final i in e.value) {
        subjects.removeWhere((s) => _same(s['subject'], i.subject));
        subjects.add({'subject': i.subject.trim(), 'teacherUid': i.teacherUid, 'teacherName': names[i.teacherUid] ?? ''});
        if (i.inCharge) {
          inChargeUid = i.teacherUid;
          inChargeName = names[i.teacherUid] ?? '';
        }
      }
      batch.set(
        ref,
        {
          'subjects': subjects,
          'classTeacherUid': inChargeUid,
          'classTeacherName': inChargeName,
          'updatedAt': FieldValue.serverTimestamp(),
        },
        SetOptions(merge: true),
      );
    }
    await batch.commit();
    await syncSchool(schoolId);
  }

  /// Brings everything in [schoolId] in step with the class documents:
  ///  - creates a class for any student whose class does not exist yet
  ///  - rebuilds each class's student list from users/{uid}.classId
  ///  - refreshes teacher names on the classes
  ///  - writes classes, subjects, classTeacherOf and teaching onto every teacher
  /// Safe to run any time.
  static Future<SyncResult> syncSchool(String schoolId) async {
    final people = await AuthService.members(schoolId).where('role', whereIn: [Roles.teacher, Roles.student]).get();
    final teachers = {for (final d in people.docs) if (d.data()['role'] == Roles.teacher) d.id: d.data()};
    final students = [for (final d in people.docs) if (d.data()['role'] == Roles.student) d];

    // Students by class (from className + section, the same way ParentLinkService does it).
    final byClass = <String, List<Map<String, dynamic>>>{};
    final classLabel = <String, (String, String)>{};
    for (final s in students) {
      final d = s.data();
      final className = '${d['className'] ?? ''}'.trim();
      if (className.isEmpty) continue;
      final section = '${d['section'] ?? ''}'.trim();
      final id = TimetableService.classIdFor(className, section);
      classLabel[id] = (className, section);
      (byClass[id] ??= []).add({'uid': s.id, 'name': '${d['name'] ?? ''}', 'rollNo': '${d['rollNo'] ?? ''}'});
    }

    final classDocs = {for (final c in (await _classes(schoolId).get()).docs) c.id: c.data()};
    final batch = _ChunkedBatch(_db);
    final createdClasses = <String>[];

    // Classes: student lists, teacher names, and any missing class.
    for (final id in {...classDocs.keys, ...byClass.keys}) {
      final existing = classDocs[id];
      final list = (byClass[id] ?? [])
        ..sort((a, b) => (int.tryParse('${a['rollNo']}') ?? 0).compareTo(int.tryParse('${b['rollNo']}') ?? 0));
      final subjects = [
        for (final s in _subjectsOf(existing))
          {...s, 'teacherName': '${teachers[s['teacherUid']]?['name'] ?? s['teacherName'] ?? ''}'},
      ];
      final inCharge = '${existing?['classTeacherUid'] ?? ''}';
      final update = <String, dynamic>{
        'schoolId': schoolId,
        'students': list,
        'studentUids': [for (final s in list) s['uid']],
        'subjects': subjects,
        'classTeacherUid': inCharge,
        'classTeacherName': inCharge.isEmpty ? '' : '${teachers[inCharge]?['name'] ?? existing?['classTeacherName'] ?? ''}',
        'updatedAt': FieldValue.serverTimestamp(),
      };
      if (existing == null) {
        createdClasses.add(id);
        update['className'] = classLabel[id]!.$1;
        update['section'] = classLabel[id]!.$2.toUpperCase();
      }
      batch.set(_classes(schoolId).doc(id), update, SetOptions(merge: true));
      classDocs[id] = {...?existing, ...update};
    }

    // Teachers: what they teach, from the classes.
    final unassigned = <String>[];
    for (final t in teachers.entries) {
      final teaching = <Map<String, String>>[];
      final inCharge = <String>[];
      for (final c in classDocs.entries) {
        for (final s in _subjectsOf(c.value)) {
          if (s['teacherUid'] == t.key) teaching.add({'classId': c.key, 'subject': '${s['subject']}'});
        }
        if (c.value['classTeacherUid'] == t.key) inCharge.add(c.key);
      }
      inCharge.sort();
      final classes = {for (final x in teaching) x['classId']!, ...inCharge}.toList()..sort();
      final subjects = {for (final x in teaching) x['subject']!}.toList()..sort();
      if (classes.isEmpty) unassigned.add('${t.value['name'] ?? t.key}');
      final data = <String, dynamic>{
        'classes': classes,
        'subjects': subjects,
        'subject': subjects.isEmpty ? '' : subjects.first,
        'classTeacherOf': inCharge.isEmpty ? '' : inCharge.first,
        'classTeacherOfAll': inCharge,
        'teaching': teaching,
      };
      batch.set(_db.collection('users').doc(t.key), data, SetOptions(merge: true));
      batch.set(AuthService.members(schoolId).doc(t.key), data, SetOptions(merge: true));
    }

    await batch.commit();
    return SyncResult(
      classes: classDocs.length,
      teachers: teachers.length,
      createdClasses: createdClasses,
      unassignedTeachers: unassigned,
      classesWithoutInCharge: [for (final c in classDocs.entries) if ('${c.value['classTeacherUid'] ?? ''}'.isEmpty) c.key],
    );
  }

  /// The teacher's name from the school's member list (the admin may read it; the admin may not read users/).
  static Future<String> _teacherName(String schoolId, String uid) async =>
      '${(await AuthService.members(schoolId).doc(uid).get()).data()?['name'] ?? ''}';

  static List<Map<String, dynamic>> _subjectsOf(Map<String, dynamic>? classDoc) => [
        for (final s in (classDoc?['subjects'] as List<dynamic>? ?? const []))
          if (s is Map) Map<String, dynamic>.from(s),
      ];

  static bool _same(Object? a, String b) => '${a ?? ''}'.trim().toLowerCase() == b.trim().toLowerCase();
}

/// What [ClassSetupService.syncSchool] found, so the admin can fix gaps.
class SyncResult {
  SyncResult({
    required this.classes,
    required this.teachers,
    required this.createdClasses,
    required this.unassignedTeachers,
    required this.classesWithoutInCharge,
  });
  final int classes;
  final int teachers;
  final List<String> createdClasses;
  final List<String> unassignedTeachers;
  final List<String> classesWithoutInCharge;
}

/// A write batch that commits every 400 writes, since Firestore allows at most 500 in one batch.
class _ChunkedBatch {
  _ChunkedBatch(this._db) : _batch = _db.batch();
  final FirebaseFirestore _db;
  WriteBatch _batch;
  int _count = 0;
  final _pending = <Future<void>>[];

  void set(DocumentReference<Map<String, dynamic>> ref, Map<String, dynamic> data, [SetOptions? options]) {
    _batch.set(ref, data, options);
    if (++_count == 400) {
      _pending.add(_batch.commit());
      _batch = _db.batch();
      _count = 0;
    }
  }

  Future<void> commit() async {
    if (_count > 0) _pending.add(_batch.commit());
    await Future.wait(_pending);
  }
}
