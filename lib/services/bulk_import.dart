import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:excel/excel.dart' as xl;
import 'package:firebase_auth/firebase_auth.dart';

import 'auth_service.dart';
import 'class_setup_service.dart';
import 'onboarding.dart';
import 'timetable_service.dart';

/// One person read from the school's sheet, after checking.
class ImportRow {
  ImportRow({required this.line, required this.fields, this.error, this.generatedSecret = false});

  /// The row number in the sheet (1 = the heading row), shown to the admin next to any problem.
  final int line;

  /// Clean values by field key (see [BulkImport.columns]).
  final Map<String, String> fields;

  /// Why this row cannot be imported; null when it is fine.
  String? error;

  /// True when the PIN or temporary password was left blank and the app made one.
  final bool generatedSecret;

  String get name => fields['name'] ?? '';
  bool get ok => error == null;
}

/// What happened to one row when the logins were created.
enum ImportOutcome { added, alreadyThere, failed, notTried }

class ImportResult {
  ImportResult(this.row, this.outcome, [this.message]);
  final ImportRow row;
  final ImportOutcome outcome;
  final String? message;
}

/// Adds many students, teachers or parents at once from an Excel (.xlsx) or CSV file.
///
/// Reading and checking ([readTable], [check]) are pure and unit-tested; [run] creates the logins.
class BulkImport {
  BulkImport._();

  /// The sheet's columns per role: (field key, heading in the template, required, other headings accepted).
  /// Everything the app needs to work is required: a student needs a class and a parent, a teacher a class and
  /// a subject, a parent a child. Age and blood group stay optional.
  static List<(String, String, bool, List<String>)> columns(String role) => switch (role) {
        Roles.student => const [
            ('name', 'Full name', true, ['name', 'student name', 'student']),
            ('rollNo', 'Roll number', true, ['roll', 'roll no', 'roll no.', 'admission no', 'admission number']),
            ('className', 'Class', true, ['grade', 'standard', 'std']),
            ('section', 'Section', true, ['sec', 'division', 'div']),
            ('parentName', "Parent's name", true, ['parent name', 'father name', 'mother name', 'guardian name']),
            ('parentEmail', "Parent's email", true, ['parent email', 'guardian email']),
            ('pin', 'PIN', false, ['student pin', 'pin (4 to 8 digits)']),
            ('age', 'Age', false, []),
            ('bloodGroup', 'Blood group', false, ['blood']),
          ],
        Roles.teacher => const [
            ('name', 'Full name', true, ['name']),
            ('email', 'Email', true, ['email id', 'email address', 'mail']),
            ('className', 'Class', true, ['grade', 'standard', 'std']),
            ('section', 'Section', true, ['sec', 'division', 'div']),
            ('subject', 'Subject', true, ['subject taught']),
            ('classTeacher', 'Class teacher', false, ['class teacher (yes/no)', 'in charge', 'incharge']),
            ('password', 'Temporary password', false, ['password']),
          ],
        _ => const [
            ('name', 'Full name', true, ['name']),
            ('email', 'Email', true, ['email id', 'email address', 'mail']),
            ('childName', "Child's full name", true, ['child name', "child's name", 'student name', 'child']),
            ('childRoll', "Child's roll number", true, ['child roll', 'child roll no', "child's roll no", "child's roll", 'student roll number', 'roll number']),
            ('password', 'Temporary password', false, ['password']),
          ],
      };

  static const bloodGroups = ['A+', 'A-', 'B+', 'B-', 'AB+', 'AB-', 'O+', 'O-'];

  /// Most rows one import takes. Firebase limits how many logins one computer can create in an hour,
  /// so a bigger school imports in parts; rows already added are skipped when the same file is run again.
  static const maxRows = 1000;

  // ------------------------------------------------------------------ reading

