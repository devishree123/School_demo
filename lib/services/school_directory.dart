import 'package:cloud_firestore/cloud_firestore.dart';

import 'auth_service.dart';

/// The public list of onboarded schools shown on the landing page before sign-in.
/// It holds only what a visitor may see: the school's id, name, city and whether it is active.
/// The owner keeps it in step with the school records (and a school admin may rename their school).
class SchoolDirectory {
  static CollectionReference<Map<String, dynamic>> get _col =>
      AuthService.db.collection('schoolDirectory');

  /// Active schools, sorted by name.
  static Stream<List<({String id, String name, String city})>> active() {
    final Stream<QuerySnapshot<Map<String, dynamic>>> source;
    try {
      source = _col.where('active', isEqualTo: true).snapshots();
    } catch (e) {
      return Stream.error(e); // Firebase not ready (for example in a widget test).
    }
    return source.map((s) {
      final list = [
        for (final d in s.docs) (id: d.id, name: '${d.data()['name'] ?? ''}', city: '${d.data()['city'] ?? ''}'),
      ]..removeWhere((e) => e.name.trim().isEmpty);
      list.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
      return list;
    });
  }

  /// Owner: write the public entry for one school.
  static Future<void> sync(String id, Map<String, dynamic> school) =>
      _col.doc(id).set({
        'name': '${school['name'] ?? ''}',
        'city': '${school['city'] ?? ''}',
        'active': school['active'] != false,
      });

  /// Owner: make sure every existing school has an up-to-date public entry.
  static Future<void> backfill() async {
    final schools = await AuthService.db.collection('schools').get();
    final existing = {for (final d in (await _col.get()).docs) d.id: d.data()};
    for (final s in schools.docs) {
      final d = s.data();
      final e = existing[s.id];
      if (e == null ||
          e['name'] != d['name'] ||
          (e['city'] ?? '') != (d['city'] ?? '') ||
          (e['active'] == true) != (d['active'] != false)) {
        await sync(s.id, d);
      }
    }
  }

  /// School admin: rename. Ignored when the entry is missing or not allowed.
  static Future<void> rename(String id, String name) async {
    try {
      await _col.doc(id).update({'name': name});
    } catch (_) {}
  }
}
