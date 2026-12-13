import 'package:flutter/material.dart';

import '../services/auth_service.dart';
import '../services/event_service.dart';
import '../services/file_service.dart';
import '../services/timetable_service.dart';
import '../theme.dart';
import 'file_chips.dart';

const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

/// "2026-12-05" -> "5 Dec".
String shortDate(String yyyyMmDd) {
  final p = yyyyMmDd.split('-');
  if (p.length != 3) return yyyyMmDd;
  final m = int.tryParse(p[1]) ?? 0;
  return '${int.tryParse(p[2]) ?? p[2]} ${m >= 1 && m <= 12 ? _months[m - 1] : p[1]}';
}

String audienceLabel(String audience) =>
    audience == EventService.wholeSchool ? 'Whole school' : TimetableService.labelFor(audience);

/// A list of upcoming events or exams. [kind] null shows both.
class EventList extends StatelessWidget {
  const EventList({
    super.key,
    required this.stream,
    this.kind,
    this.schoolId,
    this.canDelete,
    this.emptyText = 'Nothing planned yet.',
  });

  final Stream<List<SchoolEvent>> stream;
  final String? kind;

  /// Needed (with [canDelete]) to show a delete button.
  final String? schoolId;
  final bool Function(SchoolEvent e)? canDelete;
  final String emptyText;

  @override
  Widget build(BuildContext context) => StreamBuilder<List<SchoolEvent>>(
        stream: stream,
        builder: (context, snap) {
          if (snap.hasError) {
            return Padding(
              padding: const EdgeInsets.all(16),
              child: Text('Could not load: ${snap.error}', style: const TextStyle(color: Colors.red)),
            );
          }
          if (!snap.hasData) return const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator()));
          final list = [for (final e in snap.data!) if (kind == null || e.kind == kind) e];
          if (list.isEmpty) {
            return Padding(padding: const EdgeInsets.all(16), child: Text(emptyText, style: const TextStyle(color: AppColors.muted)));
          }
          return Column(children: [for (final e in list) _EventTile(e, schoolId: schoolId, canDelete: canDelete?.call(e) ?? false)]);
        },
      );
}

class _EventTile extends StatelessWidget {
  const _EventTile(this.e, {this.schoolId, required this.canDelete});
  final SchoolEvent e;
  final String? schoolId;
  final bool canDelete;

  Future<void> _delete(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('Delete?'),
        content: Text('Remove "${e.title}"?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('Delete')),
        ],
      ),
    );
    if (ok != true || schoolId == null) return;
    try {
      await EventService.delete(schoolId!, e.id);
      await FileService.removeAll(e.photos);
    } catch (err) {
      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not delete: $err')));
    }
  }

  Future<void> _addPhoto(BuildContext context) async {
    try {
      await FileService.addEventPhoto(schoolId!, e.id, e.photos.length);
    } catch (err) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(err is StateError ? err.message : 'Could not add the photo: $err')));
      }
    }
  }

  Future<void> _removePhoto(BuildContext context, StoredFile p) async {
    try {
      await FileService.remove(schoolId!, 'events', e.id, 'photos', p);
    } catch (err) {
      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not remove: $err')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final color = e.isExam ? const Color(0xFF4F46E5) : const Color(0xFFEA580C);
    final bg = e.isExam ? const Color(0xFFE0E7FF) : const Color(0xFFFFEDD5);
    final sub = [
      if (e.time.isNotEmpty) e.time,
      if (e.subject.isNotEmpty) e.subject,
      audienceLabel(e.audience),
    ].join(' · ');
    return Card(
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 10),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: BorderSide(color: Colors.grey.shade200)),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 64,
              padding: const EdgeInsets.symmetric(vertical: 8),
              decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(12)),
              child: Text(shortDate(e.date),
                  textAlign: TextAlign.center, style: TextStyle(color: color, fontWeight: FontWeight.w800, fontSize: 13)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(e.title, style: const TextStyle(fontWeight: FontWeight.w700)),
                  Text(sub, style: const TextStyle(color: AppColors.muted, fontSize: 12.5)),
                  if (e.description.isNotEmpty)
                    Padding(padding: const EdgeInsets.only(top: 4), child: Text(e.description, style: const TextStyle(fontSize: 13))),
                  PhotoStrip(
                    photos: e.photos,
                    onRemove: canDelete && schoolId != null ? (p) => _removePhoto(context, p) : null,
                  ),
                  if (canDelete && schoolId != null && FileService.enabled && e.photos.length < FileService.maxFilesPerItem)
                    TextButton.icon(
                      style: TextButton.styleFrom(padding: EdgeInsets.zero, visualDensity: VisualDensity.compact),
                      onPressed: () => _addPhoto(context),
                      icon: const Icon(Icons.add_photo_alternate_outlined, size: 18),
                      label: const Text('Add photo'),
                    ),
                ],
              ),
            ),
            if (canDelete)
              IconButton(
                tooltip: 'Delete',
                icon: const Icon(Icons.delete_outline_rounded, color: AppColors.muted),
                onPressed: () => _delete(context),
              ),
          ],
        ),
      ),
    );
  }
}