  /// The first sheet of an .xlsx file, or a .csv file, as rows of trimmed text. Empty rows are dropped.
  static List<List<String>> readTable(Uint8List bytes, String extension) {
    final ext = extension.toLowerCase().replaceFirst('.', '');
    final List<List<String>> rows;
    if (ext == 'xlsx') {
      final book = xl.Excel.decodeBytes(bytes);
      if (book.tables.isEmpty) return [];
      final sheet = book.tables[book.tables.keys.first]!;
      rows = [
        for (final r in sheet.rows) [for (final c in r) _cellText(c?.value)],
      ];
    } else if (ext == 'csv') {
      rows = parseCsv(utf8.decode(bytes, allowMalformed: true));
    } else {
      throw const FormatException('Choose an Excel (.xlsx) or CSV file.');
    }
    return rows.where((r) => r.any((c) => c.isNotEmpty)).toList();
  }

  static String _cellText(xl.CellValue? v) {
    if (v == null) return '';
    if (v is xl.DoubleCellValue && v.value == v.value.roundToDouble()) return v.value.toInt().toString();
    return v.toString().trim();
  }

  /// A small CSV reader: commas, "quoted, fields", "" for a quote inside quotes, any line ending.
  static List<List<String>> parseCsv(String text) {
    if (text.startsWith('﻿')) text = text.substring(1); // Excel's byte-order mark
    final rows = <List<String>>[];
    var row = <String>[];
    final cell = StringBuffer();
    var quoted = false;
    for (var i = 0; i < text.length; i++) {
      final ch = text[i];
      if (quoted) {
        if (ch == '"') {
          if (i + 1 < text.length && text[i + 1] == '"') {
            cell.write('"');
            i++;
          } else {
            quoted = false;
          }
        } else {
          cell.write(ch);
        }
      } else if (ch == '"') {
        quoted = true;
      } else if (ch == ',') {
        row.add(cell.toString().trim());
        cell.clear();
      } else if (ch == '\n' || ch == '\r') {
        if (ch == '\r' && i + 1 < text.length && text[i + 1] == '\n') i++;
        row.add(cell.toString().trim());
        cell.clear();
        rows.add(row);
        row = <String>[];
      } else {
        cell.write(ch);
      }
    }
    if (cell.isNotEmpty || row.isNotEmpty) {
      row.add(cell.toString().trim());
      rows.add(row);
    }
    return rows;
  }

  // ------------------------------------------------------------------ checking

  static String _norm(String h) => h.toLowerCase().replaceAll('’', "'").replaceAll(RegExp(r'[\s_*]+'), ' ').trim();

