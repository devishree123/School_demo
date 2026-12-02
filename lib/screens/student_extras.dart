import 'dart:async';

import 'package:flutter/material.dart';

import '../data/mock_data.dart';
import '../services/activity_log.dart';
import '../services/auth_service.dart';
import '../theme.dart';
import '../widgets/tilt_card.dart';

const _pad = EdgeInsets.all(16);

/// XP, level and streak for the student (kept while the app is open; sample values to start).
class StudentProgress {
  static int xp = 120;
  static int streak = 3;
  static final Set<String> doneHomework = {'Science: Draw and label a plant cell'};

  static int get level => xp ~/ 100 + 1;
  static double get levelProgress => (xp % 100) / 100;

  static void add(int points) => xp += points;
}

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
    final pending = homework.where((h) => !StudentProgress.doneHomework.contains('${h['subject']}: ${h['task']}')).length;
    final hour = DateTime.now().hour;
    final greeting = hour < 12 ? 'Good morning' : (hour < 17 ? 'Good afternoon' : 'Good evening');

    Widget stat(IconData icon, String value, String label, Color color) => Expanded(
          child: TiltCard(
            child: Column(
              children: [
                Icon(icon, color: color),
                const SizedBox(height: 6),
                Text(value, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: AppColors.navy)),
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
              const SizedBox(height: 4),
              Text('Level ${StudentProgress.level} · ${StudentProgress.xp} XP',
                  style: const TextStyle(color: Colors.white70, fontWeight: FontWeight.w600)),
              const SizedBox(height: 10),
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(
                  value: StudentProgress.levelProgress,
                  minHeight: 10,
                  backgroundColor: Colors.white24,
                  valueColor: const AlwaysStoppedAnimation(AppColors.gold),
                ),
              ),
              const SizedBox(height: 4),
              Text('${100 - StudentProgress.xp % 100} XP to level ${StudentProgress.level + 1}',
                  style: const TextStyle(color: Colors.white70, fontSize: 12)),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            stat(Icons.local_fire_department_rounded, '${StudentProgress.streak}', 'Day streak', const Color(0xFFF97316)),
            const SizedBox(width: 10),
            stat(Icons.menu_book_rounded, '$pending', 'Homework due', AppColors.teal),
            const SizedBox(width: 10),
            stat(Icons.event_available_rounded, '90%', 'Attendance', const Color(0xFF16A34A)),
          ],
        ),
        const SizedBox(height: 16),
        _title("Today's classes"),
        ..._timetableToday.map((p) => Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: TiltCard(
                child: Row(
                  children: [
                    Text(p[0], style: const TextStyle(color: AppColors.muted, fontWeight: FontWeight.w700)),
                    const SizedBox(width: 16),
                    Expanded(child: Text(p[1], style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.navy))),
                    Text(p[2], style: const TextStyle(color: AppColors.muted)),
                  ],
                ),
              ),
            )),
        const SizedBox(height: 8),
        _title('Notices'),
        ..._notices.map((n) => Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: TiltCard(
                child: Row(
                  children: [
                    const Icon(Icons.campaign_rounded, color: AppColors.gold),
                    const SizedBox(width: 12),
                    Expanded(child: Text(n)),
                  ],
                ),
              ),
            )),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          children: [
            ActionChip(avatar: const Icon(Icons.timer_rounded, size: 18), label: const Text('Start focus timer'), onPressed: () => onOpen(5)),
            ActionChip(avatar: const Icon(Icons.assignment_rounded, size: 18), label: const Text('Homework'), onPressed: () => onOpen(2)),
          ],
        ),
      ],
    );
  }
}

const _timetableToday = [
  ['09:00', 'Maths', 'Mr. Ravi'],
  ['10:30', 'Science', 'Mr. Kumar'],
  ['12:15', 'English', 'Ms. Anita'],
  ['14:00', 'Social Studies', 'Ms. Priya'],
];

const _notices = [
  'Annual sports day on 12 Dec: wear your house colours.',
  'Unit test 1 (Maths) on 5 Dec at 09:30.',
  'Library books are due this Friday.',
];

// ------------------------------------------------------------ HOMEWORK

class StudentHomeworkTab extends StatefulWidget {
  const StudentHomeworkTab({super.key});

  @override
  State<StudentHomeworkTab> createState() => _StudentHomeworkTabState();
}

