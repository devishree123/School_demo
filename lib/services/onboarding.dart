import 'package:cloud_firestore/cloud_firestore.dart';

import 'auth_service.dart';
import 'class_setup_service.dart';
import 'timetable_service.dart';

/// A class of the school as the Add forms and the Excel import need it.
class ClassOption {
  ClassOption({required this.id, required this.label, required this.subjectTeachers});
  final String id;
  final String label;

  /// subject (lower case) -> the teacher who already teaches it in this class.
  final Map<String, String> subjectTeachers;
}

/// What the school already has, so an import or a form can check its rows against it.
class SchoolContext {
  SchoolContext({this.classes = const [], this.studentLogins = const {}, this.students = const [], this.parentEmails = const {}});

  final List<ClassOption> classes;

  /// A student's login email -> their uid (the email is built from name + roll number).
  final Map<String, String> studentLogins;

  /// Emails (lower case) of the parents who already have a login.
  final Set<String> parentEmails;

  /// Students for pickers: uid, name, roll number, class label and the parent email on file.
  final List<({String uid, String name, String rollNo, String classLabel, String parentEmail})> students;

  Set<String> get classIds => {for (final c in classes) c.id};
  Set<String> get takenSubjects => {
        for (final c in classes) for (final s in c.subjectTeachers.keys) '${c.id}|$s',
      };
}

/// What a new person must have before they can be added. A teacher needs a class and a subject, a student
/// needs a class, section and a parent, a parent needs a child. This is what stops the gaps (a teacher with
/// no class, a student nobody can message, a parent who sees nothing).
class Onboarding {
  Onboarding._();

  static final _email = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');
  static bool isEmail(String e) => _email.hasMatch(e.trim());

  static String subjectKey(String s) => s.trim().toLowerCase();

  /// The problem with a new or edited student, or null when every needed detail is there.
  /// Age and blood group stay optional.
  static String? studentProblem({
    required String name,
    required String rollNo,
    required String className,
    required String section,
    required String parentName,
    required String parentEmail,
    String age = '',
    String bloodGroup = '',
  }) {
    if (name.trim().isEmpty) return 'Full name is empty.';
    if (rollNo.trim().isEmpty) return 'Roll number is empty.';
    if (className.trim().isEmpty) return 'Class is empty (for example Class 8).';
    if (section.trim().isEmpty) return 'Section is empty (for example B).';
    if (parentName.trim().isEmpty) return "Parent's name is empty.";
    if (parentEmail.trim().isEmpty) return "Parent's mobile number is empty. It links the parent to this child.";
    if (!isEmail(parentEmail) && !AuthService.isMobile(parentEmail)) return "Parent's mobile number must be 10 digits.";
    final a = age.trim();
    if (a.isNotEmpty && (int.tryParse(a) == null || int.parse(a) < 2 || int.parse(a) > 25)) {
      return 'Age must be a number between 2 and 25.';
    }
    final b = bloodGroup.trim();
    if (b.isNotEmpty && !const ['A+', 'A-', 'B+', 'B-', 'AB+', 'AB-', 'O+', 'O-'].contains(b)) {
      return 'Blood group must be one of A+ A- B+ B- AB+ AB- O+ O-.';
    }
    return null;
  }

  /// The problem with a new teacher's class and subject, or null.
  /// [classes] are the school's existing classes; [subject] must not already have a teacher in that class.
  static String? teacherProblem({
    required String className,
    required String section,
    required String subject,
    required List<ClassOption> classes,
  }) {
    if (className.trim().isEmpty) return 'Class is empty. A teacher must be given a class.';
    if (section.trim().isEmpty) return 'Section is empty.';
    if (subject.trim().isEmpty) return 'Subject is empty. A teacher must be given a subject.';
    final id = TimetableService.classIdFor(className, section);
    final match = classes.where((c) => c.id == id);
    if (match.isEmpty) {
      return '${TimetableService.labelFor(id)} does not exist yet. Add the class first (add its students, or use Classes & teachers).';
    }
    return teacherSlotProblem(match.first, subject);
  }

