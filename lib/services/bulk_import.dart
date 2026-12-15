import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:excel/excel.dart' as xl;
import 'package:firebase_auth/firebase_auth.dart';

import 'auth_service.dart';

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
  static List<(String, String, bool, List<String>)> columns(String role) => role == Roles.student
      ? const [
          ('name', 'Full name', true, ['name', 'student name', 'student']),
          ('rollNo', 'Roll number', true, ['roll', 'roll no', 'roll no.', 'admission no', 'admission number']),
          ('className', 'Class', false, ['grade', 'standard', 'std']),
          ('section', 'Section', false, ['sec', 'division', 'div']),
          ('pin', 'PIN', false, ['student pin', 'pin (4 to 8 digits)']),
          ('age', 'Age', false, []),
          ('bloodGroup', 'Blood group', false, ['blood']),
          ('parentName', "Parent's name", false, ['parent name', 'father name', 'mother name', 'guardian name']),
          ('parentEmail', "Parent's email", false, ['parent email', 'guardian email']),
        ]
      : const [
          ('name', 'Full name', true, ['name']),
          ('email', 'Email', true, ['email id', 'email address', 'mail']),
          ('password', 'Temporary password', false, ['password']),
        ];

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
    required String schoolCode,
    Set<String> existingEmails = const {},
    Random? random,
  }) {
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
        final age = f['age'] ?? '';
        if (error == null && (f['rollNo'] ?? '').isEmpty) error = 'Roll number is empty.';
        if (error == null && !RegExp(r'^\d{4,8}$').hasMatch(f['pin']!)) error = 'PIN must be 4 to 8 digits.';
        if (error == null && age.isNotEmpty && ((int.tryParse(age) ?? 0) < 2 || int.parse(age) > 25)) {
          error = 'Age must be a number between 2 and 25.';
        }
        if (error == null && f['bloodGroup']!.isNotEmpty && !bloodGroups.contains(f['bloodGroup'])) {
          error = 'Blood group must be one of ${bloodGroups.join(' ')}.';
        }
        if (error == null && f['parentEmail']!.isNotEmpty && !_isEmail(f['parentEmail']!)) {
          error = "Parent's email is not valid.";
        }
        if (error == null) f['email'] = AuthService.studentEmail(f['name']!, f['rollNo']!, schoolCode);
      } else {
        f['email'] = (f['email'] ?? '').toLowerCase();
        if ((f['password'] ?? '').isEmpty) {
          f['password'] = tempPassword(rnd);
          generated = true;
        }
        if (error == null && !_isEmail(f['email']!)) error = 'Email is not valid.';
        if (error == null && f['password']!.length < 6) error = 'Temporary password must be 6 or more characters.';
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
    final notes = role == Roles.student
        ? const [
            ('Full name *', 'Asha Kumar', 'The student signs in with this exact name.'),
            ('Roll number *', '12', 'The student signs in with this too. Name + roll number must be different for each student.'),
            ('Class', 'Class 8', 'Write it the same way as on the Classes page.'),
            ('Section', 'B', ''),
            ('PIN', '', '4 to 8 digits. Leave blank and the app makes one; you download them after the import.'),
            ('Age', '13', 'Optional.'),
            ('Blood group', 'O+', 'Optional. One of A+ A- B+ B- AB+ AB- O+ O-.'),
            ("Parent's name", 'Ravi Kumar', 'Optional.'),
            (
              "Parent's email",
              'ravi@example.com',
              'Optional. The parent is linked to this child when they sign up with this email.',
            ),
          ]
        : const [
            ('Full name *', 'Meena Iyer', ''),
            ('Email *', 'meena@example.com', 'They sign in with this email.'),
            (
              'Temporary password',
              '',
              '6 or more characters. Leave blank and the app makes one; you download them after the import.',
            ),
          ];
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
        for (final h in ['Full name', 'Roll number', 'Class', 'Section', 'School code', 'PIN']) xl.TextCellValue(h),
      ]);
      for (final r in added) {
        book.appendRow(sheet, [
          for (final v in [
            r.name,
            r.fields['rollNo']!,
            r.fields['className'] ?? '',
            r.fields['section'] ?? '',
            schoolCode,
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
        await batch.commit();
        results.add(ImportResult(r, ImportOutcome.added));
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
    return results;
  }
}
