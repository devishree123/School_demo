import 'package:cloud_firestore/cloud_firestore.dart';

import 'auth_service.dart';

/// Records what students, parents and teachers do, so the school admin
/// (their own school) and the super admin (every school) can follow it.
/// Stored at schools/{schoolId}/activity/{id}.
class ActivityLog {
  static CollectionReference<Map<String, dynamic>> forSchool(String schoolId) =>
      AuthService.db.collection('schools').doc(schoolId).collection('activity');

  /// Every school's activity, newest first (super admin only).
  static Query<Map<String, dynamic>> everySchool() =>
      AuthService.db.collectionGroup('activity').orderBy('at', descending: true).limit(300);

  /// [action] is a short label such as "Posted homework"; [detail] is optional extra text.
  /// Never throws: tracking must not break what the person is doing.
  static Future<void> log(String action, {String detail = ''}) async {
    try {
      final p = AuthService.profile;
      if (p == null || p.schoolId == null) return;
      await forSchool(p.schoolId!).add({
        'action': action,
        'detail': detail.length > 500 ? detail.substring(0, 500) : detail,
        'role': p.role,
        'uid': p.uid,
        'name': p.name,
        'email': p.email,
        'className': p.className,
        'schoolId': p.schoolId,
        'at': DateTime.now().toUtc().toIso8601String(),
      });
    } catch (_) {}
  }
}
