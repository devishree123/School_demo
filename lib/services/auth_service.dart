import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart' show kIsWeb;

import 'school_brand.dart';

/// The six kinds of login in the platform.
class Roles {
  static const superAdmin = 'superadmin';
  static const schoolAdmin = 'schoolAdmin';
  static const teacher = 'teacher';
  static const student = 'student';
  static const parent = 'parent';
  static const driver = 'driver';

  static String label(String r) => switch (r) {
        superAdmin => 'Super admin',
        schoolAdmin => 'School admin',
        teacher => 'Teacher',
        student => 'Student',
        parent => 'Parent',
        driver => 'Bus driver',
        _ => r,
      };
}

/// Who is signed in, and which school they belong to.
class Profile {
  Profile({
    required this.uid,
    required this.role,
    required this.name,
    required this.email,
    this.schoolId,
    this.className,
    this.section,
    this.classId,
  });

  final String uid;
  final String role;
  final String name;
  final String email;
  final String? schoolId;
  final String? className;
  final String? section;

  /// The student's class id ("class-8-B"), set by the school's parent/class link.
  final String? classId;

  factory Profile.fromMap(String uid, Map<String, dynamic> d) => Profile(
        uid: uid,
        role: (d['role'] ?? '') as String,
        name: (d['name'] ?? '') as String,
        email: (d['email'] ?? '') as String,
        schoolId: d['schoolId'] as String?,
        className: d['className'] as String?,
        section: d['section'] as String?,
        classId: d['classId'] as String?,
      );
}

class SchoolSuspended implements Exception {
  @override
  String toString() => 'This school is switched off. Please contact the platform owner.';
}

class AuthService {
  static final FirebaseAuth _auth = FirebaseAuth.instance;
  static final FirebaseFirestore db = FirebaseFirestore.instance;

  /// Set once the signed-in person's profile has loaded.
  static Profile? profile;

  static Stream<User?> get authChanges => _auth.authStateChanges();
  static User? get user => _auth.currentUser;

  /// Students without an email sign in with a Login ID (no "@"). Behind the scenes
  /// that ID is stored as an email on this internal domain.
  static const _idDomain = '@students.schoolplatform.app';

  static String loginEmail(String input) {
    final t = input.trim().toLowerCase();
    return t.contains('@') ? input.trim() : '$t$_idDomain';
  }

  /// A new Login ID for a student, such as "ravi482".
  static String newLoginId(String name) {
    final letters = name.toLowerCase().replaceAll(RegExp('[^a-z]'), '');
    final head = letters.isEmpty ? 'student' : (letters.length > 10 ? letters.substring(0, 10) : letters);
    return '$head${100 + DateTime.now().microsecondsSinceEpoch % 900}';
  }

  static String _slug(String s) => s.toLowerCase().replaceAll(RegExp('[^a-z0-9]'), '');

  /// Students sign in with full name + roll number + PIN. Behind the scenes that becomes an internal email
  /// ("ravi.12@students.schoolplatform.app") and password, so no real email is needed.
  /// [schoolCode] is accepted for older callers but no longer part of the login.
  static String studentEmail(String name, String roll, [String? schoolCode]) =>
      '${_slug(name)}.${_slug(roll)}$_idDomain';

  /// The student's secret PIN (4 or more digits) becomes the internal password.
  static String studentPassword(String pin) => 'pin-${pin.trim()}';

  static Future<void> signInStudent(String name, String roll, String pin) =>
      _auth.signInWithEmailAndPassword(email: studentEmail(name, roll), password: studentPassword(pin));

  /// The school's code (e.g. "ABC639"), which students type when signing in.
  static Future<String> schoolCode(String schoolId) async =>
      '${(await db.collection('schools').doc(schoolId).get()).data()?['code'] ?? ''}';

  static const _teacherDomain = '@teachers.schoolplatform.app';
  static const _parentDomain = '@parents.schoolplatform.app';

  /// A mobile number with spaces, dashes and a +91 / 91 / 0 prefix removed. Not checked yet.
  static String mobileDigits(String s) {
    var d = s.replaceAll(RegExp(r'[\s\-()+]'), '');
    if (d.length == 12 && d.startsWith('91')) d = d.substring(2);
    if (d.length == 11 && d.startsWith('0')) d = d.substring(1);
    return d;
  }

  /// True for a 10-digit Indian mobile number.
  static bool isMobile(String s) => RegExp(r'^[6-9]\d{9}$').hasMatch(mobileDigits(s));

  /// Parents and teachers sign in with their mobile number as both username and password.
  /// Behind the scenes the number becomes an internal email, so no real email is needed.
  static String mobileEmail(String role, String mobile) =>
      '${mobileDigits(mobile)}${role == Roles.teacher ? _teacherDomain : _parentDomain}';

  /// The login email for what was typed: a mobile number becomes the internal email, a real email stays as it is.
  static String contactEmail(String role, String input) =>
      isMobile(input) ? mobileEmail(role, input) : input.trim().toLowerCase();

