import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../services/auth_service.dart';
import '../services/bulk_import.dart';
import '../services/onboarding.dart';
import '../theme.dart';

const _xlsxType = 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet';

/// Saves the empty import sheet for [role] to the admin's computer.
Future<void> downloadImportTemplate(BuildContext context, String role) async {
  try {
    await FilePicker.saveFile(
      fileName: '${Roles.label(role).toLowerCase()}s_import_template.xlsx',
      bytes: Uint8List.fromList(BulkImport.template(role)),
      mimeType: _xlsxType,
    );
  } catch (e) {
    if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not save the file: $e')));
  }
}

/// Picks an Excel or CSV file, shows what will be added, then adds everyone.
/// [existingEmails] are the school's current logins, so rows already added are skipped.
/// [onDone] runs once after anyone was added (to link classes and parents).
Future<void> showBulkImport(
  BuildContext context, {
  required String role,
  required String schoolId,
  required String schoolCode,
  required Set<String> existingEmails,
  required Future<void> Function() onDone,
}) async {
  final picked = await FilePicker.pickFiles(type: FileType.custom, allowedExtensions: ['xlsx', 'csv']);
  if (picked.isEmpty || !context.mounted) return;
  final file = picked.first;
  List<ImportRow> rows;
  try {
    final table = BulkImport.readTable(await file.readAsBytes(), file.extension ?? '');
    final ctx = await Onboarding.load(schoolId);
    rows = BulkImport.check(table, role, schoolCode: schoolCode, existingEmails: existingEmails, context: ctx);
  } on FormatException catch (e) {
    if (context.mounted) _message(context, 'Cannot read ${file.name}', e.message);
    return;
  } catch (e) {
    if (context.mounted) _message(context, 'Cannot read ${file.name}', 'Save it again as .xlsx or .csv and retry.\n\n$e');
    return;
  }
  if (!context.mounted) return;
  await showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) =>
        _ImportDialog(fileName: file.name, role: role, schoolId: schoolId, schoolCode: schoolCode, rows: rows, onDone: onDone),
  );
}

void _message(BuildContext context, String title, String text) => showDialog<void>(
  context: context,
  builder: (ctx) => AlertDialog(
    title: Text(title),
    content: Text(text),
    actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('OK'))],
  ),
);

class _ImportDialog extends StatefulWidget {
  const _ImportDialog({
    required this.fileName,
    required this.role,
    required this.schoolId,
    required this.schoolCode,
    required this.rows,
    required this.onDone,
  });

  final String fileName;
  final String role;
  final String schoolId;
  final String schoolCode;
  final List<ImportRow> rows;
  final Future<void> Function() onDone;

  @override
  State<_ImportDialog> createState() => _ImportDialogState();
}

class _ImportDialogState extends State<_ImportDialog> {
  bool _running = false;
  bool _stop = false;
  int _done = 0;
  List<ImportResult>? _results;
  bool _savedSheet = false;

  String get _who => '${Roles.label(widget.role).toLowerCase()}(s)';

  Future<void> _start() async {
    setState(() => _running = true);
    final results = await BulkImport.run(
      schoolId: widget.schoolId,
      role: widget.role,
      rows: widget.rows,
      onProgress: (d, _) {
        if (mounted) setState(() => _done = d);
      },
      cancelled: () => _stop,
    );
    if (results.any((r) => r.outcome == ImportOutcome.added)) {
      try {
        await widget.onDone();
      } catch (_) {}
    }
    if (mounted) {
      setState(() {
        _running = false;
        _results = results;
      });
    }
  }

  Future<void> _saveSheet() async {
    try {
      await FilePicker.saveFile(
        fileName: '${Roles.label(widget.role).toLowerCase()}_logins_${DateTime.now().toIso8601String().substring(0, 10)}.xlsx',
        bytes: Uint8List.fromList(BulkImport.loginsSheet(widget.role, widget.schoolCode, _results!)),
        mimeType: _xlsxType,
      );
      if (mounted) setState(() => _savedSheet = true);
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not save the file: $e')));
    }
  }

