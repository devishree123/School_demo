import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../services/activity_log.dart';
import '../services/auth_service.dart';
import '../services/marks_service.dart';
import '../services/report_export.dart';
import '../services/school_brand.dart';
import '../theme.dart';

/// Saves a made file. On the web this downloads it; on a phone or computer it asks where to save.
Future<void> saveExport(BuildContext context, String fileName, Uint8List bytes, String mimeType) async {
  try {
    await FilePicker.saveFile(fileName: fileName, bytes: bytes, mimeType: mimeType);
  } catch (e) {
    if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not save the file: $e')));
  }
}

/// The school admin's Reports page: fees, attendance and report cards as Excel or PDF.
class ReportsPage extends StatefulWidget {
  const ReportsPage({super.key});

  @override
  State<ReportsPage> createState() => _ReportsPageState();
}

class _ReportsPageState extends State<ReportsPage> {
  String get _schoolId => AuthService.profile!.schoolId!;
  late final Future<List<ExportClass>> _classes = ReportExport.loadClasses(_schoolId);

  String? _attClass;
  String? _cardClass;
  String _term = MarksService.terms.first;
  late DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);
  String? _busy;
  String? _error;

  List<DateTime> get _months {
    final now = DateTime.now();
    return [for (var i = 0; i < 14; i++) DateTime(now.year, now.month - i)];
  }

  Future<void> _run(String key, Future<void> Function() job) async {
    setState(() {
      _busy = key;
      _error = null;
    });
    try {
      await job();
    } catch (e) {
      _error = AuthService.friendly(e);
    }
    if (mounted) setState(() => _busy = null);
  }

  String get _school => SchoolBrand.name;

  Future<void> _fees(bool pdf) => _run(pdf ? 'fees-pdf' : 'fees-xlsx', () async {
        final lines = await ReportExport.loadFees(_schoolId);
        if (lines.isEmpty) throw 'There are no fees or no students yet.';
        final name = 'fees_report_${DateTime.now().toIso8601String().substring(0, 10)}';
        if (pdf) {
          final bytes = await ReportExport.feesPdf(_school, SchoolBrand.logo, lines);
          if (!mounted) return;
          await saveExport(context, '$name.pdf', bytes, ReportExport.pdfType);
        } else {
          if (!mounted) return;
          await saveExport(context, '$name.xlsx', ReportExport.feesXlsx(_school, lines), ReportExport.xlsxType);
        }
        ActivityLog.log('Downloaded the fees report');
      });

  Future<void> _attendance(List<ExportClass> all, bool pdf) => _run(pdf ? 'att-pdf' : 'att-xlsx', () async {
        final cls = all.firstWhere((c) => c.id == _attClass);
        if (cls.students.isEmpty) throw '${cls.label} has no students yet.';
        final days = await ReportExport.loadAttendance(_schoolId, cls, _month);
        final name = 'attendance_${ReportExport.fileSafe(cls.label)}_${_month.year}-${_month.month.toString().padLeft(2, '0')}';
        if (pdf) {
          final bytes = await ReportExport.attendancePdf(_school, SchoolBrand.logo, cls.label, _month, cls.students, days);
          if (!mounted) return;
          await saveExport(context, '$name.pdf', bytes, ReportExport.pdfType);
        } else {
          final bytes = ReportExport.attendanceXlsx(_school, cls.label, _month, cls.students, days);
          if (!mounted) return;
          await saveExport(context, '$name.xlsx', bytes, ReportExport.xlsxType);
        }
        ActivityLog.log('Downloaded an attendance report', detail: cls.label);
      });

  Future<void> _cards(List<ExportClass> all, bool pdf) => _run(pdf ? 'card-pdf' : 'card-xlsx', () async {
        final cls = all.firstWhere((c) => c.id == _cardClass);
        if (cls.students.isEmpty) throw '${cls.label} has no students yet.';
        final cards = await ReportExport.loadReportCards(_schoolId, cls, _term);
        final name = 'report_cards_${ReportExport.fileSafe(cls.label)}_${ReportExport.fileSafe(_term)}';
        if (pdf) {
          final bytes = await ReportExport.reportCardsPdf(_school, SchoolBrand.logo, cls.label, _term, cards);
          if (!mounted) return;
          await saveExport(context, '$name.pdf', bytes, ReportExport.pdfType);
        } else {
          if (!mounted) return;
          await saveExport(context, '$name.xlsx', ReportExport.reportCardsXlsx(_school, cls.label, _term, cards), ReportExport.xlsxType);
        }
        ActivityLog.log('Downloaded report cards', detail: '${cls.label}, $_term');
      });

  Widget _buttons(String keyBase, VoidCallback? onXlsx, VoidCallback? onPdf) => Wrap(spacing: 8, runSpacing: 8, children: [
        FilledButton.icon(
          onPressed: _busy != null ? null : onXlsx,
          icon: _busy == '$keyBase-xlsx'
              ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
              : const Icon(Icons.table_chart_outlined),
          label: const Text('Excel'),
        ),
        OutlinedButton.icon(
          onPressed: _busy != null ? null : onPdf,
          icon: _busy == '$keyBase-pdf'
              ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
              : const Icon(Icons.picture_as_pdf_outlined),
          label: const Text('PDF'),
        ),
      ]);

  Widget _card(IconData icon, String title, String sub, List<Widget> children) => Card(
        margin: const EdgeInsets.only(bottom: 14),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              CircleAvatar(backgroundColor: AppColors.tealSoft, child: Icon(icon, color: AppColors.teal)),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: AppColors.navy)),
                  Text(sub, style: const TextStyle(color: AppColors.muted)),
                ]),
              ),
            ]),
            const SizedBox(height: 12),
            ...children,
          ]),
        ),
      );

  Widget _classPicker(List<ExportClass> all, String? value, ValueChanged<String?> onChanged) => DropdownButtonFormField<String>(
        initialValue: value,
        decoration: const InputDecoration(labelText: 'Class'),
        items: [for (final c in all) DropdownMenuItem(value: c.id, child: Text('${c.label} (${c.students.length} students)'))],
        onChanged: onChanged,
      );

  @override
  Widget build(BuildContext context) => FutureBuilder<List<ExportClass>>(
        future: _classes,
        builder: (context, snap) {
          final all = snap.data ?? const <ExportClass>[];
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
            children: [
              const Text('Reports', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: AppColors.navy)),
              const SizedBox(height: 4),
              const Text('Download fees, attendance and report cards as Excel or PDF. Files are made on this device.',
                  style: TextStyle(color: AppColors.muted)),
              const SizedBox(height: 14),
              if (snap.hasError) Text('Could not load classes: ${AuthService.friendly(snap.error!)}'),
              if (!snap.hasData && !snap.hasError) const LinearProgressIndicator(minHeight: 2),
              if (_error != null) Padding(padding: const EdgeInsets.only(bottom: 10), child: Text(_error!, style: const TextStyle(color: AppColors.danger))),
              _card(Icons.currency_rupee_rounded, 'Fees', 'Every fee, every student: paid, due or overdue, with totals collected and outstanding.', [
                _buttons('fees', () => _fees(false), () => _fees(true)),
              ]),
              _card(Icons.how_to_reg_rounded, 'Attendance', 'A class for one month: present, absent and leave for every day.', [
                _classPicker(all, _attClass, (v) => setState(() => _attClass = v)),
                const SizedBox(height: 8),
                DropdownButtonFormField<DateTime>(
                  initialValue: _month,
                  decoration: const InputDecoration(labelText: 'Month'),
                  items: [for (final m in _months) DropdownMenuItem(value: m, child: Text(ReportExport.monthLabel(m)))],
                  onChanged: (v) => setState(() => _month = v ?? _month),
                ),
                const SizedBox(height: 12),
                _buttons('att', _attClass == null ? null : () => _attendance(all, false), _attClass == null ? null : () => _attendance(all, true)),
              ]),
              _card(Icons.workspace_premium_rounded, 'Report cards', 'A class for one term, from the marks teachers have published. The PDF has one page per student.', [
                _classPicker(all, _cardClass, (v) => setState(() => _cardClass = v)),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  initialValue: _term,
                  decoration: const InputDecoration(labelText: 'Term'),
                  items: [for (final t in MarksService.terms) DropdownMenuItem(value: t, child: Text(t))],
                  onChanged: (v) => setState(() => _term = v ?? _term),
                ),
                const SizedBox(height: 12),
                _buttons('card', _cardClass == null ? null : () => _cards(all, false), _cardClass == null ? null : () => _cards(all, true)),
              ]),
            ],
          );
        },
      );
}