  /// The problem with giving [subject] to a new teacher in [cls], or null.
  static String? teacherSlotProblem(ClassOption? cls, String subject) {
    if (cls == null) return 'Choose the teacher\'s class.';
    if (subject.trim().isEmpty) return 'Subject is empty. A teacher must be given a subject.';
    final other = cls.subjectTeachers[subjectKey(subject)];
    if (other != null) {
      return '${subject.trim()} in ${cls.label} already has a teacher${other.isEmpty ? '' : ' ($other)'}. Change it under Classes & teachers.';
    }
    return null;
  }

  /// The problem with linking a new parent ([parentEmail]) to a child, or null. A child has one parent login.
  static String? childLinkProblem(SchoolContext ctx, String? childUid, String parentEmail) {
    if (childUid == null) return "Choose the parent's child.";
    final kid = ctx.students.where((k) => k.uid == childUid);
    final current = kid.isEmpty ? '' : kid.first.parentEmail;
    final email = parentEmail.trim().toLowerCase();
    if (current.isNotEmpty && current != email && ctx.parentEmails.contains(current)) {
      return 'This child is already linked to the parent login $current. A child has one parent login.';
    }
    return null;
  }

  /// The school's classes, students and logins, read once for a form or an import.
  static Future<SchoolContext> load(String schoolId) async {
    final db = AuthService.db.collection('schools').doc(schoolId);
    final classDocs = await db.collection('classes').get();
    final classes = <ClassOption>[
      for (final d in classDocs.docs)
        ClassOption(
          id: d.id,
          label: TimetableService.labelFor(d.id),
          subjectTeachers: {
            for (final s in (d.data()['subjects'] as List<dynamic>? ?? const []))
              if (s is Map && '${s['subject'] ?? ''}'.trim().isNotEmpty) subjectKey('${s['subject']}'): '${s['teacherName'] ?? ''}',
          },
        ),
    ]..sort((a, b) => a.label.compareTo(b.label));
    final parents = await AuthService.members(schoolId).where('role', isEqualTo: Roles.parent).get();
    final people = await AuthService.members(schoolId).where('role', isEqualTo: Roles.student).get();
    final logins = <String, String>{};
    final students = <({String uid, String name, String rollNo, String classLabel, String parentEmail})>[];
    for (final d in people.docs) {
      final m = d.data();
      final email = '${m['email'] ?? ''}'.toLowerCase();
      if (email.isNotEmpty) logins[email] = d.id;
      final cls = '${m['className'] ?? ''}'.trim();
      students.add((
        uid: d.id,
        name: '${m['name'] ?? ''}',
        rollNo: '${m['rollNo'] ?? ''}',
        classLabel: cls.isEmpty ? '' : '$cls ${m['section'] ?? ''}'.trim(),
        parentEmail: '${m['parentEmail'] ?? ''}'.trim().toLowerCase(),
      ));
    }
    students.sort((a, b) => '${a.classLabel}${a.name}'.compareTo('${b.classLabel}${b.name}'));
    return SchoolContext(
      classes: classes,
      studentLogins: logins,
      students: students,
      parentEmails: {for (final d in parents.docs) '${d.data()['email'] ?? ''}'.toLowerCase()},
    );
  }

  /// Gives a new teacher their class and subject (and makes them the class teacher if asked).
  /// Then brings the classes and the teacher's profile in step.
  static Future<void> assignTeacher(String schoolId, String teacherUid, String classId, String subject, {bool inCharge = false}) =>
      ClassSetupService.assignMany(schoolId, [(classId: classId, subject: subject.trim(), teacherUid: teacherUid, inCharge: inCharge)]);

  /// Puts a parent's name and email on the child's record. The parent is linked to the child when the sync runs.
  static Future<void> linkChild(String schoolId, String childUid, String parentName, String parentEmail) async {
    final changes = {'parentName': parentName.trim(), 'parentEmail': parentEmail.trim().toLowerCase()};
    final batch = AuthService.db.batch();
    batch.set(AuthService.members(schoolId).doc(childUid), changes, SetOptions(merge: true));
    batch.set(AuthService.db.collection('users').doc(childUid), changes, SetOptions(merge: true));
    await batch.commit();
  }
}
