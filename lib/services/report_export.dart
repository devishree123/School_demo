import 'dart:typed_data';

import 'package:excel/excel.dart' as xl;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'attendance_service.dart';
import 'auth_service.dart';
import 'fee_service.dart';
import 'marks_service.dart';

/// A class of the school, for the pickers on the Reports page.
typedef ExportClass = ({String id, String label, List<ClassStudent> students});

/// A student with the class they are in.
typedef StudentInfo = ({String uid, String name, String rollNo, String classId, String classLabel});

/// One row of the fees report: one fee for one student.
class FeeLine {
  FeeLine({
    required this.fee,
    required this.term,
    required this.dueDate,
    required this.amount,
    required this.classLabel,
    required this.student,
    required this.rollNo,
    required this.status,
    this.paidOn = '',
    this.method = '',
    this.receiptNo = '',
  });

  final String fee;
  final String term;
  final String dueDate;
  final int amount;
  final String classLabel;
  final String student;
  final String rollNo;

  /// Paid, Due or Overdue.
  final String status;
  final String paidOn;
  final String method;
  final String receiptNo;

  bool get paid => status == 'Paid';
}

/// One student's report card for one term.
class CardData {
  CardData({required this.name, required this.rollNo, required this.rows});
  final String name;
  final String rollNo;
  final List<ReportRow> rows;

  num get obtained => rows.fold<num>(0, (a, r) => a + r.obtained);
  num get max => rows.fold<num>(0, (a, r) => a + r.max);
  double get percent => max == 0 ? 0 : obtained * 100 / max;
  String get grade => MarksService.grade(percent);
}

/// Report cards, attendance and fees as Excel or PDF files.
///
/// The `load…` functions read the school's records (the school admin can read all of them; the rules decide).
/// The `…Xlsx` and `…Pdf` functions only turn data into a file, so they are easy to test.
/// Files are made on this device and are not uploaded anywhere.
class ReportExport {
  static const xlsxType = 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet';
  static const pdfType = 'application/pdf';

  static const monthNames = [
    'January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'
  ];

  static int daysIn(DateTime month) => DateTime(month.year, month.month + 1, 0).day;

  static String monthLabel(DateTime m) => '${monthNames[m.month - 1]} ${m.year}';