class _StudentHomeworkTabState extends State<StudentHomeworkTab> {
  @override
  Widget build(BuildContext context) {
    final done = StudentProgress.doneHomework;
    return ListView(
      padding: _pad,
      children: [
        _title('Homework', 'Tick it off to earn 20 XP'),
        ...homework.map((h) {
          final key = '${h['subject']}: ${h['task']}';
          final isDone = done.contains(key);
          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: TiltCard(
              child: Row(
                children: [
                  Checkbox(
                    value: isDone,
                    onChanged: isDone
                        ? null
                        : (v) {
                            setState(() {
                              done.add(key);
                              StudentProgress.add(20);
                            });
                            ActivityLog.log('Finished homework', detail: key);
                            ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('+20 XP. Well done!')));
                          },
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('${h['subject']}', style: const TextStyle(color: AppColors.teal, fontWeight: FontWeight.w700, fontSize: 13)),
                        Text('${h['task']}',
                            style: TextStyle(
                                fontWeight: FontWeight.w700,
                                color: AppColors.navy,
                                decoration: isDone ? TextDecoration.lineThrough : null)),
                        Text('Due: ${h['due']}', style: const TextStyle(color: AppColors.muted)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        }),
      ],
    );
  }
}

// ------------------------------------------------------------ MARKS

class StudentMarksTab extends StatelessWidget {
  const StudentMarksTab({super.key});

  Color _color(int m) => m >= 90 ? const Color(0xFF16A34A) : (m >= 75 ? AppColors.teal : AppColors.gold);

  @override
  Widget build(BuildContext context) {
    final marks = reportCard.map((r) => int.parse(r[1])).toList();
    final avg = marks.reduce((a, b) => a + b) / marks.length;
    final best = reportCard[marks.indexOf(marks.reduce((a, b) => a > b ? a : b))][0];
    return ListView(
      padding: _pad,
      children: [
        _title('My marks', 'Latest report card'),
        Row(
          children: [
            Expanded(
              child: TiltCard(
                child: Column(children: [
                  Text(avg.toStringAsFixed(1), style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: AppColors.navy)),
                  const Text('Average', style: TextStyle(color: AppColors.muted)),
                ]),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: TiltCard(
                child: Column(children: [
                  Text(best, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: AppColors.navy), textAlign: TextAlign.center),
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
              for (final r in reportCard)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(
                    children: [
                      SizedBox(width: 110, child: Text(r[0], style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.navy))),
                      Expanded(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(6),
                          child: LinearProgressIndicator(
                            value: int.parse(r[1]) / 100,
                            minHeight: 12,
                            backgroundColor: AppColors.tealSoft,
                            valueColor: AlwaysStoppedAnimation(_color(int.parse(r[1]))),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      SizedBox(width: 56, child: Text('${r[1]} · ${r[2]}', style: const TextStyle(fontWeight: FontWeight.w700))),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

// ------------------------------------------------------------ TIMETABLE

class StudentTimetableTab extends StatelessWidget {
  const StudentTimetableTab({super.key});

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: _pad,
      children: [
        _title('Timetable', 'Your classes today'),
        ..._timetableToday.map((p) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: TiltCard(
                child: Row(
                  children: [
                    Text(p[0], style: const TextStyle(color: AppColors.muted, fontWeight: FontWeight.w700)),
                    const SizedBox(width: 16),
                    Expanded(child: Text(p[1], style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.navy))),
                    Text(p[2], style: const TextStyle(color: AppColors.muted)),
                  ],
                ),
              ),
            )),
        const SizedBox(height: 8),
        _title('Exams coming up'),
        ...examPlanner.map((e) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: TiltCard(
                child: Row(
                  children: [
                    const Icon(Icons.event_note_rounded, color: AppColors.gold),
                    const SizedBox(width: 12),
                    Expanded(child: Text(e[0], style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.navy))),
                    Text('${e[1]} · ${e[2]}', style: const TextStyle(color: AppColors.muted)),
                  ],
                ),
              ),
            )),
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
  static const _minutes = [15, 25, 45];
  int _choice = 1;
  late int _left = _minutes[_choice] * 60;
  Timer? _timer;
  String _subject = 'Maths';

  bool get _running => _timer != null;

  void _start() {
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (_left <= 1) {
        t.cancel();
        _timer = null;
        final mins = _minutes[_choice];
        StudentProgress.add(mins);
        ActivityLog.log('Finished a focus session', detail: '$_subject · $mins min');
        if (mounted) {
          setState(() => _left = mins * 60);
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Session done. +$mins XP!')));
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

  @override
  Widget build(BuildContext context) {
    final mm = (_left ~/ 60).toString().padLeft(2, '0');
    final ss = (_left % 60).toString().padLeft(2, '0');
    final xp = StudentProgress.xp;
    final badges = <(String, String, IconData, int)>[
      ('Starter', '50 XP', Icons.emoji_events_rounded, 50),
      ('Learner', '150 XP', Icons.school_rounded, 150),
      ('Scholar', '300 XP', Icons.military_tech_rounded, 300),
      ('Champion', '600 XP', Icons.workspace_premium_rounded, 600),
    ];

    return ListView(
      padding: _pad,
      children: [
        _title('Focus timer', 'Study without distractions. Each finished minute earns 1 XP.'),
        TiltCard(
          child: Column(
            children: [
              DropdownButtonFormField<String>(
                initialValue: _subject,
                decoration: const InputDecoration(labelText: 'Subject'),
                items: const ['Maths', 'Science', 'English', 'Social Studies', 'Computer']
                    .map((s) => DropdownMenuItem(value: s, child: Text(s)))
                    .toList(),
                onChanged: _running ? null : (v) => setState(() => _subject = v ?? _subject),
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
                onPressed: _running ? _stop : _start,
                icon: Icon(_running ? Icons.stop_rounded : Icons.play_arrow_rounded),
                label: Text(_running ? 'Give up' : 'Start'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        _title('My badges', '$xp XP so far'),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final b in badges)
              SizedBox(
                width: 150,
                child: TiltCard(
                  child: Column(
                    children: [
                      Icon(b.$3, size: 34, color: xp >= b.$4 ? AppColors.gold : AppColors.line),
                      Text(b.$1, style: TextStyle(fontWeight: FontWeight.w800, color: xp >= b.$4 ? AppColors.navy : AppColors.muted)),
                      Text(xp >= b.$4 ? 'Unlocked' : 'Reach ${b.$2}', style: const TextStyle(fontSize: 12, color: AppColors.muted)),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}
