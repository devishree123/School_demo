import 'dart:async';

import 'package:flutter/material.dart';

import '../services/activity_log.dart';
import '../services/attendance_service.dart';
import '../services/auth_service.dart';
import '../services/chat_service.dart';
import '../services/event_service.dart';
import '../services/focus_service.dart';
import '../services/homework_service.dart';
import '../services/insight_service.dart';
import '../services/marks_service.dart';
import '../services/progress_service.dart';
import '../services/quiz_service.dart';
import '../services/teacher_review_service.dart';
import '../services/timetable_service.dart';
import '../theme.dart';
import '../widgets/chat_view.dart';
import '../widgets/events_view.dart';
import '../widgets/file_chips.dart';
import '../widgets/tilt_card.dart';

const _pad = EdgeInsets.all(16);

Widget _title(String text, [String? sub]) => Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(text, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.navy)),
          if (sub != null) Text(sub, style: const TextStyle(color: AppColors.muted)),
        ],
      ),
    );

// ------------------------------------------------------------ HOME

class StudentDashboardTab extends StatelessWidget {
  const StudentDashboardTab({super.key, required this.onOpen});
  final void Function(int) onOpen;

  @override
  Widget build(BuildContext context) {
    final name = (AuthService.profile?.name ?? 'Student').split(' ').first;
    final hour = DateTime.now().hour;
    final greeting = hour < 12 ? 'Good morning' : (hour < 17 ? 'Good afternoon' : 'Good evening');

    Widget stat(IconData icon, Widget value, String label, Color color) => Expanded(
          child: TiltCard(
            child: Column(
              children: [
                Icon(icon, color: color),
                const SizedBox(height: 6),
                value,
                Text(label, style: const TextStyle(fontSize: 12, color: AppColors.muted), textAlign: TextAlign.center),
              ],
            ),
          ),
        );

    return ListView(
      padding: _pad,
      children: [
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            gradient: const LinearGradient(colors: [AppColors.teal, AppColors.navy2]),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('$greeting, $name', style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w800)),
              const SizedBox(height: 8),
              const _ClassBadges(),
              const SizedBox(height: 10),
              const _MyProgressBar(),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            stat(Icons.event_available_rounded, const _MyAttendance(), 'Attendance (this month)', const Color(0xFF16A34A)),
            const SizedBox(width: 10),
            stat(Icons.menu_book_rounded, const _MyHomeworkDue(), 'Homework due', AppColors.teal),
            const SizedBox(width: 10),
            stat(Icons.event_note_rounded, const _MyNextExam(), 'Next exam', const Color(0xFF4F46E5)),
          ],
        ),
        const SizedBox(height: 16),
        _title("Today's classes",
            _myClassId() == null ? null : '${TimetableService.labelFor(_myClassId()!)} · ${TimetableService.today()}'),
        const _TodayClasses(),
        const SizedBox(height: 8),
        _title('Coming up', 'School events and exams'),
        const _MyUpcoming(),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          children: [
            ActionChip(avatar: const Icon(Icons.timer_rounded, size: 18), label: const Text('Start focus timer'), onPressed: () => onOpen(7)),
            ActionChip(avatar: const Icon(Icons.assignment_rounded, size: 18), label: const Text('Homework'), onPressed: () => onOpen(2)),
            ActionChip(avatar: const Icon(Icons.event_available_rounded, size: 18), label: const Text('My attendance'), onPressed: () => onOpen(5)),
            ActionChip(avatar: const Icon(Icons.event_note_rounded, size: 18), label: const Text('Events & exams'), onPressed: () => onOpen(6)),
          ],
        ),
      ],
    );
  }
}


const _statText = TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: AppColors.navy);

/// Upcoming events and exams for the student's class and the whole school.
Stream<List<SchoolEvent>> _myEvents() {
  final p = AuthService.profile;
  final c = _myClassId();
  if (p?.schoolId == null) return Stream.value(const <SchoolEvent>[]);
  return EventService.watchForParent(p!.schoolId!, [?c]);
}

/// This month's attendance: present days out of marked days.
class _MyAttendance extends StatefulWidget {
  const _MyAttendance();

  @override
  State<_MyAttendance> createState() => _MyAttendanceState();
}

class _MyAttendanceState extends State<_MyAttendance> {
  final _days = () {
    final p = AuthService.profile;
    if (p?.schoolId == null) return Future.value(const <int, String>{});
    return AttendanceService.studentMonth(p!.schoolId!, p.uid, DateTime.now());
  }();

  @override
  Widget build(BuildContext context) => FutureBuilder<Map<int, String>>(
        future: _days,
        builder: (context, snap) {
          final days = snap.data ?? const <int, String>{};
          final marked = days.values.where((s) => s == 'Present' || s == 'Absent' || s == 'Leave').length;
          if (marked == 0) return const Text('—', style: _statText);
          final present = days.values.where((s) => s == 'Present').length;
          return Text('${(present * 100 / marked).round()}%', style: _statText);
        },
      );
}

/// Homework of the student's class not yet ticked as done.
class _MyHomeworkDue extends StatefulWidget {
  const _MyHomeworkDue();

  @override
  State<_MyHomeworkDue> createState() => _MyHomeworkDueState();
}

class _MyHomeworkDueState extends State<_MyHomeworkDue> {
  final _p = AuthService.profile;
  late final _hw = _myClassId() == null ? null : HomeworkService.watchClass(_p!.schoolId!, _myClassId()!);
  late final _done = _p?.schoolId == null ? null : HomeworkService.watchDone(_p!.schoolId!, _p.uid);

  @override
  Widget build(BuildContext context) {
    if (_hw == null || _done == null) return const Text('—', style: _statText);
    return StreamBuilder<List<Homework>>(
      stream: _hw,
      builder: (context, hw) => StreamBuilder<Map<String, bool>>(
        stream: _done,
        builder: (context, d) {
          if (!hw.hasData || !d.hasData) return const Text('—', style: _statText);
          return Text('${hw.data!.where((h) => d.data![h.id] != true).length}', style: _statText);
        },
      ),
    );
  }
}

/// Date of the next exam for the student's class.
class _MyNextExam extends StatefulWidget {
  const _MyNextExam();

  @override
  State<_MyNextExam> createState() => _MyNextExamState();
}

class _MyNextExamState extends State<_MyNextExam> {
  final _events = _myEvents();

  @override
  Widget build(BuildContext context) => StreamBuilder<List<SchoolEvent>>(
        stream: _events,
        builder: (context, snap) {
          final exams = [for (final e in snap.data ?? const <SchoolEvent>[]) if (e.isExam) e];
          return Text(exams.isEmpty ? '—' : shortDate(exams.first.date), style: _statText);
        },
      );
}

/// The next few events and exams.
class _MyUpcoming extends StatefulWidget {
  const _MyUpcoming();

  @override
  State<_MyUpcoming> createState() => _MyUpcomingState();
}

class _MyUpcomingState extends State<_MyUpcoming> {
  final _events = _myEvents();

