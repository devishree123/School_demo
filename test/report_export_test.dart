import 'package:excel/excel.dart' as xl;
import 'package:flutter_test/flutter_test.dart';
import 'package:school_app/services/attendance_service.dart';
import 'package:school_app/services/fee_service.dart';
import 'package:school_app/services/marks_service.dart';
import 'package:school_app/services/report_export.dart';

void main() {
  final students = <ClassStudent>[
    (uid: 'a', name: 'Asha Kumar', rollNo: '2'),
    (uid: 'b', name: 'Ravi Nair', rollNo: '1'),
  ];

  Mark mark(String uid, String subject, num? m, {String term = 'Term 1', num max = 50, bool absent = false}) => Mark(
      studentUid: uid, assessmentId: '$subject$term', subject: subject, name: 'Test', term: term, marks: m, maxMarks: max, absent: absent, remark: '');

  group('fees', () {
    final fees = [
      FeeItem(id: 'f1', title: 'Term 1 fee', amount: 5000, dueDate: '2026-11-01', term: 'Term 1', audience: 'school'),
      FeeItem(id: 'f2', title: 'Lab fee', amount: 800, dueDate: '2027-02-01', term: '', audience: 'class-8-B'),
    ];
    final studs = <StudentInfo>[
      (uid: 'a', name: 'Asha', rollNo: '1', classId: 'class-8-B', classLabel: 'Class 8 B'),
      (uid: 'b', name: 'Ravi', rollNo: '2', classId: 'class-9-A', classLabel: 'Class 9 A'),
    ];
    final paid = FeePayment(
        feeId: 'f1', studentUid: 'a', amount: 5000, method: 'cash', receiptNo: 'R-1', reference: '', paidAt: DateTime(2026, 10, 20), recordedByName: 'Admin');
    final lines = ReportExport.feeLines(fees, studs, {FeeService.paymentId('f1', 'a'): paid}, DateTime(2026, 12, 15));

    test('a whole-school fee applies to everyone, a class fee only to its class', () {
      expect(lines.where((l) => l.fee == 'Term 1 fee').length, 2);
      expect(lines.where((l) => l.fee == 'Lab fee').map((l) => l.student), ['Asha']);
    });

    test('paid, overdue and due are told apart', () {
      String status(String fee, String who) => lines.firstWhere((l) => l.fee == fee && l.student == who).status;
      expect(status('Term 1 fee', 'Asha'), 'Paid');
      expect(status('Term 1 fee', 'Ravi'), 'Overdue');
      expect(status('Lab fee', 'Asha'), 'Due');
      expect(lines.firstWhere((l) => l.paid).paidOn, '2026-10-20');
    });

    test('the summary adds up collected and outstanding', () {
      final s = ReportExport.feeSummary(lines).first; // Term 1 fee
      expect(s.sublist(4), [2, 1, 5000, 5000]);
    });

    test('Excel and PDF files are made', () async {
      final book = xl.Excel.decodeBytes(ReportExport.feesXlsx('ABC School', lines));
      expect(book.tables.keys, containsAll(['Summary', 'Details']));
      expect(book.tables['Details']!.rows.length, lines.length + 1);
      final pdf = await ReportExport.feesPdf('ABC School', null, lines);
      expect(String.fromCharCodes(pdf.sublist(0, 5)), '%PDF-');
    });
  });

  group('attendance', () {
    final days = {
      'a': {1: 'Present', 2: 'Present', 3: 'Absent', 4: 'Leave'},
      'b': <int, String>{},
    };

    test('totals and percentage', () {
      final t = ReportExport.attendanceTotals(days['a']!);
      expect((t.present, t.absent, t.leave), (2, 1, 1));
      expect(t.percent, 50);
      expect(ReportExport.attendanceTotals(const {}).percent, 0);
    });

    test('Excel has a column per day and P/A/L marks', () {
      final book = xl.Excel.decodeBytes(ReportExport.attendanceXlsx('ABC', 'Class 8 B', DateTime(2026, 12), students, days));
      final rows = book.tables['Attendance']!.rows;
      String cell(int r, int c) => '${rows[r][c]?.value ?? ''}';
      expect(cell(1, 0), 'Roll no');
      expect(cell(1, 2), '1');
      expect(cell(1, 32), '31'); // December has 31 days
      expect(cell(2, 1), 'Asha Kumar');
      expect([cell(2, 2), cell(2, 4), cell(2, 5)], ['P', 'A', 'L']);
    });

    test('PDF is made', () async {
      final pdf = await ReportExport.attendancePdf('ABC', null, 'Class 8 B', DateTime(2026, 2), students, days);
      expect(String.fromCharCodes(pdf.sublist(0, 5)), '%PDF-');
    });
  });

  group('report cards', () {
    final marks = {
      'a': [mark('a', 'Maths', 45), mark('a', 'Maths', 40), mark('a', 'English', 30), mark('a', 'Maths', 10, term: 'Term 2')],
      'b': [mark('b', 'Maths', null, absent: true)],
    };
    final cards = ReportExport.reportCards(students, marks, 'Term 1');

    test('a card per student, totals only from marks that were entered', () {
      expect(cards.length, 2);
      final asha = cards.first;
      expect(asha.rows.map((r) => r.subject), ['English', 'Maths']);
      expect(asha.obtained, 115);
      expect(asha.max, 150);
      expect(asha.percent, closeTo(76.67, 0.01));
      expect(asha.grade, 'B1');
      expect(cards.last.rows, isEmpty); // absent only
    });

    test('Excel has a column per subject', () {
      final book = xl.Excel.decodeBytes(ReportExport.reportCardsXlsx('ABC', 'Class 8 B', 'Term 1', cards));
      final rows = book.tables['Report cards']!.rows;
      expect('${rows[1][2]?.value}', 'English (marks)');
      expect('${rows[2][1]?.value}', 'Asha Kumar');
      expect('${rows[3][7]?.value}', 'No marks');
    });

    test('PDF has a page per student', () async {
      final pdf = await ReportExport.reportCardsPdf('ABC', null, 'Class 8 B', 'Term 1', cards);
      expect(String.fromCharCodes(pdf.sublist(0, 5)), '%PDF-');
      final one = await ReportExport.reportCardsPdf('ABC', null, 'Class 8 B', 'Term 1', cards.take(1).toList());
      expect(pdf.length, greaterThan(one.length));
    });
  });

  test('file names are made safe', () => expect(ReportExport.fileSafe(' Class 8 / B '), 'Class_8_B'));
}