  /// Checks every row. [existingEmails] are the logins the school already has (lower case), so rows
  /// already added are marked as such instead of failing. [schoolCode] builds a student's login.
  /// Throws a [FormatException] when the heading row is missing a required column.
  static List<ImportRow> check(
    List<List<String>> table,
    String role, {
    String schoolCode = '',
    Set<String> existingEmails = const {},
    SchoolContext? context,
    Random? random,
  }) {
    final ctx = context ?? SchoolContext();
    if (table.isEmpty) throw const FormatException('The file is empty.');
    final cols = columns(role);
    final head = table.first.map(_norm).toList();
    final index = <String, int>{};
    for (final (key, title, _, also) in cols) {
      final names = {_norm(title), for (final a in also) _norm(a)};
      final at = head.indexWhere(names.contains);
      if (at >= 0) index[key] = at;
    }
    final missing = [
      for (final (key, title, req, _) in cols)
        if (req && !index.containsKey(key)) title,
    ];
    if (missing.isNotEmpty) {
      throw FormatException(
        'The first row must have the column heading(s): ${missing.join(', ')}. '
        'Download the template to see the headings.',
      );
    }
    if (table.length - 1 > maxRows) {
      throw FormatException('The file has ${table.length - 1} rows. Import at most $maxRows at a time.');
    }

    final rnd = random ?? Random.secure();
    final seen = <String, int>{};
    final seenSlots = <String, int>{};
    final seenChildren = <String, int>{};
    final out = <ImportRow>[];
    for (var i = 1; i < table.length; i++) {
      final r = table[i];
      final f = <String, String>{for (final e in index.entries) e.key: e.value < r.length ? r[e.value].trim() : ''};
      var generated = false;
      String? error;

      if ((f['name'] ?? '').isEmpty) error = 'Full name is empty.';

      if (role == Roles.student) {
        f['section'] = (f['section'] ?? '').toUpperCase();
        f['bloodGroup'] = (f['bloodGroup'] ?? '').toUpperCase().replaceAll(' ', '').replaceAll('VE', '');
        f['parentEmail'] = (f['parentEmail'] ?? '').toLowerCase();
        if ((f['pin'] ?? '').isEmpty) {
          f['pin'] = (100000 + rnd.nextInt(900000)).toString();
          generated = true;
        }
        error ??= Onboarding.studentProblem(
          name: f['name'] ?? '',
          rollNo: f['rollNo'] ?? '',
          className: f['className'] ?? '',
          section: f['section'] ?? '',
          parentName: f['parentName'] ?? '',
          parentEmail: f['parentEmail'] ?? '',
          age: f['age'] ?? '',
          bloodGroup: f['bloodGroup'] ?? '',
        );
        if (error == null && !RegExp(r'^\d{4,8}$').hasMatch(f['pin']!)) error = 'PIN must be 4 to 8 digits.';
        if (error == null) f['email'] = AuthService.studentEmail(f['name']!, f['rollNo']!);
      } else {
        f['email'] = (f['email'] ?? '').toLowerCase();
        if ((f['password'] ?? '').isEmpty) {
          f['password'] = tempPassword(rnd);
          generated = true;
        }
        if (error == null && !_isEmail(f['email']!)) error = 'Email is not valid.';
        if (error == null && f['password']!.length < 6) error = 'Temporary password must be 6 or more characters.';
        if (role == Roles.teacher) {
          f['section'] = (f['section'] ?? '').toUpperCase();
          final inCharge = (f['classTeacher'] ?? '').toLowerCase();
          f['classTeacher'] = const ['yes', 'y', 'true', '1'].contains(inCharge) ? 'yes' : 'no';
          error ??= Onboarding.teacherProblem(
            className: f['className'] ?? '',
            section: f['section'] ?? '',
            subject: f['subject'] ?? '',
            classes: ctx.classes,
          );
          if (error == null) {
            final classId = TimetableService.classIdFor(f['className']!, f['section']!);
            f['classId'] = classId;
            final slot = '$classId|${Onboarding.subjectKey(f['subject']!)}';
            final other = seenSlots[slot];
            if (other != null) {
              error = 'Same class and subject as row $other. One teacher per subject in a class.';
            } else {
              seenSlots[slot] = i + 1;
            }
          }
        } else {
          final childName = f['childName'] ?? '';
          final childRoll = f['childRoll'] ?? '';
          if (error == null && (childName.isEmpty || childRoll.isEmpty)) {
            error = "A parent needs the child's full name and roll number.";
          }
          if (error == null) {
            final uid = ctx.studentLogins[AuthService.studentEmail(childName, childRoll).toLowerCase()];
            if (uid == null) {
              error = 'No student "$childName" with roll number $childRoll in this school. Add the student first.';
            } else {
              f['childUid'] = uid;
              final other = seenChildren[uid];
              if (other != null) {
                error = 'Same child as row $other.';
              } else {
                seenChildren[uid] = i + 1;
              }
            }
          }
        }
      }

      if (error == null) {
        final key = f['email']!;
        final first = seen[key];
        if (first != null) {
          error = role == Roles.student ? 'Same full name and roll number as row $first.' : 'Same email as row $first.';
        } else {
          seen[key] = i + 1;
        }
      }
      final row = ImportRow(line: i + 1, fields: f, error: error, generatedSecret: generated);
      if (row.ok && existingEmails.contains(f['email'])) row.error = 'Already added.';
      out.add(row);
    }
    return out;
  }

  static bool _isEmail(String e) => RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(e);

  /// An 8-character password without look-alike letters (no 0/O, 1/l/I).
  static String tempPassword(Random rnd) {
    const chars = 'abcdefghjkmnpqrstuvwxyzABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    return List.generate(8, (_) => chars[rnd.nextInt(chars.length)]).join();
  }

  // ------------------------------------------------------------------ files

