import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:school_app/services/auth_service.dart';
import 'package:school_app/services/bulk_import.dart';
import 'package:school_app/services/onboarding.dart';

/// A school with Class 8 B (Maths and English already have teachers) and two students.
final ctx = SchoolContext(
  classes: [
    ClassOption(id: 'class-8-B', label: 'Class 8 B', subjectTeachers: {'maths': 'Priya', 'english': 'Ravi'}),
    ClassOption(id: 'class-9-A', label: 'Class 9 A', subjectTeachers: {}),
  ],
  studentLogins: {AuthService.studentEmail('Asha Kumar', '12'): 'kid1'},
  students: [
    (uid: 'kid1', name: 'Asha Kumar', rollNo: '12', classLabel: 'Class 8 B', parentEmail: ''),
    (uid: 'kid2', name: 'Rohan', rollNo: '3', classLabel: 'Class 8 B', parentEmail: 'old@x.com'),
  ],
  parentEmails: {'old@x.com'},
);

void main() {
  mobileLoginTests();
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
    test('the student template reads back as headings only, and a full row passes the check', () {
      final t = BulkImport.readTable(Uint8List.fromList(BulkImport.template(Roles.student)), 'xlsx');
      expect(t, hasLength(1));
      expect(t.first.first, 'Full name *');
      final row = ['Asha', '12', 'Class 8', 'B', 'Ravi', 'ravi@x.com', '', '', ''];
      expect(BulkImport.check([...t, row], Roles.student).single.ok, isTrue);
    });

    test('the teacher template needs a class and a subject', () {
      final t = BulkImport.readTable(Uint8List.fromList(BulkImport.template(Roles.teacher)), 'xlsx');
      final rows = BulkImport.check([
        ...t,
        ['Meena', '9876543210', 'Class 8', 'B', 'Science', 'Yes', ''],
      ], Roles.teacher, context: ctx);
      expect(rows.single.ok, isTrue, reason: rows.single.error);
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
        BulkImport.check(rows, Roles.student, existingEmails: existing, random: Random(1));

    final head = ['Full name *', 'Roll No', 'Class', 'Sec', "Parent's name", 'Parent Email', 'PIN', 'Age', 'Blood group'];
    List<String> row(String name, String roll,
            {String cls = 'Class 8', String sec = 'b', String pn = 'Ravi', String pe = '98765 43210', String pin = '', String age = '', String blood = ''}) =>
        [name, roll, cls, sec, pn, pe, pin, age, blood];

    test('a good row builds the login and makes a PIN when blank', () {
      final r = run([head, row('Asha Kumar', '12', age: '13', blood: 'o+')]).single;
      expect(r.ok, isTrue, reason: r.error);
      expect(r.fields['email'], AuthService.studentEmail('Asha Kumar', '12'));
      expect(r.fields['section'], 'B');
      expect(r.fields['bloodGroup'], 'O+');
      expect(r.fields['parentEmail'], '9876543210@parents.schoolplatform.app');
      expect(r.fields['pin'], matches(RegExp(r'^\d{6}$')));
      expect(r.generatedSecret, isTrue);
    });

    test('a given PIN is kept', () {
      final r = run([head, row('Asha', '12', pin: '4321')]).single;
      expect(r.fields['pin'], '4321');
      expect(r.generatedSecret, isFalse);
    });

    test('every needed detail is mandatory; age and blood group are not', () {
      final rows = run([
        head,
        row('', '1'),
        row('Ben', ''),
        row('Cara', '3', cls: ''),
        row('Dev', '4', sec: ''),
        row('Eli', '5', pn: ''),
        row('Fay', '6', pe: ''),
        row('Gus', '7', pe: '12345'),
        row('Hal', '8', pin: '12'),
        row('Ian', '9', age: '40'),
        row('Jo', '10', blood: 'Z+'),
        row('Kim', '11', blood: 'B +ve'),
      ]);
      expect(rows.map((r) => r.error).toList(), [
        'Full name is empty.',
        'Roll number is empty.',
        startsWith('Class is empty'),
        startsWith('Section is empty'),
        "Parent's name is empty.",
        startsWith("Parent's mobile number is empty"),
        "Parent's mobile number must be 10 digits.",
        'PIN must be 4 to 8 digits.',
        'Age must be a number between 2 and 25.',
        startsWith('Blood group must be'),
        null,
      ]);
      expect(rows.last.fields['bloodGroup'], 'B+');
      expect(rows.first.line, 2);
    });

    test('duplicates in the file and students already in the school', () {
      final existing = {AuthService.studentEmail('Old Kid', '9')};
      final rows = run([
        head,
        row('Asha', '1'),
        row('asha', '1'),
        row('Old Kid', '9'),
      ], existing: existing);
      expect(rows[0].ok, isTrue);
      expect(rows[1].error, 'Same full name and roll number as row 2.');
      expect(rows[2].error, 'Already added.');
    });

    test('a missing required heading is a clear error', () {
      expect(
        () => run([
          ['Full name', 'Roll number', 'Class', 'Section'],
          ['A', '8', 'Class 8', 'B'],
        ]),
        throwsA(isA<FormatException>().having((e) => e.message, 'message', contains("Parent's name"))),
      );
    });

    test('too many rows', () {
      expect(
        () => run([
          head,
          for (var i = 0; i <= BulkImport.maxRows; i++) row('N$i', '$i'),
        ]),
        throwsFormatException,
      );
    });
  });

  group('check teachers', () {
    final head = ['Name', 'Email address', 'Class', 'Section', 'Subject', 'Class teacher', 'Password'];
    List<ImportRow> run(List<List<String>> rows) => BulkImport.check([head, ...rows], Roles.teacher, context: ctx, random: Random(2));

    test('a good row: mobile is both username and password, class and subject kept', () {
      final r = run([['Meena', ' 98765 43210 ', 'Class 8', 'b', 'Science', 'yes', '']]).single;
      expect(r.ok, isTrue, reason: r.error);
      expect(r.fields['email'], '9876543210@teachers.schoolplatform.app');
      expect(r.fields['password'], '9876543210');
      expect(r.fields['classId'], 'class-8-B');
      expect(r.fields['classTeacher'], 'yes');
    });

    test('a teacher must have a class that exists and a subject nobody teaches yet', () {
      final rows = run([
        ['A', '9800000000', '', 'B', 'Maths', '', ''],
        ['B', '9800000001', 'Class 8', '', 'Maths', '', ''],
        ['C', '9800000002', 'Class 8', 'B', '', '', ''],
        ['D', '9800000003', 'Class 9', 'Z', 'Maths', '', ''],
        ['E', '9800000004', 'Class 8', 'B', 'english', '', ''],
        ['F', '9800000005', 'Class 8', 'B', 'Science', '', ''],
        ['G', '9800000006', 'Class 8', 'B', 'science', '', ''],
      ]);
      expect(rows.map((r) => r.error).toList(), [
        startsWith('Class is empty'),
        startsWith('Section is empty'),
        startsWith('Subject is empty'),
        contains('does not exist yet'),
        allOf(contains('already has a teacher'), contains('Ravi')),
        null,
        'Same class and subject as row 7. One teacher per subject in a class.',
      ]);
    });

    test('the mobile number must be 10 digits', () {
      final rows = run([
        ['Ravi', '12345', 'Class 8', 'B', 'Hindi', '', ''],
        ['Sam', 'nope', 'Class 8', 'B', 'Hindi', '', ''],
      ]);
      expect(rows[0].error, 'Mobile number must be 10 digits.');
      expect(rows[1].error, 'Mobile number must be 10 digits.');
    });
  });

  group('check parents', () {
    final head = ['Name', 'Email', "Child's name", "Child's roll number", 'Password'];
    List<ImportRow> run(List<List<String>> rows) => BulkImport.check([head, ...rows], Roles.parent, context: ctx, random: Random(3));

    test('a parent must name a child who is already in the school', () {
      final rows = run([
        ['Ravi', '9811111111', 'Asha Kumar', '12', ''],
        ['Sita', '9822222222', 'Nobody', '5', ''],
        ['Mo', '9833333333', '', '', ''],
        ['Ravi2', '9844444444', 'asha kumar', '12', ''],
      ]);
      expect(rows[0].ok, isTrue, reason: rows[0].error);
      expect(rows[0].fields['childUid'], 'kid1');
      expect(rows[1].error, contains('Add the student first'));
      expect(rows[2].error, contains('child'));
      expect(rows[3].error, 'Same child as row 2.');
    });
  });

  group('Onboarding rules', () {
    test('a student needs class, section and parent', () {
      String? p({String c = 'Class 8', String s = 'B', String pn = 'Ravi', String pe = 'r@x.com'}) =>
          Onboarding.studentProblem(name: 'Asha', rollNo: '1', className: c, section: s, parentName: pn, parentEmail: pe);
      expect(p(), isNull);
      expect(p(c: ' '), isNotNull);
      expect(p(s: ''), isNotNull);
      expect(p(pn: ''), isNotNull);
      expect(p(pe: ''), isNotNull);
    });

    test('a child already linked to a parent login cannot get a second parent login', () {
      expect(Onboarding.childLinkProblem(ctx, null, '9800000000'), isNotNull);
      expect(Onboarding.childLinkProblem(ctx, 'kid1', 'new@x.com'), isNull);
      expect(Onboarding.childLinkProblem(ctx, 'kid2', 'new@x.com'), contains('already linked'));
      expect(Onboarding.childLinkProblem(ctx, 'kid2', 'old@x.com'), isNull);
    });
  });

  test('sign-in sheet lists only the people added', () {
    final rows = BulkImport.check([
      ['Name', 'Roll', 'Class', 'Section', "Parent's name", "Parent's email", 'PIN'],
      ['Asha', '1', 'Class 8', 'B', 'Ravi', 'r@x.com', '1111'],
      ['Ben', '2', 'Class 8', 'B', 'Ravi', 'r@x.com', '2222'],
    ], Roles.student);
    final sheet = BulkImport.loginsSheet(Roles.student, 'ABC', [
      ImportResult(rows[0], ImportOutcome.added),
      ImportResult(rows[1], ImportOutcome.failed, 'x'),
    ]);
    final t = BulkImport.readTable(Uint8List.fromList(sheet), 'xlsx');
    expect(t, [
      ['Full name', 'Roll number', 'Class', 'Section', 'PIN'],
      ['Asha', '1', 'Class 8', 'B', '1111'],
    ]);
  });
}

void mobileLoginTests() {
  group('mobile login', () {
    test('mobile numbers are cleaned and turned into an internal email', () {
      expect(AuthService.isMobile('98765 43210'), isTrue);
      expect(AuthService.isMobile('+91 98765-43210'), isTrue);
      expect(AuthService.isMobile('12345'), isFalse);
      expect(AuthService.contactEmail(Roles.parent, '98765 43210'), '9876543210@parents.schoolplatform.app');
      expect(AuthService.contactEmail(Roles.teacher, '9876543210'), '9876543210@teachers.schoolplatform.app');
      expect(AuthService.contactEmail(Roles.teacher, ' Old@School.in '), 'old@school.in');
      expect(AuthService.shownId('9876543210@parents.schoolplatform.app'), '9876543210');
    });
  });
}