/// Dialog to add an event or exam. [audiences] are the class ids allowed; [allowSchool] adds "Whole school".
Future<void> showAddEventDialog(
  BuildContext context, {
  required String schoolId,
  required List<String> audiences,
  bool allowSchool = false,
  String initialKind = EventService.exam,
  String subject = '',
}) async {
  final options = [if (allowSchool) EventService.wholeSchool, ...audiences];
  if (options.isEmpty) {
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('You have no classes assigned yet.')));
    return;
  }
  final title = TextEditingController();
  final subjectCtl = TextEditingController(text: subject);
  final desc = TextEditingController();
  var kind = initialKind;
  var audience = options.first;
  var date = DateTime.now().add(const Duration(days: 1));
  TimeOfDay? time;
  var saving = false;
  String? error;

  await showDialog<void>(
    context: context,
    builder: (d) => StatefulBuilder(
      builder: (d, setS) {
        Future<void> save() async {
          if (title.text.trim().isEmpty) {
            setS(() => error = 'Please give it a title.');
            return;
          }
          setS(() {
            saving = true;
            error = null;
          });
          try {
            final allClasses = audience == EventService.wholeSchool
                ? [for (final c in (await AuthService.db.collection('schools').doc(schoolId).collection('classes').get()).docs) c.id]
                : const <String>[];
            await EventService.add(
              schoolId,
              kind: kind,
              title: title.text,
              date: date,
              time: time == null ? '' : '${time!.hour.toString().padLeft(2, '0')}:${time!.minute.toString().padLeft(2, '0')}',
              subject: kind == EventService.exam ? subjectCtl.text : '',
              description: desc.text,
              audience: audience,
              allClassIds: allClasses,
            );
            if (d.mounted) Navigator.pop(d);
          } catch (err) {
            setS(() {
              saving = false;
              error = 'Could not save: $err';
            });
          }
        }

        return AlertDialog(
          title: const Text('Add to planner'),
          content: SizedBox(
            width: 420,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SegmentedButton<String>(
                    segments: const [
                      ButtonSegment(value: EventService.exam, label: Text('Exam / test'), icon: Icon(Icons.event_note_rounded)),
                      ButtonSegment(value: EventService.event, label: Text('Event'), icon: Icon(Icons.celebration_rounded)),
                    ],
                    selected: {kind},
                    onSelectionChanged: (s) => setS(() => kind = s.first),
                  ),
                  const SizedBox(height: 12),
                  TextField(controller: title, maxLength: 120, decoration: const InputDecoration(labelText: 'Title')),
                  if (kind == EventService.exam)
                    TextField(controller: subjectCtl, maxLength: 100, decoration: const InputDecoration(labelText: 'Subject')),
                  DropdownButtonFormField<String>(
                    initialValue: audience,
                    decoration: const InputDecoration(labelText: 'For'),
                    items: [for (final o in options) DropdownMenuItem(value: o, child: Text(audienceLabel(o)))],
                    onChanged: (v) => setS(() => audience = v ?? audience),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          icon: const Icon(Icons.calendar_today_rounded, size: 18),
                          label: Text('${shortDate(EventService.dateKey(date))} ${date.year}'),
                          onPressed: () async {
                            final p = await showDatePicker(
                              context: d,
                              initialDate: date,
                              firstDate: DateTime.now().subtract(const Duration(days: 1)),
                              lastDate: DateTime.now().add(const Duration(days: 730)),
                            );
                            if (p != null) setS(() => date = p);
                          },
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton.icon(
                          icon: const Icon(Icons.schedule_rounded, size: 18),
                          label: Text(time == null ? 'Time (optional)' : time!.format(d)),
                          onPressed: () async {
                            final p = await showTimePicker(context: d, initialTime: time ?? const TimeOfDay(hour: 9, minute: 30));
                            if (p != null) setS(() => time = p);
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: desc,
                    maxLength: 500,
                    maxLines: 3,
                    decoration: const InputDecoration(labelText: 'Details (optional)'),
                  ),
                  if (error != null) Text(error!, style: const TextStyle(color: Colors.red)),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: saving ? null : () => Navigator.pop(d), child: const Text('Cancel')),
            FilledButton(onPressed: saving ? null : save, child: Text(saving ? 'Saving…' : 'Save')),
          ],
        );
      },
    ),
  );
}
