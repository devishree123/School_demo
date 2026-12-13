import 'package:cloud_firestore/cloud_firestore.dart';

import 'auth_service.dart';
import 'timetable_service.dart';

/// The child a parent is linked to.
class LinkedChild {
  LinkedChild({required this.uid, required this.schoolId, required this.classId, required this.data});
  final String uid;
  final String schoolId;
  final String classId;

  /// The child's users/{uid} profile (name, rollNo, className, section, ...).
  final Map<String, dynamic> data;

  String get name => '${data['name'] ?? ''}';
  String get rollNo => '${data['rollNo'] ?? ''}';
}

/// Links parents to their children.
///
/// A student's `parentEmail` is matched to a parent's login email in the same school. Then:
///   users/{parentUid}, members/{parentUid}, parents/{parentUid}
///       childUid   - the first (main) child
///       childUids  - every linked child (a parent can have more than one)
///       classId    - the main child's class, e.g. "class-8-B"
///       classIds   - every linked child's class (rules use it for homework and other class records)
///   users/{studentUid}, members/{studentUid}
///       parentUid, classId
///
/// Firestore rules let a parent read users/{uid} of every uid in their own childUids.
class ParentLinkService {
  static final _db = AuthService.db;

  /// Links every parent and student of [schoolId]. Run by the school admin (or the owner).
  /// Safe to run again: it only rewrites the link fields. Returns how many parents were linked.
  static Future<int> linkSchool(String schoolId) async {
    final members = await AuthService.members(schoolId).where('role', whereIn: [Roles.student, Roles.parent]).get();

    final parentsByEmail = <String, String>{}; // email -> parent uid
    final students = <QueryDocumentSnapshot<Map<String, dynamic>>>[];
    for (final m in members.docs) {
      final d = m.data();
      if (d['role'] == Roles.parent) {
        final email = '${d['email'] ?? ''}'.trim().toLowerCase();
        if (email.isNotEmpty) parentsByEmail[email] = m.id;
      } else {
        students.add(m);
      }
    }

    // parent uid -> [(student uid, classId)]
    final children = <String, List<(String, String)>>{};
    final batch = _ChunkedBatch(_db);
    for (final s in students) {
      final d = s.data();
      final classId = '${d['className'] ?? ''}'.trim().isEmpty
          ? ''
          : TimetableService.classIdFor('${d['className']}', '${d['section'] ?? ''}');
      final parentUid = parentsByEmail['${d['parentEmail'] ?? ''}'.trim().toLowerCase()];
      final studentLink = <String, dynamic>{
        if (classId.isNotEmpty) 'classId': classId,
        'parentUid': parentUid ?? FieldValue.delete(),
      };
      batch.set(_db.collection('users').doc(s.id), studentLink, SetOptions(merge: true));
      batch.set(AuthService.members(schoolId).doc(s.id), studentLink, SetOptions(merge: true));
      if (parentUid != null) (children[parentUid] ??= []).add((s.id, classId));
    }

    for (final p in parentsByEmail.values) {
      final kids = children[p] ?? const <(String, String)>[];
      final parentLink = <String, dynamic>{
        'schoolId': schoolId,
        'childUids': [for (final k in kids) k.$1],
        'childUid': kids.isEmpty ? FieldValue.delete() : kids.first.$1,
        'classId': kids.isEmpty || kids.first.$2.isEmpty ? FieldValue.delete() : kids.first.$2,
        'classIds': {for (final k in kids) if (k.$2.isNotEmpty) k.$2}.toList(),
        'linkedAt': FieldValue.serverTimestamp(),
      };
      batch.set(_db.collection('users').doc(p), parentLink, SetOptions(merge: true));
      batch.set(AuthService.members(schoolId).doc(p), parentLink, SetOptions(merge: true));
      batch.set(_db.collection('parents').doc(p), parentLink, SetOptions(merge: true));
    }

    await batch.commit();
    return children.length;
  }

  /// The signed-in parent's linked children, main child first. Empty if none are linked yet.
  static Future<List<LinkedChild>> myChildren() async {
    final me = AuthService.user;
    if (me == null) return const [];
    final profile = (await _db.collection('users').doc(me.uid).get()).data() ?? {};
    final schoolId = '${profile['schoolId'] ?? ''}';
    final uids = List<String>.from(profile['childUids'] as List? ?? const []);
    final result = <LinkedChild>[];
    for (final uid in uids) {
      final d = (await _db.collection('users').doc(uid).get()).data();
      if (d == null) continue;
      result.add(LinkedChild(uid: uid, schoolId: schoolId, classId: '${d['classId'] ?? ''}', data: d));
    }
    return result;
  }

  /// The signed-in parent's main child, or null if none is linked yet.
  static Future<LinkedChild?> myChild() async {
    final all = await myChildren();
    return all.isEmpty ? null : all.first;
  }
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
