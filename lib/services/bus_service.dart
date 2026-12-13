import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:geolocator/geolocator.dart';

import 'auth_service.dart';

/// A school bus, its crew and the students who ride it.
class Bus {
  Bus({
    required this.id,
    required this.number,
    required this.route,
    required this.driverName,
    required this.driverPhone,
    required this.attendantUid,
    required this.attendantName,
    required this.studentUids,
  });

  factory Bus.fromDoc(DocumentSnapshot<Map<String, dynamic>> d) {
    final m = d.data() ?? const {};
    return Bus(
      id: d.id,
      number: '${m['number'] ?? ''}',
      route: '${m['route'] ?? ''}',
      driverName: '${m['driverName'] ?? ''}',
      driverPhone: '${m['driverPhone'] ?? ''}',
      attendantUid: '${m['attendantUid'] ?? ''}',
      attendantName: '${m['attendantName'] ?? ''}',
      studentUids: [for (final s in (m['studentUids'] as List<dynamic>? ?? const [])) '$s'],
    );
  }

  final String id;
  final String number;
  final String route;
  final String driverName;
  final String driverPhone;

  /// The teacher/staff login that shares the bus's location from their phone.
  final String attendantUid;
  final String attendantName;
  final List<String> studentUids;
}

/// The bus's last shared position.
class BusLocation {
  BusLocation({required this.lat, required this.lng, required this.speedKmh, required this.active, required this.updatedAt});

  factory BusLocation.fromMap(Map<String, dynamic> m) => BusLocation(
        lat: (m['lat'] as num?)?.toDouble() ?? 0,
        lng: (m['lng'] as num?)?.toDouble() ?? 0,
        speedKmh: (m['speedKmh'] as num?)?.toDouble() ?? 0,
        active: m['active'] == true,
        updatedAt: (m['updatedAt'] as Timestamp?)?.toDate(),
      );

  final double lat;
  final double lng;
  final double speedKmh;

  /// true while a trip is running.
  final bool active;
  final DateTime? updatedAt;
}

/// Buses and live bus location.
///
///   schools/{schoolId}/buses/{busId}
///     { number, route, driverName, driverPhone, attendantUid, attendantName, studentUids[], updatedAt }
///   schools/{schoolId}/busLocations/{busId}
///     { lat, lng, speedKmh, active, updatedAt, by }
///   users/{studentUid}.busId and members/{studentUid}.busId point a child at their bus.
///
/// Rules: the school admin sets up buses. Only the bus's attendant writes its location. A parent reads
/// only the bus one of their children rides; teachers and the admin read all.
class BusService {
  static CollectionReference<Map<String, dynamic>> _buses(String s) =>
      AuthService.db.collection('schools').doc(s).collection('buses');
  static CollectionReference<Map<String, dynamic>> _locations(String s) =>
      AuthService.db.collection('schools').doc(s).collection('busLocations');

  // ---------------------------------------------------------------- admin

  static Stream<List<Bus>> watchAll(String schoolId) =>
      _buses(schoolId).snapshots().map((s) => [for (final d in s.docs) Bus.fromDoc(d)]..sort((a, b) => a.number.compareTo(b.number)));

  /// Creates or updates a bus, and points each rider (and any student taken off it) at the right bus.
  static Future<void> save(String schoolId,
      {String? busId,
      required String number,
      required String route,
      required String driverName,
      required String driverPhone,
      required String attendantUid,
      required String attendantName,
      required List<String> studentUids,
      List<String> previousStudentUids = const []}) async {
    if (number.trim().isEmpty) throw ArgumentError('Please enter the bus number.');
    final db = AuthService.db;
    final ref = busId == null ? _buses(schoolId).doc() : _buses(schoolId).doc(busId);
    final batch = db.batch();
    batch.set(ref, {
      'number': number.trim(),
      'route': route.trim(),
      'driverName': driverName.trim(),
      'driverPhone': driverPhone.trim(),
      'attendantUid': attendantUid,
      'attendantName': attendantName,
      'studentUids': studentUids,
      'updatedAt': FieldValue.serverTimestamp(),
    });
    final members = AuthService.members(schoolId);
    for (final uid in studentUids) {
      batch.set(db.collection('users').doc(uid), {'busId': ref.id}, SetOptions(merge: true));
      batch.set(members.doc(uid), {'busId': ref.id}, SetOptions(merge: true));
    }
    for (final uid in previousStudentUids.where((u) => !studentUids.contains(u))) {
      batch.set(db.collection('users').doc(uid), {'busId': FieldValue.delete()}, SetOptions(merge: true));
      batch.set(members.doc(uid), {'busId': FieldValue.delete()}, SetOptions(merge: true));
    }
    await batch.commit();
  }