  static String _num(num n) => n == n.roundToDouble() ? '${n.round()}' : n.toStringAsFixed(1);
  static String _day(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  /// A file-name-safe piece of text.
  static String fileSafe(String s) => s.trim().replaceAll(RegExp(r'[^A-Za-z0-9]+'), '_').replaceAll(RegExp(r'^_+|_+$'), '');

  // ================================================================ loading

  /// Every class with its students, by class name then section.
  static Future<List<ExportClass>> loadClasses(String schoolId) async {
    final snap = await AuthService.db.collection('schools').doc(schoolId).collection('classes').get();
    final out = <ExportClass>[];
    for (final d in snap.docs) {
      final m = d.data();
      final label = '${m['className'] ?? d.id}${'${m['section'] ?? ''}'.isEmpty ? '' : ' ${m['section']}'}'.trim();
      final students = <ClassStudent>[
        for (final s in (m['students'] as List<dynamic>? ?? const []))
          if (s is Map<String, dynamic>) (uid: '${s['uid'] ?? ''}', name: '${s['name'] ?? ''}', rollNo: '${s['rollNo'] ?? ''}'),
      ]..sort((a, b) => (int.tryParse(a.rollNo) ?? 0).compareTo(int.tryParse(b.rollNo) ?? 0));
      out.add((id: d.id, label: label, students: students));
    }
    out.sort((a, b) => _classOrder(a.label).compareTo(_classOrder(b.label)));
    return out;
  }

  static String _classOrder(String label) {
    final n = int.tryParse(RegExp(r'\d+').firstMatch(label)?.group(0) ?? '') ?? 999;
    return '${n.toString().padLeft(3, '0')}$label';
  }

  /// All fees against all students, with what has been paid.
  static Future<List<FeeLine>> loadFees(String schoolId, {DateTime? today}) async {
    final db = AuthService.db.collection('schools').doc(schoolId);
    final classes = await loadClasses(schoolId);
    final fees = [for (final d in (await db.collection('fees').orderBy('dueDate').get()).docs) FeeItem.fromDoc(d)];
    final payments = {
      for (final d in (await db.collection('feePayments').get()).docs) d.id: FeePayment.fromMap(d.data()),
    };
    final students = <StudentInfo>[
      for (final c in classes)
        for (final s in c.students) (uid: s.uid, name: s.name, rollNo: s.rollNo, classId: c.id, classLabel: c.label),
    ];
    return feeLines(fees, students, payments, today ?? DateTime.now());
  }

  /// Pure: one line per fee per student it applies to. A whole-school fee applies to every student;
  /// a class fee only to that class.
  static List<FeeLine> feeLines(List<FeeItem> fees, List<StudentInfo> students, Map<String, FeePayment> payments, DateTime today) {
    final todayKey = _day(today);
    final lines = <FeeLine>[];
    for (final f in fees) {
      for (final s in students) {
        if (f.audience != FeeService.wholeSchool && f.audience != s.classId) continue;
        final p = payments[FeeService.paymentId(f.id, s.uid)];
        final overdue = f.dueDate.isNotEmpty && f.dueDate.compareTo(todayKey) < 0;
        lines.add(FeeLine(
          fee: f.title,
          term: f.term,
          dueDate: f.dueDate,
          amount: f.amount,
          classLabel: s.classLabel,
          student: s.name,
          rollNo: s.rollNo,
          status: p != null ? 'Paid' : (overdue ? 'Overdue' : 'Due'),
          paidOn: p?.paidAt == null ? '' : _day(p!.paidAt!),
          method: p?.method ?? '',
          receiptNo: p?.receiptNo ?? '',
        ));
      }
    }
    lines.sort((a, b) {
      final c = a.dueDate.compareTo(b.dueDate);
      if (c != 0) return c;
      final f = a.fee.compareTo(b.fee);
      if (f != 0) return f;
      final k = _classOrder(a.classLabel).compareTo(_classOrder(b.classLabel));
      return k != 0 ? k : (int.tryParse(a.rollNo) ?? 0).compareTo(int.tryParse(b.rollNo) ?? 0);
    });
    return lines;
  }

  /// A class's attendance for [month]: student uid -> day of month -> Present / Absent / Leave.
  static Future<Map<String, Map<int, String>>> loadAttendance(String schoolId, ExportClass cls, DateTime month) async {
    final out = <String, Map<int, String>>{};
    final results = await Future.wait([
      for (final s in cls.students) AttendanceService.studentMonth(schoolId, s.uid, month),
    ]);
    for (var i = 0; i < cls.students.length; i++) {
      out[cls.students[i].uid] = results[i];
    }
    return out;
  }

  /// The report cards of a class for [term], from published marks. Students with no marks get an empty card.
  static Future<List<CardData>> loadReportCards(String schoolId, ExportClass cls, String term) async {
    final snap = await AuthService.db
        .collection('schools')
        .doc(schoolId)
        .collection('marks')
        .where('classId', isEqualTo: cls.id)
        .where('published', isEqualTo: true)
        .get();
    final byStudent = <String, List<Mark>>{};
    for (final d in snap.docs) {
      final m = Mark.fromMap(d.data());
      (byStudent[m.studentUid] ??= []).add(m);
    }
    return reportCards(cls.students, byStudent, term);
  }

  /// Pure: a card per student for [term].
  static List<CardData> reportCards(List<ClassStudent> students, Map<String, List<Mark>> marks, String term) => [
        for (final s in students)
          CardData(name: s.name, rollNo: s.rollNo, rows: MarksService.reportCard(marks[s.uid] ?? const [])[term] ?? const []),
      ];

  // ================================================================ Excel

  static xl.CellValue _t(String s) => xl.TextCellValue(s);
  static xl.CellValue _i(num n) => n is int ? xl.IntCellValue(n) : xl.DoubleCellValue(n.toDouble());

  static xl.Excel _book(String firstSheet) {
    final book = xl.Excel.createExcel();
    book.rename(book.getDefaultSheet()!, firstSheet);
    return book;
  }

  static Uint8List _bytes(xl.Excel book) => Uint8List.fromList(book.encode()!);

  /// Per fee: how many students, how many have paid, what is collected and what is outstanding.
  static List<List<Object>> feeSummary(List<FeeLine> lines) {
    final byFee = <String, List<FeeLine>>{};
    for (final l in lines) {
      (byFee['${l.dueDate}|${l.fee}'] ??= []).add(l);
    }
    return [
      for (final e in byFee.entries)
        [
          e.value.first.fee,
          e.value.first.term,
          e.value.first.dueDate,
          e.value.first.amount,
          e.value.length,
          e.value.where((l) => l.paid).length,
          e.value.where((l) => l.paid).fold<int>(0, (a, l) => a + l.amount),
          e.value.where((l) => !l.paid).fold<int>(0, (a, l) => a + l.amount),
        ],
    ];
  }

  static const _feeHeads = ['Fee', 'Term', 'Due date', 'Amount (Rs)', 'Class', 'Roll no', 'Student', 'Status', 'Paid on', 'Method', 'Receipt'];
  static const _feeSummaryHeads = ['Fee', 'Term', 'Due date', 'Amount each (Rs)', 'Students', 'Paid', 'Collected (Rs)', 'Outstanding (Rs)'];

  static Uint8List feesXlsx(String schoolName, List<FeeLine> lines) {
    final book = _book('Summary');
    book.appendRow('Summary', [_t('$schoolName - fees report')]);
    book.appendRow('Summary', [for (final h in _feeSummaryHeads) _t(h)]);
    final summary = feeSummary(lines);
    for (final r in summary) {
      book.appendRow('Summary', [for (final v in r) v is num ? _i(v) : _t('$v')]);
    }
    book.appendRow('Summary', [
      _t('Total'), _t(''), _t(''), _t(''),
      _i(summary.fold<int>(0, (a, r) => a + (r[4] as int))),
      _i(summary.fold<int>(0, (a, r) => a + (r[5] as int))),
      _i(summary.fold<int>(0, (a, r) => a + (r[6] as int))),
      _i(summary.fold<int>(0, (a, r) => a + (r[7] as int))),
    ]);
    book.appendRow('Details', [for (final h in _feeHeads) _t(h)]);
    for (final l in lines) {
      book.appendRow('Details', [
        _t(l.fee), _t(l.term), _t(l.dueDate), _i(l.amount), _t(l.classLabel), _t(l.rollNo), _t(l.student),
        _t(l.status), _t(l.paidOn), _t(l.method), _t(l.receiptNo),
      ]);
    }
    book.setDefaultSheet('Summary');
    return _bytes(book);
  }

  /// [days]: student uid -> day -> Present / Absent / Leave. [daysInMonth] is the number of days of that month.
  static Uint8List attendanceXlsx(String schoolName, String classLabel, DateTime month, List<ClassStudent> students,
      Map<String, Map<int, String>> days) {
    final n = daysIn(month);
    final book = _book('Attendance');
    book.appendRow('Attendance', [_t('$schoolName - attendance, $classLabel, ${monthLabel(month)}')]);
    book.appendRow('Attendance', [
      _t('Roll no'), _t('Student'),
      for (var d = 1; d <= n; d++) _t('$d'),
      _t('Present'), _t('Absent'), _t('Leave'), _t('Attendance %'),
    ]);
    for (final s in students) {
      final m = days[s.uid] ?? const {};
      final t = attendanceTotals(m);
      book.appendRow('Attendance', [
        _t(s.rollNo), _t(s.name),
        for (var d = 1; d <= n; d++) _t(_code(m[d])),
        _i(t.present), _i(t.absent), _i(t.leave), _i(t.percent.round()),
      ]);
    }
    book.appendRow('Attendance', [_t('P = present, A = absent, L = leave, blank = not marked')]);
    return _bytes(book);
  }

  static Uint8List reportCardsXlsx(String schoolName, String classLabel, String term, List<CardData> cards) {
    final subjects = {for (final c in cards) for (final r in c.rows) r.subject}.toList()..sort();
    final book = _book('Report cards');
    book.appendRow('Report cards', [_t('$schoolName - report cards, $classLabel, $term')]);
    book.appendRow('Report cards', [
      _t('Roll no'), _t('Student'),
      for (final s in subjects) _t('$s (marks)'),
      _t('Total'), _t('Out of'), _t('Percent'), _t('Grade'),
    ]);
    for (final c in cards) {
      final bySubject = {for (final r in c.rows) r.subject: r};
      book.appendRow('Report cards', [
        _t(c.rollNo), _t(c.name),
        for (final s in subjects) bySubject[s] == null ? _t('') : _i(bySubject[s]!.obtained),
        if (c.rows.isEmpty) _t('') else _i(c.obtained),
        if (c.rows.isEmpty) _t('') else _i(c.max),
        if (c.rows.isEmpty) _t('') else _i(double.parse(c.percent.toStringAsFixed(1))),
        _t(c.rows.isEmpty ? 'No marks' : c.grade),
      ]);
    }
    return _bytes(book);
  }

  // ================================================================ attendance maths

  static String _code(String? s) => switch (s) {
        'Present' => 'P',
        'Absent' => 'A',
        'Leave' => 'L',
        _ => '',
      };

  /// Present / absent / leave days and the attendance percentage (leave counts as a day marked, not as present).
  static ({int present, int absent, int leave, double percent}) attendanceTotals(Map<int, String> days) {
    final present = days.values.where((v) => v == 'Present').length;
    final absent = days.values.where((v) => v == 'Absent').length;
    final leave = days.values.where((v) => v == 'Leave').length;
    final marked = present + absent + leave;
    return (present: present, absent: absent, leave: leave, percent: marked == 0 ? 0 : present * 100 / marked);
  }

  // ================================================================ PDF

  static pw.Widget _title(String schoolName, Uint8List? logo, String title, String sub) => pw.Row(children: [
        if (logo != null) ...[pw.Container(width: 44, height: 44, child: pw.Image(pw.MemoryImage(logo))), pw.SizedBox(width: 10)],
        pw.Expanded(
          child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
            pw.Text(schoolName, style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold)),
            pw.Text(title, style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold, color: PdfColors.red900)),
            if (sub.isNotEmpty) pw.Text(sub, style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey700)),
          ]),
        ),
      ]);

  static pw.Widget _table(List<String> heads, List<List<String>> rows, {double fontSize = 9, Map<int, pw.TableColumnWidth>? widths}) =>
      pw.TableHelper.fromTextArray(
        headers: heads,
        data: rows,
        headerStyle: pw.TextStyle(fontSize: fontSize, fontWeight: pw.FontWeight.bold, color: PdfColors.white),
        headerDecoration: const pw.BoxDecoration(color: PdfColors.red900),
        cellStyle: pw.TextStyle(fontSize: fontSize),
        cellPadding: const pw.EdgeInsets.symmetric(horizontal: 3, vertical: 3),
        rowDecoration: const pw.BoxDecoration(border: pw.Border(bottom: pw.BorderSide(color: PdfColors.grey300, width: 0.5))),
        columnWidths: widths,
      );

  static Future<Uint8List> feesPdf(String schoolName, Uint8List? logo, List<FeeLine> lines) async {
    final doc = pw.Document();
    final summary = feeSummary(lines);
    doc.addPage(pw.MultiPage(
      pageFormat: PdfPageFormat.a4.landscape,
      margin: const pw.EdgeInsets.all(28),
      header: (_) => _title(schoolName, logo, 'Fees report', 'Made on ${_day(DateTime.now())}'),
      build: (_) => [
        pw.SizedBox(height: 10),
        pw.Text('Summary', style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold)),
        pw.SizedBox(height: 4),
        _table(_feeSummaryHeads, [for (final r in summary) [for (final v in r) '$v']]),
        pw.SizedBox(height: 14),
        pw.Text('Every student', style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold)),
        pw.SizedBox(height: 4),
        _table(
          ['Fee', 'Due date', 'Amount (Rs)', 'Class', 'Roll', 'Student', 'Status', 'Paid on', 'Method', 'Receipt'],
          [
            for (final l in lines)
              [l.fee, l.dueDate, '${l.amount}', l.classLabel, l.rollNo, l.student, l.status, l.paidOn, l.method, l.receiptNo],
          ],
          fontSize: 8,
        ),
      ],
      footer: (c) => pw.Align(alignment: pw.Alignment.centerRight, child: pw.Text('Page ${c.pageNumber} of ${c.pagesCount}', style: const pw.TextStyle(fontSize: 8))),
    ));
    return doc.save();
  }

  static Future<Uint8List> attendancePdf(String schoolName, Uint8List? logo, String classLabel, DateTime month,
      List<ClassStudent> students, Map<String, Map<int, String>> days) async {
    final n = daysIn(month);
    final doc = pw.Document();
    doc.addPage(pw.MultiPage(
      pageFormat: PdfPageFormat.a4.landscape,
      margin: const pw.EdgeInsets.all(24),
      header: (_) => _title(schoolName, logo, 'Attendance, $classLabel', monthLabel(month)),
      build: (_) => [
        pw.SizedBox(height: 10),
        _table(
          ['Roll', 'Student', for (var d = 1; d <= n; d++) '$d', 'P', 'A', 'L', '%'],
          [
            for (final s in students)
              () {
                final m = days[s.uid] ?? const <int, String>{};
                final t = attendanceTotals(m);
                return [s.rollNo, s.name, for (var d = 1; d <= n; d++) _code(m[d]), '${t.present}', '${t.absent}', '${t.leave}', '${t.percent.round()}'];
              }(),
          ],
          fontSize: 7,
          widths: {0: const pw.FixedColumnWidth(26), 1: const pw.FixedColumnWidth(96)},
        ),
        pw.SizedBox(height: 8),
        pw.Text('P = present, A = absent, L = leave, blank = not marked. % = present days of days marked.',
            style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700)),
      ],
    ));
    return doc.save();
  }

  /// One page per student.
  static Future<Uint8List> reportCardsPdf(String schoolName, Uint8List? logo, String classLabel, String term, List<CardData> cards) async {
    final doc = pw.Document();
    if (cards.isEmpty) {
      doc.addPage(pw.Page(build: (_) => pw.Text('No students in $classLabel.')));
    }
    for (final c in cards) {
      doc.addPage(pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(40),
        build: (_) => pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
          _title(schoolName, logo, 'Report card - $term', ''),
          pw.Divider(color: PdfColors.red900),
          pw.SizedBox(height: 6),
          pw.Text('Student: ${c.name}', style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold)),
          pw.Text('Class: $classLabel     Roll no: ${c.rollNo}', style: const pw.TextStyle(fontSize: 11)),
          pw.SizedBox(height: 14),
          if (c.rows.isEmpty)
            pw.Text('No marks have been published for this term yet.')
          else ...[
            _table(
              ['Subject', 'Marks', 'Out of', '%', 'Grade'],
              [for (final r in c.rows) [r.subject, _num(r.obtained), _num(r.max), '${r.percent.round()}', r.grade]],
              fontSize: 11,
            ),
            pw.SizedBox(height: 10),
            pw.Container(
              padding: const pw.EdgeInsets.all(8),
              decoration: const pw.BoxDecoration(color: PdfColors.grey200),
              child: pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceBetween, children: [
                pw.Text('Total ${_num(c.obtained)} / ${_num(c.max)}', style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold)),
                pw.Text('${c.percent.toStringAsFixed(1)}%   Grade ${c.grade}', style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold)),
              ]),
            ),
          ],
          pw.Spacer(),
          pw.Text('Made on ${_day(DateTime.now())}', style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700)),
        ]),
      ));
    }
    return doc.save();
  }
}