  static bool isLoginId(String email) => email.endsWith(_idDomain) || email.endsWith(_teacherDomain) || email.endsWith(_parentDomain);
  static String shownId(String email) =>
      isLoginId(email) ? email.replaceAll(_idDomain, '').replaceAll(_teacherDomain, '').replaceAll(_parentDomain, '') : email;

  /// Parents and teachers who sign in with a mobile number must also confirm a one-time code (OTP).
  /// Switch this off to go back to password only. The code is checked by Firebase Phone sign-in; for the
  /// demo, numbers listed as test numbers in the Firebase console take a fixed code and send no SMS.
  /// Web only for now.
  static const otpEnabled = true;

  /// The "+91…" phone number to send the OTP to, or null when this login needs no OTP.
  static String? otpPhone(User u, String role) {
    if (!otpEnabled || !kIsWeb) return null;
    if (role != Roles.parent && role != Roles.teacher) return null;
    final id = shownId(u.email ?? '');
    return isMobile(id) ? '+91${mobileDigits(id)}' : null;
  }

  /// Sends the OTP. The phone is linked to the signed-in account, so a re-send first removes an older link.
  static Future<ConfirmationResult> sendOtp(User u, String phone) async {
    if (u.providerData.any((p) => p.providerId == 'phone')) await u.unlink('phone');
    return u.linkWithPhoneNumber(phone);
  }

  static Future<void> signIn(String email, String password) =>
      _auth.signInWithEmailAndPassword(email: loginEmail(email), password: password);

  static Future<void> signOut() async {
    profile = null;
    SchoolBrand.reset();
    await _auth.signOut();
  }

  static Future<void> sendReset(String email) => _auth.sendPasswordResetEmail(email: email.trim());

  /// Checks the signed-in person's own password again (used to open private pages such as payroll).
  /// Throws when the password is wrong.
  static Future<void> confirmPassword(String password) async {
    final u = _auth.currentUser;
    if (u == null || u.email == null) throw StateError('Not signed in');
    await u.reauthenticateWithCredential(EmailAuthProvider.credential(email: u.email!, password: password));
  }

  /// Loads the profile for a signed-in user. Returns null when the account has no profile yet.
  static Future<Profile?> loadProfile(User u) async {
    final snap = await db.collection('users').doc(u.uid).get();
    if (!snap.exists || snap.data() == null) {
      profile = null;
      return null;
    }
    final p = Profile.fromMap(u.uid, snap.data()!);
    if (p.schoolId != null) {
      final s = await db.collection('schools').doc(p.schoolId).get();
      if (s.exists && s.data()?['active'] == false) throw SchoolSuspended();
      SchoolBrand.load(s.data());
    }
    profile = p;
    return p;
  }

  /// Members of one school (teachers, students, parents, admins).
  static CollectionReference<Map<String, dynamic>> members(String schoolId) =>
      db.collection('schools').doc(schoolId).collection('members');

  /// Creates a login for someone else WITHOUT signing the current person out.
  /// A second, temporary Firebase app does the sign-up, then signs itself out.
  static Future<String> createLogin(String email, String password) async {
    FirebaseApp app;
    try {
      app = Firebase.app('creator');
    } catch (_) {
      app = await Firebase.initializeApp(name: 'creator', options: Firebase.app().options);
    }
    final other = FirebaseAuth.instanceFor(app: app);
    final cred = await other.createUserWithEmailAndPassword(email: email.trim(), password: password);
    final uid = cred.user!.uid;
    await other.signOut();
    return uid;
  }

  /// Short, readable messages for the common sign-in and sign-up errors.
  static String friendly(Object e) {
    if (e is FirebaseAuthException) {
      switch (e.code) {
        case 'invalid-credential':
        case 'wrong-password':
        case 'user-not-found':
        case 'invalid-email':
          return 'Wrong email or password.';
        case 'too-many-requests':
          return 'Too many tries. Please wait a few minutes and try again.';
        case 'email-already-in-use':
          return 'That email already has a login.';
        case 'weak-password':
          return 'The password must be at least 6 characters.';
        case 'invalid-verification-code':
          return 'That code is wrong. Check it and try again.';
        case 'code-expired':
        case 'session-expired':
          return 'That code has expired. Ask for a new one.';
        case 'captcha-check-failed':
        case 'missing-client-identifier':
          return 'Could not verify this browser. Refresh the page and try again.';
        case 'network-request-failed':
          return 'No internet connection.';
        case 'configuration-not-found':
        case 'operation-not-allowed':
          return 'Sign-in is not switched on yet in Firebase. Please enable Email/Password.';
      }
      return e.message ?? e.code;
    }
    if (e is FirebaseException && e.code == 'permission-denied') {
      return 'You do not have permission to do that.';
    }
    return e.toString();
  }
}