  static Future<void> delete(String schoolId, Bus bus) async {
    final db = AuthService.db;
    final batch = db.batch();
    for (final uid in bus.studentUids) {
      batch.set(db.collection('users').doc(uid), {'busId': FieldValue.delete()}, SetOptions(merge: true));
      batch.set(AuthService.members(schoolId).doc(uid), {'busId': FieldValue.delete()}, SetOptions(merge: true));
    }
    batch.delete(_locations(schoolId).doc(bus.id));
    batch.delete(_buses(schoolId).doc(bus.id));
    await batch.commit();
  }

  // ---------------------------------------------------------------- attendant (teacher app)

  /// The buses the signed-in person is the attendant of.
  static Stream<List<Bus>> watchMine(String schoolId) => _buses(schoolId)
      .where('attendantUid', isEqualTo: AuthService.profile?.uid ?? '-')
      .snapshots()
      .map((s) => [for (final d in s.docs) Bus.fromDoc(d)]);

  /// Asks for location permission. Returns an error message, or null when allowed.
  static Future<String?> askPermission() async {
    if (!await Geolocator.isLocationServiceEnabled()) return 'Please turn on location on this device.';
    var p = await Geolocator.checkPermission();
    if (p == LocationPermission.denied) p = await Geolocator.requestPermission();
    if (p == LocationPermission.denied || p == LocationPermission.deniedForever) {
      return 'Location permission was refused. Please allow location for this site/app.';
    }
    return null;
  }

  /// Starts sharing this device's position for [busId]. Writes at most every 10 seconds.
  /// Cancel the returned subscription (or call [stopTrip]) to stop.
  static StreamSubscription<Position> startTrip(String schoolId, String busId, {void Function(Object e)? onError}) {
    DateTime? last;
    return Geolocator.getPositionStream(
      locationSettings: const LocationSettings(accuracy: LocationAccuracy.high, distanceFilter: 15),
    ).listen((p) {
      final now = DateTime.now();
      if (last != null && now.difference(last!) < const Duration(seconds: 10)) return;
      last = now;
      _locations(schoolId).doc(busId).set({
        'lat': p.latitude,
        'lng': p.longitude,
        'speedKmh': p.speed.isFinite && p.speed > 0 ? p.speed * 3.6 : 0,
        'active': true,
        'by': AuthService.profile?.uid ?? '',
        'updatedAt': FieldValue.serverTimestamp(),
      }).catchError((Object e) => onError?.call(e));
    }, onError: (Object e) => onError?.call(e));
  }

  /// Marks the trip as finished (parents then see "Not running").
  static Future<void> stopTrip(String schoolId, String busId) => _locations(schoolId).doc(busId).set({
        'active': false,
        'by': AuthService.profile?.uid ?? '',
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

  // ---------------------------------------------------------------- parents

  static Future<Bus?> busFor(String schoolId, String busId) async {
    if (busId.isEmpty) return null;
    final d = await _buses(schoolId).doc(busId).get();
    return d.exists ? Bus.fromDoc(d) : null;
  }

  static Stream<BusLocation?> watchLocation(String schoolId, String busId) =>
      _locations(schoolId).doc(busId).snapshots().map((d) => d.exists ? BusLocation.fromMap(d.data()!) : null);
}