  @override
  Widget build(BuildContext context) => StreamBuilder<List<SchoolEvent>>(
        stream: _events,
        builder: (context, snap) {
          if (snap.hasError) return Text(AuthService.friendly(snap.error!));
          if (!snap.hasData) return const LinearProgressIndicator(minHeight: 2);
          final list = snap.data!.take(3).toList();
          if (list.isEmpty) {
            return const Padding(
              padding: EdgeInsets.only(bottom: 8),
              child: Text('Nothing planned yet.', style: TextStyle(color: AppColors.muted)),
            );
          }
          return Column(
            children: [
              for (final e in list)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: TiltCard(
                    child: Row(
                      children: [
                        Icon(e.isExam ? Icons.event_note_rounded : Icons.campaign_rounded, color: AppColors.gold),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(e.title, style: const TextStyle(fontWeight: FontWeight.w700)),
                              Text(
                                  '${shortDate(e.date)}${e.time.isEmpty ? '' : ' · ${e.time}'}'
                                  '${e.subject.isEmpty ? '' : ' · ${e.subject}'}',
                                  style: const TextStyle(color: AppColors.muted, fontSize: 12.5)),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          );
        },
      );
}

// ------------------------------------------------------------ HOMEWORK

class StudentHomeworkTab extends StatefulWidget {
  const StudentHomeworkTab({super.key});

  @override
  State<StudentHomeworkTab> createState() => _StudentHomeworkTabState();
}

class _StudentHomeworkTabState extends State<StudentHomeworkTab> {
  final _p = AuthService.profile;
  final _classId = _myClassId();
  late final Stream<List<Homework>>? _homework =
      _classId == null || _p?.schoolId == null ? null : HomeworkService.watchClass(_p!.schoolId!, _classId);
  late final Stream<Map<String, bool>>? _done = _p?.schoolId == null ? null : HomeworkService.watchDone(_p!.schoolId!, _p.uid);
  bool _showDone = false;
  final _saving = <String>{};

  Future<void> _tick(Homework h, bool done) async {
    setState(() => _saving.add(h.id));
    try {
      await HomeworkService.setDone(_p!.schoolId!, h, _p.uid, done);
      ActivityLog.log(done ? 'Finished homework' : 'Marked homework not done', detail: '${h.subject}: ${h.task}');
      if (done && mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Well done! Marked as done.')));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not save: ${AuthService.friendly(e)}')));
    } finally {
      if (mounted) setState(() => _saving.remove(h.id));
    }
  }

  bool _overdue(Homework h) {
    if (h.dueDate.isEmpty) return false;
    final d = DateTime.tryParse(h.dueDate);
    final today = DateTime.now();
    return d != null && d.isBefore(DateTime(today.year, today.month, today.day));
  }

  @override
  Widget build(BuildContext context) {
    if (_homework == null || _done == null) {
      return ListView(padding: _pad, children: [
        _title('Homework'),
        const Text('Your class is not set yet. Please ask the school office.', style: TextStyle(color: AppColors.muted)),
      ]);
    }
    return StreamBuilder<List<Homework>>(
      stream: _homework,
      builder: (context, hw) => StreamBuilder<Map<String, bool>>(
        stream: _done,
        builder: (context, d) {
          final error = hw.error ?? d.error;
          final doneMap = d.data ?? const <String, bool>{};
          final all = hw.data ?? const <Homework>[];
          final todo = [for (final h in all) if (doneMap[h.id] != true) h];
          final finished = [for (final h in all) if (doneMap[h.id] == true) h];
          final list = _showDone ? finished : todo;
          return ListView(
            padding: _pad,
            children: [
              _title('Homework', 'Tick it when you finish. Your teacher and parents see it.'),
              SegmentedButton<bool>(
                segments: [
                  ButtonSegment(value: false, label: Text('To do (${todo.length})')),
                  ButtonSegment(value: true, label: Text('Done (${finished.length})')),
                ],
                selected: {_showDone},
                onSelectionChanged: (v) => setState(() => _showDone = v.first),
              ),
              const SizedBox(height: 12),
              if (error != null) Text('Could not load homework: ${AuthService.friendly(error)}'),
              if (error == null && (!hw.hasData || !d.hasData)) const LinearProgressIndicator(minHeight: 2),
              if (hw.hasData && d.hasData && list.isEmpty)
                Text(_showDone ? 'Nothing finished yet.' : 'No homework to do. Nice!', style: const TextStyle(color: AppColors.muted)),
              for (final h in list)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: TiltCard(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Checkbox(
                          value: doneMap[h.id] == true,
                          onChanged: _saving.contains(h.id) ? null : (v) => _tick(h, v ?? false),
                        ),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(h.teacherName.isEmpty ? h.subject : '${h.subject} · ${h.teacherName}',
                                  style: const TextStyle(color: AppColors.teal, fontWeight: FontWeight.w700, fontSize: 13)),
                              Text(h.task,
                                  style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.navy,
                                      decoration: doneMap[h.id] == true ? TextDecoration.lineThrough : null)),
                              Text(
                                'Due: ${h.due}${doneMap[h.id] != true && _overdue(h) ? ' · overdue' : ''}',
                                style: TextStyle(color: doneMap[h.id] != true && _overdue(h) ? AppColors.danger : AppColors.muted),
                              ),
                              FileChips(files: h.attachments),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

// ------------------------------------------------------------ MARKS

class StudentMarksTab extends StatefulWidget {
  const StudentMarksTab({super.key});

  @override
  State<StudentMarksTab> createState() => _StudentMarksTabState();
}

class _StudentMarksTabState extends State<StudentMarksTab> {
  final _p = AuthService.profile;
  late final Stream<List<Mark>>? _marks =
      _p?.schoolId == null ? null : MarksService.watchStudentMarks(_p!.schoolId!, _p.uid);
  String? _term;

  Color _color(double pct) => pct >= 90 ? const Color(0xFF16A34A) : (pct >= 75 ? AppColors.teal : (pct >= 50 ? AppColors.gold : AppColors.danger));

  String _num(num n) => n == n.roundToDouble() ? '${n.round()}' : n.toStringAsFixed(1);

  @override
  Widget build(BuildContext context) {
    if (_marks == null) return ListView(padding: _pad, children: [_title('My marks')]);
    return StreamBuilder<List<Mark>>(
      stream: _marks,
      builder: (context, snap) {
        if (snap.hasError) {
          return ListView(padding: _pad, children: [_title('My marks'), Text('Could not load marks: ${AuthService.friendly(snap.error!)}')]);
        }
        if (!snap.hasData) return ListView(padding: _pad, children: [_title('My marks'), const LinearProgressIndicator(minHeight: 2)]);
        final card = MarksService.reportCard(snap.data!);
        if (card.isEmpty) {
          return ListView(padding: _pad, children: [
            _title('My marks', 'Report card'),
            const Text('No results yet. Marks show here once your teacher publishes them.', style: TextStyle(color: AppColors.muted)),
          ]);
        }
        final term = card.containsKey(_term) ? _term! : card.keys.last;
        final rows = card[term]!;
        final got = rows.fold<num>(0, (a, r) => a + r.obtained);
        final max = rows.fold<num>(0, (a, r) => a + r.max);
        final overall = max == 0 ? 0.0 : got * 100 / max;
        final best = (rows.toList()..sort((a, b) => b.percent.compareTo(a.percent))).first;
        final tests = [for (final m in snap.data!) if (m.term == term) m]
          ..sort((a, b) => a.subject == b.subject ? a.name.compareTo(b.name) : a.subject.compareTo(b.subject));
        return ListView(
          padding: _pad,
          children: [
            _title('My marks', 'Report card · published results only'),
            if (card.length > 1)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Wrap(spacing: 8, children: [
                  for (final t in card.keys) ChoiceChip(label: Text(t), selected: t == term, onSelected: (_) => setState(() => _term = t)),
                ]),
              ),
            Row(
              children: [
                Expanded(
                  child: TiltCard(
                    child: Column(children: [
                      Text('${overall.round()}%', style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: AppColors.navy)),
                      Text('Overall · ${MarksService.grade(overall)}', style: const TextStyle(color: AppColors.muted)),
                    ]),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TiltCard(
                    child: Column(children: [
                      Text(best.subject,
                          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: AppColors.navy), textAlign: TextAlign.center),
                      const Text('Best subject', style: TextStyle(color: AppColors.muted)),
                    ]),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            TiltCard(
              child: Column(
                children: [
                  for (final r in rows)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Row(
                        children: [
                          SizedBox(width: 110, child: Text(r.subject, style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.navy))),
                          Expanded(
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(6),
                              child: LinearProgressIndicator(
                                value: r.percent / 100,
                                minHeight: 12,
                                backgroundColor: AppColors.tealSoft,
                                valueColor: AlwaysStoppedAnimation(_color(r.percent)),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          SizedBox(
                            width: 70,
                            child: Text('${r.percent.round()}% · ${r.grade}', style: const TextStyle(fontWeight: FontWeight.w700)),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            _title('Tests', term),
            for (final m in tests)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: TiltCard(
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('${m.subject} · ${m.name}', style: const TextStyle(fontWeight: FontWeight.w700)),
                            if (m.remark.isNotEmpty)
                              Text('"${m.remark}"', style: const TextStyle(color: AppColors.muted, fontStyle: FontStyle.italic)),
                          ],
                        ),
                      ),
                      Text(
                        m.absent ? 'Absent' : (m.marks == null ? 'Not entered' : '${_num(m.marks!)} / ${_num(m.maxMarks)}'),
                        style: TextStyle(fontWeight: FontWeight.w800, color: m.absent ? AppColors.danger : AppColors.navy),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

// ------------------------------------------------------------ TIMETABLE

/// The signed-in student's class id, for other screens.
String? studentClassId() => _myClassId();

/// The student's class id ("class-8-B"), from their class and section; null if not set.
String? _myClassId() {
  final p = AuthService.profile;
  if (p == null || p.schoolId == null) return null;
  if ((p.classId ?? '').isNotEmpty) return p.classId;
  if ((p.className ?? '').trim().isEmpty || (p.section ?? '').trim().isEmpty) return null;
  return TimetableService.classIdFor(p.className!, p.section!);
}

Widget _periodCard(Period p, {bool now = false}) => Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: TiltCard(
        child: Row(
          children: [
            SizedBox(
              width: 104,
              child: Text('${p.start} – ${p.end}', style: const TextStyle(color: AppColors.muted, fontWeight: FontWeight.w700)),
            ),
            Expanded(child: Text(p.subject, style: const TextStyle(fontWeight: FontWeight.w800, color: AppColors.navy))),
            if (now)
              Container(
                margin: const EdgeInsets.only(right: 10),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(color: AppColors.teal, borderRadius: BorderRadius.circular(10)),
                child: const Text('NOW', style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w800)),
              ),
            Text(p.teacherName, style: const TextStyle(color: AppColors.muted)),
          ],
        ),
      ),
    );

bool _isNow(Period p) {
  final t = TimeOfDay.now();
  final hm = '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
  return hm.compareTo(p.start) >= 0 && hm.compareTo(p.end) < 0;
}

/// Today's periods from the live timetable (used on the student home page).
class _TodayClasses extends StatefulWidget {
  const _TodayClasses();

  @override
  State<_TodayClasses> createState() => _TodayClassesState();
}

class _TodayClassesState extends State<_TodayClasses> {
  final _classId = _myClassId();
  late final _week = _classId == null ? null : TimetableService.watch(AuthService.profile!.schoolId!, _classId);

  @override
  Widget build(BuildContext context) {
    if (_week == null) return const Text('Your class is not set yet.', style: TextStyle(color: AppColors.muted));
    final today = TimetableService.today();
    return StreamBuilder<Map<String, List<Period>>>(
      stream: _week,
      builder: (context, snap) {
        if (snap.hasError) return Text(AuthService.friendly(snap.error!));
        if (!snap.hasData) return const LinearProgressIndicator();
        final periods = snap.data![today] ?? const <Period>[];
        if (periods.isEmpty) {
          return const Text('No classes in the timetable for today.', style: TextStyle(color: AppColors.muted));
        }
        final isToday = DateTime.now().weekday <= TimetableService.days.length;
        return Column(children: [for (final p in periods) _periodCard(p, now: isToday && _isNow(p))]);
      },
    );
  }
}

/// The whole week's timetable, as set by the class's teachers.
class StudentTimetableTab extends StatefulWidget {
  const StudentTimetableTab({super.key});

  @override
  State<StudentTimetableTab> createState() => _StudentTimetableTabState();
}

class _StudentTimetableTabState extends State<StudentTimetableTab> {
  String _day = TimetableService.today();
  final _classId = _myClassId();
  late final _week = _classId == null ? null : TimetableService.watch(AuthService.profile!.schoolId!, _classId);
  final _events = _myEvents();

  @override
  Widget build(BuildContext context) {
    final classId = _classId;
    return ListView(
      padding: _pad,
      children: [
        _title('Timetable', classId == null ? 'Your class is not set yet' : '${TimetableService.labelFor(classId)} · set by your teachers'),
        if (classId == null)
          const Text('Ask your school to add your class and section.', style: TextStyle(color: AppColors.muted))
        else
          StreamBuilder<Map<String, List<Period>>>(
            stream: _week,
            builder: (context, snap) {
              if (snap.hasError) return Text(AuthService.friendly(snap.error!));
              if (!snap.hasData) return const Center(child: Padding(padding: EdgeInsets.all(24), child: CircularProgressIndicator()));
              final week = snap.data!;
              final periods = week[_day] ?? const <Period>[];
              final isToday = _day == TimetableService.today() && DateTime.now().weekday <= TimetableService.days.length;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        for (final d in TimetableService.days)
                          Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: ChoiceChip(
                              label: Text(d == TimetableService.today() ? '$d · today' : d),
                              selected: d == _day,
                              onSelected: (_) => setState(() => _day = d),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (week.values.every((l) => l.isEmpty))
                    const Text('Your teachers have not published a timetable yet.', style: TextStyle(color: AppColors.muted))
                  else if (periods.isEmpty)
                    Text('No classes on $_day.', style: const TextStyle(color: AppColors.muted)),
                  for (final p in periods) _periodCard(p, now: isToday && _isNow(p)),
                ],
              );
            },
          ),
        const SizedBox(height: 8),
        _title('Exams coming up'),
        StreamBuilder<List<SchoolEvent>>(
          stream: _events,
          builder: (context, snap) {
            if (snap.hasError) return Text(AuthService.friendly(snap.error!));
            if (!snap.hasData) return const LinearProgressIndicator(minHeight: 2);
            final exams = [for (final e in snap.data!) if (e.isExam) e];
            if (exams.isEmpty) return const Text('No exams planned yet.', style: TextStyle(color: AppColors.muted));
            return Column(
              children: [
                for (final e in exams)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: TiltCard(
                      child: Row(
                        children: [
                          const Icon(Icons.event_note_rounded, color: AppColors.gold),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(e.subject.isEmpty ? e.title : '${e.subject} · ${e.title}',
                                style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.navy)),
                          ),
                          Text('${shortDate(e.date)}${e.time.isEmpty ? '' : ' · ${e.time}'}',
                              style: const TextStyle(color: AppColors.muted)),
                        ],
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}

// ------------------------------------------------------------ FOCUS + BADGES

class StudentFocusTab extends StatefulWidget {
  const StudentFocusTab({super.key});

  @override
  State<StudentFocusTab> createState() => _StudentFocusTabState();
}

class _StudentFocusTabState extends State<StudentFocusTab> {
  static const _minutes = FocusService.lengths;
  final _p = AuthService.profile;
  int _choice = 1;
  late int _left = _minutes[_choice] * 60;
  Timer? _timer;
  String? _subject;

  /// The class's subjects, for the subject list.
  late final Future<List<String>> _subjects = () async {
    final c = _myClassId();
    if (c == null || _p?.schoolId == null) return const <String>[];
    try {
      return (await TimetableService.classInfo(_p!.schoolId!, c)).subjectNames;
    } catch (_) {
      return const <String>[];
    }
  }();
  late final Stream<List<FocusSession>>? _week =
      _p?.schoolId == null ? null : FocusService.watch(_p!.schoolId!, _p.uid, FocusService.weekStart());
  late Future<Progress?> _progress = _loadProgress();

  Future<Progress?> _loadProgress() => _p?.schoolId == null
      ? Future.value(null)
      : ProgressService.load(_p!.schoolId!, _p.uid, _myClassId() ?? '').then<Progress?>((v) => v);

  bool get _running => _timer != null;

  void _start() {
    _timer = Timer.periodic(const Duration(seconds: 1), (t) async {
      if (_left <= 1) {
        t.cancel();
        _timer = null;
        final mins = _minutes[_choice];
        final subject = _subject ?? 'General';
        if (mounted) setState(() => _left = mins * 60);
        try {
          await FocusService.save(_p!.schoolId!, subject, mins);
          ActivityLog.log('Finished a focus session', detail: '$subject · $mins min');
          if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Session done: $mins minutes of $subject. Saved!')));
        } catch (e) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Session done, but not saved: ${AuthService.friendly(e)}')));
          }
        }
      } else if (mounted) {
        setState(() => _left--);
      }
    });
    setState(() {});
  }

  void _stop() {
    _timer?.cancel();
    _timer = null;
    setState(() => _left = _minutes[_choice] * 60);
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  /// Every badge, whether earned, and how to earn it.
  static const _allBadges = <(String kind, String name, String how, IconData icon)>[
    ('attendance', 'Attendance star', 'Full attendance this month, or 90%+ over 3 months', Icons.verified_rounded),
    ('homework', 'Homework hero', 'Finish 80%+ of your homework (at least 3 given)', Icons.local_fire_department_rounded),
    ('marks', 'Star scorer', '90%+ overall in published marks', Icons.star_rounded),
    ('subject', 'Subject topper', 'A1 grade (91%+) in any subject', Icons.emoji_events_rounded),
    ('improving', 'Rising star', 'Improve by 5%+ from one term to the next', Icons.trending_up_rounded),
    ('focus', 'Focused learner', '60+ minutes on the focus timer this week', Icons.timer_rounded),
  ];

  @override
  Widget build(BuildContext context) {
    final mm = (_left ~/ 60).toString().padLeft(2, '0');
    final ss = (_left % 60).toString().padLeft(2, '0');

    return RefreshIndicator(
      onRefresh: () async {
        setState(() => _progress = _loadProgress());
        await _progress;
      },
      child: StreamBuilder<List<FocusSession>>(
        stream: _week,
        builder: (context, weekSnap) {
          final week = weekSnap.data ?? const <FocusSession>[];
          final weekMinutes = week.fold<int>(0, (a, f) => a + f.minutes);
          return ListView(
            padding: _pad,
            children: [
              _title('Focus timer', 'Study without distractions. Finished sessions are saved.'),
              TiltCard(
                child: Column(
                  children: [
                    FutureBuilder<List<String>>(
                      future: _subjects,
                      builder: (context, subs) {
                        final list = [...?subs.data, 'General'];
                        final value = list.contains(_subject) ? _subject! : list.first;
                        return DropdownButtonFormField<String>(
                          key: ValueKey(list.join('|')),
                          initialValue: value,
                          decoration: const InputDecoration(labelText: 'Subject'),
                          items: [for (final s in list) DropdownMenuItem(value: s, child: Text(s))],
                          onChanged: _running ? null : (v) => setState(() => _subject = v),
                        );
                      },
                    ),
                    const SizedBox(height: 12),
                    SegmentedButton<int>(
                      segments: [for (var i = 0; i < _minutes.length; i++) ButtonSegment(value: i, label: Text('${_minutes[i]} min'))],
                      selected: {_choice},
                      onSelectionChanged: _running
                          ? null
                          : (s) => setState(() {
                                _choice = s.first;
                                _left = _minutes[_choice] * 60;
                              }),
                    ),
                    const SizedBox(height: 16),
                    Text('$mm:$ss', style: const TextStyle(fontSize: 54, fontWeight: FontWeight.w800, color: AppColors.navy)),
                    const SizedBox(height: 8),
                    FilledButton.icon(
                      onPressed: _running
                          ? _stop
                          : () async {
                              // Use the subject shown in the list if none was picked.
                              _subject ??= (await _subjects).firstOrNull ?? 'General';
                              _start();
                            },
                      icon: Icon(_running ? Icons.stop_rounded : Icons.play_arrow_rounded),
                      label: Text(_running ? 'Give up' : 'Start'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              TiltCard(
                child: Row(children: [
                  const Icon(Icons.timer_rounded, color: AppColors.teal),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      weekSnap.hasError
                          ? 'Could not load your sessions: ${AuthService.friendly(weekSnap.error!)}'
                          : 'This week: $weekMinutes minutes in ${week.length} ${week.length == 1 ? 'session' : 'sessions'}',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ]),
              ),
              const SizedBox(height: 20),
              FutureBuilder<Progress?>(
                future: _progress,
                builder: (context, prog) {
                  final earned = <String, String>{
                    for (final b in prog.data?.badges ?? const <ProgressBadge>[]) b.kind: b.text,
                    if (weekMinutes >= 60) 'focus': 'Focused learner: $weekMinutes min this week',
                  };
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _title('My badges', '${earned.length} of ${_allBadges.length} earned · from your attendance, homework and marks'),
                      if (prog.connectionState != ConnectionState.done) const LinearProgressIndicator(minHeight: 2),
                      Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        children: [
                          for (final b in _allBadges)
                            SizedBox(
                              width: 170,
                              child: TiltCard(
                                child: Column(
                                  children: [
                                    Icon(b.$4, size: 34, color: earned.containsKey(b.$1) ? AppColors.gold : AppColors.line),
                                    Text(b.$2,
                                        style: TextStyle(
                                            fontWeight: FontWeight.w800, color: earned.containsKey(b.$1) ? AppColors.navy : AppColors.muted)),
                                    Text(
                                      earned[b.$1] ?? b.$3,
                                      textAlign: TextAlign.center,
                                      style: const TextStyle(fontSize: 12, color: AppColors.muted),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                        ],
                      ),
                    ],
                  );
                },
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Class, section, roll number and class in-charge of the signed-in student (from users/{uid}).
class _ClassBadges extends StatefulWidget {
  const _ClassBadges();

  @override
  State<_ClassBadges> createState() => _ClassBadgesState();
}

class _ClassBadgesState extends State<_ClassBadges> {
  /// The student's profile and their class's in-charge.
  final _data = () async {
    final p = AuthService.profile;
    if (p == null) return (const <String, dynamic>{}, '');
    final d = (await AuthService.db.collection('users').doc(p.uid).get()).data() ?? const <String, dynamic>{};
    final c = _myClassId();
    var inCharge = '';
    if (c != null && p.schoolId != null) {
      try {
        inCharge = (await TimetableService.classInfo(p.schoolId!, c)).classTeacherName;
      } catch (_) {}
    }
    return (d, inCharge);
  }();

  @override
  Widget build(BuildContext context) {
    if (AuthService.profile == null) return const SizedBox.shrink();
    return FutureBuilder<(Map<String, dynamic>, String)>(
      future: _data,
      builder: (context, snap) {
        final d = snap.data?.$1 ?? const <String, dynamic>{};
        final inCharge = snap.data?.$2 ?? '';
        final p = AuthService.profile!;
        final className = '${d['className'] ?? p.className ?? ''}'.trim();
        final section = '${d['section'] ?? p.section ?? ''}'.trim();
        final chips = <(IconData, String)>[
          if (className.isNotEmpty) (Icons.class_rounded, section.isEmpty ? className : '$className · Section $section'),
          if ('${d['rollNo'] ?? ''}'.isNotEmpty) (Icons.badge_rounded, 'Roll ${d['rollNo']}'),
          if (inCharge.isNotEmpty) (Icons.verified_user_rounded, 'Class in-charge: $inCharge'),
        ];
        if (chips.isEmpty) {
          return const Text('Class not set yet', style: TextStyle(color: Colors.white70, fontWeight: FontWeight.w600));
        }
        return Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final c in chips)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: Colors.white.withValues(alpha: 0.3)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(c.$1, color: Colors.white, size: 15),
                    const SizedBox(width: 6),
                    Text(c.$2, style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w700)),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}

// ------------------------------------------------------------ PROGRESS (home header)

/// Overall progress from real attendance, homework and published marks, with badges earned.
class _MyProgressBar extends StatefulWidget {
  const _MyProgressBar();

  @override
  State<_MyProgressBar> createState() => _MyProgressBarState();
}

class _MyProgressBarState extends State<_MyProgressBar> {
  final _progress = () {
    final p = AuthService.profile;
    if (p?.schoolId == null) return Future<Progress?>.value(null);
    return ProgressService.load(p!.schoolId!, p.uid, _myClassId() ?? '').then<Progress?>((v) => v);
  }();

  @override
  Widget build(BuildContext context) => FutureBuilder<Progress?>(
        future: _progress,
        builder: (context, snap) {
          const white = TextStyle(color: Colors.white70, fontWeight: FontWeight.w600);
          if (snap.connectionState != ConnectionState.done) {
            return const LinearProgressIndicator(minHeight: 10, backgroundColor: Colors.white24);
          }
          final p = snap.data;
          final parts = [?p?.attendancePct, ?p?.homeworkPct, ?p?.marksPct];
          if (p == null || parts.isEmpty) {
            return const Text('Your progress shows here once attendance, homework or marks are added.', style: white);
          }
          final overall = parts.reduce((a, b) => a + b) / parts.length;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Overall progress ${overall.round()}% · ${p.badges.length} ${p.badges.length == 1 ? 'badge' : 'badges'}',
                  style: white),
              const SizedBox(height: 10),
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(
                  value: overall / 100,
                  minHeight: 10,
                  backgroundColor: Colors.white24,
                  valueColor: const AlwaysStoppedAnimation(AppColors.gold),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                [
                  if (p.attendancePct != null) 'Attendance ${p.attendancePct!.round()}%',
                  if (p.homeworkPct != null) 'Homework ${p.homeworkPct!.round()}%',
                  if (p.marksPct != null) 'Marks ${p.marksPct!.round()}%',
                ].join(' · '),
                style: const TextStyle(color: Colors.white70, fontSize: 12),
              ),
            ],
          );
        },
      );
}

// ------------------------------------------------------------ CLASSES

/// The student's subjects and who teaches each one, from their class record.
class StudentClassesTab extends StatefulWidget {
  const StudentClassesTab({super.key});

  @override
  State<StudentClassesTab> createState() => _StudentClassesTabState();
}

class _StudentClassesTabState extends State<StudentClassesTab> {
  final _classId = _myClassId();
  final _schoolId = AuthService.profile?.schoolId;
  late final Future<ClassInfo>? _info =
      _classId == null || _schoolId == null ? null : TimetableService.classInfo(_schoolId, _classId);
  late final Stream<Map<String, List<Period>>>? _week =
      _classId == null || _schoolId == null ? null : TimetableService.watch(_schoolId, _classId);

  void _open(({String subject, String teacherName, String teacherUid}) s, Map<String, List<Period>> week) {
    final periods = [
      for (final d in TimetableService.days)
        for (final p in week[d] ?? const <Period>[])
          if (p.subject == s.subject) (d, p),
    ];
    final homework = HomeworkService.watchClass(_schoolId!, _classId!);
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(s.subject, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: AppColors.navy)),
                Text(s.teacherName.isEmpty ? 'Teacher not set yet' : 'Teacher: ${s.teacherName}',
                    style: const TextStyle(color: AppColors.muted)),
                const SizedBox(height: 14),
                Text('This week (${periods.length} ${periods.length == 1 ? 'period' : 'periods'})',
                    style: const TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(height: 6),
                if (periods.isEmpty) const Text('Not in the timetable yet.', style: TextStyle(color: AppColors.muted)),
                for (final (d, p) in periods)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Text('$d · ${p.start} – ${p.end}${p.teacherName.isEmpty ? '' : ' · ${p.teacherName}'}'),
                  ),
                const SizedBox(height: 14),
                const Text('Homework', style: TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(height: 6),
                StreamBuilder<List<Homework>>(
                  stream: homework,
                  builder: (context, h) {
                    final list = [for (final x in h.data ?? const <Homework>[]) if (x.subject == s.subject) x].take(5).toList();
                    if (!h.hasData) return const LinearProgressIndicator(minHeight: 2);
                    if (list.isEmpty) return const Text('No homework for this subject.', style: TextStyle(color: AppColors.muted));
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        for (final x in list)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 6),
                            child: Text('• ${x.task}  (due ${x.due})'),
                          ),
                      ],
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_info == null) {
      return ListView(padding: _pad, children: [
        _title('My classes'),
        const Text('Your class is not set yet. Please ask the school office.', style: TextStyle(color: AppColors.muted)),
      ]);
    }
    return FutureBuilder<ClassInfo>(
      future: _info,
      builder: (context, info) => StreamBuilder<Map<String, List<Period>>>(
        stream: _week,
        builder: (context, week) {
          final w = week.data ?? const <String, List<Period>>{};
          int perWeek(String subject) => [for (final d in w.values) ...d].where((p) => p.subject == subject).length;
          return ListView(
            padding: _pad,
            children: [
              _title('My classes', TimetableService.labelFor(_classId!)),
              if (info.hasError) Text(AuthService.friendly(info.error!)),
              if (!info.hasData && !info.hasError) const LinearProgressIndicator(minHeight: 2),
              if (info.hasData) ...[
                if (info.data!.classTeacherName.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: TiltCard(
                      color: AppColors.goldSoft,
                      child: Row(children: [
                        const Icon(Icons.verified_user_rounded, color: AppColors.gold),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text('Class in-charge: ${info.data!.classTeacherName}',
                              style: const TextStyle(fontWeight: FontWeight.w700)),
                        ),
                      ]),
                    ),
                  ),
                if (info.data!.subjects.isEmpty)
                  const Text('No subjects have been set for your class yet.', style: TextStyle(color: AppColors.muted)),
                for (final sub in info.data!.subjects)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: TiltCard(
                      child: Row(
                        children: [
                          const CircleAvatar(backgroundColor: AppColors.tealSoft, child: Icon(Icons.menu_book, color: AppColors.teal)),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(sub.subject, style: const TextStyle(fontWeight: FontWeight.w700)),
                                Text(sub.teacherName.isEmpty ? 'Teacher not set yet' : sub.teacherName,
                                    style: const TextStyle(color: AppColors.muted)),
                                const SizedBox(height: 4),
                                Chip(
                                  label: Text('${perWeek(sub.subject)} periods a week'),
                                  visualDensity: VisualDensity.compact,
                                ),
                              ],
                            ),
                          ),
                          FilledButton.tonal(onPressed: () => _open(sub, w), child: const Text('Open')),
                        ],
                      ),
                    ),
                  ),
              ],
            ],
          );
        },
      ),
    );
  }
}

// ------------------------------------------------------------ ATTENDANCE

/// The student's own attendance, a month at a time, as marked by the class in-charge.
class StudentAttendanceTab extends StatefulWidget {
  const StudentAttendanceTab({super.key});

  @override
  State<StudentAttendanceTab> createState() => _StudentAttendanceTabState();
}

class _StudentAttendanceTabState extends State<StudentAttendanceTab> {
  static const _months = ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October',
      'November', 'December'];
  static const _heads = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

  final _p = AuthService.profile;
  DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);
  late Future<Map<int, String>> _days = _load();

  Future<Map<int, String>> _load() => _p?.schoolId == null
      ? Future.value(const <int, String>{})
      : AttendanceService.studentMonth(_p!.schoolId!, _p.uid, _month);

  void _move(int by) {
    final next = DateTime(_month.year, _month.month + by);
    final now = DateTime.now();
    if (next.isAfter(DateTime(now.year, now.month))) return;
    setState(() {
      _month = next;
      _days = _load();
    });
  }

  Color _color(String? s) => switch (s) {
        'Present' => const Color(0xFF16A34A),
        'Absent' => AppColors.danger,
        'Leave' => AppColors.gold,
        _ => AppColors.line,
      };

  Widget _count(String label, int n, Color c) => Column(children: [
        Text('$n', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: c)),
        Text(label, style: const TextStyle(color: AppColors.muted, fontSize: 12)),
      ]);

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final isThisMonth = _month.year == now.year && _month.month == now.month;
    return FutureBuilder<Map<int, String>>(
      future: _days,
      builder: (context, snap) {
        final days = snap.data ?? const <int, String>{};
        final present = days.values.where((s) => s == 'Present').length;
        final absent = days.values.where((s) => s == 'Absent').length;
        final leave = days.values.where((s) => s == 'Leave').length;
        final marked = present + absent + leave;
        final inMonth = DateTime(_month.year, _month.month + 1, 0).day;
        final offset = DateTime(_month.year, _month.month, 1).weekday - 1;
        return ListView(
          padding: _pad,
          children: [
            _title('My attendance', 'Marked by your class in-charge'),
            Row(
              children: [
                IconButton(onPressed: () => _move(-1), icon: const Icon(Icons.chevron_left_rounded)),
                Expanded(
                  child: Text('${_months[_month.month - 1]} ${_month.year}',
                      textAlign: TextAlign.center, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: AppColors.navy)),
                ),
                IconButton(onPressed: isThisMonth ? null : () => _move(1), icon: const Icon(Icons.chevron_right_rounded)),
              ],
            ),
            if (snap.hasError) Text('Could not load attendance: ${AuthService.friendly(snap.error!)}'),
            if (snap.connectionState != ConnectionState.done) const LinearProgressIndicator(minHeight: 2),
            const SizedBox(height: 8),
            TiltCard(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _count('Present', present, const Color(0xFF16A34A)),
                  _count('Absent', absent, AppColors.danger),
                  _count('Leave', leave, AppColors.gold),
                  _count('Attendance', marked == 0 ? 0 : (present * 100 / marked).round(), AppColors.navy),
                ],
              ),
            ),
            if (marked > 0)
              const Padding(
                padding: EdgeInsets.only(top: 4),
                child: Text('Attendance is the % of marked days you were present.', style: TextStyle(color: AppColors.muted, fontSize: 12)),
              ),
            const SizedBox(height: 12),
            TiltCard(
              child: Column(
                children: [
                  Row(children: [
                    for (final h in _heads)
                      Expanded(
                        child: Text(h,
                            textAlign: TextAlign.center,
                            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.muted)),
                      ),
                  ]),
                  const SizedBox(height: 6),
                  GridView.count(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    crossAxisCount: 7,
                    mainAxisSpacing: 6,
                    crossAxisSpacing: 6,
                    childAspectRatio: 1.15,
                    children: [
                      for (var i = 0; i < offset; i++) const SizedBox(),
                      for (var d = 1; d <= inMonth; d++)
                        Container(
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: days[d] == null ? Colors.transparent : _color(days[d]).withValues(alpha: 0.18),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: isThisMonth && d == now.day ? AppColors.navy : _color(days[d]).withValues(alpha: days[d] == null ? 0.4 : 1),
                              width: isThisMonth && d == now.day ? 2 : 1,
                            ),
                          ),
                          child: Text('$d',
                              style: TextStyle(
                                  fontWeight: days[d] == null ? FontWeight.w500 : FontWeight.w800,
                                  color: days[d] == null ? AppColors.muted : _color(days[d]))),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Wrap(spacing: 14, runSpacing: 6, children: [
              for (final s in ['Present', 'Absent', 'Leave'])
                Row(mainAxisSize: MainAxisSize.min, children: [
                  Container(width: 12, height: 12, decoration: BoxDecoration(color: _color(s), borderRadius: BorderRadius.circular(3))),
                  const SizedBox(width: 6),
                  Text(s, style: const TextStyle(fontSize: 12)),
                ]),
              const Text('Blank: not marked / holiday', style: TextStyle(fontSize: 12, color: AppColors.muted)),
            ]),
          ],
        );
      },
    );
  }
}

// ------------------------------------------------------------ EVENTS & EXAMS

/// Upcoming exams and school events for the student's class and the whole school.
class StudentEventsTab extends StatefulWidget {
  const StudentEventsTab({super.key});

  @override
  State<StudentEventsTab> createState() => _StudentEventsTabState();
}

class _StudentEventsTabState extends State<StudentEventsTab> {
  final _events = _myEvents();
  String _kind = EventService.exam;

  @override
  Widget build(BuildContext context) => ListView(
        padding: _pad,
        children: [
          _title('Events & exams', 'Planned by your teachers and school'),
          SegmentedButton<String>(
            segments: const [
              ButtonSegment(value: EventService.exam, label: Text('Exams'), icon: Icon(Icons.event_note_rounded)),
              ButtonSegment(value: EventService.event, label: Text('Events'), icon: Icon(Icons.celebration_rounded)),
            ],
            selected: {_kind},
            onSelectionChanged: (v) => setState(() => _kind = v.first),
          ),
          const SizedBox(height: 12),
          EventList(
            stream: _events,
            kind: _kind,
            emptyText: _kind == EventService.exam ? 'No exams planned yet.' : 'No upcoming events.',
          ),
        ],
      );
}

// ------------------------------------------------------------ ONLINE TESTS

/// Tests the teachers posted for the student's class. Each can be sent once; the score
/// is worked out from the teacher's answer key, which opens after submitting if the teacher allows.
class StudentTestsTab extends StatefulWidget {
  const StudentTestsTab({super.key});

  @override
  State<StudentTestsTab> createState() => _StudentTestsTabState();
}

class _StudentTestsTabState extends State<StudentTestsTab> {
  final _schoolId = AuthService.profile?.schoolId;
  final _classId = _myClassId();
  late final _quizzes = _classId == null ? null : QuizService.watchClass(_schoolId!, _classId);
  late final _mine = _schoolId == null ? null : QuizService.watchMySubmissions(_schoolId);
  Quiz? _taking;
  Quiz? _reviewing;

  @override
  Widget build(BuildContext context) {
    if (_taking != null) {
      return _TakeQuiz(
        schoolId: _schoolId!,
        quiz: _taking!,
        onDone: (sent) => setState(() {
          if (sent) _reviewing = _taking;
          _taking = null;
        }),
      );
    }
    return StreamBuilder<Map<String, QuizSubmission>>(
      stream: _mine,
      builder: (context, mineSnap) {
        final mine = mineSnap.data ?? const <String, QuizSubmission>{};
        if (_reviewing != null) {
          final sub = mine[_reviewing!.id];
          return _QuizResult(
            schoolId: _schoolId!,
            quiz: _reviewing!,
            submission: sub,
            onBack: () => setState(() => _reviewing = null),
          );
        }
        return ListView(
          padding: _pad,
          children: [
            _title('Online tests', 'Posted by your teachers. You can send each test once.'),
            if (_quizzes == null)
              const Text('Your class is not set yet. Please ask the school office.', style: TextStyle(color: AppColors.muted))
            else
              StreamBuilder<List<Quiz>>(
                stream: _quizzes,
                builder: (context, snap) {
                  if (snap.hasError) return Text('Could not load: ${snap.error}', style: const TextStyle(color: Colors.red));
                  if (!snap.hasData || !mineSnap.hasData && !mineSnap.hasError) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  final list = snap.data!;
                  if (list.isEmpty) return const Text('No tests yet. Your teachers will post them here.', style: TextStyle(color: AppColors.muted));
                  final todo = [for (final q in list) if (!mine.containsKey(q.id)) q];
                  final done = [for (final q in list) if (mine.containsKey(q.id)) q];
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('To do (${todo.length})', style: const TextStyle(fontWeight: FontWeight.w800, color: AppColors.navy)),
                      const SizedBox(height: 8),
                      if (todo.isEmpty) const Text('All done!', style: TextStyle(color: AppColors.muted)),
                      for (final q in todo) _quizTile(q, 'Start', () => setState(() => _taking = q)),
                      const SizedBox(height: 16),
                      Text('Sent (${done.length})', style: const TextStyle(fontWeight: FontWeight.w800, color: AppColors.navy)),
                      const SizedBox(height: 8),
                      for (final q in done) _quizTile(q, q.resultsOpen ? 'See score' : 'Waiting for results', () => setState(() => _reviewing = q)),
                    ],
                  );
                },
              ),
          ],
        );
      },
    );
  }

  Widget _quizTile(Quiz q, String action, VoidCallback onTap) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: TiltCard(
          onTap: onTap,
          child: ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.quiz_outlined, color: AppColors.teal),
            title: Text(q.title, style: const TextStyle(fontWeight: FontWeight.w700)),
            subtitle: Text('${q.subject} · ${q.questions.length} questions · ${q.teacherName}'),
            trailing: Text(action, style: const TextStyle(color: AppColors.teal, fontWeight: FontWeight.w700)),
          ),
        ),
      );
}

class _TakeQuiz extends StatefulWidget {
  const _TakeQuiz({required this.schoolId, required this.quiz, required this.onDone});
  final String schoolId;
  final Quiz quiz;
  final void Function(bool sent) onDone;

  @override
  State<_TakeQuiz> createState() => _TakeQuizState();
}

class _TakeQuizState extends State<_TakeQuiz> {
  late final List<int?> _answers = List.filled(widget.quiz.questions.length, null);
  bool _sending = false;

  Future<void> _send() async {
    final missing = _answers.where((a) => a == null).length;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Send your answers?'),
        content: Text(missing == 0
            ? 'You can send this test only once.'
            : '$missing question${missing == 1 ? ' is' : 's are'} not answered and will count as wrong. You can send only once.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Go back')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Send')),
        ],
      ),
    );
    if (ok != true) return;
    setState(() => _sending = true);
    try {
      await QuizService.submit(widget.schoolId, widget.quiz, [for (final a in _answers) a ?? -1]);
      ActivityLog.log('Finished a test', detail: widget.quiz.title);
      widget.onDone(true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _sending = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not send: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final q = widget.quiz;
    return ListView(
      padding: _pad,
      children: [
        Row(
          children: [
            IconButton(onPressed: _sending ? null : () => widget.onDone(false), icon: const Icon(Icons.arrow_back)),
            Expanded(child: _title(q.title, '${q.subject} · ${q.questions.length} questions')),
          ],
        ),
        for (var i = 0; i < q.questions.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: TiltCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('${i + 1}. ${q.questions[i].text}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 6),
                  RadioGroup<int>(
                    groupValue: _answers[i],
                    onChanged: (v) => setState(() => _answers[i] = v),
                    child: Column(
                      children: [
                        for (var o = 0; o < q.questions[i].options.length; o++)
                          RadioListTile<int>(
                            contentPadding: EdgeInsets.zero,
                            dense: true,
                            value: o,
                            title: Text(q.questions[i].options[o]),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        FilledButton(onPressed: _sending ? null : _send, child: Text(_sending ? 'Sending...' : 'Send answers')),
      ],
    );
  }
}

class _QuizResult extends StatefulWidget {
  const _QuizResult({required this.schoolId, required this.quiz, required this.submission, required this.onBack});
  final String schoolId;
  final Quiz quiz;
  final QuizSubmission? submission;
  final VoidCallback onBack;

  @override
  State<_QuizResult> createState() => _QuizResultState();
}

class _QuizResultState extends State<_QuizResult> {
  Future<List<int>?>? _key;

  @override
  Widget build(BuildContext context) {
    final q = widget.quiz;
    final sub = widget.submission;
    // Read the key only once our submission is saved on the server (the rules check that it exists);
    // until then the submitted time is still empty.
    final saved = sub != null && sub.at != null;
    if (saved && q.resultsOpen) _key ??= QuizService.key(widget.schoolId, q.id);
    return ListView(
      padding: _pad,
      children: [
        Row(
          children: [
            IconButton(onPressed: widget.onBack, icon: const Icon(Icons.arrow_back)),
            Expanded(child: _title(q.title, '${q.subject} · ${q.teacherName}')),
          ],
        ),
        if (!saved)
          const Center(child: CircularProgressIndicator())
        else if (!q.resultsOpen)
          const TiltCard(
            child: ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(Icons.check_circle, color: Colors.green),
              title: Text('Your answers were sent'),
              subtitle: Text('Your teacher will share the results soon.'),
            ),
          )
        else
          FutureBuilder<List<int>?>(
            future: _key,
            builder: (context, snap) {
              if (snap.hasError) return Text('Could not load the result: ${snap.error}', style: const TextStyle(color: Colors.red));
              if (snap.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
              final key = snap.data;
              if (key == null) return const Text('Results are not open yet.', style: TextStyle(color: AppColors.muted));
              final score = QuizService.score(sub.answers, key);
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TiltCard(
                    child: Column(
                      children: [
                        const Icon(Icons.emoji_events, size: 56, color: AppColors.gold),
                        Text('Score: $score of ${key.length}', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
                        Text('${(score * 100 / (key.isEmpty ? 1 : key.length)).round()}%', style: const TextStyle(color: AppColors.muted)),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  for (var i = 0; i < q.questions.length && i < key.length; i++) _answerRow(i, sub.answers, key),
                ],
              );
            },
          ),
      ],
    );
  }

  Widget _answerRow(int i, List<int> answers, List<int> key) {
    final question = widget.quiz.questions[i];
    final mine = i < answers.length ? answers[i] : -1;
    final right = mine == key[i];
    String opt(int o) => o >= 0 && o < question.options.length ? question.options[o] : 'Not answered';
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: TiltCard(
        child: ListTile(
          contentPadding: EdgeInsets.zero,
          leading: Icon(right ? Icons.check_circle : Icons.cancel, color: right ? Colors.green : Colors.red),
          title: Text('${i + 1}. ${question.text}'),
          subtitle: Text(right ? 'Your answer: ${opt(mine)}' : 'Your answer: ${opt(mine)}\nRight answer: ${opt(key[i])}'),
        ),
      ),
    );
  }
}

// ------------------------------------------------------------ REVIEW TEACHERS

/// The student rates a teacher of their class. The school admin checks it first; the teacher then
/// sees the stars and words, never the student's name.
class StudentReviewTab extends StatefulWidget {
  const StudentReviewTab({super.key});

  @override
  State<StudentReviewTab> createState() => _StudentReviewTabState();
}

class _StudentReviewTabState extends State<StudentReviewTab> {
  final _schoolId = AuthService.profile?.schoolId;
  final _classId = _myClassId();
  late final _teachers = _classId == null ? null : TeacherReviewService.teachersOf(_schoolId!, _classId);
  late final _mine = _schoolId == null ? null : TeacherReviewService.watchMine(_schoolId);
  final _text = TextEditingController();
  String? _teacherUid;
  int _stars = 0;
  bool _sending = false;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _submit(List<({String uid, String name, String subject})> teachers) async {
    final t = teachers.where((t) => t.uid == _teacherUid).firstOrNull;
    if (t == null || _stars == 0) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Choose a teacher and a star rating.')));
      return;
    }
    setState(() => _sending = true);
    try {
      await TeacherReviewService.submit(_schoolId!,
          classId: _classId!, teacherUid: t.uid, teacherName: t.name, subject: t.subject, rating: _stars, text: _text.text);
      ActivityLog.log('Submitted a review', detail: '${t.name} · $_stars stars');
      if (!mounted) return;
      setState(() {
        _text.clear();
        _stars = 0;
        _teacherUid = null;
      });
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Thank you. The school checks your review before the teacher sees it.')));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not send: ${AuthService.friendly(e)}')));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_teachers == null) {
      return ListView(padding: _pad, children: [
        _title('Review your teachers'),
        const Text('Your class is not set yet. Please ask the school office.', style: TextStyle(color: AppColors.muted)),
      ]);
    }
    return ListView(
      padding: _pad,
      children: [
        _title('Review your teachers', 'The school checks each review first. Your teacher never sees your name.'),
        FutureBuilder<List<({String uid, String name, String subject})>>(
          future: _teachers,
          builder: (context, snap) {
            if (snap.hasError) return Text('Could not load teachers: ${snap.error}', style: const TextStyle(color: Colors.red));
            if (!snap.hasData) return const Center(child: CircularProgressIndicator());
            final teachers = snap.data!;
            if (teachers.isEmpty) {
              return const Text('No teachers have been set for your class yet.', style: TextStyle(color: AppColors.muted));
            }
            return TiltCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  DropdownButtonFormField<String>(
                    initialValue: _teacherUid,
                    decoration: const InputDecoration(labelText: 'Teacher'),
                    items: [for (final t in teachers) DropdownMenuItem(value: t.uid, child: Text('${t.name} · ${t.subject}'))],
                    onChanged: (v) => setState(() => _teacherUid = v),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: List.generate(
                      5,
                      (i) => IconButton(
                        tooltip: '${i + 1} star${i == 0 ? '' : 's'}',
                        onPressed: () => setState(() => _stars = i + 1),
                        icon: Icon(i < _stars ? Icons.star : Icons.star_border, color: AppColors.gold, size: 30),
                      ),
                    ),
                  ),
                  TextField(
                    controller: _text,
                    maxLines: 3,
                    maxLength: 1000,
                    decoration: const InputDecoration(labelText: 'What went well, and what could be better?'),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: _sending ? null : () => _submit(teachers),
                      child: Text(_sending ? 'Sending...' : 'Send review'),
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text('Reviewing the same teacher again replaces your earlier review.',
                      style: TextStyle(color: AppColors.muted, fontSize: 12)),
                ],
              ),
            );
          },
        ),
        const SizedBox(height: 20),
        const Text('My reviews', style: TextStyle(fontWeight: FontWeight.w800, color: AppColors.navy)),
        const SizedBox(height: 8),
        StreamBuilder<List<TeacherReview>>(
          stream: _mine,
          builder: (context, snap) {
            if (snap.hasError) return Text('Could not load: ${snap.error}', style: const TextStyle(color: Colors.red));
            if (!snap.hasData) return const Center(child: CircularProgressIndicator());
            if (snap.data!.isEmpty) return const Text('You have not written any reviews yet.', style: TextStyle(color: AppColors.muted));
            return Column(
              children: [
                for (final r in snap.data!)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: TiltCard(
                      child: ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text('${r.teacherName} · ${r.subject}', style: const TextStyle(fontWeight: FontWeight.w700)),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(children: [for (var i = 0; i < 5; i++) Icon(i < r.rating ? Icons.star : Icons.star_border, color: AppColors.gold, size: 16)]),
                            if (r.text.isNotEmpty) Text(r.text),
                          ],
                        ),
                        trailing: _statusPill(r.status),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }

  Widget _statusPill(String status) {
    final (label, color) = switch (status) {
      'approved' => ('Shown to teacher', Colors.green),
      'rejected' => ('Not approved', Colors.red),
      _ => ('Waiting for school', Colors.orange),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(20)),
      child: Text(label, style: TextStyle(color: color, fontWeight: FontWeight.w700, fontSize: 12)),
    );
  }
}

// ------------------------------------------------------------ STUDY TIPS

/// Study tips worked out from the student's own marks, attendance, homework, exams and focus time.
class StudentInsightsTab extends StatefulWidget {
  const StudentInsightsTab({super.key});

  @override
  State<StudentInsightsTab> createState() => _StudentInsightsTabState();
}

class _StudentInsightsTabState extends State<StudentInsightsTab> {
  late Future<List<Insight>>? _tips = _load();

  Future<List<Insight>>? _load() {
    final p = AuthService.profile;
    final classId = _myClassId();
    if (p == null || p.schoolId == null || classId == null) return null;
    return _gather(p.schoolId!, p.uid, classId);
  }

  static Future<List<Insight>> _gather(String schoolId, String uid, String classId) async {
    final results = await Future.wait([
      ProgressService.load(schoolId, uid, classId),
      FocusService.watch(schoolId, uid, FocusService.weekStart()).first,
      EventService.watchForParent(schoolId, [classId]).first,
      HomeworkService.watchClass(schoolId, classId).first,
      HomeworkService.watchDone(schoolId, uid).first,
    ]);
    final progress = results[0] as Progress;
    final focus = <String, int>{};
    for (final f in results[1] as List<FocusSession>) {
      focus[f.subject] = (focus[f.subject] ?? 0) + f.minutes;
    }
    final exams = <UpcomingExam>[
      for (final e in results[2] as List<SchoolEvent>)
        if (e.isExam && DateTime.tryParse(e.date) != null) (title: e.title, subject: e.subject, date: DateTime.parse(e.date)),
    ];
    final done = results[4] as Map<String, bool>;
    final todayKey = EventService.dateKey(DateTime.now());
    final pending = [for (final h in results[3] as List<Homework>) if (done[h.id] != true) h];
    final overdue = pending.where((h) => h.dueDate.isNotEmpty && h.dueDate.compareTo(todayKey) < 0).length;
    return InsightService.build(
      progress: progress,
      focusMinutes: focus,
      exams: exams,
      overdueHomework: overdue,
      pendingHomework: pending.length,
    );
  }

  static const _look = <String, (IconData, Color)>{
    'exam': (Icons.event_note_rounded, Color(0xFF4F46E5)),
    'homework': (Icons.assignment_late_outlined, Color(0xFFF97316)),
    'weak': (Icons.trending_flat_rounded, Color(0xFFDC2626)),
    'down': (Icons.trending_down_rounded, Color(0xFFDC2626)),
    'up': (Icons.trending_up_rounded, Color(0xFF16A34A)),
    'attendance': (Icons.event_available_rounded, Color(0xFF0891B2)),
    'strong': (Icons.emoji_events_outlined, AppColors.gold),
    'focus': (Icons.timer_outlined, Color(0xFF7C3AED)),
    'start': (Icons.auto_awesome, AppColors.gold),
  };

  @override
  Widget build(BuildContext context) => RefreshIndicator(
        onRefresh: () async {
          setState(() => _tips = _load());
          await _tips;
        },
        child: ListView(
          padding: _pad,
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            _title('Study tips', 'Made from your own marks, attendance, homework, exams and focus time. Pull down to refresh.'),
            if (_tips == null)
              const Text('Your class is not set yet. Please ask the school office.', style: TextStyle(color: AppColors.muted))
            else
              FutureBuilder<List<Insight>>(
                future: _tips,
                builder: (context, snap) {
                  if (snap.hasError) return Text('Could not load: ${snap.error}', style: const TextStyle(color: Colors.red));
                  if (!snap.hasData) return const Center(child: CircularProgressIndicator());
                  if (snap.data!.isEmpty) {
                    return const Text('All looks good. Keep up your routine!', style: TextStyle(color: AppColors.muted));
                  }
                  return Column(
                    children: [
                      for (final t in snap.data!)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: TiltCard(
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Icon(_look[t.kind]?.$1 ?? Icons.lightbulb_outline, color: _look[t.kind]?.$2 ?? AppColors.gold),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(t.title, style: const TextStyle(fontWeight: FontWeight.w800, color: AppColors.navy)),
                                      const SizedBox(height: 2),
                                      Text(t.text),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  );
                },
              ),
          ],
        ),
      );
}

// ------------------------------------------------------------ MESSAGES

/// The student's conversations with their teachers. Their parents are in the same conversations.
class StudentMessagesTab extends StatefulWidget {
  const StudentMessagesTab({super.key});

  @override
  State<StudentMessagesTab> createState() => _StudentMessagesTabState();
}

class _StudentMessagesTabState extends State<StudentMessagesTab> {
  final _schoolId = AuthService.profile?.schoolId;
  final _classId = _myClassId();
  late final _threads = _schoolId == null ? null : ChatService.watchChildThreads(_schoolId, AuthService.profile!.uid);

  @override
  Widget build(BuildContext context) => ListView(
        padding: _pad,
        children: [
          _title('Messages', 'Ask your teachers about lessons and homework. Your parents can see these messages too.'),
          if (_threads == null || _classId == null)
            const Text('Your class is not set yet. Please ask the school office.', style: TextStyle(color: AppColors.muted))
          else
            ChatInbox(
              schoolId: _schoolId!,
              threads: _threads,
              contacts: () => ChatService.studentContacts(_schoolId, _classId),
              titleOf: (t) => t.teacherName,
              emptyText: 'No messages yet. Tap "New message" to write to a teacher.',
            ),
        ],
      );
}