  /// An .xlsx for the admin to fill: the first sheet has only the headings (the import reads that sheet),
  /// the second sheet explains each column with an example.
  static List<int> template(String role) {
    final book = xl.Excel.createExcel();
    final first = role == Roles.student ? 'Students' : '${Roles.label(role)}s';
    book.rename(book.getDefaultSheet()!, first);
    book.appendRow(first, [for (final (_, title, req, _) in columns(role)) xl.TextCellValue(req ? '$title *' : title)]);

    const help = 'How to fill';
    final notes = switch (role) {
      Roles.student => const [
          ('Full name *', 'Asha Kumar', 'The student signs in with this exact name.'),
          ('Roll number *', '12', 'The student signs in with this too. Name + roll number must be different for each student.'),
          ('Class *', 'Class 8', 'Write it the same way as on the Classes page. A class that does not exist yet is created.'),
          ('Section *', 'B', ''),
          ("Parent's name *", 'Ravi Kumar', ''),
          ("Parent's email *", 'ravi@example.com', 'Links the parent to this child. Add the parent in the Parents App folder with this same email.'),
          ('PIN', '', '4 to 8 digits. Leave blank and the app makes one; you download them after the import.'),
          ('Age', '13', 'Optional.'),
          ('Blood group', 'O+', 'Optional. One of A+ A- B+ B- AB+ AB- O+ O-.'),
        ],
      Roles.teacher => const [
          ('Full name *', 'Meena Iyer', ''),
          ('Email *', 'meena@example.com', 'They sign in with this email.'),
          ('Class *', 'Class 8', 'The class must already exist (add its students first, or create it under Classes & teachers).'),
          ('Section *', 'B', ''),
          ('Subject *', 'Maths', 'One teacher per subject in a class. A teacher with more classes gets them under Classes & teachers.'),
          ('Class teacher', 'Yes', 'Optional. Yes makes them the in-charge of this class.'),
          ('Temporary password', '', '6 or more characters. Leave blank and the app makes one; you download them after the import.'),
        ],
      _ => const [
          ('Full name *', 'Ravi Kumar', ''),
          ('Email *', 'ravi@example.com', 'They sign in with this email. It should match the parent email on the child.'),
          ("Child's full name *", 'Asha Kumar', 'The student must already be added.'),
          ("Child's roll number *", '12', ''),
          ('Temporary password', '', '6 or more characters. Leave blank and the app makes one; you download them after the import.'),
        ],
    };
    book.appendRow(help, [
      for (final h in ['Column', 'Example', 'Notes']) xl.TextCellValue(h),
    ]);
    for (final (col, example, note) in notes) {
      book.appendRow(help, [xl.TextCellValue(col), xl.TextCellValue(example), xl.TextCellValue(note)]);
    }
    book.appendRow(help, [
      xl.TextCellValue('* = must be filled. Fill the "$first" sheet, one person per row, and keep the first row as it is.'),
    ]);
    book.setDefaultSheet(first);
    return book.encode()!;
  }

  /// The sign-in details of everyone just added, for the admin to print and hand out.
  /// Holds PINs and passwords: the file is made on this computer and never uploaded.
  static List<int> loginsSheet(String role, String schoolCode, List<ImportResult> results) {
    final book = xl.Excel.createExcel();
    final sheet = book.getDefaultSheet()!;
    final added = results.where((r) => r.outcome == ImportOutcome.added).map((r) => r.row);
    if (role == Roles.student) {
      book.appendRow(sheet, [
        for (final h in ['Full name', 'Roll number', 'Class', 'Section', 'PIN']) xl.TextCellValue(h),
      ]);
      for (final r in added) {
        book.appendRow(sheet, [
          for (final v in [
            r.name,
            r.fields['rollNo']!,
            r.fields['className'] ?? '',
            r.fields['section'] ?? '',
            r.fields['pin']!,
          ])
            xl.TextCellValue(v),
        ]);
      }
    } else {
      book.appendRow(sheet, [
        for (final h in ['Full name', 'Email', 'Temporary password']) xl.TextCellValue(h),
      ]);
      for (final r in added) {
        book.appendRow(sheet, [
          for (final v in [r.name, r.fields['email']!, r.fields['password']!]) xl.TextCellValue(v),
        ]);
      }
    }
    return book.encode()!;
  }

  // ------------------------------------------------------------------ creating