  Future<void> _close() async {
    final added = _results?.where((r) => r.outcome == ImportOutcome.added).length ?? 0;
    if (added > 0 && !_savedSheet) {
      final leave = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Close without the sign-in sheet?'),
          content: Text(
            widget.role == Roles.student
                ? 'The PINs made by the app are shown only now. Without the sheet you will have to delete and re-add these students to give them a PIN.'
                : 'The temporary passwords are shown only now. Without the sheet these people will have to use "Forgot password" to sign in.',
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Go back')),
            TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Close anyway')),
          ],
        ),
      );
      if (leave != true) return;
    }
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final results = _results;
    return AlertDialog(
      title: Text(results == null ? 'Import ${widget.fileName}' : 'Import finished'),
      content: SizedBox(width: 520, child: results == null ? _preview() : _summary(results)),
      actions: results != null
          ? [
              if (results.any((r) => r.outcome == ImportOutcome.added))
                FilledButton.icon(
                  onPressed: _saveSheet,
                  icon: const Icon(Icons.download_rounded),
                  label: const Text('Download sign-in sheet'),
                ),
              TextButton(onPressed: _close, child: const Text('Close')),
            ]
          : _running
          ? [TextButton(onPressed: _stop ? null : () => setState(() => _stop = true), child: Text(_stop ? 'Stopping…' : 'Stop'))]
          : [
              TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
              FilledButton(
                onPressed: widget.rows.any((r) => r.ok) ? _start : null,
                child: Text('Add ${widget.rows.where((r) => r.ok).length} $_who'),
              ),
            ],
    );
  }

  Widget _preview() {
    final ready = widget.rows.where((r) => r.ok).toList();
    final already = widget.rows.where((r) => r.error == 'Already added.').length;
    final bad = widget.rows.where((r) => !r.ok && r.error != 'Already added.').toList();
    final generated = ready.where((r) => r.generatedSecret).length;
    final total = ready.length;
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          _line(Icons.check_circle_rounded, AppColors.teal, '$total ready to add'),
          if (already > 0)
            _line(Icons.remove_circle_outline_rounded, AppColors.muted, '$already already in the school (skipped)'),
          if (bad.isNotEmpty) _line(Icons.error_rounded, AppColors.danger, '${bad.length} with a problem (skipped)'),
          if (generated > 0)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                widget.role == Roles.student
                    ? '$generated student(s) have no PIN in the file. The app will make a 6-digit PIN for each; you download them at the end.'
                    : '$generated have no temporary password in the file. The app will make one for each; you download them at the end.',
                style: const TextStyle(color: AppColors.navy),
              ),
            ),
          if (bad.isNotEmpty) ...[
            const SizedBox(height: 12),
            const Text('Fix these rows in the file and import it again:', style: TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            for (final r in bad.take(50))
              Text(
                'Row ${r.line}${r.name.isEmpty ? '' : ' (${r.name})'}: ${r.error}',
                style: const TextStyle(color: AppColors.danger),
              ),
            if (bad.length > 50) Text('…and ${bad.length - 50} more.'),
          ],
          if (_running) ...[
            const SizedBox(height: 16),
            LinearProgressIndicator(value: total == 0 ? null : _done / total),
            const SizedBox(height: 6),
            Text('Adding $_done of $total… keep this page open.'),
          ],
        ],
      ),
    );
  }

  Widget _summary(List<ImportResult> results) {
    int n(ImportOutcome o) => results.where((r) => r.outcome == o).length;
    final problems = results.where((r) => r.outcome == ImportOutcome.failed || r.outcome == ImportOutcome.alreadyThere).toList();
    final notTried = results.where((r) => r.outcome == ImportOutcome.notTried).toList();
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          _line(Icons.check_circle_rounded, AppColors.teal, '${n(ImportOutcome.added)} added'),
          if (n(ImportOutcome.alreadyThere) > 0)
            _line(Icons.remove_circle_outline_rounded, AppColors.muted, '${n(ImportOutcome.alreadyThere)} already had a login'),
          if (n(ImportOutcome.failed) > 0) _line(Icons.error_rounded, AppColors.danger, '${n(ImportOutcome.failed)} failed'),
          if (notTried.isNotEmpty) ...[
            _line(Icons.pause_circle_rounded, AppColors.navy, '${notTried.length} not added yet'),
            Padding(padding: const EdgeInsets.only(top: 4), child: Text(notTried.first.message ?? '')),
          ],
          if (n(ImportOutcome.added) > 0)
            Container(
              margin: const EdgeInsets.only(top: 12),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: const Color(0xFFFFF4E5), borderRadius: BorderRadius.circular(12)),
              child: Text(
                widget.role == Roles.student
                    ? 'Download the sign-in sheet now: it has each student\'s PIN and is shown only once. Keep it safe and give each student only their own row.'
                    : 'Download the sign-in sheet now: it has each temporary password and is shown only once. Keep it safe.',
                style: const TextStyle(color: AppColors.navy),
              ),
            ),
          if (problems.isNotEmpty) ...[
            const SizedBox(height: 12),
            for (final r in problems.take(50))
              Text('Row ${r.row.line} (${r.row.name}): ${r.message}', style: const TextStyle(color: AppColors.danger)),
          ],
        ],
      ),
    );
  }

  Widget _line(IconData icon, Color color, String text) => Padding(
    padding: const EdgeInsets.only(bottom: 4),
    child: Row(
      children: [
        Icon(icon, color: color, size: 20),
        const SizedBox(width: 8),
        Expanded(
          child: Text(text, style: const TextStyle(fontWeight: FontWeight.w600)),
        ),
      ],
    ),
  );
}
