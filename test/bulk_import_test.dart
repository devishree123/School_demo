import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:school_app/services/auth_service.dart';
import 'package:school_app/services/bulk_import.dart';

void main() {
  group('parseCsv', () {
    test('quotes, commas inside quotes, doubled quotes, CRLF and BOM', () {
      final rows = BulkImport.parseCsv('﻿Full name,Roll\r\n"Kumar, Asha",12\r\n"Say ""hi""",7\n');
      expect(rows, [
        ['Full name', 'Roll'],
        ['Kumar, Asha', '12'],
        ['Say "hi"', '7'],
      ]);
    });

    test('last line without a line ending', () {
      expect(BulkImport.parseCsv('a,b\nc,d'), [
        ['a', 'b'],
        ['c', 'd'],
      ]);
    });
  });

  group('readTable', () {
    test('the student template reads back as headings only, and those headings pass the check', () {
      final t = BulkImport.readTable(Uint8List.fromList(BulkImport.template(Roles.student)), 'xlsx');
      expect(t, hasLength(1));
      expect(t.first.first, 'Full name *');
      expect(BulkImport.check([...t, ['Asha', '12']], Roles.student, schoolCode: 'ABC').single.ok, isTrue);
    });

    test('the teacher template headings pass the check', () {
      final t = BulkImport.readTable(Uint8List.fromList(BulkImport.template(Roles.teacher)), 'xlsx');
      expect(BulkImport.check([...t, ['Meena', 'm@x.com']], Roles.teacher, schoolCode: 'ABC').single.ok, isTrue);
    });

    test('csv drops empty rows', () {
      final t = BulkImport.readTable(Uint8List.fromList(utf8.encode('Full name,Email\n,\nMeena,m@x.com\n')), '.CSV');
      expect(t.length, 2);
    });

    test('other file types are refused', () {
      expect(() => BulkImport.readTable(Uint8List(0), 'xls'), throwsFormatException);
    });
  });

  group('check students', () {
    List<ImportRow> run(List<List<String>> rows, {Set<String> existing = const {}}) =>
        BulkImport.check(rows, Roles.student, schoolCode: 'ABC', existingEmails: existing, random: Random(1));

    final head = ['Full name *', 'Roll No', 'Class', 'Sec', 'PIN', 'Age', 'Blood group', "Parent's name", 'Parent Email'];

    test('a good row builds the login and makes a PIN when blank', () {
      final r = run([head, ['Asha Kumar', '12', 'Class 8', 'b', '', '13', 'o+', 'Ravi', 'Ravi@X.com']]).single;
      expect(r.ok, isTrue, reason: r.error);
      expect(r.fields['email'], AuthService.studentEmail('Asha Kumar', '12'));
      expect(r.fields['section'], 'B');
      expect(r.fields['bloodGroup'], 'O+');
      expect(r.fields['parentEmail'], 'ravi@x.com');
      expect(r.fields['pin'], matches(RegExp(r'^\d{6}$')));
      expect(r.generatedSecret, isTrue);
    });

    test('a given PIN is kept', () {
      final r = run([head, ['Asha', '12', '', '', '4321', '', '', '', '']]).single;
      expect(r.fields['pin'], '4321');
      expect(r.generatedSecret, isFalse);
    });

    test('problems are reported per row', () {
      final rows = run([
        head,
        ['', '1', '', '', '', '', '', '', ''],
        ['Ben', '', '', '', '', '', '', '', ''],
        ['Cara', '3', '', '', '12', '', '', '', ''],
        ['Dev', '4', '', '', '', '40', '', '', ''],
        ['Eli', '5', '', '', '', '', 'Z+', '', ''],
        ['Fay', '6', '', '', '', '', '', '', 'not-an-email'],
        ['Gita', '7', '', '', '', '', 'B +ve', '', ''],
      ]);
      expect(rows.map((r) => r.error).toList(), [
        'Full name is empty.',
        'Roll number is empty.',
        'PIN must be 4 to 8 digits.',
        'Age must be a number between 2 and 25.',
        startsWith('Blood group must be'),
        "Parent's email is not valid.",
        null,
      ]);
      expect(rows.last.fields['bloodGroup'], 'B+');
      expect(rows.first.line, 2);
    });

    test('duplicates in the file and students already in the school', () {
      final existing = {AuthService.studentEmail('Old Kid', '9')};
      final rows = run([
        ['Name', 'Roll'],
        ['Asha', '1'],
        ['asha', '1'],
        ['Old Kid', '9'],
      ], existing: existing);
      expect(rows[0].ok, isTrue);
      expect(rows[1].error, 'Same full name and roll number as row 2.');
      expect(rows[2].error, 'Already added.');
    });

    test('a missing required heading is a clear error', () {
      expect(
        () => run([
          ['Full name', 'Class'],
          ['A', '8'],
        ]),
        throwsA(isA<FormatException>().having((e) => e.message, 'message', contains('Roll number'))),
      );
    });

    test('too many rows', () {
      expect(
        () => run([
          ['Name', 'Roll'],
          for (var i = 0; i <= BulkImport.maxRows; i++) ['N$i', '$i'],
        ]),
        throwsFormatException,
      );
    });
  });

  group('check teachers and parents', () {
    test('email is cleaned, password made when blank, short password refused', () {
      final rows = BulkImport.check([
        ['Name', 'Email address', 'Password'],
        ['Meena', ' Meena@School.IN ', ''],
        ['Ravi', 'ravi@x.com', '123'],
        ['Sam', 'nope', ''],
        ['Meena 2', 'meena@school.in', 'secret1'],
      ], Roles.teacher, schoolCode: 'ABC', random: Random(2));
      expect(rows[0].ok, isTrue);
      expect(rows[0].fields['email'], 'meena@school.in');
      expect(rows[0].fields['password'], hasLength(8));
      expect(rows[1].error, 'Temporary password must be 6 or more characters.');
      expect(rows[2].error, 'Email is not valid.');
      expect(rows[3].error, 'Same email as row 2.');
    });
  });

  test('sign-in sheet lists only the people added', () {
    final rows = BulkImport.check([
      ['Name', 'Roll', 'PIN'],
      ['Asha', '1', '1111'],
      ['Ben', '2', '2222'],
    ], Roles.student, schoolCode: 'ABC');
    final sheet = BulkImport.loginsSheet(Roles.student, 'ABC', [
      ImportResult(rows[0], ImportOutcome.added),
      ImportResult(rows[1], ImportOutcome.failed, 'x'),
    ]);
    final t = BulkImport.readTable(Uint8List.fromList(sheet), 'xlsx');
    expect(t, [
      ['Full name', 'Roll number', 'Class', 'Section', 'School code', 'PIN'],
      ['Asha', '1', '', '', 'ABC', '1111'],
    ]);
  });
}