  /// Creates a login and member record for each good row, one at a time.
  /// Stops early when Firebase says too many logins were made; the rest are [ImportOutcome.notTried]
  /// and can be added by importing the same file again later.
  static Future<List<ImportResult>> run({
    required String schoolId,
    required String role,
    required List<ImportRow> rows,
    void Function(int done, int total)? onProgress,
    bool Function()? cancelled,
  }) async {
    final todo = rows.where((r) => r.ok).toList();
    final results = <ImportResult>[];
    final assignments = <({String classId, String subject, String teacherUid, bool inCharge})>[];
    final assigned = <ImportResult>[];
    var stopped = false;
    String? stopReason;
    for (var i = 0; i < todo.length; i++) {
      final r = todo[i];
      if (stopped || (cancelled?.call() ?? false)) {
        results.add(ImportResult(r, ImportOutcome.notTried, stopReason ?? 'Stopped before this row.'));
        continue;
      }
      try {
        final f = r.fields;
        final isStudent = role == Roles.student;
        final uid = await AuthService.createLogin(
          f['email']!,
          isStudent ? AuthService.studentPassword(f['pin']!) : f['password']!,
        );
        final data = <String, dynamic>{
          'role': role,
          'schoolId': schoolId,
          'name': f['name'],
          'email': f['email'],
          'hasLogin': true,
          if (isStudent) ...{
            'rollNo': f['rollNo'],
            'className': f['className'] ?? '',
            'section': f['section'] ?? '',
            'age': int.tryParse(f['age'] ?? ''),
            'bloodGroup': f['bloodGroup'] ?? '',
            'parentName': f['parentName'] ?? '',
            'parentEmail': f['parentEmail'] ?? '',
          },
        };
        final batch = AuthService.db.batch();
        batch.set(AuthService.db.collection('users').doc(uid), data);
        batch.set(AuthService.members(schoolId).doc(uid), {...data, 'createdAt': FieldValue.serverTimestamp(), 'imported': true});
        if (role == Roles.parent) {
          // The parent's name and email go on the child's record; that is what links them.
          final link = {'parentName': f['name'], 'parentEmail': f['email']};
          batch.set(AuthService.members(schoolId).doc(f['childUid']), link, SetOptions(merge: true));
          batch.set(AuthService.db.collection('users').doc(f['childUid']), link, SetOptions(merge: true));
        }
        await batch.commit();
        final done = ImportResult(r, ImportOutcome.added);
        results.add(done);
        if (role == Roles.teacher) {
          assignments.add((classId: f['classId']!, subject: f['subject']!, teacherUid: uid, inCharge: f['classTeacher'] == 'yes'));
          assigned.add(done);
        }
      } on FirebaseAuthException catch (e) {
        if (e.code == 'email-already-in-use') {
          results.add(
            ImportResult(
              r,
              ImportOutcome.alreadyThere,
              'A login with this name and roll number (or email) already exists, perhaps from a deleted person. Change the roll number or email.',
            ),
          );
        } else if (e.code == 'too-many-requests' || e.code == 'network-request-failed') {
          stopped = true;
          stopReason = e.code == 'too-many-requests'
              ? 'Firebase paused new logins for a while. Import the same file again in an hour to add the rest.'
              : 'The internet connection dropped. Import the same file again to add the rest.';
          results.add(ImportResult(r, ImportOutcome.notTried, stopReason));
        } else {
          results.add(ImportResult(r, ImportOutcome.failed, AuthService.friendly(e)));
        }
      } catch (e) {
        results.add(ImportResult(r, ImportOutcome.failed, AuthService.friendly(e)));
      }
      onProgress?.call(i + 1, todo.length);
    }
    if (assignments.isNotEmpty) {
      try {
        await ClassSetupService.assignMany(schoolId, assignments);
      } catch (e) {
        // The logins exist but the classes were not set: say so, so the admin fixes it under Classes & teachers.
        for (final d in assigned) {
          final at = results.indexOf(d);
          results[at] = ImportResult(d.row, ImportOutcome.failed,
              'Login created, but the class and subject were not saved (${AuthService.friendly(e)}). Set them under Classes & teachers.');
        }
      }
    }
    return results;
  }
}
