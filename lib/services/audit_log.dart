import 'package:cloud_firestore/cloud_firestore.dart';

import 'auth_service.dart';

/// A record of what the owner changed, kept in the top-level `auditLog` collection
/// (only the owner can read or add to it; nobody can edit or remove an entry).
class AuditLog {
  static Future<void> record(String action, {String? schoolId, String? target}) async {
    try {
      await AuthService.db.collection('auditLog').add({
        'action': action,
        'schoolId': ?schoolId,
        'target': ?target,
        'by': AuthService.user?.email ?? '',
        'at': FieldValue.serverTimestamp(),
      });
    } catch (_) {
      // Keeping the log must never block the change itself.
    }
  }
}
